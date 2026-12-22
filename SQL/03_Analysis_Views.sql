-- =====================================================================
-- 03_Analysis_Views.sql
-- Online Retail customer analysis: analysis units and derived variables
-- Run after 02, from the repository root:
--   psql -U postgres -d online_retail -f SQL/03_Analysis_Views.sql
-- Builds one view per analysis unit of the plan:
--   vw_invoices        invoice level      (missingness analysis, H9 input)
--   vw_customers       customer level     (H1, H3, H6, H8, H9)
--   vw_products        product level      (H4, H5, H6)
--   vw_product_weekly  product x week     (H7)
--   vw_lines_clean     line level         (H2) -- built in 02
-- Analytic thresholds (wholesale cut-off by GMM, price tiers, outlier
-- rules) are NOT set here; they are decided in the Jupyter stage.
-- =====================================================================

-- Reference date for recency and customer age: day after the last sale
-- (2011-12-10), as agreed in the analysis plan.

-- Drop first so the script can be re-run after column changes
DROP VIEW IF EXISTS retail.vw_product_weekly, retail.vw_products,
                    retail.vw_customers, retail.vw_invoices,
                    retail.vw_product_tags CASCADE;

-- ---------------------------------------------------------------------
-- Special-day product tags (H7)
-- Keyword search on the product description. Word boundaries (\m, \M)
-- keep 'EGG' or 'HEART' style false hits out; only clearly seasonal
-- words are used.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW retail.vw_product_tags AS
SELECT stock_code,
       CASE
           WHEN description ~ '\m(CHRISTMAS|XMAS|SANTA|ADVENT|NOEL)\M' THEN 'christmas'
           WHEN description ~ '\m(EASTER|BUNNY)\M'                     THEN 'easter'
           WHEN description ~ '\mVALENTINE'                            THEN 'valentine'
           WHEN description ~ '\m(HALLOWEEN|PUMPKIN)\M'                THEN 'halloween'
           WHEN description ~ '\mMOTHER'                               THEN 'mothers_day'
       END AS special_day
FROM (                                  -- one description per product code (most frequent)
    SELECT stock_code,
           MODE() WITHIN GROUP (ORDER BY description) AS description
    FROM retail.vw_lines_clean
    GROUP BY stock_code
) d
WHERE description ~ '\m(CHRISTMAS|XMAS|SANTA|ADVENT|NOEL|EASTER|BUNNY|VALENTINE|HALLOWEEN|PUMPKIN|MOTHER)';

-- ---------------------------------------------------------------------
-- Invoice level: one row = one real sale invoice (incl. missing customer)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW retail.vw_invoices AS
SELECT invoice_no,
       MIN(invoice_date)                       AS invoice_date,
       MIN(customer_id)                        AS customer_id,
       BOOL_OR(is_missing_id)                  AS is_missing_id,
       MIN(country)                            AS country,
       BOOL_OR(is_uk)                          AS is_uk,
       COUNT(*)                                AS n_lines,
       SUM(quantity)                           AS total_quantity,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY quantity)   AS median_line_quantity,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY unit_price) AS median_unit_price,
       SUM(revenue)                            AS revenue,
       EXTRACT(MONTH FROM MIN(invoice_date))::INT AS month,
       EXTRACT(HOUR  FROM MIN(invoice_date))::INT AS hour,
       EXTRACT(ISODOW FROM MIN(invoice_date))::INT AS weekday       -- 1 = Monday
FROM retail.vw_lines_clean
GROUP BY invoice_no;

-- ---------------------------------------------------------------------
-- Customer level: one row = one registered customer with a real sale
-- monetary_gross  = clean sales revenue
-- returns_value   = value of real returns (cancellations that are not
--                   the counterpart of a mistaken order, product codes only)
-- monetary_net    = gross - returns (can be 0 or negative -> IHS in Python)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW retail.vw_customers AS
WITH sales AS (
    SELECT customer_id,
           MIN(invoice_date)                    AS first_purchase,
           MAX(invoice_date)                    AS last_purchase,
           COUNT(DISTINCT invoice_no)           AS frequency,
           COUNT(*)                             AS n_lines,
           COUNT(DISTINCT stock_code)           AS n_products,
           SUM(revenue)                         AS monetary_gross,
           PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY quantity) AS wholesale_score,
           SUM(CASE WHEN invoice_date < '2011-09-01' THEN revenue ELSE 0 END) AS revenue_calibration,
           SUM(CASE WHEN invoice_date >= '2011-09-01' THEN revenue ELSE 0 END) AS revenue_holdout
    FROM retail.vw_lines_clean
    WHERE NOT is_missing_id
    GROUP BY customer_id
),
country_mode AS (                      -- 8 customers appear with 2 countries
    SELECT customer_id,
           MODE() WITHIN GROUP (ORDER BY country) AS country
    FROM retail.vw_lines_clean
    WHERE NOT is_missing_id
    GROUP BY customer_id
),
purchase_days AS (                     -- distinct purchase DAYS, for H8 and H9:
    SELECT customer_id, purchase_day,      -- two invoices on the same day count as one
           ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY purchase_day) AS k,
           COUNT(*)     OVER (PARTITION BY customer_id)                       AS n_purchase_days
    FROM (SELECT DISTINCT customer_id, invoice_date::DATE AS purchase_day
          FROM retail.vw_invoices
          WHERE NOT is_missing_id) x
),
returns AS (
    SELECT customer_id,
           SUM(-quantity * unit_price) AS returns_value
    FROM retail.transactions
    WHERE is_cancel
      AND NOT is_matched_cancel
      AND NOT is_non_product
      AND NOT is_zero_price
      AND customer_id IS NOT NULL
    GROUP BY customer_id
)
SELECT s.customer_id,
       c.country,
       c.country = 'United Kingdom'                           AS is_uk,
       c.country IN ('Unspecified', 'European Community')     AS is_country_unknown,
       s.first_purchase,
       s.last_purchase,
       DATE_TRUNC('month', s.first_purchase)::DATE            AS cohort_month,
       (DATE '2011-12-10' - s.last_purchase::DATE)            AS recency_days,
       (DATE '2011-12-10' - s.first_purchase::DATE)           AS customer_age_days,   -- T
       (s.last_purchase::DATE - s.first_purchase::DATE)       AS relationship_days,
       s.frequency,
       i2.n_purchase_days,
       s.n_lines,
       s.n_products,
       s.monetary_gross,
       COALESCE(r.returns_value, 0)                           AS returns_value,
       s.monetary_gross - COALESCE(r.returns_value, 0)        AS monetary_net,
       COALESCE(r.returns_value, 0) / NULLIF(s.monetary_gross, 0) AS return_rate,
       s.monetary_gross / s.frequency                         AS avg_basket_value,
       s.n_lines::NUMERIC / s.frequency                       AS avg_lines_per_invoice,
       s.wholesale_score,
       -- H8: time to second purchase, censored at the reference date
       COALESCE(i2s.purchase_day, DATE '2011-12-10')
           - s.first_purchase::DATE                           AS days_to_second_purchase,
       (i2s.purchase_day IS NOT NULL)                         AS has_second_purchase,
       -- H9: revenue split for the calibration / holdout check
       s.revenue_calibration,
       s.revenue_holdout
FROM sales s
JOIN country_mode c          ON c.customer_id = s.customer_id
JOIN purchase_days i2        ON i2.customer_id = s.customer_id AND i2.k = 1
LEFT JOIN purchase_days i2s  ON i2s.customer_id = s.customer_id AND i2s.k = 2
LEFT JOIN returns r          ON r.customer_id = s.customer_id;

-- ---------------------------------------------------------------------
-- Product level: one row = one product code
-- ABC classes use the standard cut-offs: A = first 80% of revenue,
-- B = next 15%, C = last 5% (long tail, H6).
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW retail.vw_products AS
WITH p AS (
    SELECT stock_code,
           MODE() WITHIN GROUP (ORDER BY description)               AS description,
           COUNT(*)                                                 AS n_lines,
           COUNT(DISTINCT invoice_no)                               AS n_invoices,
           COUNT(DISTINCT customer_id)                              AS n_customers,
           SUM(quantity)                                            AS total_quantity,
           SUM(revenue)                                             AS revenue,
           PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY unit_price)  AS median_unit_price,
           MIN(unit_price)                                          AS min_unit_price,
           MAX(unit_price)                                          AS max_unit_price,
           COUNT(DISTINCT unit_price)                               AS n_price_points
    FROM retail.vw_lines_clean
    GROUP BY stock_code
),
ranked AS (
    SELECT p.*,
           revenue / SUM(revenue) OVER ()                           AS revenue_share,
           SUM(revenue) OVER (ORDER BY revenue DESC, stock_code
                              ROWS UNBOUNDED PRECEDING)
             / SUM(revenue) OVER ()                                 AS cumulative_share,
           ROW_NUMBER() OVER (ORDER BY revenue DESC, stock_code)    AS revenue_rank
    FROM p
)
SELECT r.*,
       CASE WHEN cumulative_share - revenue_share < 0.80 THEN 'A'
            WHEN cumulative_share - revenue_share < 0.95 THEN 'B'
            ELSE 'C' END                                            AS abc_class,
       t.special_day
FROM ranked r
LEFT JOIN retail.vw_product_tags t ON t.stock_code = r.stock_code;

-- ---------------------------------------------------------------------
-- Product x week (H7): weekly sales per product, weeks start on Monday
-- Only weeks with sales are stored; zero weeks are filled in Python.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW retail.vw_product_weekly AS
SELECT l.stock_code,
       DATE_TRUNC('week', l.invoice_date)::DATE AS week_start,
       t.special_day,
       SUM(l.quantity)                          AS quantity,
       SUM(l.revenue)                           AS revenue,
       COUNT(DISTINCT l.invoice_no)             AS n_invoices
FROM retail.vw_lines_clean l
LEFT JOIN retail.vw_product_tags t ON t.stock_code = l.stock_code
GROUP BY l.stock_code, DATE_TRUNC('week', l.invoice_date)::DATE, t.special_day;

-- ---------------------------------------------------------------------
-- Checks
-- ---------------------------------------------------------------------
SELECT 'invoices'  AS view, COUNT(*) AS rows FROM retail.vw_invoices
UNION ALL SELECT 'customers',      COUNT(*) FROM retail.vw_customers
UNION ALL SELECT 'products',       COUNT(*) FROM retail.vw_products
UNION ALL SELECT 'product_weekly', COUNT(*) FROM retail.vw_product_weekly
UNION ALL SELECT 'lines_clean',    COUNT(*) FROM retail.vw_lines_clean;

SELECT special_day, COUNT(*) AS products, ROUND(SUM(revenue)) AS revenue_gbp
FROM retail.vw_products
GROUP BY special_day
ORDER BY products DESC;

SELECT abc_class, COUNT(*) AS products, ROUND(100 * SUM(revenue_share), 1) AS revenue_pct
FROM retail.vw_products
GROUP BY abc_class
ORDER BY abc_class;
