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

## Mg 9 — CDC dengan MERGE di PostgreSQL (`sql/pg/02_cdc_merge_postgresql.sql`)

BigQuery Sandbox menolak DML, sehingga `MERGE` dikerjakan di PostgreSQL 18 atas arahan dosen:
ekspor `silver.orders` (CSV) → `MERGE` dengan staging (100 perubahan status + 50 order baru) →
unggah `orders_merged.csv` ke BigQuery sebagai `silver.orders`.

| Status | Sebelum | Sesudah |
|---|---|---|
| Shipped | 37.372 | 37.472 (+100) |
| Processing | 24.960 | 24.910 (−100 +50) |
| Complete / Cancelled / Returned | 31.351 / 18.497 / 12.309 | tidak berubah |
| **Total** | **124.489** | **124.539** (+50) |

- `MERGE 150` pada eksekusi pertama (100 update + 50 insert); `MERGE 0` pada eksekusi kedua (idempoten).
- `COUNT(*)` = `COUNT(DISTINCT order_id)` sebelum dan sesudah (tanpa duplikasi).
- Ini batch CDC kedua: batch pertama dijalankan dengan upsert set-based di BigQuery
  (124.439 → 124.489; Shipped +100, Processing −50), tersedia sebagai alternatif di `sql/02`.

## Mg 14 — Evaluasi model (`sql/06_bqml_predict.sql`)

Model akhir `gold.model_batal_retur` (`LOGISTIC_REG`, split acak 80/20) memprediksi apakah sebuah order
berakhir Cancelled/Returned (1) atau Complete (0). Dilatih hanya pada order final; fitur hanya yang
diketahui saat order dibuat: country, traffic_source, gender, age, num_of_item, jumlah_item, total_harga,
rata_harga, kategori_utama, department_utama, bulan_order, hari_order. Kolom waktu status
(`shipped_at`, `returned_at`, `delivered_at`) tidak dipakai karena membocorkan label.

Hasil `ML.EVALUATE`:

| Metrik | Nilai |
|---|---|
| precision | 0,4915 |
| recall | 0,1093 |
| accuracy | 0,5057 |
| f1_score | 0,1788 |
| roc_auc | 0,5009 |

Interpretasi: ROC AUC ≈ 0,50 dan accuracy ≈ proporsi kelas terbesar (Complete ≈ 50,4% dari order final,
dihitung dari jumlah status 31.351 Complete vs 30.806 Cancelled+Returned) berarti model tidak lebih baik
dari tebakan acak. Recall rendah karena probabilitas berkumpul di sekitar 0,5.

Bukti bahwa fitur tidak menjelaskan status: tingkat batal/retur per kategori utama hampir seragam
(10 kategori terbesar berkisar 0,480–0,512).

| kategori_utama | order_final | tingkat_batal_retur |
|---|---|---|
| Jeans | 5.194 | 0,497 |
| Intimates | 4.232 | 0,491 |
| Sweaters | 4.215 | 0,488 |
| Fashion Hoodies & Sweatshirts | 4.175 | 0,492 |
| Swim | 3.968 | 0,480 |
| Tops & Tees | 3.851 | 0,494 |
| Outerwear & Coats | 3.790 | 0,511 |
| Sleep & Lounge | 3.718 | 0,493 |
| Shorts | 3.607 | 0,498 |
| Active | 3.081 | 0,512 |

Riwayat percobaan (dicatat apa adanya):

| Percobaan | Target | Fitur | Hasil |
|---|---|---|---|
| 1 | Sesi berakhir pembelian | country, age, traffic_source, browsing, cart, total (total menghitung purchase) | semua metrik 1,0 (data leakage) |
| 2 | Sesi berakhir pembelian | traffic_source, browsing, cart, total (tanpa purchase/cancel) | ≈ 0,99 hingga 1,0 |
| 3 | Sesi berakhir pembelian | traffic_source dan browsing_events saja | semua metrik 1,0 |
| 4 (akhir) | Order batal/retur | fitur order di atas | ROC AUC 0,5009; accuracy 0,5057 |

Kesimpulan: pada data thelook, prediksi sesi pembelian trivial (sesi beli/tidak beli dibangkitkan dengan pola
berbeda sehingga fitur apa pun memisahkannya) dan prediksi status order tidak memiliki sinyal (status tampak
acak terhadap fitur). Keduanya adalah sifat data sintetis, bukan kegagalan pipeline. Hasil akhir dilaporkan
sebagai hasil negatif; skor risiko pada `gold.hasil_prediksi` bersifat ilustratif.
