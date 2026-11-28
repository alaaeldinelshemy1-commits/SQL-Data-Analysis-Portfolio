/* ============================================================================
   PROJECT 5: ENTERPRISE SQL DATA WAREHOUSE (MEDALLION ARCHITECTURE)
   Tools: SQL Server (T-SQL)
   Key Skills: Bronze/Silver/Gold Layers, Stored Procedures, BULK INSERT,
               Data Cleansing (CTEs, LEAD, TRY_CONVERT), Star Schema Views
   ============================================================================ */

-- ============================================================================
-- 1. BRONZE LAYER: Raw Data Ingestion via Stored Procedure
-- ============================================================================
CREATE OR ALTER PROCEDURE bronze.load_bronze AS 
BEGIN 
    BEGIN TRY
        DECLARE @batch_start_time DATETIME = GETDATE();
        PRINT 'Start Loading Bronze Layer...';

        TRUNCATE TABLE bronze.crm_cust_info;
        BULK INSERT bronze.crm_cust_info
        FROM 'H:\datasets\Sql\sql-data-warehouse-project-main\01_datasets\source_crm\cust_info.csv'
        WITH (FIRSTROW = 2, FIELDTERMINATOR = ',', TABLOCK);

        TRUNCATE TABLE bronze.crm_prd_info;
        BULK INSERT bronze.crm_prd_info
        FROM 'H:\datasets\Sql\sql-data-warehouse-project-main\01_datasets\source_crm\prd_info.csv'
        WITH (FIRSTROW = 2, FIELDTERMINATOR = ',', TABLOCK);

        TRUNCATE TABLE bronze.crm_sales_details;
        BULK INSERT bronze.crm_sales_details
        FROM 'H:\datasets\Sql\sql-data-warehouse-project-main\01_datasets\source_crm\sales_details.csv'
        WITH (FIRSTROW = 2, FIELDTERMINATOR = ',', TABLOCK);

        TRUNCATE TABLE bronze.erp_cust_az12;
        BULK INSERT bronze.erp_cust_az12
        FROM 'H:\datasets\Sql\sql-data-warehouse-project-main\01_datasets\source_erp\CUST_AZ12.csv'
        WITH (FIRSTROW = 2, FIELDTERMINATOR = ',', TABLOCK);

        TRUNCATE TABLE bronze.erp_loc_a101;
        BULK INSERT bronze.erp_loc_a101
        FROM 'H:\datasets\Sql\sql-data-warehouse-project-main\01_datasets\source_erp\LOC_A101.csv'
        WITH (FIRSTROW = 2, FIELDTERMINATOR = ',', TABLOCK);

        TRUNCATE TABLE bronze.erp_px_cat_g1v2;
        BULK INSERT bronze.erp_px_cat_g1v2
        FROM 'H:\datasets\Sql\sql-data-warehouse-project-main\01_datasets\source_erp\PX_CAT_G1V2.csv'
        WITH (FIRSTROW = 2, FIELDTERMINATOR = ',', TABLOCK);

        DECLARE @batch_end_time DATETIME = GETDATE();
        PRINT 'Bronze Layer Loaded Successfully. Duration: ' + CAST(DATEDIFF(SECOND, @batch_start_time, @batch_end_time) AS NVARCHAR) + ' seconds';
    END TRY
    BEGIN CATCH
        PRINT 'Error Occurred: ' + ERROR_MESSAGE();
    END CATCH
END;
GO

-- ============================================================================
-- 2. SILVER LAYER: Data Cleansing & Standardization
-- ============================================================================
-- Clean CRM Customer Info (Deduplication & Standardization)
WITH CTE_Clean_Cust AS (
    SELECT 
        cst_id,
        cst_key,
        TRIM(cst_firstname) AS cst_firstname,
        TRIM(cst_lastname) AS cst_lastname,
        CASE 
            WHEN UPPER(TRIM(cst_marital_status)) = 'S' THEN 'Single' 
            WHEN UPPER(TRIM(cst_marital_status)) = 'M' THEN 'Married'
            ELSE 'n/a'
        END AS cst_marital_status,
        CASE
            WHEN UPPER(TRIM(cst_gndr)) = 'M' THEN 'Male'
            WHEN UPPER(TRIM(cst_gndr)) = 'F' THEN 'Female'
            ELSE 'n/a'
        END AS cst_gndr,
        TRY_CONVERT(DATE, cst_create_date) AS cst_create_date,
        ROW_NUMBER() OVER (PARTITION BY cst_id ORDER BY TRY_CONVERT(DATE, cst_create_date) DESC) AS flag_last
    FROM bronze.crm_cust_info 
    WHERE cst_id IS NOT NULL
)
INSERT INTO silver.crm_cust_info (cst_id, cst_key, cst_firstname, cst_lastname, cst_marital_status, cst_gndr, cst_create_date)
SELECT cst_id, cst_key, cst_firstname, cst_lastname, cst_marital_status, cst_gndr, cst_create_date
FROM CTE_Clean_Cust
WHERE flag_last = 1;

-- Clean CRM Product Info (Key Extraction & LEAD Date Fix)
INSERT INTO silver.crm_prd_info (prd_id, cat_id, prd_key, prd_nm, prd_cost, prd_line, prd_start_dt, prd_end_dt)
SELECT 
    prd_id,
    REPLACE(SUBSTRING(prd_key, 1, 5), '-', '_') AS cat_id,
    SUBSTRING(prd_key, 7, LEN(prd_key)) AS prd_key,
    prd_nm,
    ISNULL(prd_cost, 0) AS prd_cost,
    CASE 
        WHEN UPPER(TRIM(prd_line)) = 'R' THEN 'Road'
        WHEN UPPER(TRIM(prd_line)) = 'S' THEN 'Other Sales'
        WHEN UPPER(TRIM(prd_line)) = 'M' THEN 'Mountain'
        WHEN UPPER(TRIM(prd_line)) = 'T' THEN 'Touring'
        ELSE 'n/a'
    END AS prd_line,
    TRY_CONVERT(DATE, prd_start_dt) AS prd_start_dt,
    DATEADD(DAY, -1, LEAD(TRY_CONVERT(DATE, prd_start_dt)) OVER (PARTITION BY prd_key ORDER BY TRY_CONVERT(DATE, prd_start_dt))) AS prd_end_dt 
FROM bronze.crm_prd_info;

-- Clean CRM Sales Details (Date Validation & Price/Sales Recalculation)
WITH CTE_cleaning AS (  
    SELECT
        sls_ord_num,
        sls_prd_key,
        sls_cust_id,
        CASE WHEN LEN(sls_order_dt) = 8 THEN TRY_CONVERT(DATE, sls_order_dt) END AS sls_order_dt,
        CASE WHEN LEN(sls_ship_dt) = 8  THEN TRY_CONVERT(DATE, sls_ship_dt)  END AS sls_ship_dt,
        CASE WHEN LEN(sls_due_dt) = 8   THEN TRY_CONVERT(DATE, sls_due_dt)   END AS sls_due_dt,
        TRY_CONVERT(INT, sls_sales) AS sls_clean,
        sls_quantity,
        CASE 
            WHEN sls_price < 0 THEN ABS(sls_price)
            WHEN sls_price IS NULL OR sls_price <= 0 THEN TRY_CONVERT(INT, sls_sales) / NULLIF(sls_quantity, 0)
            ELSE sls_price 
        END AS sls_price_clean 
    FROM bronze.crm_sales_details
)
INSERT INTO silver.crm_sales_details (sls_ord_num, sls_prd_key, sls_cust_id, sls_order_dt, sls_ship_dt, sls_due_dt, sls_sales, sls_quantity, sls_price)
SELECT 
    sls_ord_num, sls_prd_key, sls_cust_id, sls_order_dt, sls_ship_dt, sls_due_dt,
    CASE 
        WHEN sls_clean <= 0 OR sls_clean IS NULL OR sls_clean != sls_price_clean * sls_quantity
            THEN ISNULL(sls_price_clean * sls_quantity, 0)
        ELSE sls_clean
    END AS sls_sales,
    sls_quantity,
    sls_price_clean AS sls_price
FROM CTE_cleaning;
GO

-- ============================================================================
-- 3. GOLD LAYER: Star Schema Views for BI & Analytics
-- ============================================================================
CREATE OR ALTER VIEW gold.dim_customers AS
SELECT 
    ROW_NUMBER() OVER (ORDER BY ci.cst_id) AS customer_key,
    ci.cst_id AS customer_id,
    ci.cst_key AS customer_number,
    ci.cst_firstname AS first_name,
    ci.cst_lastname AS last_name,
    la.cntry AS country,
    ci.cst_marital_status AS marital_status,
    CASE 
        WHEN UPPER(ci.cst_gndr) != 'N/A' THEN ci.cst_gndr
        ELSE ISNULL(ca.gen, 'n/a')
    END AS gender,
    ca.bdate AS birthdate,
    ci.cst_create_date AS create_date
FROM silver.crm_cust_info ci
LEFT JOIN silver.erp_cust_az12 ca ON ci.cst_key = ca.cid
LEFT JOIN silver.erp_loc_a101 la ON ci.cst_key = la.cid;
GO

CREATE OR ALTER VIEW gold.dim_products AS
SELECT
    ROW_NUMBER() OVER (ORDER BY pn.prd_start_dt, pn.prd_key) AS product_key,
    pn.prd_id AS product_id,
    pn.prd_key AS product_number,
    pn.prd_nm AS product_name,
    pn.cat_id AS category_id,
    pc.cat AS category,
    pc.subcat AS subcategory,
    pc.maintenance AS maintenance,
    pn.prd_cost AS cost,
    pn.prd_line AS product_line,
    pn.prd_start_dt AS start_date
FROM silver.crm_prd_info pn
LEFT JOIN silver.erp_px_cat_g1v2 pc ON pn.cat_id = pc.id
WHERE pn.prd_end_dt IS NULL;
GO

CREATE OR ALTER VIEW gold.fact_sales AS
SELECT
    sd.sls_ord_num  AS order_number,
    pr.product_key  AS product_key,
    cu.customer_key AS customer_key,
    sd.sls_order_dt AS order_date,
    sd.sls_ship_dt  AS ship_date,
    sd.sls_due_dt   AS due_date,
    sd.sls_sales    AS sales_amount,
    sd.sls_quantity AS quantity,
    sd.sls_price    AS price 
FROM silver.crm_sales_details sd
LEFT JOIN gold.dim_customers cu ON sd.sls_cust_id = cu.customer_id
LEFT JOIN gold.dim_products pr  ON sd.sls_prd_key = pr.product_number;
GO
