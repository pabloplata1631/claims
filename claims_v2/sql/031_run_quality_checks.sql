USE Claims_Analytics_Dev;
GO
DECLARE @RunID uniqueidentifier=NEWID();
DECLARE @CheckedAt datetime2(0)=SYSUTCDATETIME();
INSERT INTO audit.data_quality_result (run_id, checked_at_utc, check_name, severity, issue_count, check_result)
SELECT @RunID,@CheckedAt,CheckName,Severity,IssueCount,CheckResult
FROM audit.vw_data_quality_checks;
SELECT check_name, severity, issue_count, check_result
FROM audit.data_quality_result
WHERE run_id=@RunID
ORDER BY CASE check_result WHEN 'FAIL' THEN 1 WHEN 'WARN' THEN 2 ELSE 3 END, check_name;
