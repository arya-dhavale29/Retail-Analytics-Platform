# Retail Analytics Platform

[![Quality checks](https://github.com/arya-dhavale29/Retail-Analytics-Platform/actions/workflows/checks.yml/badge.svg)](https://github.com/arya-dhavale29/Retail-Analytics-Platform/actions/workflows/checks.yml)

An end-to-end analytics project that brings sales data from Snowflake and delivery data from Databricks into one Power BI model.

**Status:** in progress. See [PROGRESS.md](PROGRESS.md) for completed steps and test results.

![Overview page](screenshots/overview.png)

## Architecture

```mermaid
flowchart LR
    A[Delivery data] --> B[Databricks<br/>bronze, silver, gold]
    C[Sales data] --> D[Snowflake<br/>gold star schema]
    B --> E[Power BI<br/>composite model]
    D --> E
    E --> F[Reports]
```

The data pipelines, Power BI model, DAX measures, security role, report pages, automated checks and releases are built.

## Databricks pipeline

| Layer | Table | Purpose |
|---|---|---|
| Bronze | `bronze.deliveries` | Raw data, including duplicates and missing values |
| Silver | `silver.deliveries` | Clean, de-duplicated deliveries with a late flag |
| Silver | `silver.deliveries_quarantine` | Rejected rows with a reason |
| Gold | `gold.fact_delivery_daily` | One row per day and market, for Power BI |

- A scheduled job runs silver, then gold. Gold only runs if silver succeeds.
- Each notebook stops with an error if its data quality checks fail.

### Results

| Check | Result |
|---|---|
| Raw rows loaded | 20,050,000 |
| Duplicate rows removed | 50,000 |
| Rows quarantined | 2,000 |
| Clean rows | 19,998,000 |

## Snowflake star schema

| Table | One row per | Rows |
|---|---|---|
| `fact_sales` | Order line | 59,986,052 |
| `agg_sales_daily` | Day and market | 300,750 |
| `dim_date` | Day | 2,557 |
| `dim_market` | Country and customer segment | 125 |
| `dim_product` | Product | 2,000,000 |
| `security_user_region` | User and region | 7 |

- `market_key` uses the same numbering as the Databricks delivery data, so Power BI can combine both systems.
- Net sales in the detail table match the source and the summary table exactly.
- Separate roles build the tables (`retail_engineer`) and read them (`powerbi_reader`).
- A resource monitor caps spending, and the warehouse sleeps after 60 idle seconds.

## Power BI composite model

| Table | Source | Storage mode |
|---|---|---|
| `FACT_SALES` | Snowflake | DirectQuery |
| `AGG_SALES_DAILY` | Snowflake | Import |
| `DIM_DATE`, `DIM_MARKET`, `DIM_PRODUCT`, `SECURITY_USER_REGION` | Snowflake | Dual |
| `fact_delivery_daily` | Databricks | Import |

Power BI answers summary questions from `AGG_SALES_DAILY` in memory, and only queries the 60 million rows in Snowflake when a visual needs product or order detail.

### Speed test

Sales by country and year, measured once with Performance Analyzer on an X-Small warehouse:

| | DAX query time |
|---|---|
| Without the summary table | 1,297 ms |
| With the summary table | 13 ms |

### DAX highlights

- **Fair year-on-year:** sales data stops on 2 August 2026, so a simple comparison shows 2026 down 41%. `Revenue LY` compares matching dates only, and the real change is -0.08%.
- **Time View:** a calculation group that applies Current, YTD, Last Year and YoY % to any measure.
- **Metric:** a field parameter that switches a chart between Revenue, Margin and Deliveries.

### Row-level security

The `Regional Access` role filters `SECURITY_USER_REGION` by the signed-in email. That filter passes to `DIM_MARKET`, and then to both the Snowflake sales and the Databricks deliveries.

## Report pages

| Page | Shows |
|---|---|
| Overview | Sales, margin, deliveries, a headline that rewrites itself, and countries above or below average |
| Delivery Performance | On-time and late rates, and average delivery days |
| Explore | One chart with switches for metric and time view |

![Delivery page](screenshots/performance_delivery.png)

## Automated checks

GitHub Actions runs `ci/validate_project.py` on every push and pull request. It fails if:

- a file is broken, or contains a secret or a real email address
- a storage mode, relationship or summary-table mapping changes by mistake
- a measure or visual uses a field that no longer exists
- the row-level security rule is missing

The checks read the project files. They do not connect to Snowflake or Databricks, or confirm the numbers, which are checked in the SQL scripts and notebooks.

## Releases

The `Release` workflow runs the same checks, packages the project into a zip file and publishes it on the Releases page. If a check fails, nothing is published.

Publishing to the Power BI service is not automated here, because it needs a work or school account.

## How to run

1. Create a Databricks Free Edition workspace.
2. Import the notebooks from `databricks/`.
3. Run them in order: `01`, `02`, `03`.
4. In a Snowflake account, run the scripts in `snowflake/` in order. Each of `02` and `03` ends with checks that should all say `PASS`.
5. Open `powerbi/retail_analytics.pbip` in Power BI Desktop, and change the Snowflake and Databricks addresses to your own.

## Data

The delivery data is synthetic and generated by the first notebook. The sales data is Snowflake's built-in TPC-H sample, with dates moved forward 28 years. Neither contains real customer or company data.
