-- ============================================================================
-- Mg 14: Advanced Analytics (BigQuery ML: CREATE MODEL, ML.EVALUATE, ML.PREDICT)
-- Project ID : praktikum-dwh-rifky (Location: US)
-- Model      : LOGISTIC_REG
-- Target     : apakah sebuah sesi berakhir dengan pembelian (event 'purchase')
-- ============================================================================

-- Fitur level-sesi (gold). Event 'purchase' sengaja TIDAK dijadikan fitur
-- karena itu adalah label (menghindari data leakage).
CREATE OR REPLACE TABLE `praktikum-dwh-rifky.gold.ml_session_features` AS
SELECT
  e.session_id,
  MIN(DATE(e.created_at)) AS session_date,
  COALESCE(ANY_VALUE(u.country), 'Unknown') AS country,
  COALESCE(ANY_VALUE(e.traffic_source), 'Unknown') AS traffic_source,
  COALESCE(ANY_VALUE(u.age), 0) AS age,
  COUNTIF(e.event_type IN ('home', 'department', 'product')) AS browsing_events,
  COUNTIF(e.event_type = 'cart') AS cart_events,
  -- 'purchase' (label) dan 'cancel' (hasil akhir) dikeluarkan agar tidak bocor ke fitur
  COUNTIF(e.event_type NOT IN ('purchase', 'cancel')) AS total_events,
  IF(COUNTIF(e.event_type = 'purchase') > 0, 1, 0) AS label_beli
FROM `praktikum-dwh-rifky.silver.events` AS e
LEFT JOIN `praktikum-dwh-rifky.silver.users` AS u ON e.user_id = u.user_id
WHERE e.session_id IS NOT NULL
GROUP BY e.session_id;

-- Langkah 1: latih model (80% latih / 20% evaluasi, acak)
CREATE OR REPLACE MODEL `praktikum-dwh-rifky.gold.model_konversi_sesi`
OPTIONS (
  model_type = 'LOGISTIC_REG',
  input_label_cols = ['label_beli'],
  data_split_method = 'RANDOM',
  data_split_eval_fraction = 0.2
) AS
-- Catatan leakage: di data thelook, sesi anonim (tanpa login) tidak pernah membeli,
-- sehingga country/age (hasil join ke users, 'Unknown'/0 untuk sesi anonim) membocorkan
-- label dan menghasilkan metrik 1,0. Keduanya sengaja TIDAK dipakai sebagai fitur;
-- model hanya belajar dari perilaku sesi.
SELECT
  traffic_source,
  browsing_events, cart_events, total_events,
  label_beli
FROM `praktikum-dwh-rifky.gold.ml_session_features`;

-- Langkah 2: evaluasi (precision, recall, accuracy, f1_score, roc_auc)
-- Catat/screenshot hasilnya untuk Laporan PDF dan slide.
SELECT precision, recall, accuracy, f1_score, roc_auc
FROM ML.EVALUATE(MODEL `praktikum-dwh-rifky.gold.model_konversi_sesi`);

-- Langkah 3: simpan prediksi ke tabel fisik untuk Looker Studio (halaman 2)
CREATE OR REPLACE TABLE `praktikum-dwh-rifky.gold.hasil_prediksi` AS
SELECT
  session_id,
  session_date,
  country,
  traffic_source,
  browsing_events,
  cart_events,
  probabilitas_beli,
  predicted_label_beli,
  CASE
    WHEN probabilitas_beli >= 0.7 THEN 'Prioritas Tinggi - Voucher Retargeting'
    WHEN probabilitas_beli >= 0.3 THEN 'Prioritas Sedang - Reminder Keranjang'
    ELSE 'Prioritas Rendah - Tanpa Promo'
  END AS segmen_aksi_bisnis
FROM (
  SELECT
    p.session_id,
    p.session_date,
    p.country,
    p.traffic_source,
    p.browsing_events,
    p.cart_events,
    (SELECT prob FROM UNNEST(p.predicted_label_beli_probs) WHERE label = 1) AS probabilitas_beli,
    p.predicted_label_beli
  FROM ML.PREDICT(
    MODEL `praktikum-dwh-rifky.gold.model_konversi_sesi`,
    (SELECT * FROM `praktikum-dwh-rifky.gold.ml_session_features`)
  ) AS p
);
