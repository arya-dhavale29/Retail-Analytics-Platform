
-- Retail Analytics Platform
-- Step 5: Snowflake setup (spend cap, warehouse, roles, database)
-- Safe to rerun. Contains no passwords.

USE ROLE ACCOUNTADMIN;

-- 1. Spend cap: warns at 75%, stops the warehouse at 90%
CREATE RESOURCE MONITOR IF NOT EXISTS retail_monitor
  WITH CREDIT_QUOTA = 40
       FREQUENCY = MONTHLY
       START_TIMESTAMP = IMMEDIATELY
  TRIGGERS ON 75 PERCENT DO NOTIFY
           ON 90 PERCENT DO SUSPEND
           ON 100 PERCENT DO SUSPEND_IMMEDIATE;

-- 2. Compute: smallest size, sleeps after 60 idle seconds
CREATE WAREHOUSE IF NOT EXISTS bi_wh
  WAREHOUSE_TYPE = 'STANDARD'
  WAREHOUSE_SIZE = 'XSMALL'
  AUTO_SUSPEND = 60
  AUTO_RESUME = TRUE
  INITIALLY_SUSPENDED = TRUE;

-- Some accounts create adaptive warehouses by default, so set the type explicitly
ALTER WAREHOUSE bi_wh SET WAREHOUSE_TYPE = 'STANDARD';

ALTER WAREHOUSE bi_wh SET
  WAREHOUSE_SIZE = 'XSMALL'
  AUTO_SUSPEND = 60
  AUTO_RESUME = TRUE
  ENABLE_QUERY_ACCELERATION = FALSE
  RESOURCE_MONITOR = retail_monitor
  STATEMENT_TIMEOUT_IN_SECONDS = 1800;

-- 3. Roles: one builds the tables, one only reads them
CREATE ROLE IF NOT EXISTS retail_engineer;
CREATE ROLE IF NOT EXISTS powerbi_reader;

GRANT ROLE retail_engineer TO ROLE SYSADMIN;
GRANT ROLE powerbi_reader  TO ROLE SYSADMIN;

SET me = '"' || CURRENT_USER() || '"';
GRANT ROLE retail_engineer TO USER IDENTIFIER($me);
GRANT ROLE powerbi_reader  TO USER IDENTIFIER($me);

-- 4. What the engineer role can do
GRANT USAGE, OPERATE ON WAREHOUSE bi_wh TO ROLE retail_engineer;
GRANT CREATE DATABASE ON ACCOUNT TO ROLE retail_engineer;
GRANT IMPORTED PRIVILEGES ON DATABASE snowflake_sample_data TO ROLE retail_engineer;

-- 5. Development database, owned by the engineer role
USE ROLE retail_engineer;
CREATE DATABASE IF NOT EXISTS retail_dev;
CREATE SCHEMA IF NOT EXISTS retail_dev.gold;

-- 6. Power BI can read the gold schema, including tables added later
USE ROLE ACCOUNTADMIN;
GRANT USAGE ON WAREHOUSE bi_wh TO ROLE powerbi_reader;
GRANT USAGE ON DATABASE retail_dev TO ROLE powerbi_reader;
GRANT USAGE ON SCHEMA retail_dev.gold TO ROLE powerbi_reader;
GRANT SELECT ON ALL TABLES IN SCHEMA retail_dev.gold TO ROLE powerbi_reader;
GRANT SELECT ON FUTURE TABLES IN SCHEMA retail_dev.gold TO ROLE powerbi_reader;
