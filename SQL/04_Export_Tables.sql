-- =====================================================================
-- 04_Export_Tables.sql
-- Online Retail customer analysis: export the analysis tables to CSV
-- Run after 03, from the repository root:
--   psql -U postgres -d online_retail -f SQL/04_Export_Tables.sql
-- Output goes to Data/Processed/ and is read by the notebooks.
-- Booleans are written as t / f; read them in pandas with
--   pd.read_csv(path, true_values=["t"], false_values=["f"])
-- =====================================================================

\copy (SELECT * FROM retail.vw_lines_clean     ORDER BY row_id)                  TO 'Data/Processed/Lines_Clean.csv'     WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy (SELECT * FROM retail.vw_invoices        ORDER BY invoice_date, invoice_no) TO 'Data/Processed/Invoices.csv'        WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy (SELECT * FROM retail.vw_customers       ORDER BY customer_id)             TO 'Data/Processed/Customers.csv'       WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy (SELECT * FROM retail.vw_products        ORDER BY revenue_rank)            TO 'Data/Processed/Products.csv'        WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy (SELECT * FROM retail.vw_product_weekly  ORDER BY stock_code, week_start)  TO 'Data/Processed/Product_Weekly.csv'  WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
