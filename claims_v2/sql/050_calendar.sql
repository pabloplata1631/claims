USE Claims_Analytics_Dev;
GO
SET LANGUAGE us_english;
IF OBJECT_ID('core.dim_date','U') IS NULL
BEGIN
    CREATE TABLE core.dim_date (
        calendar_date date PRIMARY KEY,
        calendar_year smallint NOT NULL,
        calendar_quarter tinyint NOT NULL,
        calendar_month tinyint NOT NULL,
        month_name varchar(20) NOT NULL,
        year_month char(7) NOT NULL
    );
END;

DECLARE @StartDate date, @EndDate date;
SELECT @StartDate=DATEFROMPARTS(YEAR(MIN(claim_date)),1,1),
       @EndDate=DATEFROMPARTS(YEAR(MAX(claim_date)),12,31)
FROM core.fact_claim;

IF @StartDate IS NULL OR @EndDate IS NULL
    THROW 50011, 'No loaded claim dates available for the calendar.', 1;

WITH Calendar AS (
    SELECT @StartDate AS calendar_date
    UNION ALL
    SELECT DATEADD(day,1,calendar_date) FROM Calendar WHERE calendar_date<@EndDate
)
INSERT INTO core.dim_date (calendar_date,calendar_year,calendar_quarter,calendar_month,month_name,year_month)
SELECT calendar_date,YEAR(calendar_date),DATEPART(quarter,calendar_date),MONTH(calendar_date),
       DATENAME(month,calendar_date),CONVERT(char(7),calendar_date,120)
FROM Calendar c
WHERE NOT EXISTS (SELECT 1 FROM core.dim_date d WHERE d.calendar_date=c.calendar_date)
OPTION (MAXRECURSION 0);
SELECT COUNT_BIG(*) AS CalendarDays FROM core.dim_date;
