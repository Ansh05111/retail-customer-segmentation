"""Load Online Retail.xlsx into retail.db, run both SQL files, save every result
as a CSV and (optionally) compare with the tables behind the Power BI report.

    python run_sql.py "Online Retail.xlsx"
    python run_sql.py "Online Retail.xlsx" results/tables
"""
import sqlite3
import sys
from pathlib import Path

import pandas as pd

HERE = Path(__file__).parent


def load(path):
    text = {"InvoiceNo": str, "StockCode": str, "CustomerID": str}
    df = pd.read_excel(path, dtype=text)
    df["InvoiceDate"] = pd.to_datetime(df["InvoiceDate"]).dt.strftime("%Y-%m-%d %H:%M:%S")
    df["CustomerID"] = df["CustomerID"].str.replace(r"\.0$", "", regex=True)
    return df


def run(con, filename):
    """Run each statement in a .sql file and return the query results."""
    results, buffer = [], ""
    for line in (HERE / filename).read_text().splitlines(keepends=True):
        buffer += line
        if sqlite3.complete_statement(buffer):
            cursor = con.execute(buffer)
            if cursor.description:  # only SELECTs return columns
                names = [c[0] for c in cursor.description]
                results.append(pd.DataFrame(cursor.fetchall(), columns=names))
            buffer = ""
    con.commit()
    return results


def check(name, sql, tables, keys, columns):
    """Compare one SQL result with the matching Power BI table, row by row."""
    pbi = pd.read_csv(tables / f"{name}.csv", dtype={k: str for k in keys if k != "months_since"})
    if keys:
        both = sql.merge(pbi, on=keys, how="outer", suffixes=("_sql", "_pbi"), indicator=True)
        same = both["_merge"] == "both"
    else:
        both = sql.join(pbi, lsuffix="_sql", rsuffix="_pbi")
        same = pd.Series(True, index=both.index)
    for col in columns:
        same &= (both[f"{col}_sql"] - both[f"{col}_pbi"]).abs() < 0.011 if col != "retention" \
            else (both[f"{col}_sql"] - both[f"{col}_pbi"]).abs() < 0.00001
    status = "MATCH" if same.all() else "DIFF"
    print(f"{name:24} {same.sum():>5} of {len(both):<5} rows  {status}")


def main():
    if len(sys.argv) not in (2, 3):
        raise SystemExit(__doc__)
    print("Loading Excel (takes a minute or two)...")
    raw = load(sys.argv[1])

    con = sqlite3.connect(HERE / "retail.db")
    raw.to_sql("retail", con, index=False, if_exists="replace")
    con.execute("DROP VIEW IF EXISTS sales")
    out = HERE / "output"
    out.mkdir(exist_ok=True)

    original = run(con, "retail_queries.sql")
    for name, df in zip(["rfm_quartiles", "cohort_retention", "top10_net"], original):
        df.to_csv(out / f"original_{name}.csv", index=False)

    names = ["overall_kpis", "monthly_kpis", "country_revenue", "top_products",
             "customer_segments", "cohort_retention_long"]
    matched = dict(zip(names, run(con, "powerbi_match.sql")))
    for name, df in matched.items():
        df.to_csv(out / f"{name}.csv", index=False)
    con.close()
    print(f"Loaded {len(raw):,} rows into retail.db. Results are in {out}")
    print(matched["overall_kpis"].to_string(index=False))

    if len(sys.argv) == 3:
        tables = Path(sys.argv[2])
        print("\nSQL compared with Power BI:")
        checks = {
            "overall_kpis": ([], ["revenue", "orders", "customers", "repeat_customers"]),
            "monthly_kpis": (["invoice_month"], ["revenue", "orders", "customers"]),
            "country_revenue": (["country"], ["revenue", "customers"]),
            "top_products": (["stock_code"], ["units_sold", "revenue"]),
            "customer_segments": (["customer_id"], ["recency_days", "frequency", "monetary"]),
            "cohort_retention_long": (["cohort_month", "months_since"], ["retention"]),
        }
        for name, (keys, columns) in checks.items():
            check(name, matched[name], tables, keys, columns)


if __name__ == "__main__":
    main()
