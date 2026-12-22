-- =====================================================================
-- 02_Flags_And_Cleaning.sql
-- Online Retail customer analysis: cleaning rules and flags
-- Implements the 12 cleaning rules of the analysis plan.
-- The raw table stays untouched; all work happens on retail.transactions.
--   psql -U postgres -d online_retail -f SQL/02_Flags_And_Cleaning.sql
-- =====================================================================

-- ---------------------------------------------------------------------
-- 0. Working copy of the raw table
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS retail.transactions CASCADE;

CREATE TABLE retail.transactions AS
SELECT * FROM retail.raw_transactions;

ALTER TABLE retail.transactions ADD PRIMARY KEY (row_id);

-- ---------------------------------------------------------------------
-- Rule 1. Exact duplicate rows: delete, keep the first occurrence
-- PARTITION BY treats NULLs as equal, so rows with a missing
-- customer_id or description are compared correctly.
-- ---------------------------------------------------------------------
DELETE FROM retail.transactions t
USING (
    SELECT row_id,
           ROW_NUMBER() OVER (
               PARTITION BY invoice_no, stock_code, description, quantity,
                            invoice_date, unit_price, customer_id, country
               ORDER BY row_id
           ) AS rn
    FROM retail.transactions
) d
WHERE t.row_id = d.row_id
  AND d.rn > 1;                                   -- expected: 5,268 rows

-- ---------------------------------------------------------------------
-- Rule 2. 'A' invoices ("Adjust bad debt"): accounting entries, delete
-- ---------------------------------------------------------------------
DELETE FROM retail.transactions
WHERE invoice_no LIKE 'A%';                       -- expected: 3 rows

-- Rule 12 (customer_id stored as a decimal in Excel) was already handled
-- in 01: the column was loaded as INTEGER.

-- ---------------------------------------------------------------------
-- Flag columns
-- ---------------------------------------------------------------------
ALTER TABLE retail.transactions
    ADD COLUMN is_cancel          BOOLEAN NOT NULL DEFAULT FALSE,  -- rule 3
    ADD COLUMN is_adjustment      BOOLEAN NOT NULL DEFAULT FALSE,  -- rule 4
    ADD COLUMN is_zero_price      BOOLEAN NOT NULL DEFAULT FALSE,  -- rule 5
    ADD COLUMN is_non_product     BOOLEAN NOT NULL DEFAULT FALSE,  -- rule 6
    ADD COLUMN desc_filled        BOOLEAN NOT NULL DEFAULT FALSE,  -- rule 7
    ADD COLUMN is_missing_id      BOOLEAN NOT NULL DEFAULT FALSE,  -- rule 8
    ADD COLUMN is_country_unknown BOOLEAN NOT NULL DEFAULT FALSE,  -- rule 9
    ADD COLUMN is_matched_cancel  BOOLEAN NOT NULL DEFAULT FALSE,  -- rule 10
    ADD COLUMN is_partial_month   BOOLEAN NOT NULL DEFAULT FALSE;  -- rule 11

UPDATE retail.transactions
SET is_cancel          = invoice_no LIKE 'C%',
    is_adjustment      = quantity < 0 AND invoice_no NOT LIKE 'C%',
    is_zero_price      = unit_price = 0,
    -- product codes are 5 digits, optionally followed by letters (variants);
    -- everything else (POST, DOT, M, D, C2, BANK CHARGES, AMAZONFEE, ...) is not a product
    is_non_product     = stock_code !~ '^[0-9]{5}[A-Za-z]*$',
    is_missing_id      = customer_id IS NULL,
    is_country_unknown = country IN ('Unspecified', 'European Community'),
    is_partial_month   = invoice_date >= DATE '2011-12-01';

-- ---------------------------------------------------------------------
-- Rule 7. Fill missing descriptions from the same stock_code
-- The most frequent description of that code is used (MODE).
-- Codes with no description anywhere stay NULL; those rows have
-- unit_price = 0 and are excluded by rule 5 anyway.
-- ---------------------------------------------------------------------
WITH code_desc AS (
    SELECT stock_code,
           MODE() WITHIN GROUP (ORDER BY description) AS description
    FROM retail.transactions
    WHERE description IS NOT NULL
    GROUP BY stock_code
)
UPDATE retail.transactions t
SET description = cd.description,
    desc_filled = TRUE
FROM code_desc cd
WHERE t.stock_code = cd.stock_code
  AND t.description IS NULL;                      -- expected: ~1,342 rows

-- ---------------------------------------------------------------------
-- Rule 10. Sales cancelled shortly after they were placed
-- A sale is flagged when the same customer cancels the same product,
-- with exactly the same quantity, within 24 hours after the sale.
-- This covers the two extreme orders (80,995 and 74,215 units) and other
-- orders that were placed by mistake and cancelled at once.
-- The cancellation rows themselves are already flagged by is_cancel.
-- ---------------------------------------------------------------------
UPDATE retail.transactions s
SET is_matched_cancel = TRUE
WHERE NOT s.is_cancel
  AND s.quantity > 0
  AND EXISTS (
      SELECT 1
      FROM retail.transactions c
      WHERE c.is_cancel
        AND c.customer_id = s.customer_id
        AND c.stock_code  = s.stock_code
        AND c.quantity    = -s.quantity
        AND c.invoice_date BETWEEN s.invoice_date
                               AND s.invoice_date + INTERVAL '1 day'
  );

-- The matching cancellation rows get the same flag, so that a mistaken
-- order and its cancellation can both be left out of the return rate
-- (they net to zero and are not real returns).
UPDATE retail.transactions c
SET is_matched_cancel = TRUE
WHERE c.is_cancel
  AND EXISTS (
      SELECT 1
      FROM retail.transactions s
      WHERE s.is_matched_cancel
        AND NOT s.is_cancel
        AND s.customer_id = c.customer_id
        AND s.stock_code  = c.stock_code
        AND s.quantity    = -c.quantity
        AND c.invoice_date BETWEEN s.invoice_date
                               AND s.invoice_date + INTERVAL '1 day'
  );

-- ---------------------------------------------------------------------
-- Clean line view: one row = one product line of a real sale
-- Keeps rows with a missing customer_id (used in H2, H4, H5, H7);
-- customer-level views filter them out later.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW retail.vw_lines_clean AS
SELECT row_id,
       invoice_no,
       stock_code,
       description,
       quantity,
       invoice_date,
       unit_price,
       customer_id,
       country,
       quantity * unit_price                  AS revenue,          -- GBP
       country = 'United Kingdom'             AS is_uk,
       is_missing_id,
       is_country_unknown,
       is_partial_month,
       desc_filled
FROM retail.transactions
WHERE NOT is_cancel
  AND NOT is_adjustment
  AND NOT is_zero_price
  AND NOT is_non_product
  AND NOT is_matched_cancel;

-- ---------------------------------------------------------------------
-- Checks: flag counts on the working table and size of the clean view
-- ---------------------------------------------------------------------
SELECT
    (SELECT COUNT(*) FROM retail.raw_transactions)        AS raw_rows,
    COUNT(*)                                              AS working_rows,
    COUNT(*) FILTER (WHERE is_cancel)                     AS cancel,
    COUNT(*) FILTER (WHERE is_adjustment)                 AS adjustment,
    COUNT(*) FILTER (WHERE is_zero_price)                 AS zero_price,
    COUNT(*) FILTER (WHERE is_non_product)                AS non_product,
    COUNT(*) FILTER (WHERE desc_filled)                   AS desc_filled,
    COUNT(*) FILTER (WHERE description IS NULL)           AS desc_still_missing,
    COUNT(*) FILTER (WHERE is_missing_id)                 AS missing_id,
    COUNT(*) FILTER (WHERE is_country_unknown)            AS country_unknown,
    COUNT(*) FILTER (WHERE is_matched_cancel AND NOT is_cancel) AS matched_cancel_sales,
    COUNT(*) FILTER (WHERE is_matched_cancel AND is_cancel)     AS matched_cancel_rows,
    COUNT(*) FILTER (WHERE is_partial_month)              AS partial_month,
    (SELECT COUNT(*) FROM retail.vw_lines_clean)          AS clean_lines,
    (SELECT ROUND(SUM(revenue), 2) FROM retail.vw_lines_clean) AS clean_revenue_gbp
FROM retail.transactions;
