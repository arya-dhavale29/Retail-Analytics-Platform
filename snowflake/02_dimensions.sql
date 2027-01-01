-- Retail Analytics Platform
-- Step 6: Dimension tables in RETAIL_DEV.GOLD
-- Safe to rerun: each table is rebuilt from scratch.

USE ROLE retail_engineer;
USE WAREHOUSE bi_wh;
USE SCHEMA retail_dev.gold;

-- 1. Dates: one row per day, full years 2020 to 2026
--    Sample orders run 1992 to 1998, so sales dates are moved forward 28 years.
CREATE OR REPLACE TABLE dim_date AS
WITH days AS (
  SELECT DATEADD(day, ROW_NUMBER() OVER (ORDER BY SEQ4()) - 1, '2020-01-01'::DATE) AS date_day
  FROM TABLE(GENERATOR(ROWCOUNT => 2557))
),
sales_range AS (
  SELECT DATEADD(year, 28, MIN(o_orderdate))::DATE AS first_sale,
         DATEADD(year, 28, MAX(o_orderdate))::DATE AS last_sale
  FROM snowflake_sample_data.tpch_sf10.orders
)
SELECT d.date_day,
       YEAR(d.date_day)                                  AS year_no,
       'Q' || QUARTER(d.date_day)                        AS quarter_name,
       MONTH(d.date_day)                                 AS month_no,
       MONTHNAME(d.date_day)                             AS month_name,
       MONTHNAME(d.date_day) || ' ' || YEAR(d.date_day)  AS year_month,
       YEAR(d.date_day) * 100 + MONTH(d.date_day)        AS year_month_sort,
       DAYNAME(d.date_day)                               AS day_name,
       DAYOFWEEKISO(d.date_day)                          AS day_of_week_no,
       DAYOFWEEKISO(d.date_day) >= 6                     AS is_weekend,
       d.date_day BETWEEN r.first_sale AND r.last_sale   AS has_sales
FROM days d
CROSS JOIN sales_range r;

-- 2. Markets: one row per country and customer segment
--    market_key uses the same formula as the Databricks delivery data.
CREATE OR REPLACE TABLE dim_market AS
WITH segments AS (
  SELECT c_mktsegment,
         ROW_NUMBER() OVER (ORDER BY c_mktsegment) AS segment_no
  FROM (SELECT DISTINCT c_mktsegment FROM snowflake_sample_data.tpch_sf10.customer)
)
SELECT (n.n_nationkey * 10 + s.segment_no)::INTEGER AS market_key,
       INITCAP(TRIM(r.r_name))                      AS region_name,
       INITCAP(TRIM(n.n_name))                      AS nation_name,
       INITCAP(TRIM(s.c_mktsegment))                AS segment_name,
       n.n_nationkey                                AS nation_key,
       s.c_mktsegment                               AS source_segment
FROM snowflake_sample_data.tpch_sf10.nation n
JOIN snowflake_sample_data.tpch_sf10.region r
  ON r.r_regionkey = n.n_regionkey
CROSS JOIN segments s;

-- 3. Products: one row per product
CREATE OR REPLACE TABLE dim_product AS
SELECT p_partkey                          AS product_key,
       INITCAP(p_name)                    AS product_name,
       TRIM(p_mfgr)                       AS manufacturer,
       TRIM(p_brand)                      AS brand,
       INITCAP(SPLIT_PART(p_type, ' ', 1)) AS product_range,
       INITCAP(SPLIT_PART(p_type, ' ', 2)) AS finish,
       INITCAP(SPLIT_PART(p_type, ' ', 3)) AS material,
       p_size                             AS size_no,
       INITCAP(TRIM(p_container))         AS container,
       p_retailprice                      AS retail_price
FROM snowflake_sample_data.tpch_sf10.part;

-- 4. Who can see which region (used for row-level security in Step 13)
--    Example addresses only. Never commit real emails to GitHub.
CREATE OR REPLACE TABLE security_user_region (
  user_email  VARCHAR NOT NULL,
  region_name VARCHAR NOT NULL
);

INSERT INTO security_user_region (user_email, region_name)
SELECT column1, column2
FROM VALUES
  ('europe.manager@example.com', 'Europe'),
  ('asia.manager@example.com',   'Asia'),
  ('global.director@example.com', 'Africa'),
  ('global.director@example.com', 'America'),
  ('global.director@example.com', 'Asia'),
  ('global.director@example.com', 'Europe'),
  ('global.director@example.com', 'Middle East');

-- 5. Record the keys (Snowflake does not enforce these, so they are tested below)
ALTER TABLE dim_date    ADD PRIMARY KEY (date_day);
ALTER TABLE dim_market  ADD PRIMARY KEY (market_key);
ALTER TABLE dim_product ADD PRIMARY KEY (product_key);

-- 6. Checks: every row should say PASS
WITH checks AS (
  SELECT 1 AS check_no, 'Dates in calendar' AS check_name, COUNT(*) AS actual, 2557 AS expected FROM dim_date
  UNION ALL SELECT 2,  'Dates are unique',             COUNT(DISTINCT date_day), 2557 FROM dim_date
  UNION ALL SELECT 3,  'Dates with sales',             COUNT_IF(has_sales), 2406 FROM dim_date
  UNION ALL SELECT 4,  'Markets',                      COUNT(*), 125 FROM dim_market
  UNION ALL SELECT 5,  'Market keys are unique',       COUNT(DISTINCT market_key), 125 FROM dim_market
  UNION ALL SELECT 6,  'Lowest market key',            MIN(market_key), 1 FROM dim_market
  UNION ALL SELECT 7,  'Highest market key',           MAX(market_key), 245 FROM dim_market
  UNION ALL SELECT 8,  'Regions',                      COUNT(DISTINCT region_name), 5 FROM dim_market
  UNION ALL SELECT 9,  'Countries',                    COUNT(DISTINCT nation_name), 25 FROM dim_market
  UNION ALL SELECT 10, 'Products',                     COUNT(*), 2000000 FROM dim_product
  UNION ALL SELECT 11, 'Product keys are unique',      COUNT(DISTINCT product_key), 2000000 FROM dim_product
  UNION ALL SELECT 12, 'Security regions not in markets', COUNT(*), 0
            FROM security_user_region
            WHERE region_name NOT IN (SELECT region_name FROM dim_market)
)
SELECT check_no, check_name, actual, expected,
       IFF(actual = expected, 'PASS', 'FAIL') AS result
FROM checks
ORDER BY check_no;