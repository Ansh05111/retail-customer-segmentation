-- SQLite. Load the raw UCI Online Retail data as table retail
-- (InvoiceNo, StockCode, Description, Quantity, InvoiceDate 'YYYY-MM-DD HH:MM:SS', UnitPrice, CustomerID, Country).
-- Check results against your Power BI figures: cleaning rules may differ.
CREATE VIEW sales AS
SELECT * FROM retail WHERE CustomerID IS NOT NULL AND CustomerID <> '' AND UnitPrice > 0;

-- 1. RFM values and quartile scores (4 = best)
WITH rfm AS (
  SELECT CustomerID,
         julianday((SELECT MAX(InvoiceDate) FROM sales)) - julianday(MAX(InvoiceDate)) AS recency,
         COUNT(DISTINCT CASE WHEN Quantity > 0 THEN InvoiceNo END) AS frequency,
         SUM(Quantity * UnitPrice) AS monetary
  FROM sales GROUP BY CustomerID
)
SELECT *, NTILE(4) OVER (ORDER BY recency DESC) AS r,
          NTILE(4) OVER (ORDER BY frequency) AS f,
          NTILE(4) OVER (ORDER BY monetary) AS m
FROM rfm WHERE frequency > 0;

-- 2. Monthly cohort retention
WITH orders AS (
  SELECT DISTINCT CustomerID,
         CAST(strftime('%Y', InvoiceDate) AS INT) * 12 + CAST(strftime('%m', InvoiceDate) AS INT) AS mon
  FROM sales WHERE Quantity > 0
), firsts AS (
  SELECT CustomerID, MIN(mon) AS cohort FROM orders GROUP BY CustomerID
), counts AS (
  SELECT cohort, mon - cohort AS month_no, COUNT(*) AS customers
  FROM orders JOIN firsts USING (CustomerID) GROUP BY cohort, month_no
)
SELECT printf('%d-%02d', (cohort - 1) / 12, (cohort - 1) % 12 + 1) AS cohort_month,
       month_no, customers,
       ROUND(100.0 * customers / FIRST_VALUE(customers) OVER (PARTITION BY cohort ORDER BY month_no), 1) AS retention_pct
FROM counts;

-- 3. Top 10 products by net revenue
SELECT StockCode, MAX(Description) AS product, ROUND(SUM(Quantity * UnitPrice), 2) AS net_revenue
FROM sales GROUP BY StockCode ORDER BY net_revenue DESC LIMIT 10;
