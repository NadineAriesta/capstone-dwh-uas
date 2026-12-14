-- ============================================================================
-- Mg 14: Advanced Analytics (BigQuery ML: CREATE MODEL, ML.EVALUATE, ML.PREDICT)
-- Project ID : praktikum-dwh-rifky (Location: US)
-- Model      : LOGISTIC_REG
-- Target     : apakah sebuah order berakhir Cancelled atau Returned (1) dibanding Complete (0)
-- Catatan    : Prediksi sesi pembelian pada data thelook menghasilkan metrik 1,0 (data leakage
--              dan sesi beli/tidak beli dibangkitkan dengan pola berbeda), sehingga target
--              diganti ke risiko batal/retur order yang tidak trivial dan bermakna bisnis.
--              Model dilatih hanya pada order yang sudah final; fitur hanya yang diketahui saat
--              order dibuat (shipped_at/returned_at/delivered_at TIDAK dipakai karena membocorkan label).
-- ============================================================================

-- Langkah 0: fitur level-order (gold)
CREATE OR REPLACE TABLE `praktikum-dwh-rifky.gold.ml_order_features` AS
WITH item_agg AS (
  SELECT
    oi.order_id,
    COUNT(*)           AS jumlah_item,
    SUM(oi.sale_price) AS total_harga,
    AVG(oi.sale_price) AS rata_harga,
    ARRAY_AGG(p.category   IGNORE NULLS ORDER BY oi.sale_price DESC LIMIT 1)[SAFE_OFFSET(0)] AS kategori_utama,
    ARRAY_AGG(p.department IGNORE NULLS ORDER BY oi.sale_price DESC LIMIT 1)[SAFE_OFFSET(0)] AS department_utama
  FROM `praktikum-dwh-rifky.silver.order_items` AS oi
  JOIN `praktikum-dwh-rifky.silver.products`    AS p ON oi.product_id = p.product_id
  GROUP BY oi.order_id
)
SELECT
  o.order_id,
  DATE(o.created_at) AS order_date,
  o.status,
  COALESCE(u.country, 'Unknown')        AS country,
  COALESCE(u.traffic_source, 'Unknown') AS traffic_source,
  COALESCE(u.gender, 'Unknown')         AS gender,
  u.age,
  o.num_of_item,
  a.jumlah_item,
  a.total_harga,
  a.rata_harga,
  COALESCE(a.kategori_utama, 'Unknown')   AS kategori_utama,
  COALESCE(a.department_utama, 'Unknown') AS department_utama,
  CAST(EXTRACT(MONTH FROM o.created_at)     AS STRING) AS bulan_order,
  CAST(EXTRACT(DAYOFWEEK FROM o.created_at) AS STRING) AS hari_order,
  IF(o.status IN ('Cancelled', 'Returned'), 1, 0)      AS label_batal_retur
FROM `praktikum-dwh-rifky.silver.orders` AS o
JOIN item_agg AS a ON o.order_id = a.order_id
LEFT JOIN `praktikum-dwh-rifky.silver.users` AS u ON o.user_id = u.user_id;

-- Pembanding: proporsi kelas pada order final (acuan: accuracy model harus dibaca terhadap angka ini)
SELECT
  COUNT(*) AS order_final,
  ROUND(AVG(label_batal_retur), 4) AS proporsi_batal_retur,
  ROUND(1 - AVG(label_batal_retur), 4) AS proporsi_complete
FROM `praktikum-dwh-rifky.gold.ml_order_features`
WHERE status IN ('Complete', 'Cancelled', 'Returned');

-- Langkah 1: latih model (80% latih / 20% evaluasi, acak) hanya pada order final
CREATE OR REPLACE MODEL `praktikum-dwh-rifky.gold.model_batal_retur`
OPTIONS (
  model_type = 'LOGISTIC_REG',
  input_label_cols = ['label_batal_retur'],
  data_split_method = 'RANDOM',
  data_split_eval_fraction = 0.2
) AS
SELECT
  country, traffic_source, gender, age,
  num_of_item, jumlah_item, total_harga, rata_harga,
  kategori_utama, department_utama, bulan_order, hari_order,
  label_batal_retur
FROM `praktikum-dwh-rifky.gold.ml_order_features`
WHERE status IN ('Complete', 'Cancelled', 'Returned');

-- Langkah 2: evaluasi (precision, recall, accuracy, f1_score, roc_auc)
-- Catat/screenshot hasilnya untuk Laporan PDF dan slide.
SELECT precision, recall, accuracy, f1_score, roc_auc
FROM ML.EVALUATE(MODEL `praktikum-dwh-rifky.gold.model_batal_retur`);

-- Langkah 3: simpan skor risiko semua order ke tabel fisik untuk Looker Studio (halaman 2).
-- Order Processing/Shipped adalah sasaran utama (hasil akhirnya belum diketahui).
-- Segmen berdasarkan peringkat risiko: 20% teratas = Tinggi, 30% berikutnya = Sedang, sisanya = Rendah.
CREATE OR REPLACE TABLE `praktikum-dwh-rifky.gold.hasil_prediksi` AS
WITH skor AS (
  SELECT
    order_id, order_date, status, country, traffic_source, kategori_utama, total_harga,
    (SELECT prob FROM UNNEST(predicted_label_batal_retur_probs) WHERE label = 1) AS probabilitas_batal_retur,
    predicted_label_batal_retur
  FROM ML.PREDICT(
    MODEL `praktikum-dwh-rifky.gold.model_batal_retur`,
    (SELECT * FROM `praktikum-dwh-rifky.gold.ml_order_features`)
  )
)
SELECT
  *,
  CASE
    WHEN PERCENT_RANK() OVER (ORDER BY probabilitas_batal_retur DESC) <= 0.2 THEN 'Risiko Tinggi - Konfirmasi Order'
    WHEN PERCENT_RANK() OVER (ORDER BY probabilitas_batal_retur DESC) <= 0.5 THEN 'Risiko Sedang - Pantau'
    ELSE 'Risiko Rendah - Proses Normal'
  END AS segmen_aksi_bisnis
FROM skor;
