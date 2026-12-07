-- ============================================================================
-- Mg 9: CDC Inkremental dengan MERGE di PostgreSQL (butuh PostgreSQL 15+)
-- Alasan   : BigQuery Sandbox menolak DML (MERGE/UPDATE/INSERT), sehingga proses DML
--            dikerjakan di PostgreSQL lalu hasilnya diunggah kembali ke BigQuery
--            (arahan dosen).
-- Alur     : BigQuery silver.orders --(CSV)--> PostgreSQL --(MERGE)--> CSV --> BigQuery
-- Cara pakai (dari folder yang berisi orders_silver.csv):
--   createdb capstone_dwh
--   psql -d capstone_dwh -f 02_cdc_merge_postgresql.sql
-- Hasil    : orders_merged.csv (unggah ke BigQuery sebagai tabel silver.orders)
-- ============================================================================

\set ON_ERROR_STOP on
SET TIME ZONE 'UTC';

DROP TABLE IF EXISTS orders_stg;
DROP TABLE IF EXISTS orders;

-- ----------------------------------------------------------------------------
-- 1. Muat silver.orders hasil ekspor BigQuery (orders_silver.csv)
-- ----------------------------------------------------------------------------
CREATE TABLE orders (
  order_id     BIGINT PRIMARY KEY,
  user_id      BIGINT,
  status       TEXT,
  gender       TEXT,
  created_at   TIMESTAMPTZ,
  returned_at  TIMESTAMPTZ,
  shipped_at   TIMESTAMPTZ,
  delivered_at TIMESTAMPTZ,
  num_of_item  INTEGER,
  updated_at   TIMESTAMPTZ NOT NULL
);

\copy orders FROM 'orders_silver.csv' WITH (FORMAT csv, HEADER true)

-- ----------------------------------------------------------------------------
-- 2. Simulasi CDC: staging berisi 100 perubahan status + 50 order baru
-- ----------------------------------------------------------------------------
CREATE TABLE orders_stg (LIKE orders);

INSERT INTO orders_stg
SELECT order_id, user_id, 'Shipped', gender, created_at, returned_at,
       now(), delivered_at, num_of_item, now()
FROM orders
WHERE status = 'Processing'
ORDER BY order_id
LIMIT 100;

INSERT INTO orders_stg
SELECT (SELECT MAX(order_id) FROM orders) + ROW_NUMBER() OVER (ORDER BY order_id),
       user_id, 'Processing', gender, now(), NULL, NULL, NULL, num_of_item, now()
FROM (SELECT * FROM orders ORDER BY order_id DESC LIMIT 50) AS contoh;

-- Snapshot SEBELUM MERGE
SELECT 'sebelum' AS kondisi, status, COUNT(*) AS jumlah
FROM orders GROUP BY status ORDER BY jumlah DESC;

SELECT COUNT(*) AS total_sebelum, COUNT(DISTINCT order_id) AS distinct_sebelum FROM orders;

-- ----------------------------------------------------------------------------
-- 3. MERGE (upsert): update bila perubahan lebih baru, insert bila order baru
-- ----------------------------------------------------------------------------
MERGE INTO orders AS t
USING orders_stg AS s
ON t.order_id = s.order_id
WHEN MATCHED AND s.updated_at > t.updated_at THEN
  UPDATE SET
    status       = s.status,
    shipped_at   = s.shipped_at,
    delivered_at = s.delivered_at,
    returned_at  = s.returned_at,
    updated_at   = s.updated_at
WHEN NOT MATCHED THEN
  INSERT (order_id, user_id, status, gender, created_at, returned_at,
          shipped_at, delivered_at, num_of_item, updated_at)
  VALUES (s.order_id, s.user_id, s.status, s.gender, s.created_at, s.returned_at,
          s.shipped_at, s.delivered_at, s.num_of_item, s.updated_at);

-- Snapshot SESUDAH MERGE
SELECT 'sesudah' AS kondisi, status, COUNT(*) AS jumlah
FROM orders GROUP BY status ORDER BY jumlah DESC;

SELECT COUNT(*) AS total_sesudah, COUNT(DISTINCT order_id) AS distinct_sesudah FROM orders;

-- ----------------------------------------------------------------------------
-- 4. Bukti idempoten: MERGE kedua dengan staging yang sama tidak mengubah apa pun
--    (perintah harus melapor "MERGE 0")
-- ----------------------------------------------------------------------------
MERGE INTO orders AS t
USING orders_stg AS s
ON t.order_id = s.order_id
WHEN MATCHED AND s.updated_at > t.updated_at THEN
  UPDATE SET status = s.status, shipped_at = s.shipped_at, delivered_at = s.delivered_at,
             returned_at = s.returned_at, updated_at = s.updated_at
WHEN NOT MATCHED THEN
  INSERT (order_id, user_id, status, gender, created_at, returned_at,
          shipped_at, delivered_at, num_of_item, updated_at)
  VALUES (s.order_id, s.user_id, s.status, s.gender, s.created_at, s.returned_at,
          s.shipped_at, s.delivered_at, s.num_of_item, s.updated_at);

-- ----------------------------------------------------------------------------
-- 5. Ekspor hasil untuk diunggah ke BigQuery (timestamp UTC tanpa zona,
--    format yang diterima kolom TIMESTAMP BigQuery)
-- ----------------------------------------------------------------------------
\copy (SELECT order_id, user_id, status, gender, to_char(created_at AT TIME ZONE 'UTC', 'YYYY-MM-DD HH24:MI:SS.US') AS created_at, to_char(returned_at AT TIME ZONE 'UTC', 'YYYY-MM-DD HH24:MI:SS.US') AS returned_at, to_char(shipped_at AT TIME ZONE 'UTC', 'YYYY-MM-DD HH24:MI:SS.US') AS shipped_at, to_char(delivered_at AT TIME ZONE 'UTC', 'YYYY-MM-DD HH24:MI:SS.US') AS delivered_at, num_of_item, to_char(updated_at AT TIME ZONE 'UTC', 'YYYY-MM-DD HH24:MI:SS.US') AS updated_at FROM orders ORDER BY order_id) TO 'orders_merged.csv' WITH (FORMAT csv, HEADER true)
