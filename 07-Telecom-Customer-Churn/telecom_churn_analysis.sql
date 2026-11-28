/* ============================================================================
   PROJECT 7: TELECOM CUSTOMER CHURN & REVENUE LOSS ANALYSIS (SQL + POWER BI)
   Tools: SQL Server (T-SQL) & Power BI
   Key Skills: Churn Rate Modeling, Window Functions, Customer Tenure Segmentation
   ============================================================================ */

-- 1. Analytical View for Power BI Dashboard
CREATE OR ALTER VIEW vw_Telco_Churn AS 
SELECT 
    Customer_ID,
    TRIM(Gender)                    AS Gender,
    Age,
    TRIM(Contract)                  AS Contract,
    CASE 
        WHEN Internet_Service = 0 THEN 'No'
        WHEN Internet_Service = 1 THEN 'Yes'
        ELSE 'n/a'
    END                             AS Internet_Service,
    TRIM(Payment_Method)            AS Payment_Method,
    Tenure_in_Months,
    CASE 
        WHEN Tenure_in_Months <= 6  THEN '0-6 Months' 
        WHEN Tenure_in_Months <= 12 THEN '7-12 Months'
        WHEN Tenure_in_Months < 24  THEN '1-2 Years'
        ELSE '+2 Years'
    END                             AS Tenure_Group,
    TRY_CONVERT(DECIMAL(10,2), REPLACE(Monthly_Charge, '$', '')) AS Monthly_Charge,
    TRY_CONVERT(DECIMAL(10,2), REPLACE(Total_Revenue, '$', ''))  AS Total_Revenue,
    CASE 
        WHEN UPPER(TRIM(Customer_Status)) IN ('STAYED', 'JOINED') THEN 'No'
        WHEN UPPER(TRIM(Customer_Status)) = 'CHURNED'             THEN 'Yes'
        ELSE 'n/a' 
    END                             AS Is_Churned,
    ISNULL(Churn_Reason, 'Active Customer') AS Churn_Reason,
    ISNULL(Churn_Category, 'Active')        AS Churn_Category 
FROM telco_raw;
GO

-- 2. Churn Rate by Contract Type (CTE & Decimal Precision)
WITH CTE_Churn_Rate AS (
    SELECT 
        Contract,
        COUNT(*) AS Total_Customers,
        SUM(CASE WHEN Is_Churned = 'Yes' THEN 1 ELSE 0 END) AS Churned_Customers
    FROM vw_Telco_Churn
    GROUP BY Contract 
)
SELECT
    Contract,
    Total_Customers,
    Churned_Customers,
    ROUND((Churned_Customers * 100.0) / NULLIF(Total_Customers, 0), 2) AS Churn_Rate_Pct
FROM CTE_Churn_Rate
ORDER BY Churn_Rate_Pct DESC;

-- 3. Monthly Revenue Lost by Churn Category & Reason (With Window Function)
SELECT 
    Churn_Category,
    Churn_Reason,
    COUNT(*) AS Customer_Churned,
    ROUND(SUM(Monthly_Charge), 2) AS Lost_Monthly_Revenue,
    ROUND(SUM(SUM(Monthly_Charge)) OVER (PARTITION BY Churn_Category), 2) AS Category_Total_Loss
FROM vw_Telco_Churn
WHERE Is_Churned = 'Yes'
GROUP BY Churn_Category, Churn_Reason
ORDER BY Category_Total_Loss DESC, Lost_Monthly_Revenue DESC;
