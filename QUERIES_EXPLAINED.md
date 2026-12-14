# The SQL, line by line

# Part 1: retail_queries.sql (your original queries)

## The `sales` view
| Line | What it does |
|---|---|
| `CREATE VIEW sales AS` | Saves the next SELECT under the name `sales`. No data is copied. |
| `SELECT * FROM retail` | Takes every column of the raw table. |
| `WHERE CustomerID IS NOT NULL AND CustomerID <> ''` | Drops rows with no customer (both a true NULL and an empty string). |
| `AND UnitPrice > 0` | Drops free and negative-price rows. Negative quantities (returns) stay. |

## Query 1: RFM
| Line | What it does |
|---|---|
| `WITH rfm AS (` | Starts a named temporary result (a CTE). |
| `SELECT CustomerID,` | One output row per customer. |
| `julianday((SELECT MAX(InvoiceDate) FROM sales)) - julianday(MAX(InvoiceDate)) AS recency` | Days between the last date in the data and this customer's last row. `julianday` turns a date into a number so dates can be subtracted. The result can be fractional. |
| `COUNT(DISTINCT CASE WHEN Quantity > 0 THEN InvoiceNo END) AS frequency` | Number of different purchase invoices. For return rows CASE gives NULL, which COUNT ignores. DISTINCT stops a multi-line invoice counting twice. |
| `SUM(Quantity * UnitPrice) AS monetary` | Net spend: returns are negative, so they subtract. |
| `FROM sales GROUP BY CustomerID` | Reads the cleaned rows and collapses them per customer. |
| `)` | Ends the CTE. |
| `SELECT *, NTILE(4) OVER (ORDER BY recency DESC) AS r,` | Splits customers into 4 near-equal groups. Oldest come first, so the most recent get 4. |
| `NTILE(4) OVER (ORDER BY frequency) AS f,` | Most frequent get 4. |
| `NTILE(4) OVER (ORDER BY monetary) AS m` | Highest spenders get 4. |
| `FROM rfm WHERE frequency > 0;` | Removes customers with only returns. This filter runs before NTILE, so they do not affect the groups. |

## Query 2: cohort retention
| Line | What it does |
|---|---|
| `WITH orders AS (` | First CTE: the months in which each customer bought. |
| `SELECT DISTINCT CustomerID,` | One row per customer per month. |
| `CAST(strftime('%Y', ...) AS INT) * 12 + CAST(strftime('%m', ...) AS INT) AS mon` | Turns year and month into one running month number, so subtraction works across years. `strftime` returns text, hence CAST. |
| `FROM sales WHERE Quantity > 0` | Purchases only. |
| `), firsts AS (` | Second CTE. |
| `SELECT CustomerID, MIN(mon) AS cohort FROM orders GROUP BY CustomerID` | A customer's cohort is their first purchase month in this data. |
| `), counts AS (` | Third CTE. |
| `SELECT cohort, mon - cohort AS month_no, COUNT(*) AS customers` | `month_no` is months since first purchase. COUNT(*) counts customers because `orders` has one row per customer per month. |
| `FROM orders JOIN firsts USING (CustomerID) GROUP BY cohort, month_no` | Attaches each customer's cohort to their active months, then counts per cohort and month. |
| `)` | Ends the CTEs. |
| `SELECT printf('%d-%02d', (cohort - 1) / 12, (cohort - 1) % 12 + 1) AS cohort_month,` | Turns the month number back into `YYYY-MM`. The `- 1` keeps December in the right year. |
| `month_no, customers,` | Passes both through. |
| `ROUND(100.0 * customers / FIRST_VALUE(customers) OVER (PARTITION BY cohort ORDER BY month_no), 1) AS retention_pct` | Divides by the cohort's month-0 count. PARTITION BY restarts for each cohort; `100.0` avoids integer division. |
| `FROM counts;` | Reads the third CTE. A month with no active customers has no row. |

## Query 3: top products
| Line | What it does |
|---|---|
| `SELECT StockCode, MAX(Description) AS product,` | One row per code. MAX picks one description (the alphabetically last) if there are several. |
| `ROUND(SUM(Quantity * UnitPrice), 2) AS net_revenue` | Revenue after returns, to 2 decimals. |
| `FROM sales GROUP BY StockCode` | Totals per product code. |
| `ORDER BY net_revenue DESC LIMIT 10;` | Keeps the 10 largest. |

# Part 2: powerbi_match.sql (reproduces the dashboard)

The cleaning rule was worked out by testing which rule reproduces the dashboard numbers.
Compare it with your own cleaning code so you can say why you chose it.

## clean_sales table
| Line | What it does |
|---|---|
| `DROP TABLE IF EXISTS clean_sales;` | Lets the script run again without an error. |
| `CREATE TABLE clean_sales AS` | Saves the result as a real table, so later queries are fast. |
| `WITH base AS (SELECT rowid AS row_id, * FROM retail` | First CTE. `rowid` is SQLite's row number, used to break ties. |
| `WHERE CustomerID IS NOT NULL AND CustomerID <> ''` | Needs a known customer. |
| `AND UnitPrice > 0` | Drops zero and negative prices. |
| `AND StockCode GLOB '[0-9][0-9][0-9][0-9][0-9]*'` | Keeps codes starting with five digits. Removes POST, M, D, DOT and similar. |
| `), returned AS (` | Second CTE: total returns. |
| `SELECT CustomerID, StockCode, -SUM(Quantity) AS returned_qty` | Return quantities are negative, so the minus makes the total positive. |
| `FROM base WHERE Quantity < 0 GROUP BY CustomerID, StockCode` | One total per customer and product. |
| `), bought AS (` | Third CTE: purchases. |
| `SUM(Quantity) OVER (PARTITION BY CustomerID, StockCode ORDER BY InvoiceDate DESC, row_id DESC) AS running_qty` | Running total of units for each customer and product, newest purchase first. |
| `FROM base WHERE Quantity > 0` | Purchases only. |
| `MIN(Quantity, running_qty - COALESCE(returned_qty, 0)) AS Quantity` | Units of this line that survive the returns. COALESCE turns "no returns" into 0. |
| `FROM bought LEFT JOIN returned USING (CustomerID, StockCode)` | LEFT JOIN keeps purchases that were never returned. |
| `WHERE running_qty > COALESCE(returned_qty, 0);` | Drops lines that were returned completely. |

Example: a customer buys 5 units, later 3 units, and returns 4. Newest first, the running totals are 3 and 8.
The newer line is fully returned (3 is not above 4). The older line keeps 8 - 4 = 4 units.

## Dashboard queries
| Line | What it does |
|---|---|
| `SELECT SUM(Quantity * UnitPrice) AS spend, COUNT(DISTINCT InvoiceNo) AS orders ... GROUP BY CustomerID` | Inner query: spend and order count per customer. |
| `SUM(spend)`, `SUM(orders)`, `COUNT(*)` | Outer query: total revenue, orders and customers. |
| `SUM(orders > 1) AS repeat_customers` | The comparison is 1 or 0, so the sum counts customers with 2+ orders. |
| `strftime('%Y-%m', InvoiceDate)` | Month label, used to group monthly revenue, orders and customers. |
| `GROUP BY Country ORDER BY revenue DESC` | Totals per country, largest first. |
| `GROUP BY StockCode ORDER BY revenue DESC LIMIT 10` | Ten products with the most revenue. |
| `julianday((SELECT date(MAX(InvoiceDate)) ...)) + 1 - julianday(date(MAX(InvoiceDate)))` | Recency in whole days, counted from the day after the last date in the data. `date()` removes the time. |
| `COUNT(DISTINCT InvoiceNo) AS frequency` | Orders that still have units after returns. |
| `WHERE InvoiceDate < '2011-12-01'` (cohorts) | Leaves out December 2011, which is incomplete. |
| Rest of the cohort query | Same steps as Query 2 in Part 1. Retention is a fraction here, not a percentage. |

## Not covered
The RFM 1-5 scores, segment names and K-means clusters are not rebuilt in SQL.
