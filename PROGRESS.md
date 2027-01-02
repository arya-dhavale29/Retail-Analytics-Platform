# Retail Analytics Platform: Progress

Power BI composite model over Snowflake (sales) and Databricks (delivery), with advanced DAX, row-level security and CI/CD.

**Current step: 16** (three Step 13 tests to confirm)

Machines: Mac or Windows for Steps 1 to 7, Windows for Power BI Desktop from Step 8.

## Phase 1: Databricks
- [x] Step 1: Create account, load bronze deliveries table
- [x] Step 2: Clean into silver, with data quality checks
- [x] Step 3: Build gold table and schedule a job

## Phase 2: GitHub
- [x] Step 4: Create repo and folders, commit the Databricks work

## Phase 3: Snowflake and SQL
- [x] Step 5: Start trial, set up warehouse, database, role and spend cap
- [x] Step 6: Build dimension tables
- [x] Step 7: Build fact and aggregate tables, reconcile totals

## Phase 4: Power BI model
- [x] Step 8: Part A, Windows tools and Snowflake sign-in; Part B, connect both sources and save as .pbip
- [x] Step 9: Storage modes and relationships
- [x] Step 10: Aggregations and performance test

## Phase 5: DAX, security and report
- [x] Step 11: Core and time-intelligence measures
- [x] Step 12: Calculation group and field parameter
- [ ] Step 13: Dynamic row-level security
- [x] Step 14: Report pages

## Phase 6: CI/CD
- [x] Step 15: Automated quality checks with GitHub Actions
- [ ] Step 16: Automated releases (publishing to Power BI online needs a work or school account)

## Phase 7: Publish
- [ ] Step 17: README, diagram, screenshots and demo video

## Results log
| Step | Date | Check | Result |
|---|---|---|---|
| 1 | 2027-01-01 | Bronze rows (expected 20,050,000) | 20,050,000, pass |
| 1 | 2027-01-01 | Unique deliveries (expected 20,000,000) | 20,000,000, pass |
| 1 | 2027-01-01 | Missing days_taken (expected 2,005) | 2,005, pass |
| 1 | 2027-01-01 | Date range (expected 2020-01-01 to 2026-08-02) | As expected, pass |
| 1 | 2027-01-01 | Markets (expected 125) | 125, pass |
| 2 | 2027-01-01 | Silver rows (expected 19,998,000) | 19,998,000, pass |
| 2 | 2027-01-01 | Quarantined rows (expected 2,000) | 2,000, pass |
| 2 | 2027-01-01 | Late deliveries (expected about 25%) | 24.99%, pass |
| 3 | 2027-01-01 | Gold rows (expected 300,750) | 300,750, pass |
| 3 | 2027-01-01 | Total deliveries in gold (expected 19,998,000) | 19,998,000, pass |
| 3 | 2027-01-01 | Late rate matches silver (expected 24.99%) | 24.99%, pass |
| 3 | 2027-01-01 | Average days taken (expected about 3.5) | 3.50, pass |
| 3 | 2027-01-01 | Job run (expected success) | Succeeded in 56s, pass |
| 3 | 2027-01-01 | Daily schedule created and paused | 07:00 Europe/London, paused |
| 4 | 2027-01-01 | Repo published with README and notebooks | Live and public, pass |
| 4 | 2027-01-01 | No emails, tokens or passwords found in notebooks or README | None found, pass |
| 4 | 2027-01-01 | Files organised into folders | databricks, snowflake, screenshots, pass |
| 4 | 2027-01-01 | .gitignore added | On GitHub, pass |
| 5 | 2027-01-01 | Warehouse Standard X-Small, 60s auto-suspend, spend cap attached | As expected, pass |
| 5 | 2027-01-01 | Sample order lines readable (expected 59,986,052) | 59,986,052, pass |
| 5 | 2027-01-01 | Sample order dates (expected 1992-01-01 to 1998-08-02) | As expected, pass |
| 5 | 2027-01-01 | Read-only role cannot create tables (expected error) | Insufficient privileges, pass |
| 6 | 2027-01-01 | Dimension checks (expected 12 PASS) | 12 PASS |
| 7 | 2027-01-01 | Fact and summary checks (expected 10 PASS) | 10 PASS |
| 7 | 2027-01-01 | Net sales, detail and summary | 2,179,114,705,936.94 in both, pass |
| 7 | 2027-01-01 | Cost, detail and summary | 765,638,104,008.13 in both, pass |
| 7 | | Query time, detail vs summary table | |
| 8 | 2027-01-01 | Power BI Desktop installed on Windows | Opens, pass |
| 8 | 2027-01-01 | Six Snowflake tables connected with the read-only role | DirectQuery, pass |
| 8 | 2027-01-01 | Net sales in Power BI (expected 2.18T) | About 2.2T on chart, pass |
| 8 | 2027-01-01 | Deliveries in Power BI (expected 19,998,000) | About 20M on chart, pass |
| 9 | 2027-01-02 | Storage modes set (1 DirectQuery, 4 Dual, 2 Import) | Confirmed in project files, pass |
| 9 | 2027-01-02 | Date table marked, 3 columns sorted | Confirmed in project files, pass |
| 9 | 2027-01-02 | Relationships created (expected 7) | 7, all active, pass |
| 9 | 2027-01-02 | Region table splits both sales and deliveries | 5 regions, totals match sources exactly, pass |
| 10 | 2027-01-02 | Country by year, before summary table (ms) | 1,297, of which 1,264 Direct query |
| 10 | 2027-01-02 | Country by year, after summary table (ms) | 13, no Direct query, pass |
| 10 | 2027-01-02 | Brand table still queries Snowflake | 255, of which 237 Direct query, pass |
| 10 | 2027-01-02 | All five summary columns mapped correctly | Confirmed in project files, pass |
| 11 | 2027-01-02 | Revenue, cost and margin % (expected 2.18T, 765.64bn, 64.86%) | All match, pass |
| 11 | 2027-01-02 | Order lines and deliveries (expected 59,986,052 and 19,998,000) | Both match, pass |
| 11 | 2027-01-02 | Late % and average days (expected 24.99%, 3.50) | Both match, pass |
| 11 | 2027-01-02 | 2026 compared with the same dates in 2025 | -0.08% (a full-year comparison would show -41.38%), pass |
| 11 | 2027-01-02 | Countries ranked 1 to 25, no rank on total | As expected, pass |
| 12 | 2027-01-02 | Time switch matches the Step 11 measures | 2026 values match, pass |
| 12 | 2027-01-02 | Metric switch changes the chart | Deliveries YTD climbs to about 3M each December, pass |
| 13 | 2027-01-02 | Europe manager sees 436,890,284,129.48 only | Europe only, 4,000,127 deliveries, pass |
| 13 | 2027-01-02 | Role filters the security table by signed-in email | Confirmed in project files, pass |
| 13 | | Asia manager sees 436,738,690,443.01 only | |
| 13 | | Global director sees 2,179,114,705,936.94 | |
| 13 | | Unknown user sees nothing | |
| 14 | 2027-01-02 | Theme applied, Overview and Delivery pages built | On GitHub, pass |
| 15 | 2027-01-02 | Checks tested on a copy of the project | 8 of 8 pass, and each one tested caught a deliberate mistake |
| 15 | 2027-01-02 | Checks run on GitHub (expected green tick) | Passed in 19s |
| 15 | 2027-01-02 | Pull request with a mistake (expected red cross) | Failed as intended, pass |
| 16 | | Version 1.0 published by the release workflow | |

## Problems and fixes
| Step | Problem | Fix |
|---|---|---|
| 5 | `RETAIL_DEV` does not exist when granting access | Created roles and database first, then reran the full script |
| 5 | `auto_suspend` empty: warehouse was created as ADAPTIVE | Convert to STANDARD, X-Small, 60s auto-suspend |
| 9 | Project was saved as .pbix, which GitHub cannot compare | Saved as .pbip and removed the .pbix |
| 10 | `MARKET_KEY` was mapped as a sales total in the summary table | Cleared the row before applying, then checked the total |
| 11 | Blank country appeared with rank 26 | Only rank countries that have revenue |
| 15 | Checks did not run: folder was named `github` | Renamed it to `.github` |
