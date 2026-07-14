-- ============================================================================
-- SQL Script: create_database.sql
-- Description: Initializes the database, configures optimization settings,
--              and sets up schema boundaries for the data lakehouse serving layer.
-- Target Engine: Azure SQL Database / Synapse SQL Pool
-- ============================================================================

-- Create the Database (Note: In Azure SQL, this must be run in the master database)
-- CREATE DATABASE Azure_Data_Pipeline
-- WITH LEDGER = OFF;
-- GO

USE Azure_Data_Pipeline;
GO

-- Set compatibility level to modern standard
ALTER DATABASE CURRENT SET COMPATIBILITY_LEVEL = 160;
GO

-- Enable Query Store for performance monitoring and execution plan analysis
ALTER DATABASE CURRENT SET QUERY_STORE = ON
(
    OPERATION_MODE = READ_WRITE,
    CLEANUP_POLICY = (STALE_QUERY_THRESHOLD_DAYS = 30),
    DATA_FLUSH_INTERVAL_SECONDS = 900,
    MAX_STORAGE_SIZE_MB = 1000,
    INTERVAL_LENGTH_MINUTES = 60,
    SIZE_BASED_CLEANUP_MODE = AUTO
);
GO

-- Configure performance settings
ALTER DATABASE CURRENT SET AUTO_CREATE_STATISTICS ON;
ALTER DATABASE CURRENT SET AUTO_UPDATE_STATISTICS ON;
ALTER DATABASE CURRENT SET AUTO_UPDATE_STATISTICS_ASYNC ON;
GO

-- Create standard Schema Boundaries
CREATE SCHEMA staging;  -- For raw data lake loads
GO
CREATE SCHEMA dw;       -- For conformed star schema (Serving layer)
GO
CREATE SCHEMA audit;    -- For ETL audit logs and instrumentation
GO

PRINT 'Database configuration and schemas initialized successfully.';
GO
