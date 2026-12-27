import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
import contextlib
import io
import sys
from types import SimpleNamespace
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('load_raw', Path(__file__).resolve().parents[1] / 'etl/load_raw.py')
loader = importlib.util.module_from_spec(spec)
spec.loader.exec_module(loader)


class LoadValidationTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.folder = Path(self.tmp.name)
        self.write([{'unique_key': '123'}])

    def write(self, rows):
        data = ''.join(json.dumps(r) + '\n' for r in rows).encode()
        (self.folder / 'records.jsonl').write_bytes(data)
        (self.folder / 'manifest.json').write_text(json.dumps({
            'status': 'sample', 'eligible_for_sql_load': False, 'dataset_id': 'erm2-nwe9',
            'run_id': 'test-run', 'source_count_before': 10,
            'extracted_distinct_requests': len(rows), 'jsonl_sha256': hashlib.sha256(data).hexdigest()}))

    def test_explicit_dev_sample_accepted(self):
        manifest, rows, sample = loader.validate_run(self.folder, 'NYC_Operations_Dev', True)
        self.assertEqual(len(rows), 1)
        self.assertTrue(sample)

    def test_sample_requires_explicit_flag(self):
        with self.assertRaises(ValueError): loader.validate_run(self.folder, 'NYC_Operations_Dev', False)

    def test_prod_target_rejected(self):
        with self.assertRaises(ValueError): loader.validate_run(self.folder, 'NYC_Operations_Prod', True)

    def test_tampered_file_rejected(self):
        (self.folder / 'records.jsonl').write_text('{"unique_key":"changed"}\n')
        with self.assertRaises(ValueError): loader.validate_run(self.folder, 'NYC_Operations_Dev', True)

    def test_duplicate_ids_rejected(self):
        self.write([{'unique_key': '123'}, {'unique_key': '123'}])
        with self.assertRaises(ValueError): loader.validate_run(self.folder, 'NYC_Operations_Dev', True)

    def test_legacy_windows_line_endings_accepted(self):
        path = self.folder / 'records.jsonl'
        path.write_bytes(path.read_bytes().replace(b'\n', b'\r\n'))
        self.assertEqual(len(loader.validate_run(self.folder, 'NYC_Operations_Dev', True)[1]), 1)

    def test_failed_marker_rejected(self):
        (self.folder / '_FAILED.json').write_text('{}')
        with self.assertRaises(ValueError): loader.validate_run(self.folder, 'NYC_Operations_Dev', True)

    def fake_connection(self, payload=None):
        test = self
        class Connection:
            committed = False
            rolled_back = False
            statements = []
            def cursor(self): return self
            def execute(self, sql, *params):
                self.statements.append(sql)
                if 'SELECT DB_NAME()' in sql: self.row = ('NYC_Operations_Dev',)
                elif 'SELECT batch_id' in sql: self.row = (5,)
                elif 'SELECT source_name' in sql: self.row = ('NYC311_DEV_SAMPLE', 'Succeeded', 1)
                return self
            def fetchone(self): return self.row
            def fetchall(self):
                original = (test.folder / 'records.jsonl').read_text().strip()
                return [('123', payload if payload is not None else original)]
            def commit(self): self.committed = True
            def rollback(self): self.rolled_back = True
            def close(self): pass
        return Connection()

    def run_with_connection(self, conn, reuse):
        args = SimpleNamespace(run_dir=str(self.folder), database='NYC_Operations_Dev',
            server='local', allow_dev_sample=True, trust_server_certificate=False, reuse_existing=reuse)
        with patch.dict(sys.modules, {'pyodbc': SimpleNamespace(connect=lambda *a, **k: conn)}), contextlib.redirect_stdout(io.StringIO()):
            return loader.load(args)

    def test_recovery_reuses_only_matching_completed_raw_batch(self):
        conn = self.fake_connection()
        self.assertEqual(self.run_with_connection(conn, True)['batch_id'], 5)
        self.assertTrue(conn.committed)
        self.assertFalse(any('INSERT' in sql for sql in conn.statements))

    def test_recovery_rejects_changed_database_payload(self):
        conn = self.fake_connection('{"unique_key":"tampered"}')
        with self.assertRaisesRegex(ValueError, 'does not match'):
            self.run_with_connection(conn, True)
        self.assertTrue(conn.rolled_back)
        self.assertFalse(conn.committed)

    def test_manual_loader_still_rejects_duplicate_run_by_default(self):
        conn = self.fake_connection()
        with self.assertRaisesRegex(ValueError, 'already exists'):
            self.run_with_connection(conn, False)
        self.assertTrue(conn.rolled_back)


if __name__ == '__main__': unittest.main()
