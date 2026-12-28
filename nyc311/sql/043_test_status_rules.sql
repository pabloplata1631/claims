-- Read-only fixtures against the actual SQL mapping function.
USE [NYC_Operations_Dev];
GO
DECLARE @cases TABLE (
    input_status NVARCHAR(4000) NULL,
    expected_group NVARCHAR(7), expected_active BIT,
    expected_closed BIT, expected_unknown BIT
);
INSERT @cases VALUES
    (N'Open', N'Active', 1, 0, 0),
    (N'Assigned', N'Active', 1, 0, 0),
    (N'In Progress', N'Active', 1, 0, 0),
    (N'Closed', N'Closed', 0, 1, 0),
    (N' closed ', N'Closed', 0, 1, 0),
    (N' OPEN ', N'Active', 1, 0, 0),
    (NULL, N'Unknown', 0, 0, 1),
    (N'', N'Unknown', 0, 0, 1),
    (N'   ', N'Unknown', 0, 0, 1),
    (N'New Unmapped Value', N'Unknown', 0, 0, 1);

IF (SELECT COUNT_BIG(*) FROM @cases AS c CROSS APPLY analytics.fn_request_status(c.input_status) AS m) <> 10
    THROW 51404, 'Status mapping must return one row for every input.', 1;
IF EXISTS (
    SELECT 1 FROM @cases AS c
    CROSS APPLY analytics.fn_request_status(c.input_status) AS m
    WHERE m.status_group <> c.expected_group
       OR m.is_active <> c.expected_active
       OR m.is_recorded_closed <> c.expected_closed
       OR m.is_unknown_status <> c.expected_unknown
) THROW 51405, 'Status mapping differs from expected results.', 1;
SELECT 'Passed' AS test_status, 10 AS fixture_count;
GO
