"""
00_Baseline_Descriptive.py
Online Retail (UCI) - baseline descriptive results before the main analysis.

Usage:
    python Notebooks/00_Baseline_Descriptive.py Data/Raw/Online_Retail.xlsx

Cleaning rules (same as the analysis plan):
  1. Exact duplicate rows are dropped (count reported).
  2. Rows with a missing CustomerID are kept and FLAGGED: they count in total,
     country and product revenue, but never in customer-level results.
  3. Non-product codes (postage, fees, bank charges, manual adjustments ...) are
     dropped and listed.
  4. Stock codes with a letter suffix (85123A) are separate products.
  5. Rows with a unit price <= 0 are dropped.
  6. Cancellations / returns (invoice starting with 'C', negative quantity) are
     kept in a separate set. Main results use NET revenue = sales - returns;
     GROSS revenue (sales only) is shown for comparison.
  7. Outliers are NOT dropped; single orders that move results are reported.
Out of scope here: wholesale threshold, cohorts, CLV, hypothesis tests.
"""

import re
import sys

import pandas as pd

pd.set_option("display.width", 160)
pd.set_option("display.max_columns", 20)
pd.set_option("display.float_format", "{:,.3f}".format)

PATH = sys.argv[1] if len(sys.argv) > 1 else "Data/Raw/Online_Retail.xlsx"

# Product codes: 5 digits, optionally followed by letters only (variants).
# Everything else (POST, DOT, M, D, C2, BANK CHARGES, AMAZONFEE, ...) is not a product.
PRODUCT_CODE = re.compile(r"^\d{5}[A-Za-z]*$")


def section(title):
    print("\n" + "=" * 78 + f"\n{title}\n" + "=" * 78)


def basic_counts(df, label):
    """Rows, invoices, customers, products, countries, date range, revenue."""
    return pd.Series({
        "rows": len(df),
        "invoices": df["InvoiceNo"].nunique(),
        "customers (known ID)": df["CustomerID"].nunique(),
        "products (stock codes)": df["StockCode"].nunique(),
        "countries": df["Country"].nunique(),
        "first date": df["InvoiceDate"].min(),
        "last date": df["InvoiceDate"].max(),
        "revenue (GBP, qty x price)": round(df["value"].sum(), 2),
    }, name=label)


def top_share(values, fractions=(0.01, 0.10, 0.20)):
    """Share of the total held by the largest x% of units (customers/products)."""
    v = values.sort_values(ascending=False).reset_index(drop=True)
    total = v.sum()
    out = {}
    for f in fractions:
        k = max(1, int(round(len(v) * f)))
        out[f"top {int(f * 100)}% share"] = v.iloc[:k].sum() / total
    return pd.Series(out), v, total


def units_for_share(v_sorted, total, target=0.80):
    """Smallest share of units whose combined revenue reaches `target` of the total."""
    cum = v_sorted.cumsum() / total
    k = int((cum < target).sum()) + 1
    return k, k / len(v_sorted)


# ---------------------------------------------------------------------------
# 0. Load
# ---------------------------------------------------------------------------
raw = pd.read_excel(PATH, dtype={"InvoiceNo": str, "StockCode": str})
raw["CustomerID"] = raw["CustomerID"].astype("Int64")
raw["value"] = raw["Quantity"] * raw["UnitPrice"]          # line value in GBP

# ---------------------------------------------------------------------------
# 1. Cleaning
# ---------------------------------------------------------------------------
n_raw = len(raw)

# Rule 1: exact duplicates (all 8 original columns identical)
orig_cols = ["InvoiceNo", "StockCode", "Description", "Quantity",
             "InvoiceDate", "UnitPrice", "CustomerID", "Country"]
dup_mask = raw.duplicated(subset=orig_cols, keep="first")
n_dup = int(dup_mask.sum())
df = raw.loc[~dup_mask].copy()

# Flags
df["is_cancel"] = df["InvoiceNo"].str.startswith("C")
df["is_missing_id"] = df["CustomerID"].isna()                 # rule 2: flag only
df["is_product"] = df["StockCode"].str.match(PRODUCT_CODE)   # rule 3 / 4

# Rule 3: list and drop non-product codes
non_product = (df.loc[~df["is_product"]]
               .groupby("StockCode")
               .agg(rows=("value", "size"),
                    value_gbp=("value", "sum"),
                    example=("Description", "first"))
               .sort_values("rows", ascending=False))
n_nonprod = int((~df["is_product"]).sum())
df = df.loc[df["is_product"]].copy()

# Rule 5: drop unit price <= 0
n_price = int((df["UnitPrice"] <= 0).sum())
df = df.loc[df["UnitPrice"] > 0].copy()

# Rule 6: split sales and returns.
# After rule 5, every negative quantity belongs to a 'C' invoice
# (the non-'C' negatives were price-0 stock adjustments).
assert not ((df["Quantity"] < 0) & ~df["is_cancel"]).any()
assert not ((df["Quantity"] > 0) & df["is_cancel"]).any()
sales = df.loc[~df["is_cancel"]].copy()      # gross revenue lives here
returns = df.loc[df["is_cancel"]].copy()     # value is negative
clean = df                                   # sales + returns -> net revenue

gross = sales["value"].sum()
ret = -returns["value"].sum()
net = clean["value"].sum()

# ---------------------------------------------------------------------------
# Section 1: before / after cleaning
# ---------------------------------------------------------------------------
section("1. Before and after cleaning")
t1 = pd.concat([basic_counts(raw, "raw file"),
                basic_counts(sales, "clean: sales lines"),
                basic_counts(clean, "clean: sales + returns (net)")], axis=1)
print(t1.to_string())
print(f"\nDropped: {n_dup:,} exact duplicates | {n_nonprod:,} non-product rows | "
      f"{n_price:,} rows with price <= 0")
print(f"Gross sales {gross:,.2f} | returns {ret:,.2f} | net {net:,.2f} GBP")
print("\nNon-product codes dropped:")
print(non_product.to_string())

# ---------------------------------------------------------------------------
# Section 2: rows with a missing CustomerID
# ---------------------------------------------------------------------------
section("2. Missing CustomerID")
miss = clean["is_missing_id"]
t2 = pd.DataFrame({
    "rows": [miss.sum(), len(clean)],
    "row share": [miss.mean(), 1.0],
    "net revenue": [clean.loc[miss, "value"].sum(), net],
    "net revenue share": [clean.loc[miss, "value"].sum() / net, 1.0],
    "invoices": [clean.loc[miss, "InvoiceNo"].nunique(), clean["InvoiceNo"].nunique()],
}, index=["missing ID", "all clean rows"])
print(t2.to_string())
lines_per_inv = sales.groupby("InvoiceNo").agg(n=("value", "size"), m=("is_missing_id", "first"))
print("\nMedian lines per sales invoice: missing ID",
      lines_per_inv.loc[lines_per_inv.m, "n"].median(),
      "| known ID", lines_per_inv.loc[~lines_per_inv.m, "n"].median())

# ---------------------------------------------------------------------------
# Section 3: customer concentration (known IDs only)
# ---------------------------------------------------------------------------
section("3. Customer concentration (known CustomerID only)")
cust_net = clean.loc[~miss].groupby("CustomerID")["value"].sum()
cust_gross = sales.loc[~sales["is_missing_id"]].groupby("CustomerID")["value"].sum()
rows3 = {}
for label, s in [("net", cust_net), ("gross", cust_gross)]:
    shares, v, tot = top_share(s)
    k80, p80 = units_for_share(v, tot)
    rows3[label] = pd.concat([pd.Series({"customers": len(s), "total GBP": tot}), shares,
                              pd.Series({"customers for 80% of revenue": k80,
                                         "share of customers for 80%": p80})])
t3 = pd.DataFrame(rows3)
print(t3.to_string())
print(f"\nCustomers with net revenue <= 0: {(cust_net <= 0).sum()} "
      f"(returns of purchases made before Dec 2010 or fully refunded)")
top_c = cust_net.sort_values(ascending=False).head(5)
country_c = clean.loc[~miss].groupby("CustomerID")["Country"].agg(lambda x: x.mode().iat[0])
print("\nLargest customers (net):")
print(pd.DataFrame({"country": country_c.reindex(top_c.index), "net GBP": top_c,
                    "share of known-ID net": top_c / cust_net.sum()}).to_string())

# ---------------------------------------------------------------------------
# Section 4: UK vs abroad
# ---------------------------------------------------------------------------
section("4. United Kingdom vs abroad (net revenue, all clean rows)")
is_uk = clean["Country"].eq("United Kingdom")
t4 = pd.DataFrame({
    "net GBP": [clean.loc[is_uk, "value"].sum(), clean.loc[~is_uk, "value"].sum()],
}, index=["United Kingdom", "abroad"])
t4["share"] = t4["net GBP"] / net
# same split for known customers only (sensitivity)
known = clean.loc[~miss]
t4["share, known IDs only"] = [known.loc[known["Country"].eq("United Kingdom"), "value"].sum() / known["value"].sum(),
                               known.loc[~known["Country"].eq("United Kingdom"), "value"].sum() / known["value"].sum()]
print(t4.to_string())
abroad = (clean.loc[~is_uk].groupby("Country")["value"].sum()
          .sort_values(ascending=False))
t4b = pd.DataFrame({"net GBP": abroad.head(5),
                    "share of total net": abroad.head(5) / net,
                    "share of abroad net": abroad.head(5) / abroad.sum()})
print("\nTop 5 countries abroad:")
print(t4b.to_string())

# ---------------------------------------------------------------------------
# Section 5: product concentration
# ---------------------------------------------------------------------------
section("5. Product concentration (net revenue)")
prod_net = clean.groupby("StockCode")["value"].sum()
prod_gross = sales.groupby("StockCode")["value"].sum()
rows5 = {}
for label, s in [("net", prod_net), ("gross", prod_gross)]:
    shares, v, tot = top_share(s, fractions=(0.20,))
    k80, p80 = units_for_share(v, tot)
    rows5[label] = pd.concat([pd.Series({"products": len(s)}), shares,
                              pd.Series({"share of products for 80%": p80})])
print(pd.DataFrame(rows5).to_string())
desc = sales.groupby("StockCode")["Description"].agg(lambda x: x.mode().iat[0] if x.notna().any() else None)
top10 = prod_net.sort_values(ascending=False).head(10)
t5 = pd.DataFrame({"description": desc.reindex(top10.index),
                   "net GBP": top10, "share of net": top10 / net,
                   "gross GBP": prod_gross.reindex(top10.index)})
print("\nTop 10 products by net revenue:")
print(t5.to_string())

# ---------------------------------------------------------------------------
# Section 6: monthly revenue (no seasonality claim: only one year of data)
# ---------------------------------------------------------------------------
section("6. Monthly revenue")
month = clean["InvoiceDate"].dt.to_period("M")
t6 = pd.DataFrame({
    "gross": sales.groupby(sales["InvoiceDate"].dt.to_period("M"))["value"].sum(),
    "returns": -returns.groupby(returns["InvoiceDate"].dt.to_period("M"))["value"].sum(),
    "net": clean.groupby(month)["value"].sum(),
    "days with sales": sales.groupby(sales["InvoiceDate"].dt.to_period("M"))["InvoiceDate"]
                            .apply(lambda d: d.dt.date.nunique()),
    "last day": clean.groupby(month)["InvoiceDate"].max().dt.date,
})
print(t6.round(0).to_string())
print("\nNote: December 2011 is partial (data ends on 2011-12-09).")

# ---------------------------------------------------------------------------
# Section 7: cancellations / returns
# ---------------------------------------------------------------------------
t7 = pd.Series({
    "return lines": len(returns),
    "cancelled invoices": returns["InvoiceNo"].nunique(),
    "return value GBP": ret,
    "gross sales GBP": gross,
    "returns / gross": ret / gross,
    "returns / gross, without the 2 extreme orders": None,   # filled below
})

# ---------------------------------------------------------------------------
# Influential single orders (rule 7: report, do not drop)
# ---------------------------------------------------------------------------
section("Influential single orders")
big = sales.nlargest(5, "value")[["InvoiceNo", "InvoiceDate", "StockCode", "Description",
                                  "Quantity", "UnitPrice", "value", "CustomerID"]]
big["share of gross"] = big["value"] / gross
print("Largest sales lines:")
print(big.to_string())
# the two extreme orders and their same-day cancellations
extreme_q = [80995, 74215]
ext_sales = sales[sales["Quantity"].isin(extreme_q)]
ext_ret = returns[returns["Quantity"].isin([-q for q in extreme_q])]
print("\nMatching cancellations of the extreme orders:")
print(ext_ret[["InvoiceNo", "InvoiceDate", "Quantity", "UnitPrice", "value", "CustomerID"]].to_string())
ext_val = ext_sales["value"].sum()
t7["returns / gross, without the 2 extreme orders"] = (ret - ext_val) / (gross - ext_val)
print(f"\nThe two extreme orders: {ext_val:,.2f} GBP = {ext_val / gross:.2%} of gross sales; "
      "they net to zero in net revenue.")
# Note: a cancellation has its own invoice number ('C' + number), so an
# invoice-level "net" would still show cancelled orders. Use sales invoices
# and mark the ones that were cancelled by the same customer.
inv_gross = sales.groupby("InvoiceNo").agg(gross=("value", "sum"), customer=("CustomerID", "first"))
inv_gross = inv_gross.sort_values("gross", ascending=False).head(5)
inv_gross["share of gross"] = inv_gross["gross"] / gross
inv_gross["cancelled at once"] = inv_gross.index.isin(ext_sales["InvoiceNo"])
print("\nLargest sales invoices:")
print(inv_gross.to_string())

section("7 (table). Cancellations and returns")
print(t7.to_string())

# ---------------------------------------------------------------------------
# Sensitivity: how much each cleaning decision moves the headline numbers
# ---------------------------------------------------------------------------
section("Sensitivity to cleaning decisions")
raw_dup_value = raw.loc[dup_mask, "value"].sum()
nonprod_sales = non_product.loc[:, "value_gbp"].sum()
sens = pd.DataFrame({
    "value": [raw_dup_value, nonprod_sales,
              cust_net.sort_values(ascending=False).head(int(round(len(cust_net) * .1))).sum() / cust_net.sum(),
              cust_gross.sort_values(ascending=False).head(int(round(len(cust_gross) * .1))).sum() / cust_gross.sum(),
              t4.loc["United Kingdom", "share"], t4.loc["United Kingdom", "share, known IDs only"]],
}, index=["revenue in dropped duplicates (GBP)",
          "net value of dropped non-product codes (GBP)",
          "top-10% customer share, net",
          "top-10% customer share, gross",
          "UK share, all rows",
          "UK share, known IDs only"])
print(sens.to_string())
