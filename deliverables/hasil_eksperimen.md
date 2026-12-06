# Hasil Eksperimen

Project: `praktikum-dwh-rifky` (BigQuery Sandbox, lokasi US)

## Mg 10 — Benchmark partisi & klaster (`sql/03_optimasi_benchmark.sql`)

Kueri yang sama dijalankan pada tabel mentah dan tabel teroptimasi
(filter `DATE(created_at)` 1–30 November 2026 dan `event_type = 'purchase'`,
cache dimatikan). Rentang data `events`: 2026-10-07 s.d. 2026-12-10.

| | Tabel | Bytes processed | Bytes billed |
|---|---|---|---|
| Sebelum | `bronze.events_raw` | 58,05 MB | 59 MB |
| Sesudah | `silver.events` (partisi `DATE(created_at)`, klaster `event_type, traffic_source`) | 1,92 MB | 10 MB |

- Penghematan bytes processed: ±96,7% (≈30x lebih kecil).
- Hasil kueri identik di kedua tabel: Email 4.119, Adwords 2.869, YouTube 964, Facebook 887, Organic 475.
- Bytes billed sesudah = 10 MB karena BigQuery menagih minimum 10 MB per kueri.

## Mg 9 — CDC upsert (`sql/02_silver_cdc_merge.sql`)

Sandbox tidak mendukung DML (termasuk `MERGE`), sehingga upsert dilakukan set-based
(gabung tabel lama + staging, ambil `updated_at` terbaru per `order_id`).
Hasil: `silver.orders` berisi 124.489 baris dengan 124.489 `order_id` unik, sehingga tidak ada duplikasi.

## Mg 14 — Evaluasi model (`sql/06_bqml_predict.sql`)

Model `gold.model_konversi_sesi` (`LOGISTIC_REG`, split acak 80/20) memprediksi apakah
sebuah sesi berakhir dengan pembelian. Fitur: `traffic_source`, `browsing_events`,
`cart_events`, `total_events`. Hasil `ML.EVALUATE`:

| Metrik | Nilai |
|---|---|
| precision | 1,0 |
| recall | ≈ 0,9895 |
| accuracy | ≈ 0,9928 |
| f1_score | ≈ 0,9947 |
| roc_auc | ≈ 0,99 |

Catatan keterbatasan (penting untuk Q&A):
- Percobaan pertama menghasilkan semua metrik = 1,0 karena data leakage: fitur `country`/`age`
  (join ke `users`) bernilai `Unknown`/0 untuk sesi anonim, dan di data thelook semua sesi
  anonim tidak membeli sedangkan semua sesi yang membeli berasal dari user login.
  Kedua fitur itu dikeluarkan dari pelatihan; `total_events` juga tidak lagi menghitung
  event `purchase`/`cancel`.
- Metrik tetap sangat tinggi karena dataset thelook bersifat sintetis: sesi tanpa pembelian
  umumnya pendek (browsing 1–2, cart 0–1), sedangkan sesi pembelian lebih panjang.
  Angka ini tidak otomatis mencerminkan performa pada perilaku pelanggan nyata.
- Nilai metrik di atas dibaca dari tampilan console (dipotong); ambil nilai lengkap dari
  tab Results bila diperlukan.
