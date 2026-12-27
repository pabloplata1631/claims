"""Run one full-cohort DEV refresh through an immutable daily snapshot."""
import argparse
import datetime as dt
import json
from pathlib import Path
from types import SimpleNamespace
import uuid

import extract as extractor
import load_raw

ROOT = Path(__file__).resolve().parents[1]


def validate_scope(start, end, borough, today):
    start_date = dt.date.fromisoformat(start)
    end_date = dt.date.fromisoformat(end) if end else today
    borough = borough.strip().upper()
    if borough not in {'BROOKLYN', 'MANHATTAN', 'BRONX', 'QUEENS', 'STATEN ISLAND'}:
        raise ValueError('Use a recognized NYC borough.')
    if not start_date < end_date <= today:
        raise ValueError('Start must precede exclusive end; end must not exceed today in NYC.')
    return start_date.isoformat(), end_date.isoformat(), borough


def validate_observation(manifest, start, end, borough):
    if (manifest.get('status') != 'extracted' or manifest.get('eligible_for_sql_load') is not True
            or manifest.get('sample_limit') is not None):
        raise ValueError('The daily pipeline requires a complete extract, not a sample.')
    if manifest.get('filter') != extractor.cohort_filter(borough, start, end):
        raise ValueError('Extract filter differs from the requested daily cohort.')
    observed = dt.datetime.fromisoformat(manifest['finished_at_utc'])
    if observed.tzinfo is None:
        raise ValueError('Extract observation must have an explicit timezone.')
    return observed.astimezone(dt.timezone.utc).replace(tzinfo=None)


def read_proc_result(cursor):
    result = None
    while True:
        if cursor.description:
            columns = [c[0] for c in cursor.description]
            rows = cursor.fetchall()
            if rows:
                result = dict(zip(columns, rows[-1]))
        if not cursor.nextset():
            break
    if result is None:
        raise ValueError('Stored procedure did not return a result.')
    return result


def execute_proc(connection, sql, *params):
    cursor = connection.cursor()
    try:
        cursor.execute(sql, *params)
        return read_proc_result(cursor)
    finally:
        cursor.close()


def run(args, *, connect=None, extract_fn=None, load_fn=None):
    if not args.database.lower().endswith('_dev'):
        raise ValueError('This first pipeline supports DEV databases only.')
    if connect is None:
        import pyodbc
        connect = pyodbc.connect
    extract_fn = extract_fn or extractor.run
    load_fn = load_fn or load_raw.load
    run_id = str(uuid.uuid4())
    logs = ROOT / 'data' / 'logs'
    logs.mkdir(parents=True, exist_ok=True)
    log_file = logs / f'pipeline_{run_id}.json'
    result = {'pipeline_run_id': run_id, 'status': 'Running', 'stage': 'Connecting'}
    connection = None
    audited = False
    locked = False
    cursor = None
    try:
        connection = connect(
            'DRIVER={ODBC Driver 18 for SQL Server};'
            f'SERVER={load_raw.odbc_value(args.server)};DATABASE={load_raw.odbc_value(args.database)};'
            'Trusted_Connection=yes;Encrypt=yes;'
            f'TrustServerCertificate={"yes" if args.trust_server_certificate else "no"};',
            timeout=15, autocommit=True)
        cursor = connection.cursor()
        actual_db, today = cursor.execute("""
            SELECT DB_NAME(), CONVERT(DATE, SYSUTCDATETIME() AT TIME ZONE 'UTC'
                AT TIME ZONE 'Eastern Standard Time')
        """).fetchone()
        if actual_db.lower() != args.database.lower():
            raise ValueError('Connected to an unexpected database.')
        start, end, borough = validate_scope(args.start, args.end, args.borough, today)
        lock = cursor.execute("""
            DECLARE @r INT;
            EXEC @r = sys.sp_getapplock @Resource = N'NYC311.daily.pipeline',
                @LockMode = 'Exclusive', @LockOwner = 'Session', @LockTimeout = 0;
            SELECT @r;
        """).fetchone()[0]
        if lock < 0:
            raise ValueError('Another daily pipeline is running; this attempt did not overlap it.')
        locked = True
        cursor.execute("""
            INSERT audit.pipeline_run (pipeline_run_id, pipeline_status, current_stage,
                cohort_start, cohort_end, borough)
            VALUES (?, 'Running', 'Extracting', ?, ?, ?)
        """, run_id, start, end, borough)
        audited = True
        result.update({'stage': 'Extracting', 'cohort_start': start, 'cohort_end': end, 'borough': borough})
        print('Stage: extracting or validating a complete cohort...', flush=True)
        if args.resume_run_dir:
            folder = Path(args.resume_run_dir).resolve()
            manifest = json.loads((folder / 'manifest.json').read_text(encoding='utf-8'))
        else:
            extracted = extract_fn(SimpleNamespace(start=start, end=end, borough=borough, max_records=None))
            folder = Path(extracted['output']).resolve()
            manifest = json.loads((folder / 'manifest.json').read_text(encoding='utf-8'))
        observed_at = validate_observation(manifest, start, end, borough)
        # Reject stale recovery before loading any new raw data.
        observed_day = cursor.execute("""
            SELECT CONVERT(DATE, CONVERT(DATETIME2(7), ?) AT TIME ZONE 'UTC'
                AT TIME ZONE 'Eastern Standard Time')
        """, observed_at).fetchone()[0]
        if observed_day != today:
            raise ValueError('Daily capture requires a fresh same-NYC-day extract; run without --resume-run-dir.')
        result.update({'stage': 'RawLoading', 'raw_folder': str(folder), 'extract_run_id': manifest['run_id']})
        cursor.execute("""
            UPDATE audit.pipeline_run SET current_stage = 'RawLoading', raw_folder = ?, extract_run_id = ?
            WHERE pipeline_run_id = ?
        """, str(folder), manifest['run_id'], run_id)
        print('Stage: loading raw records...', flush=True)
        loaded = load_fn(SimpleNamespace(run_dir=str(folder), server=args.server,
            database=args.database, allow_dev_sample=False, trust_server_certificate=args.trust_server_certificate,
            reuse_existing=True))
        batch = loaded['batch_id']
        result.update({'stage': 'CoreLoading', 'batch_id': batch})
        cursor.execute("UPDATE audit.pipeline_run SET current_stage = 'CoreLoading', batch_id = ? WHERE pipeline_run_id = ?",
                       batch, run_id)
        print('Stage: processing current records and versions...', flush=True)
        core = execute_proc(connection, 'EXEC core.usp_load_request_batch @batch_id = ?', batch)
        result.update({'stage': 'Snapshot', 'core_result': core})
        cursor.execute("UPDATE audit.pipeline_run SET current_stage = 'Snapshot' WHERE pipeline_run_id = ?", run_id)
        print('Stage: capturing today\'s observed cohort...', flush=True)
        snapshot = execute_proc(connection, """
            EXEC core.usp_capture_request_snapshot @batch_id = ?, @cohort_start = ?,
                @cohort_end = ?, @borough = ?, @source_observed_at_utc = ?
        """, batch, start, end, borough, observed_at)
        cursor.execute("""
            UPDATE audit.pipeline_run SET pipeline_status = 'Succeeded', current_stage = 'Completed',
                completed_at_utc = SYSUTCDATETIME(), snapshot_id = ? WHERE pipeline_run_id = ?
        """, snapshot['snapshot_id'], run_id)
        result.update({'status': 'Succeeded', 'stage': 'Completed', 'snapshot_result': snapshot})
    except (Exception, KeyboardInterrupt) as exc:
        result.update({'status': 'Failed', 'error': str(exc) or type(exc).__name__})
        if audited:
            try:
                cursor.execute("""
                    UPDATE audit.pipeline_run SET pipeline_status = 'Failed',
                        completed_at_utc = SYSUTCDATETIME(), error_message = ?
                    WHERE pipeline_run_id = ?
                """, result['error'], run_id)
            except Exception as audit_error:
                result['audit_write_error'] = str(audit_error)
        raise
    finally:
        if connection is not None:
            if locked:
                try:
                    connection.cursor().execute("EXEC sys.sp_releaseapplock @Resource = N'NYC311.daily.pipeline', @LockOwner = 'Session'")
                except Exception:
                    pass  # Closing the owning session releases any remaining lock.
            connection.close()
        log_file.write_text(json.dumps(result, indent=2, default=str), encoding='utf-8')
        print(json.dumps({**result, 'local_log': str(log_file)}, indent=2, default=str), flush=True)
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--server', required=True)
    parser.add_argument('--database', required=True)
    parser.add_argument('--start', required=True, help='Fixed inclusive cohort start YYYY-MM-DD')
    parser.add_argument('--end', help='Exclusive end; omitted means today in NYC, excluding the partial current day')
    parser.add_argument('--borough', default='BROOKLYN')
    parser.add_argument('--resume-run-dir', help='Recover a same-day complete extract without duplicating its raw batch')
    parser.add_argument('--trust-server-certificate', action='store_true')
    run(parser.parse_args())
