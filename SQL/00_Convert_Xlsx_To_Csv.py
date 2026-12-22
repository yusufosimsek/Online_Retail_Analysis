"""
00_Convert_Xlsx_To_Csv.py
PostgreSQL cannot read Excel files, so the raw UCI file is converted to a
UTF-8 CSV before SQL/01_Create_And_Load.sql runs.

Run from the repository root:
    python SQL/00_Convert_Xlsx_To_Csv.py

Input : Data/Raw/Online_Retail.xlsx  (downloaded from UCI)
Output: Data/Raw/Online_Retail.csv

Nothing is cleaned here; the file is only re-written in a format PostgreSQL
can load. Dates are written as 'YYYY-MM-DD hh:mm:ss' so they load the same
way whatever the computer's language settings are (saving the file as CSV
from a Turkish Excel would write dates as dd.mm.yyyy and break the load).
"""
import pandas as pd

SRC = "Data/Raw/Online_Retail.xlsx"
DST = "Data/Raw/Online_Retail.csv"

df = pd.read_excel(SRC, dtype={"InvoiceNo": str, "StockCode": str})
df["CustomerID"] = df["CustomerID"].astype("Int64")          # 17850.0 -> 17850, missing stays empty
df["InvoiceDate"] = df["InvoiceDate"].dt.strftime("%Y-%m-%d %H:%M:%S")
df.to_csv(DST, index=False, encoding="utf-8")
print(f"{len(df):,} rows written to {DST}")             # expected: 541,909
