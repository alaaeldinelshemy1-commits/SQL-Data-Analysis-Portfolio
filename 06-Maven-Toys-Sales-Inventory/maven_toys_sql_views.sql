/* ============================================================================
   PROJECT 6: MAVEN TOYS SALES & INVENTORY ANALYSIS (SQL + POWER BI)
   Tools: SQL Server (T-SQL) & Power BI
   Key Skills: Analytical Views, Currency Cleaning, Profitability & Stock Analysis
   ============================================================================ */

-- 1. Clean Products View with Unit Profit Calculation
CREATE OR ALTER VIEW vw_Products AS
WITH CTE_Product AS (
    SELECT
        Product_ID,
        Product_Name,
        Product_Category,
        TRY_CONVERT(DECIMAL(10,2), REPLACE(Product_Cost, '$', ''))  AS Product_Cost,
        TRY_CONVERT(DECIMAL(10,2), REPLACE(Product_Price, '$', '')) AS Product_Price
    FROM products
)
SELECT 
    Product_ID,
    Product_Name,
    Product_Category,
    Product_Cost,
    Product_Price,
    COALESCE(Product_Price, 0) - COALESCE(Product_Cost, 0) AS Product_Profit 
FROM CTE_Product;
GO

-- 2. Clean Sales, Stores & Inventory Views for Power BI Modeling
CREATE OR ALTER VIEW vw_Sales AS
SELECT 
    Sale_ID,
    TRY_CONVERT(DATE, [Date]) AS Sales_Date,
    Store_ID,
    Product_ID,
    Units
FROM sales;
GO

CREATE OR ALTER VIEW vw_Stores AS
SELECT 
    Store_ID,
    TRIM(Store_Name)                  AS Store_Name,
    TRIM(Store_City)                  AS Store_City,
    TRIM(Store_Location)              AS Store_Location,
    TRY_CONVERT(DATE, Store_Open_Date) AS Store_Open_Date
FROM stores;
GO

CREATE OR ALTER VIEW vw_Inventory AS
SELECT 
    Store_ID,
    Product_ID,
    Stock_On_Hand
FROM inventory;
GO

-- 3. Business Query: Category Profitability Summary
SELECT 
    p.Product_Category,
    SUM(s.Units) AS Total_Units,
    SUM(s.Units * p.Product_Price) AS Total_Revenue,
    SUM(s.Units * p.Product_Cost)  AS Total_Cost,
    SUM(s.Units * p.Product_Profit) AS Total_Profit
FROM vw_Sales s
LEFT JOIN vw_Products p ON s.Product_ID = p.Product_ID
GROUP BY p.Product_Category
ORDER BY Total_Profit DESC;

-- 4. Business Query: Out-of-Stock Products Count per Store
SELECT
    s.Store_Location,
    s.Store_Name,
    COUNT(DISTINCT p.Product_ID) AS Out_Of_Stock_Products
FROM vw_Inventory i
LEFT JOIN vw_Products p ON i.Product_ID = p.Product_ID
LEFT JOIN vw_Stores s   ON i.Store_ID = s.Store_ID
WHERE i.Stock_On_Hand = 0
GROUP BY s.Store_Location, s.Store_Name 
ORDER BY Out_Of_Stock_Products DESC;
