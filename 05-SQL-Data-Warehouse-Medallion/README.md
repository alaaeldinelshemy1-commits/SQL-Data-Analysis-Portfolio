# Enterprise SQL Data Warehouse (Medallion Architecture)

## Project Overview
Designed and implemented a modern **SQL Server Data Warehouse** following the **Medallion Architecture (Bronze, Silver, Gold)** to consolidate raw transactional and master data from **CRM** and **ERP** systems into an analytics-ready **Star Schema**.

## Architecture & ETL Pipeline
1. **Bronze Layer (Raw Ingestion):** Built automated `Truncate & Load` pipelines using `BULK INSERT` wrapped inside a `Stored Procedure` (`bronze.load_bronze`) with error handling (`TRY...CATCH`) and execution duration logging.
2. **Silver Layer (Data Cleansing & Integration):**
   - Deduplicated customer records using `ROW_NUMBER()` and standardized marital status and gender codes.
   - Extracted category keys (`SUBSTRING`, `REPLACE`) and resolved overlapping product validity dates using `LEAD()`.
   - Validated integer dates (`LEN = 8`) and recalculated corrupted sales/price records via chained `CTEs`.
3. **Gold Layer (Business-Ready Star Schema):** Created analytical `Views` (`gold.dim_customers`, `gold.dim_products`, `gold.fact_sales`) with surrogate keys (`ROW_NUMBER`) and verified 100% referential integrity (0 orphan records).
