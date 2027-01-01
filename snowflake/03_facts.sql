-- Retail Analytics Platform
-- Step 7: Sales fact table and daily summary in RETAIL_DEV.GOLD
-- Safe to rerun: each table is rebuilt from scratch.

USE ROLE retail_engineer;
USE WAREHOUSE bi_wh;
USE SCHEMA retail_dev.gold;

-- 1. Sales: one row per order line (about 60 million rows)
--    Sorted by date so queries for a date range read less data.
CREATE OR REPLACE TABLE fact_sales AS
SELECT l.l_orderkey                                              AS order_key,
       l.l_linenumber                                            AS line_no,
       DATEADD(year, 28, o.o_orderdate)::DATE                    AS order_date,
       m.market_key                                              AS market_key,
       l.l_partkey                                               AS product_key,
       l.l_quantity::NUMBER(18,0)                                AS quantity,
       l.l_extendedprice::NUMBER(19,4)                           AS gross_amount,
       (l.l_extendedprice * (1 - l.l_discount))::NUMBER(19,4)    AS net_amount,
       (l.l_quantity * ps.ps_supplycost)::NUMBER(19,4)           AS cost_amount
FROM snowflake_sample_data.tpch_sf10.lineitem l
JOIN snowflake_sample_data.tpch_sf10.orders o
  ON o.o_orderkey = l.l_orderkey
JOIN snowflake_sample_data.tpch_sf10.customer c
  ON c.c_custkey = o.o_custkey
JOIN dim_market m
  ON m.nation_key = c.c_nationkey
 AND m.source_segment = c.c_mktsegment
JOIN snowflake_sample_data.tpch_sf10.partsupp ps
  ON ps.ps_partkey = l.l_partkey
 AND ps.ps_suppkey = l.l_suppkey
ORDER BY order_date;

-- 2. Daily summary: one row per day and market
CREATE OR REPLACE TABLE agg_sales_daily AS
SELECT order_date,
       market_key,
       COUNT(*)::NUMBER(18,0)            AS order_lines,
       SUM(quantity)::NUMBER(18,0)       AS quantity,
       SUM(gross_amount)::NUMBER(19,4)   AS gross_amount,
       SUM(net_amount)::NUMBER(19,4)     AS net_amount,
       SUM(cost_amount)::NUMBER(19,4)    AS cost_amount
FROM fact_sales
GROUP BY order_date, market_key;

-- 3. Checks: every row should say PASS
WITH checks AS (
  SELECT 1 AS check_no, 'Sales rows match source' AS check_name,
         (SELECT COUNT(*) FROM fact_sales)::NUMBER(38,4) AS actual,
         (SELECT COUNT(*) FROM snowflake_sample_data.tpch_sf10.lineitem)::NUMBER(38,4) AS expected
  UNION ALL
  SELECT 2, 'Order lines are unique',
         (SELECT COUNT(DISTINCT order_key * 10 + line_no) FROM fact_sales),
         (SELECT COUNT(*) FROM fact_sales)
  UNION ALL
  SELECT 3, 'Net sales match source',
         (SELECT SUM(net_amount) FROM fact_sales),
         (SELECT SUM(l_extendedprice * (1 - l_discount)) FROM snowflake_sample_data.tpch_sf10.lineitem)
  UNION ALL
  SELECT 4, 'Sales with unknown market',
         (SELECT COUNT(*) FROM fact_sales f LEFT JOIN dim_market d ON d.market_key = f.market_key WHERE d.market_key IS NULL), 0
  UNION ALL
  SELECT 5, 'Sales with unknown product',
         (SELECT COUNT(*) FROM fact_sales f LEFT JOIN dim_product d ON d.product_key = f.product_key WHERE d.product_key IS NULL), 0
  UNION ALL
  SELECT 6, 'Sales with unknown date',
         (SELECT COUNT(*) FROM fact_sales f LEFT JOIN dim_date d ON d.date_day = f.order_date WHERE d.date_day IS NULL), 0
  UNION ALL
  SELECT 7, 'Summary rows', (SELECT COUNT(*) FROM agg_sales_daily), 300750
  UNION ALL
  SELECT 8, 'Summary net sales match detail',
         (SELECT SUM(net_amount) FROM agg_sales_daily), (SELECT SUM(net_amount) FROM fact_sales)
  UNION ALL
  SELECT 9, 'Summary cost matches detail',
         (SELECT SUM(cost_amount) FROM agg_sales_daily), (SELECT SUM(cost_amount) FROM fact_sales)
  UNION ALL
  SELECT 10, 'Summary order lines match detail',
         (SELECT SUM(order_lines) FROM agg_sales_daily), (SELECT COUNT(*) FROM fact_sales)
)
SELECT check_no, check_name, actual, expected,
       IFF(actual = expected, 'PASS', 'FAIL') AS result
FROM checks
ORDER BY check_no;