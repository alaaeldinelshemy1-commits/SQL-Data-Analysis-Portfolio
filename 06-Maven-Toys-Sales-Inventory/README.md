# Maven Toys Sales & Inventory Analysis (SQL Server + Power BI)

## Project Overview
An end-to-end BI solution analyzing retail sales and store inventory across Mexico for **Maven Toys**. Raw datasets were cleaned and modeled in **SQL Server** via analytical views, then connected directly to **Power BI** to build a 2-page interactive dashboard.

## Key Insights & Dashboard Features
- **Financial Performance ($14.44M Revenue | $4.01M Profit | 27.79% Margin):** Evaluated category profitability and seasonal sales trends using a custom DAX `Dim_Date` calendar table and `SUMX`/`RELATED` measures.
- **Inventory Health & Stockouts:** Identified out-of-stock products (`Stock_On_Hand = 0`) across store locations (*Downtown*, *Commercial*, *Residential*, *Airport*) with conditional formatting alerts to prevent lost sales.
