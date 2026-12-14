# Retail Customer Segmentation & Retention Dashboard

An interactive **Power BI dashboard** that analyzes retail sales performance, segments customers using RFM analysis and tracks retention through cohort analysis, with a **SQL (SQLite) check** of the dashboard's figures.

## 📊 Project Overview

This project analyzes the UCI Online Retail dataset (2010–2011) to identify sales trends, customer segments, purchasing patterns and retention opportunities.

## 🛠️ Tools & Technologies

- **Power BI** – Dashboard development and data visualization
- **DAX** – Measures and KPIs
- **Power Query** – Loading and typing the summary tables
- **SQL (SQLite)** – Rebuilding and verifying dashboard figures from raw data
- **Python (pandas)** – Loading the raw data into SQLite and comparing results
- **RFM Analysis** – Customer segmentation
- **Cohort Analysis** – Customer retention analysis

## 📁 Dashboard Pages

### 1. Sales Overview
- Total revenue, orders, customers and repeat rate
- Average Order Value (AOV)
- Monthly revenue trend
- Revenue by country
- Top products

### 2. Customer Segmentation
- RFM-based customer segments such as Champions and At Risk
- Customer and revenue share by segment
- Customer-level orders and spend

### 3. Cohort & Retention Analysis
- Customer acquisition cohorts
- Monthly retention trends
- Cohort-by-month comparison

## 📈 Key Business Insights

The analysis covers **393,246 cleaned transaction records**:

| Metric | Result |
|---|---:|
| Total Customers | 4,322 |
| Total Orders | 18,258 |
| Net Revenue | ~£8.27M |
| Repeat Customer Rate | 65.2% |
| Average Order Value | £452.84 |
| UK Revenue Contribution | 82.3% |

### RFM Segmentation Findings

- **Champions:** 23.5% of customers, 67.1% of revenue.
- **At Risk:** 17.4% of customers, 9.9% of revenue.

### Cohort Analysis Findings

- Average retention was about **19.6% in Month 1** and **25.1% in Month 6**.
- These are averages weighted by cohort size, excluding the December 2010 cohort. December 2011 is left out because it is incomplete.

## ✅ SQL Validation

The SQL in `sql/powerbi_match.sql` starts from the raw data and matches the dashboard's summary tables:

| Check | Rows matched |
|---|---:|
| Headline KPIs | 1 / 1 |
| Monthly revenue, orders, customers | 13 / 13 |
| Country revenue and customers | 37 / 37 |
| Top 10 products | 10 / 10 |
| Customer recency, frequency, monetary | 4,322 / 4,322 |
| Cohort retention | 78 / 78 |

**Cleaning rules used:**
- Keep rows with a CustomerID and a unit price above zero.
- Keep product codes that start with five digits (removes POST, M, D and similar).
- Subtract returned units from the customer's most recent purchases of the same product.

The RFM 1–5 scores, segment names and K-means clusters are not rebuilt in SQL.

`sql/retail_queries.sql` is a separate, simpler analysis (RFM quartiles, cohort retention, top products). It uses different cleaning rules, so its totals differ from the dashboard.

## 📂 Repository Structure

```text
retail-customer-segmentation/
│
├── README.md
├── Retail_Customer_Dashboard.pbix
│
├── screenshots/
│   ├── overview.png
│   ├── customer-segmentation.png
│   └── cohort-analysis.png
│
└── sql/
    ├── retail_queries.sql
    ├── powerbi_match.sql
    ├── run_sql.py
    ├── QUERIES_EXPLAINED.md
    ├── check_results.txt
    └── tables/            # summary tables behind the dashboard
```

## 📊 Dataset

**Source:** [UCI Machine Learning Repository – Online Retail](https://archive.ics.uci.edu/dataset/352/online+retail)

Transactions from a UK-based online retailer, December 2010 to December 2011. The raw Excel file is not included in this repository.

## 🚀 How to Use

### View the dashboard
1. Clone or download this repository.
2. Install Power BI Desktop.
3. Open `Retail_Customer_Dashboard.pbix`.

### Run the SQL check
1. Download the dataset and place `Online Retail.xlsx` in the `sql` folder.
2. Run with Python 3:

```bash
cd sql
pip install pandas openpyxl
python run_sql.py "Online Retail.xlsx" tables
```

## 👨‍💻 Author

**Ansh Agarwal**

- GitHub: https://github.com/Ansh05111
- LinkedIn: https://www.linkedin.com/in/anshagarwal11/
