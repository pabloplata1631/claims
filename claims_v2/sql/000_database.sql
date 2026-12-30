-- SQL Server 2019+. Run with a login allowed to create the dedicated development DB.
USE master;
GO
IF DB_ID('Claims_Analytics_Dev') IS NULL
    CREATE DATABASE Claims_Analytics_Dev;
GO
USE Claims_Analytics_Dev;
GO
IF SCHEMA_ID('raw') IS NULL EXEC('CREATE SCHEMA raw AUTHORIZATION dbo');
IF SCHEMA_ID('stg') IS NULL EXEC('CREATE SCHEMA stg AUTHORIZATION dbo');
IF SCHEMA_ID('core') IS NULL EXEC('CREATE SCHEMA core AUTHORIZATION dbo');
IF SCHEMA_ID('analytics') IS NULL EXEC('CREATE SCHEMA analytics AUTHORIZATION dbo');
IF SCHEMA_ID('audit') IS NULL EXEC('CREATE SCHEMA audit AUTHORIZATION dbo');
GO
SELECT DB_NAME() AS DatabaseName, name AS SchemaName
FROM sys.schemas
WHERE name IN ('raw','stg','core','analytics','audit')
ORDER BY name;
