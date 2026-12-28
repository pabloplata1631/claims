import contextlib
import datetime as dt
import importlib.util
import io
import json
from pathlib import Path
import sys
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch

ETL = Path(__file__).resolve().parents[1] / 'etl'
sys.path.insert(0, str(ETL))
spec = importlib.util.spec_from_file_location('run_daily', ETL / 'run_daily.py')
daily = importlib.util.module_from_spec(spec)
spec.loader.exec_module(daily)


class FakeCursor:
    def __init__(self, connection):
        self.connection = connection

    def execute(self, sql, *params):
        self.connection.statements.append((sql, params))
        if 'SELECT DB_NAME()' in sql:
            self.row = ('NYC_Operations_Dev', dt.date(2026, 12, 27))
        elif 'DECLARE @r INT' in sql:
            self.row = (self.connection.lock_result,)
        elif "SELECT CONVERT(DATE" in sql:
            self.row = (params[0].date(),)
        else:
            self.row = None
        return self

    def fetchone(self):
        return self.row


class FakeConnection:
    def __init__(self, lock_result=0):
        self.lock_result = lock_result
        self.statements = []
        self.closed = False

    def cursor(self):
        return FakeCursor(self)

    def close(self):
        self.closed = True


class DailyPipelineTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.args = SimpleNamespace(server='local', database='NYC_Operations_Dev',
            start='2026-10-01', end='2026-10-02', borough='BROOKLYN',
            trust_server_certificate=False, resume_run_dir=None)
        self.conn = FakeConnection()
        self.order = []
        patcher = patch.object(daily, 'ROOT', self.root)
        patcher.start()
        self.addCleanup(patcher.stop)

    def extract(self, args):
        self.order.append('extract')
        self.folder = self.root / 'extract'
        self.folder.mkdir()
        self.manifest = {'status': 'extracted', 'eligible_for_sql_load': True,
            'sample_limit': None, 'run_id': 'daily-test',
            'filter': daily.extractor.cohort_filter(args.borough, args.start, args.end),
            'finished_at_utc': '2026-12-27T18:00:00+00:00'}
        (self.folder / 'manifest.json').write_text(json.dumps(self.manifest))
        return {'output': str(self.folder)}

    def load(self, args):
        self.order.append('raw')
        self.assertFalse(args.allow_dev_sample)
        self.assertTrue(args.reuse_existing)
        return {'batch_id': 42}

    def procedure(self, connection, sql, *params):
        if 'usp_load_request_batch' in sql:
            self.order.append('core')
            return {'result': 'Processed'}
        self.order.append('snapshot')
        return {'snapshot_id': 7}

    def invoke(self, **kwargs):
        with contextlib.redirect_stdout(io.StringIO()), patch.object(daily, 'execute_proc', side_effect=self.procedure):
            return daily.run(self.args, connect=lambda *a, **k: self.conn,
                             extract_fn=self.extract, load_fn=kwargs.get('load_fn', self.load))

    def test_success_orders_stages_and_records_success(self):
        result = self.invoke()
        self.assertEqual(self.order, ['extract', 'raw', 'core', 'snapshot'])
        self.assertEqual(result['status'], 'Succeeded')
        self.assertTrue(self.conn.closed)
        self.assertTrue(any("pipeline_status = 'Succeeded'" in sql for sql, _ in self.conn.statements))
        log = json.loads(next((self.root / 'data/logs').glob('*.json')).read_text())
        self.assertEqual(log['snapshot_result']['snapshot_id'], 7)

    def test_raw_failure_stops_core_and_snapshot_and_is_audited(self):
        def fail(_):
            self.order.append('raw')
            raise RuntimeError('forced raw failure')
        with self.assertRaisesRegex(RuntimeError, 'forced raw failure'):
            self.invoke(load_fn=fail)
        self.assertEqual(self.order, ['extract', 'raw'])
        self.assertTrue(any("pipeline_status = 'Failed'" in sql for sql, _ in self.conn.statements))
        log = json.loads(next((self.root / 'data/logs').glob('*.json')).read_text())
        self.assertEqual(log['status'], 'Failed')
        self.assertEqual(log['stage'], 'RawLoading')

    def test_core_failure_does_not_snapshot(self):
        with contextlib.redirect_stdout(io.StringIO()), patch.object(daily, 'execute_proc', side_effect=RuntimeError('core failed')):
            with self.assertRaisesRegex(RuntimeError, 'core failed'):
                daily.run(self.args, connect=lambda *a, **k: self.conn,
                          extract_fn=self.extract, load_fn=self.load)
        self.assertEqual(self.order, ['extract', 'raw'])
        self.assertTrue(any("pipeline_status = 'Failed'" in sql for sql, _ in self.conn.statements))

    def test_overlap_does_not_extract_or_insert_pipeline_row(self):
        self.conn.lock_result = -1
        with self.assertRaisesRegex(ValueError, 'Another daily pipeline'):
            self.invoke()
        self.assertEqual(self.order, [])
        self.assertFalse(any('INSERT audit.pipeline_run' in sql for sql, _ in self.conn.statements))

    def test_resume_uses_existing_extract_and_runs_later_stages(self):
        folder = self.extract(self.args)['output']
        self.order.clear()
        self.args.resume_run_dir = folder
        self.invoke()
        self.assertEqual(self.order, ['raw', 'core', 'snapshot'])

    def test_stale_resume_is_blocked_before_raw_loading(self):
        folder = self.extract(self.args)['output']
        self.manifest['finished_at_utc'] = '2026-12-26T18:00:00+00:00'
        (self.folder / 'manifest.json').write_text(json.dumps(self.manifest))
        self.order.clear()
        self.args.resume_run_dir = folder
        with self.assertRaisesRegex(ValueError, 'fresh same-NYC-day'):
            self.invoke()
        self.assertEqual(self.order, [])

    def test_scope_excludes_partial_today_and_rejects_future_end(self):
        today = dt.date(2026, 12, 27)
        self.assertEqual(daily.validate_scope('2026-10-01', None, ' brooklyn ', today),
                         ('2026-10-01', '2026-12-27', 'BROOKLYN'))
        with self.assertRaises(ValueError): daily.validate_scope('2026-10-01', '2026-12-28', 'BROOKLYN', today)

    def test_prod_database_is_blocked(self):
        self.args.database = 'NYC_Operations_Prod'
        with self.assertRaisesRegex(ValueError, 'DEV'):
            self.invoke()

    def test_manifest_sample_or_mismatched_scope_is_blocked(self):
        self.extract(self.args)
        self.manifest['status'] = 'sample'
        with self.assertRaises(ValueError): daily.validate_observation(self.manifest, '2026-10-01', '2026-10-02', 'BROOKLYN')
        self.manifest['status'] = 'extracted'
        with self.assertRaises(ValueError): daily.validate_observation(self.manifest, '2026-10-01', '2026-10-03', 'BROOKLYN')

    def test_procedure_reader_consumes_all_result_sets(self):
        class Cursor:
            index = 0
            @property
            def description(self):
                return None if self.index == 0 else [('snapshot_id',)]
            def fetchall(self):
                return [(7,)]
            def nextset(self):
                self.index += 1
                return self.index == 1
        self.assertEqual(daily.read_proc_result(Cursor()), {'snapshot_id': 7})


if __name__ == '__main__':
    unittest.main()
