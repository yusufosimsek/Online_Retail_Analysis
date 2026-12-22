-- =====================================================================
-- 01_Create_And_Load.sql
-- Online Retail customer analysis: schema creation and raw data load
-- PostgreSQL 16. Run with psql from the repository root:
--   psql -U postgres -d online_retail -f SQL/01_Create_And_Load.sql
-- Data/Raw/Online_Retail.csv must exist first (SQL/00_Convert_Xlsx_To_Csv.py).
-- =====================================================================

-- A separate schema keeps project objects apart from anything else in the database
CREATE SCHEMA IF NOT EXISTS retail;

-- Raw table: kept exactly as delivered, never modified after loading.
-- All cleaning happens in later scripts through flags and views.
DROP TABLE IF EXISTS retail.raw_transactions;

CREATE TABLE retail.raw_transactions (
    row_id        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY, -- original row order, for traceability
    invoice_no    TEXT          NOT NULL,  -- nominal ID; 'C' prefix = cancellation, 'A' prefix = bad-debt adjustment
    stock_code    TEXT          NOT NULL,  -- nominal ID; letter suffix = product variant
    description   TEXT,                    -- free text; 1,454 missing
    quantity      INTEGER       NOT NULL,  -- negative = return / cancellation / stock adjustment
    invoice_date  TIMESTAMP     NOT NULL,
    unit_price    NUMERIC(10,3) NOT NULL,  -- GBP; up to 3 decimals in the source
    customer_id   INTEGER,                 -- nominal ID; ~25% missing
    country       TEXT          NOT NULL
);

-- \copy runs on the client side, so the path is relative to where psql is started (repo root).
-- Postgres cannot read .xlsx; the CSV is a UTF-8 export of Online_Retail.xlsx.
\copy retail.raw_transactions (invoice_no, stock_code, description, quantity, invoice_date, unit_price, customer_id, country) FROM 'Data/Raw/Online_Retail.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

-- ---------------------------------------------------------------------
-- Load checks: every number below should match the analysis plan
-- ---------------------------------------------------------------------
SELECT
    COUNT(*)                                             AS total_rows,          -- 541,909
    COUNT(*) FILTER (WHERE customer_id IS NULL)          AS missing_customer_id, -- 135,080
    COUNT(*) FILTER (WHERE description IS NULL)          AS missing_description, -- 1,454
    COUNT(*) FILTER (WHERE invoice_no LIKE 'C%')         AS cancellation_rows,   -- 9,288
    COUNT(*) FILTER (WHERE invoice_no LIKE 'A%')         AS adjustment_invoices, -- 3
    COUNT(*) FILTER (WHERE unit_price = 0)               AS zero_price_rows,     -- 2,515
    COUNT(DISTINCT invoice_no)                           AS invoices,            -- 25,900
    COUNT(DISTINCT customer_id)                          AS customers,           -- 4,372
    COUNT(DISTINCT stock_code)                           AS products,            -- 4,070
    COUNT(DISTINCT country)                              AS countries,           -- 38
    MIN(invoice_date)                                    AS first_date,          -- 2010-12-01 08:26
    MAX(invoice_date)                                    AS last_date            -- 2011-12-09 12:50
FROM retail.raw_transactions;
