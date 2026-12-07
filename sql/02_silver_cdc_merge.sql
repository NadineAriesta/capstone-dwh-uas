-- ============================================================================
-- Mg 9 & Mg 11: Silver Layer Cleaning & CDC Inkremental (MERGE)
-- Project ID : praktikum-dwh-rifky (Location: US)
-- Catatan    : BigQuery Sandbox menolak DML (MERGE/UPDATE/INSERT). Atas arahan dosen,
--              proses MERGE (CDC) dikerjakan di PostgreSQL (sql/pg/02_cdc_merge_postgresql.sql)
--              lalu hasilnya diunggah kembali ke BigQuery sebagai silver.orders.
-- PERHATIAN  : menjalankan file ini membuat ulang silver.orders dari bronze dan
--              MENIMPA hasil unggahan dari PostgreSQL. Setelah itu ulangi langkah B.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- A. Pembersihan bronze -> silver (deduplikasi, normalisasi tipe/null)
-- ----------------------------------------------------------------------------

CREATE OR REPLACE TABLE `praktikum-dwh-rifky.silver.users` AS
SELECT
  id AS user_id,
  TRIM(first_name)  AS first_name,
  TRIM(last_name)   AS last_name,
  LOWER(TRIM(email)) AS email,
  age,
  UPPER(gender)     AS gender,
  street_address,
  postal_code,
  city,
  state,
  COALESCE(country, 'Unknown')        AS country,
  COALESCE(traffic_source, 'Unknown') AS traffic_source,
  created_at
FROM `praktikum-dwh-rifky.bronze.users_raw`
WHERE id IS NOT NULL
QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY created_at DESC) = 1;

CREATE OR REPLACE TABLE `praktikum-dwh-rifky.silver.products` AS
SELECT
  id AS product_id,
  TRIM(name) AS product_name,
  COALESCE(category, 'Unknown') AS category,
  COALESCE(brand, 'Unknown')    AS brand,
  department,
  cost,
  retail_price
FROM `praktikum-dwh-rifky.bronze.products_raw`
WHERE id IS NOT NULL
QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY id) = 1;

CREATE OR REPLACE TABLE `praktikum-dwh-rifky.silver.order_items` AS
SELECT
  id AS order_item_id,
  order_id,
  user_id,
  product_id,
  status,
  sale_price,
  created_at,
  shipped_at,
  delivered_at,
  returned_at
FROM `praktikum-dwh-rifky.bronze.order_items_raw`
WHERE id IS NOT NULL AND order_id IS NOT NULL
QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY created_at DESC) = 1;

-- Tabel orders memuat updated_at sebagai penanda waktu perubahan terakhir
-- (dasar keputusan MERGE: hanya terapkan perubahan yang lebih baru).
CREATE OR REPLACE TABLE `praktikum-dwh-rifky.silver.orders` AS
SELECT
  order_id,
  user_id,
  status,
  UPPER(gender) AS gender,
  created_at,
  returned_at,
  shipped_at,
  delivered_at,
  num_of_item,
  COALESCE(returned_at, delivered_at, shipped_at, created_at) AS updated_at
FROM `praktikum-dwh-rifky.bronze.orders_raw`
WHERE order_id IS NOT NULL
QUALIFY ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY created_at DESC) = 1;

-- ----------------------------------------------------------------------------
-- B. CDC inkremental (Mg 9) — dikerjakan di PostgreSQL, bukan di BigQuery
-- ----------------------------------------------------------------------------
-- 1. Ekspor silver.orders ke CSV (BigQuery console membatasi unduhan ±64 ribu baris,
--    sehingga unduh dalam beberapa bagian, mis. WHERE order_id <= 64259 dan > 64259):
--      SELECT * FROM `praktikum-dwh-rifky.silver.orders` ORDER BY order_id;
-- 2. Gabungkan CSV menjadi orders_silver.csv, lalu jalankan di PostgreSQL:
--      psql -d capstone_dwh -f sql/pg/02_cdc_merge_postgresql.sql
--    (membuat staging 100 perubahan status + 50 order baru, menjalankan MERGE,
--     lalu menghasilkan orders_merged.csv)
-- 3. Unggah orders_merged.csv ke BigQuery: dataset silver > Create table > Upload,
--    tabel `orders`, schema:
--      order_id:INTEGER,user_id:INTEGER,status:STRING,gender:STRING,
--      created_at:TIMESTAMP,returned_at:TIMESTAMP,shipped_at:TIMESTAMP,
--      delivered_at:TIMESTAMP,num_of_item:INTEGER,updated_at:TIMESTAMP
--    Header rows to skip = 1, Write preference = Overwrite table.
-- 4. Verifikasi, lalu jalankan ulang sql/05 agar gold.mart_sales_detail ikut diperbarui:
--      SELECT COUNT(*) AS total, COUNT(DISTINCT order_id) AS distinct_order
--      FROM `praktikum-dwh-rifky.silver.orders`;

-- ----------------------------------------------------------------------------
-- ALTERNATIF (tanpa PostgreSQL) — TIDAK dijalankan secara default.
-- Upsert set-based yang kompatibel dengan Sandbox; hapus tanda komentar bila perlu.
-- ----------------------------------------------------------------------------
-- ----------------------------------------------------------------------------
-- B. Simulasi CDC: staging berisi 100 perubahan status + 50 order baru
-- ----------------------------------------------------------------------------

-- CREATE OR REPLACE TABLE `praktikum-dwh-rifky.silver.orders_stg` AS
-- WITH perubahan_status AS (
--   SELECT
--     order_id, user_id,
--     'Shipped' AS status,
--     gender, created_at, returned_at,
--     CURRENT_TIMESTAMP() AS shipped_at,
--     delivered_at, num_of_item,
--     CURRENT_TIMESTAMP() AS updated_at
--   FROM `praktikum-dwh-rifky.silver.orders`
--   WHERE status = 'Processing'
--   ORDER BY order_id
--   LIMIT 100
-- ),
-- order_baru AS (
--   SELECT
--     (SELECT MAX(order_id) FROM `praktikum-dwh-rifky.silver.orders`)
--       + ROW_NUMBER() OVER (ORDER BY order_id) AS order_id,
--     user_id,
--     'Processing' AS status,
--     gender,
--     CURRENT_TIMESTAMP() AS created_at,
--     CAST(NULL AS TIMESTAMP) AS returned_at,
--     CAST(NULL AS TIMESTAMP) AS shipped_at,
--     CAST(NULL AS TIMESTAMP) AS delivered_at,
--     num_of_item,
--     CURRENT_TIMESTAMP() AS updated_at
--   FROM (
--     SELECT * FROM `praktikum-dwh-rifky.silver.orders`
--     ORDER BY order_id DESC
--     LIMIT 50
--   )
-- )
-- SELECT * FROM perubahan_status
-- UNION ALL
-- SELECT * FROM order_baru;

-- Sebelum MERGE: catat jumlah baris (bukti tidak ada duplikasi setelahnya)
-- SELECT COUNT(*) AS total_sebelum, COUNT(DISTINCT order_id) AS distinct_sebelum
-- FROM `praktikum-dwh-rifky.silver.orders`;

-- Snapshot status SEBELUM upsert (bandingkan dengan snapshot sesudah di bagian C)
-- SELECT 'sebelum' AS kondisi, status, COUNT(*) AS jumlah
-- FROM `praktikum-dwh-rifky.silver.orders`
-- GROUP BY status
-- ORDER BY jumlah DESC;

-- ----------------------------------------------------------------------------
-- C. Upsert inkremental (CDC) — versi kompatibel BigQuery Sandbox
--    Sandbox (free tier) menolak DML termasuk MERGE, sehingga upsert dilakukan
--    set-based: gabungkan tabel lama + staging, lalu simpan versi TERBARU
--    (updated_at terbesar) per order_id. Hasilnya setara dengan MERGE:
--    order baru masuk, status lama diperbarui, tanpa duplikasi.
--    Tie-break: bila updated_at sama, baris staging (perubahan) yang menang.
-- ----------------------------------------------------------------------------

-- CREATE OR REPLACE TABLE `praktikum-dwh-rifky.silver.orders` AS
-- SELECT * EXCEPT (prioritas)
-- FROM (
--   SELECT *, 0 AS prioritas FROM `praktikum-dwh-rifky.silver.orders`
--   UNION ALL
--   SELECT *, 1 AS prioritas FROM `praktikum-dwh-rifky.silver.orders_stg`
-- )
-- QUALIFY ROW_NUMBER() OVER (
--   PARTITION BY order_id
--   ORDER BY updated_at DESC, prioritas DESC
-- ) = 1;

-- Setelah upsert: total_sesudah = total_sebelum + 50, dan keduanya harus sama
-- dengan distinct_sesudah (tidak ada duplikasi order_id).
-- SELECT COUNT(*) AS total_sesudah, COUNT(DISTINCT order_id) AS distinct_sesudah
-- FROM `praktikum-dwh-rifky.silver.orders`;

-- Bukti perubahan status: 100 order 'Processing' berubah menjadi 'Shipped'.
-- SELECT 'sesudah' AS kondisi, status, COUNT(*) AS jumlah
-- FROM `praktikum-dwh-rifky.silver.orders`
-- GROUP BY status
-- ORDER BY jumlah DESC;

-- ----------------------------------------------------------------------------
-- Versi MERGE asli (jalankan ini sebagai ganti bagian C bila billing sudah aktif):
--
-- MERGE `praktikum-dwh-rifky.silver.orders` AS T
-- USING `praktikum-dwh-rifky.silver.orders_stg` AS S
-- ON T.order_id = S.order_id
-- WHEN MATCHED AND S.updated_at > T.updated_at THEN
--   UPDATE SET
--     status       = S.status,
--     shipped_at   = S.shipped_at,
--     delivered_at = S.delivered_at,
--     returned_at  = S.returned_at,
--     updated_at   = S.updated_at
-- WHEN NOT MATCHED THEN
--   INSERT ROW;
-- ----------------------------------------------------------------------------
