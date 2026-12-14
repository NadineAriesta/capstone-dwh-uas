-- ============================================================================
-- Mg 11 & Mg 13: Gold Layer Data Mart & Kueri OLAP (ROLLUP & Window Functions)
-- Project ID : praktikum-dwh-rifky (Location: US)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Mg 11: Mart penjualan — sumber tunggal halaman 1 Looker Studio
-- Satu baris per item pesanan; tidak memuat kolom PII.
-- ----------------------------------------------------------------------------
-- Tanpa PARTITION BY: BigQuery Sandbox menghapus partisi yang tanggalnya lebih
-- dari 60 hari, sehingga riwayat penjualan hilang. Cukup CLUSTER BY.
-- DROP diperlukan karena spesifikasi partisi tidak bisa diganti lewat REPLACE.
DROP TABLE IF EXISTS `praktikum-dwh-rifky.gold.mart_sales_detail`;

CREATE TABLE `praktikum-dwh-rifky.gold.mart_sales_detail`
CLUSTER BY order_date AS
SELECT
  DATE(o.created_at)  AS order_date,
  o.order_id,
  o.status            AS order_status,
  u.country,
  u.traffic_source,
  p.category,
  p.brand,
  p.department,
  oi.sale_price,
  p.cost,
  oi.sale_price - p.cost AS profit
FROM `praktikum-dwh-rifky.silver.order_items` AS oi
JOIN `praktikum-dwh-rifky.silver.orders`      AS o ON oi.order_id   = o.order_id
JOIN `praktikum-dwh-rifky.silver.users`       AS u ON o.user_id     = u.user_id
JOIN `praktikum-dwh-rifky.silver.products`    AS p ON oi.product_id = p.product_id;

-- ----------------------------------------------------------------------------
-- Mg 13 (a): ROLLUP omzet per country -> category -> brand
-- Baris dengan NULL menunjukkan subtotal / grand total.
-- ----------------------------------------------------------------------------
SELECT
  country,
  category,
  brand,
  ROUND(SUM(sale_price), 2) AS total_omzet,
  ROUND(SUM(profit), 2)     AS total_profit,
  GROUPING(country)  AS g_country,
  GROUPING(category) AS g_category,
  GROUPING(brand)    AS g_brand
FROM `praktikum-dwh-rifky.gold.mart_sales_detail`
GROUP BY ROLLUP(country, category, brand)
ORDER BY country, category, brand;

-- ----------------------------------------------------------------------------
-- Mg 13 (b): RANK() — 3 brand terlaris di tiap kategori
-- ----------------------------------------------------------------------------
SELECT *
FROM (
  SELECT
    category,
    brand,
    ROUND(SUM(sale_price), 2) AS total_omzet,
    RANK() OVER (PARTITION BY category ORDER BY SUM(sale_price) DESC) AS peringkat
  FROM `praktikum-dwh-rifky.gold.mart_sales_detail`
  GROUP BY category, brand
)
WHERE peringkat <= 3
ORDER BY category, peringkat;

-- ----------------------------------------------------------------------------
-- Mg 13 (c): Tren bulanan — SUM() OVER (kumulatif) dan LAG() (pertumbuhan MoM)
-- ----------------------------------------------------------------------------
WITH bulanan AS (
  SELECT
    DATE_TRUNC(order_date, MONTH) AS bulan,
    SUM(sale_price) AS omzet
  FROM `praktikum-dwh-rifky.gold.mart_sales_detail`
  GROUP BY bulan
)
SELECT
  bulan,
  ROUND(omzet, 2) AS omzet,
  ROUND(SUM(omzet) OVER (ORDER BY bulan), 2) AS omzet_kumulatif,
  ROUND(LAG(omzet) OVER (ORDER BY bulan), 2) AS omzet_bulan_lalu,
  ROUND(SAFE_DIVIDE(omzet - LAG(omzet) OVER (ORDER BY bulan),
                    LAG(omzet) OVER (ORDER BY bulan)) * 100, 2) AS pertumbuhan_mom_persen
FROM bulanan
ORDER BY bulan;
