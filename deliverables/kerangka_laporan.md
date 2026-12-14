# Kerangka Laporan PDF — Capstone Data Warehouse

> Isi `[ ... ]` = perlu diisi/ditempel tim. Angka lain sudah bersumber dari hasil eksperimen
> (lihat `hasil_eksperimen.md`). Ekspor ke PDF setelah semua `[ ... ]` terisi.

## Halaman Judul
- Judul: *Arsitektur Medallion Cloud Data Warehouse, Tata Kelola PII, dan Prediksi Perilaku Pembelian Pelanggan Berbasis BigQuery ML & Looker Studio*
- Mata kuliah Data Warehouse — Universitas Jenderal Soedirman — Pengampu: Ir. Mochammad Agri Triansyah, S.Kom., M.Kom.
- Tabel anggota: GitHub · Nama · NIM · Peran (Mg 9–14) `[ ... ]`
- Tautan: repositori GitHub `[ ... ]` · dashboard Looker Studio `[ ... ]`

## Bab 1 — Pendahuluan
1. Latar belakang: kebutuhan DWH cloud, tata kelola PII, dan analitik prediktif.
2. Tujuan: membangun pipeline medallion (bronze → silver → gold) dan dashboard BI di BigQuery.
3. Dataset: `bigquery-public-data.thelook_ecommerce` (users, orders, order_items, products, events).
4. Lingkungan: BigQuery Sandbox, project `praktikum-dwh-rifky`, lokasi US.

## Bab 2 — Arsitektur
1. Diagram orkestrasi ETL (BigQuery + PostgreSQL untuk DML) → `diagrams/etl_orchestration.png`.
2. Tabel ringkas lapisan: bronze (data mentah), silver (bersih, terstruktur, `events` terpartisi), gold (mart + fitur + prediksi).
3. Daftar skrip `sql/01`–`06` dan urutan eksekusinya.

## Bab 3 — Implementasi per Materi
### 3.1 Mg 9 — ETL & CDC (`sql/02`)
- Pembersihan: deduplikasi (`QUALIFY ROW_NUMBER`), normalisasi null/tipe.
- Kendala: BigQuery Sandbox menolak DML (`MERGE`). Atas arahan dosen, DML dikerjakan di PostgreSQL 18 (`sql/pg/02_cdc_merge_postgresql.sql`), lalu hasilnya diunggah ke BigQuery. `[bukti: screenshot pesan error DML]`
- Alur: ekspor `silver.orders` (CSV) → tabel `orders` di PostgreSQL → staging `orders_stg` (100 perubahan status + 50 order baru) → `MERGE` → `orders_merged.csv` → unggah ke `silver.orders` (Overwrite) → jalankan ulang `sql/05`.
- Hasil (data asli): Shipped 37.372 → 37.472 (+100), Processing 24.960 → 24.910 (−100 +50), total 124.489 → 124.539 (+50); `MERGE 150` pada eksekusi pertama, `MERGE 0` pada eksekusi kedua (idempoten); tanpa duplikasi `order_id`.
- Catatan: ini batch CDC kedua di atas `silver.orders`; batch pertama dijalankan dengan upsert set-based di BigQuery (disertakan sebagai alternatif di `sql/02`).

### 3.2 Mg 10 — Optimasi (`sql/03`)
- Partition key `DATE(created_at)` (filter analitik berbasis tanggal) dan cluster `event_type, traffic_source` (kolom filter/grup).
- Kueri benchmark: filter 1–30 November 2026 dan `event_type = 'purchase'`, cache dimatikan.

| | Tabel | Bytes processed | Bytes billed |
|---|---|---|---|
| Sebelum | `bronze.events_raw` | 58,05 MB | 59 MB |
| Sesudah | `silver.events` | 1,92 MB | 10 MB |

- Penghematan ±96,7%; hasil kueri identik di kedua tabel. `[screenshot]`

### 3.3 Mg 11 — Medallion
- Tangkapan layar dataset bronze/silver/gold di BigQuery `[ ... ]`.
- Peran tiap lapisan dan alasan Looker Studio hanya membaca `gold`.

### 3.4 Mg 12 — Tata Kelola & Keamanan (`sql/04`)
- View `silver.v_users_masked`: email (`ab***@domain`), nama (inisial), alamat disembunyikan, kode pos disamarkan; atribut analitik tetap.
- Akses staf non-admin hanya ke view (Authorized View), bukan tabel `users`.
- Data lineage → `diagrams/data_lineage.png`. `[screenshot data asli vs bermasking]`

### 3.5 Mg 13 — OLAP (`sql/05`)
- `gold.mart_sales_detail`; `GROUP BY ROLLUP(country, category, brand)`; `RANK()`, `SUM() OVER`, `LAG()`.
- Cuplikan hasil dan interpretasi singkat `[ ... ]`.

### 3.6 Mg 14 — BigQuery ML & BI (`sql/06`)
- Model `LOGISTIC_REG` memprediksi apakah sesi berakhir dengan pembelian.
- Fitur: `traffic_source` dan `browsing_events` saja (prediksi di tahap browsing, sebelum keranjang); split acak 80/20.
- Hasil `ML.EVALUATE` `[tempel nilai final: precision, recall, accuracy, f1_score, roc_auc]`.
- Tabel `gold.hasil_prediksi` dan segmentasi aksi bisnis (≥0,7 prioritas tinggi; ≥0,3 sedang; lainnya rendah).
- Dashboard Looker Studio 2 halaman `[screenshot halaman 1 & 2]`.

## Bab 4 — Pembahasan
1. Dampak bisnis: prioritas voucher retargeting pada sesi berprobabilitas tinggi yang berhenti di keranjang.
2. Pelajaran data leakage: percobaan awal semua metrik 1,0 karena `country`/`age` (join `users`) membedakan sesi anonim (tidak pernah membeli) dari sesi login, dan karena `cart_events`/`total_events` terjadi mendekati hasil. Fitur-fitur itu dikeluarkan; model memprediksi di tahap browsing (hanya `traffic_source` dan `browsing_events`).
3. Mengapa metrik tetap tinggi: data thelook sintetis (sesi tanpa pembelian pendek dan seragam).

## Bab 5 — Keterbatasan & Kesimpulan
- Sandbox: tanpa DML/`MERGE` (diatasi dengan PostgreSQL), tabel kedaluwarsa 60 hari, kuota 1 TB/bulan, unduhan CSV console dibatasi ±64 ribu baris (ekspor dipecah).
- Data thelook sintetis: prediksi sesi trivial (metrik 1,0) dan prediksi status order tanpa sinyal (ROC AUC ≈ 0,50); hasil ML tidak mewakili perilaku pelanggan nyata.
- Kesimpulan dan saran pengembangan (billing + `MERGE`, target prediksi lain, penjadwalan ETL) `[ ... ]`.

## Lampiran
- Struktur repositori dan tautan.
- Daftar skrip dan fungsinya.
- Screenshot pendukung (nama file sesuai nomor skrip) `[ ... ]`.
