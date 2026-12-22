# Online Retail Customer Analysis

[![Python](https://img.shields.io/badge/Python-3.11-3776AB?logo=python&logoColor=white)](https://www.python.org/)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-16-4169E1?logo=postgresql&logoColor=white)](https://www.postgresql.org/)
[![pandas](https://img.shields.io/badge/pandas-150458?logo=pandas&logoColor=white)](https://pandas.pydata.org/)
[![Jupyter](https://img.shields.io/badge/Jupyter-F37626?logo=jupyter&logoColor=white)](https://jupyter.org/)
[![statsmodels](https://img.shields.io/badge/statsmodels-4051B5)](https://www.statsmodels.org/)
[![Power BI](https://img.shields.io/badge/Power%20BI-F2C811?logo=powerbi&logoColor=black)](https://www.microsoft.com/power-platform/products/power-bi)
[![Status](https://img.shields.io/badge/status-in%20progress-orange)](#roadmap)
[![Data: CC BY 4.0](https://img.shields.io/badge/data-CC%20BY%204.0-lightgrey)](https://creativecommons.org/licenses/by/4.0/)

**Which direction should an online gift retailer grow its sales: which customers, which markets, which products and which periods?**

This project analyses one year of transaction data from a UK-based online retailer to answer that business question. Data are loaded and cleaned in SQL (PostgreSQL); the analysis moves from descriptive statistics to hypothesis tests, cohort retention and customer lifetime value (CLV) modelling, and ends with a Power BI dashboard.

> Türkçe sürüm: [README.tr.md](README.tr.md)

**Status:** in progress. The analysis plan, a baseline descriptive snapshot and the SQL data preparation are complete; descriptive analysis, hypothesis tests and models are being built (see [Roadmap](#roadmap)).

---

## Contents

- [Business question](#business-question)
- [Sub-questions](#sub-questions)
- [Hypotheses](#hypotheses)
- [Data](#data)
- [Variables](#variables)
- [Relationships between variables](#relationships-between-variables)
- [Data preparation](#data-preparation)
- [Baseline descriptive snapshot](#baseline-descriptive-snapshot)
- [Methods and tools](#methods-and-tools)
- [Repository structure](#repository-structure)
- [How to reproduce](#how-to-reproduce)
- [Roadmap](#roadmap)
- [Limitations](#limitations)
- [Data source and licence](#data-source-and-licence)

---

## Business question

The company treats all of its customers the same way. Using its sales records, this project asks:

**In which direction should the company grow its sales: in which customer type, which geography, which products and which period?**

The data contain no cost or margin information, so the project analyses **revenue**, not profit. The data cover a single firm, so the findings describe the firm's own sales, not the size of the market.

## Sub-questions

The business question is split into five analytical questions. Each one maps to one or more hypotheses.

| Axis | Sub-question | Hypotheses |
| --- | --- | --- |
| Customer type | Does the customer base consist of two different markets, wholesale and retail, and do wholesalers bring more value and stay longer? | H1, H2, H8 |
| Geography | Do overseas customers generate more revenue per customer than UK customers? | H3 |
| Product | How concentrated is revenue across products, which price tiers drive it, and what role do long-tail products play? | H4, H5, H6 |
| Time | How far ahead of a special day do sales of related products peak? | H7 |
| Customer value | Do the customers who were most valuable in the past remain the most valuable in the future, and which valuable customers are at risk of leaving? | H9 |

## Hypotheses

| Code | Hypothesis | Unit of analysis | Planned method |
| --- | --- | --- | --- |
| H1 | Wholesale customers generate higher revenue per customer and have longer relationships with the firm than retail customers. | Customer | Welch t-test or Mann–Whitney U on log(Monetary), Frequency and relationship length; effect sizes (Cohen's d, r) |
| H2 | For the same product, the unit price falls as the order quantity rises (tiered pricing). | Line, within product | log(UnitPrice) ~ log(Quantity), four-step fixed-effects regression (see below) |
| H3 | Overseas customers generate higher revenue per customer than UK customers. | Customer | Welch t-test or Mann–Whitney U; effect sizes |
| H4 | Revenue is concentrated in a small number of products (Pareto). | Product | Lorenz curve, Gini coefficient, ABC analysis |
| H5 | The high price tier dominates revenue despite its low volume. | Product | Revenue share by price tier; Kruskal–Wallis with Dunn post hoc tests |
| H6 | Long-tail products contribute little to revenue but are bought by high-value customers. | Product and customer | Revenue share of ABC class C; chi-square test and Cramér's V for high-value vs other customers |
| H7 | Sales of special-day products peak a given number of weeks before the day. | Product × week | Weekly sales series; lag between the peak week and the special day |
| H8 | Wholesale customers have a higher retention rate than retail customers. | Customer | Cohort retention curves by customer type; Kaplan–Meier and log-rank test on time to second purchase |
| H9 | The most valuable customers by past revenue and by expected future value (CLV) do not fully overlap; some high-revenue customers are at risk of churn. | Customer | BG/NBD and Gamma–Gamma models; overlap of the top 20% by Monetary and by CLV; distribution of the probability of being active among high-revenue customers |

**H2 model steps.** Unit price is the dependent variable because the price is set from the order quantity by the price list. The quantity coefficient is tracked across four models:

1. Model 1: log(UnitPrice) ~ log(Quantity) + product fixed effects
2. Model 2: + week fixed effects (seasonal swings that affect all products)
3. Model 3: + special-day window indicator (pre-season pricing and end-of-season discounts on special-day products)
4. Model 4: + customer fixed effects (separates quantity-based pricing from customer-specific price lists)

If the coefficient stays stable from Model 1 to Model 4, the tiered-pricing structure is accepted as real. The result is read as a description of the pricing structure, not as a causal effect.

**H8 design.** Customers are grouped by the month of their first purchase. Customers without a second purchase are treated as censored observations.

**H9 design.** The models are calibrated on 01.12.2010–31.08.2011 and tested on 01.09.2011–09.12.2011. The test period is the busiest part of the year, so accuracy is measured by rank agreement (Spearman correlation) rather than absolute error. The Gamma–Gamma assumption (no correlation between purchase frequency and average basket value) is checked first. Reference date for recency and customer age: 10.12.2011.

**Test choice.** The normal distribution is used as the reference model and compared with the distribution the data actually follow. Non-parametric tests are used when the distributional assumption fails. Significance level α = 0.05; an effect size is reported for every test.

## Data

| Item | Value |
| --- | --- |
| Source | [UCI Machine Learning Repository – Online Retail](https://archive.ics.uci.edu/dataset/352/online+retail) (Chen, 2015) |
| Company | UK-registered, non-store online retailer; mainly all-occasion gift-ware; many customers are wholesalers |
| Period | 01.12.2010 – 09.12.2011 (December 2011 is partial) |
| Rows | 541,909 transaction lines |
| Invoices | 25,900 |
| Identified customers | 4,372 |
| Stock codes | 4,070 |
| Countries | 38 |

The two-year Online Retail II dataset was also considered. All hypotheses can be tested with one year of data, so seasonality analysis is left out of scope.

## Variables

### Raw variables

| Variable | Description | Measurement level | Notes |
| --- | --- | --- | --- |
| InvoiceNo | Invoice number; one invoice has several lines | Nominal (ID) | Prefix `C` = cancellation; prefix `A` = bad-debt adjustment |
| StockCode | Product code | Nominal (ID) | Codes with a letter suffix are product variants and are kept as separate products |
| Description | Product name (free text) | Nominal (text) | Used to tag special-day products (H7) |
| Quantity | Units on the line | Discrete, ratio | Negative values are returns, cancellations or stock adjustments |
| InvoiceDate | Invoice date and time | Date-time (interval) | Date differences (days) are ratio-scaled |
| UnitPrice | Unit price in GBP | Continuous, ratio | Median £2.08 |
| CustomerID | Customer number | Nominal (ID) | Missing on about 25% of rows |
| Country | Customer's country | Nominal | Reduced to UK / overseas for H3 |

### Derived variables

| Variable | Definition | Level | Used in |
| --- | --- | --- | --- |
| Revenue | Quantity × UnitPrice (GBP) | Line | All revenue measures |
| Cancellation flag | Invoice starts with `C` | Line | Cleaning, return rate |
| Recency | Reference date − last purchase (days) | Customer | Descriptive, H9 |
| Frequency | Number of distinct invoices | Customer | H1 |
| Monetary | Total net revenue (GBP) | Customer | H1, H3, H6, H9 |
| Average basket value | Monetary / Frequency | Customer | H1 |
| Relationship length | Last purchase − first purchase (days) | Customer | H1 |
| Return rate | Returned value / gross revenue | Customer | Descriptive |
| Wholesale score | Median quantity per line | Customer | Customer type |
| Customer type | Wholesale / retail (threshold set with a Gaussian mixture model) | Customer | H1, H8 |
| Region | UK / overseas | Customer | H3 |
| Price tier | Tier of the product's median unit price | Product | H5 |
| ABC class | A / B / C by cumulative revenue share | Product | H4, H6 |
| Special-day tag | From keywords in the description (Christmas, Easter, Valentine's Day, Halloween, Mother's Day) | Product | H7 |
| Missing-ID flag | CustomerID is missing | Invoice | Missingness analysis |
| Cohort | Month of first purchase | Customer | H8 |
| Time to second purchase | Days between the first and second purchase days; censored at the reference date | Customer | H8 |
| Customer age (T) | Reference date − first purchase (days) | Customer | H9 |
| Probability of being active | Output of the BG/NBD model, P(alive) | Customer | H9 |
| CLV | Expected revenue for the period from BG/NBD and Gamma–Gamma (GBP) | Customer | H9 |

## Relationships between variables

Relationships are split into three types: **causal** (confounders and mediators), **definitional** (a variable calculated from others) and **selection** (filtering that changes the remaining data). A derived variable and its components are never placed on opposite sides of the same model, because such a model reports a formula as a finding.

| Variable | Relationship type | Explanation |
| --- | --- | --- |
| Special-day period | Confounder | Raises order quantities (pre-season stocking) and affects unit prices (pre-season pricing, end-of-season discounts) |
| Customer type | Confounder; mediator path tested | Wholesalers buy more and may buy from a separate price list; Model 4 of H2 tests whether the price effect runs through quantity |
| Invoice date | Carrier of the confounder | Special-day windows and week effects are derived from it |
| Cancellation | Selection variable (close to a collider) | Happens after the order; large orders and wrong prices are cancelled more often, so excluding cancellations can bias H2. A robustness check is run |
| Revenue, Monetary, Frequency, return rate | Definitional | Calculated from quantity, price and invoices |
| Wholesale score | Definitional | Median quantity per line; for this reason H1 also uses measures that do not depend on quantity (Frequency, relationship length) |

## Data preparation

Data preparation is done in **SQL (PostgreSQL 16)**, in the `SQL/` folder. Rows are flagged rather than deleted wherever possible, and each analysis uses its own filter.

| # | Case | Decision |
| --- | --- | --- |
| 1 | Exact duplicate rows (5,268) | Dropped, first copy kept |
| 2 | `A` invoices, bad-debt adjustments (3) | Dropped |
| 3 | Cancellation invoices (`C`) | Excluded from sales; used for returns and net revenue |
| 4 | Negative quantities outside `C` invoices | Excluded (price-0 stock adjustments) |
| 5 | Unit price ≤ 0 | Excluded |
| 6 | Non-product codes (postage, carriage, fees, bank charges, manual adjustments, samples, gift vouchers) | Excluded from revenue and product analysis |
| 7 | Missing descriptions | Filled from the same stock code |
| 8 | Missing CustomerID | Kept and flagged: included in total, country and product results; excluded from customer-level results |
| 9 | Unknown country (Unspecified, European Community) | Excluded from H3 |
| 10 | Orders cancelled by the same customer within 24 hours (same product, same quantity), including two extreme orders of 80,995 and 74,215 units | Excluded as mistaken orders |
| 11 | December 2011 (partial month) | Kept, noted in monthly comparisons |
| 12 | Letter-suffix stock codes | Kept as separate products |

### Analysis tables

The SQL scripts build one table per unit of analysis and export them to `Data/Processed/`.

| SQL view | Exported file | One row is | Used in |
| --- | --- | --- | --- |
| `vw_lines_clean` | `Lines_Clean.csv` | a product line of a real sale | H2 |
| `vw_invoices` | `Invoices.csv` | a sales invoice | Missingness analysis, H9 |
| `vw_customers` | `Customers.csv` | an identified customer | H1, H3, H6, H8, H9 |
| `vw_products` | `Products.csv` | a product code | H4, H5, H6 |
| `vw_product_weekly` | `Product_Weekly.csv` | a product in a week | H7 |

**Outliers** are detected with the standard IQR rule. If they distort a result, winsorisation is used instead of a transformation, but only for mean comparisons (H1, H3). Concentration measures (H4, H6) use raw revenue, because the extreme values are the finding there.

**Missing CustomerID.** No imputation (including MICE) is used. A customer ID cannot be predicted: doing so would invent purchase histories for customers who are not in the data. Instead, invoices with and without an ID are compared, and a logistic regression models the probability that an invoice has no ID. Missingness is structural: an invoice either has an ID on every line or on none.

**Transformations.** Positive, right-skewed variables (Quantity, UnitPrice, Monetary, basket value) are log-transformed. The inverse hyperbolic sine (IHS) is used only for variables that can be zero or negative, such as net Monetary after returns.

## Baseline descriptive snapshot

First results before the main analysis, from `Notebooks/00_Baseline_Descriptive.py`. Net revenue = sales − returns; gross revenue = sales only.

| Measure | Result |
| --- | --- |
| Net revenue after cleaning | £9.77 million (gross £10.25 million) |
| Identified customers / products | 4,362 / 3,914 |
| Revenue share of the top 10% of identified customers | 60% (net) / 61% (gross) |
| Share of customers that makes up 80% of revenue | 27% |
| Revenue share of the top 20% of products | 78% (net and gross) |
| Rows / net revenue with a missing CustomerID | 25% / 15% |
| UK share of net revenue | 85% (82% among identified customers) |
| Returns as a share of gross revenue | 4.6% (2.3% without two orders cancelled within minutes) |

Customer and product concentration hardly move between net and gross revenue. The return rate and the December 2011 and January 2011 figures depend strongly on two orders that were cancelled within minutes.

## Methods and tools

- **SQL (PostgreSQL 16):** data loading, cleaning rules as flag columns, analysis tables as views, export to CSV
- **Python:** pandas, NumPy, SciPy, statsmodels, scikit-learn (Gaussian mixture model), lifelines (Kaplan–Meier), PyMC-Marketing (BG/NBD, Gamma–Gamma)
- **Jupyter** notebooks for descriptive and inferential analysis
- **Power BI** for the dashboard

### Dashboard (planned)

| Page | Content | Hypotheses |
| --- | --- | --- |
| Overview | Revenue, customers, invoices and average basket; monthly revenue; UK / overseas and wholesale / retail splits | H1, H3 |
| Products | Pareto curve, ABC classes, revenue by price tier, weekly sales of special-day products | H4–H7 |
| Customer value | Cohort retention heat map, customers ranked by CLV, high-revenue customers at risk of churn | H8, H9 |

## Repository structure

```
Online_Retail_Analysis/
├── Data/
│   ├── Raw/                         # Online_Retail.xlsx and .csv – not uploaded to GitHub (see .gitignore)
│   └── Processed/                   # CSV tables exported by SQL/04 – not uploaded to GitHub
├── SQL/                             # load, cleaning rules and analysis tables
│   ├── 00_Convert_Xlsx_To_Csv.py
│   ├── 01_Create_And_Load.sql
│   ├── 02_Flags_And_Cleaning.sql
│   ├── 03_Analysis_Views.sql
│   └── 04_Export_Tables.sql
├── Notebooks/
│   ├── 00_Baseline_Descriptive.py
│   ├── 01_Descriptive_Analysis.ipynb
│   ├── 02_Hypothesis_Tests.ipynb
│   └── 03_Cohort_CLV.ipynb
├── Dashboard/                       # Power BI file, screenshots and PDF export
├── Reports/                         # analysis plan and final report (EN / TR)
├── .gitignore
├── README.md
├── README.tr.md
└── requirements.txt
```

## How to reproduce

All commands are run from the repository root.

1. Download `Online Retail.xlsx` from the [UCI repository](https://archive.ics.uci.edu/dataset/352/online+retail) and save it as `Data/Raw/Online_Retail.xlsx`.
2. Install the Python requirements: `pip install -r requirements.txt`
3. Convert the Excel file to CSV (PostgreSQL cannot read Excel): `python SQL/00_Convert_Xlsx_To_Csv.py`
4. Create the database once: `createdb -U postgres online_retail`
5. Run the SQL scripts in order:
   ```
   psql -U postgres -d online_retail -f SQL/01_Create_And_Load.sql
   psql -U postgres -d online_retail -f SQL/02_Flags_And_Cleaning.sql
   psql -U postgres -d online_retail -f SQL/03_Analysis_Views.sql
   psql -U postgres -d online_retail -f SQL/04_Export_Tables.sql
   ```
   Each script ends with a check query whose expected values are written in its comments.
6. Run the files in `Notebooks/` in numerical order; they read the CSV tables in `Data/Processed/`.

The data files are not stored in this repository: the dataset can be downloaded freely from UCI, and the SQL scripts rebuild every processed table from the raw file.

## Roadmap

- [x] Analysis plan: business question, hypotheses, variables, cleaning rules
- [x] Baseline descriptive snapshot
- [x] Data preparation and feature engineering (SQL)
- [ ] Descriptive statistics, missingness analysis, wholesale threshold
- [ ] Hypothesis tests H1–H7
- [ ] Cohort retention and CLV (H8, H9)
- [ ] Power BI dashboard
- [ ] Final report (English and Turkish)

## Limitations

- **No cost data:** revenue is analysed, not profit.
- **Single firm:** the results describe the firm's sales, not the market.
- **One year of data:** seasonality cannot be separated from trend; December 2011 is partial.
- **Systematic missing IDs:** customer-level results represent identified customers, who account for about 85% of net revenue.
- **UK dominance:** overseas sub-samples are small, so countries are compared as UK vs overseas.
- **H2 is not causal:** the price–quantity relationship describes the pricing structure.
- **Keyword tagging:** special-day products are tagged from descriptions. Valentine's Day, Halloween and Mother's Day appear in very few products, so H7 relies mainly on Christmas and Easter.
- **CLV test period:** the test period falls in the busiest months, so the models are expected to under-predict purchase counts; accuracy is judged by rank agreement.
- **Shipping and fees:** postage, carriage and fee lines are excluded because their costs cannot be separated from product revenue; only product revenue is analysed.

## Data source and licence

Chen, D. (2015). *Online Retail* [Dataset]. UCI Machine Learning Repository. https://doi.org/10.24432/C5BW33. Licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

Introductory paper: Chen, D., Sain, S. L., & Guo, K. (2012). Data mining for the online retail industry: A case study of RFM model-based customer segmentation using data mining. *Journal of Database Marketing and Customer Strategy Management*, 19(3).

## Author

**Yusuf Onur Şimşek** · [LinkedIn](https://www.linkedin.com/in/yusuf-onur-simsek) · [GitHub](https://github.com/yusufosimsek)
