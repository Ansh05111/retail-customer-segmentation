-- Rebuilds the Power BI figures from the raw table. Run after loading `retail`.

-- Cleaning: keep real products with a customer and a price, then take each
-- returned unit off that customer's latest purchase of the same product.
DROP TABLE IF EXISTS clean_sales;
CREATE TABLE clean_sales AS
WITH base AS (
  SELECT rowid AS row_id, * FROM retail
  WHERE CustomerID IS NOT NULL AND CustomerID <> ''
    AND UnitPrice > 0
    AND StockCode GLOB '[0-9][0-9][0-9][0-9][0-9]*'
), returned AS (
  SELECT CustomerID, StockCode, -SUM(Quantity) AS returned_qty
  FROM base WHERE Quantity < 0
  GROUP BY CustomerID, StockCode
), bought AS (
  SELECT *, SUM(Quantity) OVER (PARTITION BY CustomerID, StockCode
                                ORDER BY InvoiceDate DESC, row_id DESC) AS running_qty
  FROM base WHERE Quantity > 0
)
SELECT InvoiceNo, StockCode, Description, InvoiceDate, UnitPrice, CustomerID, Country,
       MIN(Quantity, running_qty - COALESCE(returned_qty, 0)) AS Quantity
FROM bought LEFT JOIN returned USING (CustomerID, StockCode)
WHERE running_qty > COALESCE(returned_qty, 0);

-- overall_kpis
SELECT ROUND(SUM(spend), 2) AS revenue,
       SUM(orders) AS orders,
       COUNT(*) AS customers,
       SUM(orders > 1) AS repeat_customers
FROM (SELECT SUM(Quantity * UnitPrice) AS spend, COUNT(DISTINCT InvoiceNo) AS orders
      FROM clean_sales GROUP BY CustomerID);

-- monthly_kpis
SELECT strftime('%Y-%m', InvoiceDate) AS invoice_month,
       ROUND(SUM(Quantity * UnitPrice), 2) AS revenue,
       COUNT(DISTINCT InvoiceNo) AS orders,
       COUNT(DISTINCT CustomerID) AS customers
FROM clean_sales GROUP BY invoice_month ORDER BY invoice_month;

-- country_revenue
SELECT Country AS country,
       COUNT(DISTINCT CustomerID) AS customers,
       ROUND(SUM(Quantity * UnitPrice), 2) AS revenue
FROM clean_sales GROUP BY Country ORDER BY revenue DESC;

-- top_products
SELECT StockCode AS stock_code,
       SUM(Quantity) AS units_sold,
       ROUND(SUM(Quantity * UnitPrice), 2) AS revenue
FROM clean_sales GROUP BY StockCode ORDER BY revenue DESC LIMIT 10;

-- customer_segments (recency, frequency, monetary)
SELECT CustomerID AS customer_id,
       CAST(julianday((SELECT date(MAX(InvoiceDate)) FROM clean_sales)) + 1
            - julianday(date(MAX(InvoiceDate))) AS INT) AS recency_days,
       COUNT(DISTINCT InvoiceNo) AS frequency,
       ROUND(SUM(Quantity * UnitPrice), 2) AS monetary
FROM clean_sales GROUP BY CustomerID;

-- cohort_retention_long (December 2011 left out: only a few days of data)
WITH orders AS (
  SELECT DISTINCT CustomerID,
         CAST(strftime('%Y', InvoiceDate) AS INT) * 12 + CAST(strftime('%m', InvoiceDate) AS INT) AS mon
  FROM clean_sales
  WHERE InvoiceDate < '2011-12-01'
), firsts AS (
  SELECT CustomerID, MIN(mon) AS cohort FROM orders GROUP BY CustomerID
), counts AS (
  SELECT cohort, mon - cohort AS months_since, COUNT(*) AS customers
  FROM orders JOIN firsts USING (CustomerID) GROUP BY cohort, months_since
)
SELECT printf('%d-%02d', (cohort - 1) / 12, (cohort - 1) % 12 + 1) AS cohort_month,
       months_since,
       1.0 * customers / FIRST_VALUE(customers) OVER (PARTITION BY cohort ORDER BY months_since) AS retention
FROM counts;
