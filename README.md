# Capstone Data Warehouse — TheLook E-Commerce

Proyek Akhir Mata Kuliah **Data Warehouse** (Integrasi Materi 9–15)  
Program Studi Informatika / Teknik Komputer — Universitas Jenderal Soedirman  
Pengampu: Ir. Mochammad Agri Triansyah, S.Kom., M.Kom.

## Informasi Proyek
- **Public Dataset:** `bigquery-public-data.thelook_ecommerce` (Region `US`)
- **GCP Project ID:** `praktikum-dwh-rifky`
- **Arsitektur:** Medallion (`bronze` → `silver` → `gold`)
- **Model Machine Learning:** BigQuery ML (`LOGISTIC_REG`)
- **Link Dashboard Looker Studio:** *(tambahkan link akses publik setelah dashboard selesai)*

## Anggota Kelompok & Pembagian Peran
| GitHub | Nama | NIM | Peran & Tanggung Jawab |
| :--- | :--- | :--- | :--- |
| `@NadineAriesta` | *(Isi Nama)* | *(Isi NIM)* | *(Isi Peran: Mg 9 & 11 / Mg 10 & 13 / Mg 12 / Mg 14)* |
| `@intanayy11` | *(Isi Nama)* | *(Isi NIM)* | *(Isi Peran)* |
| `@yunanfs` | *(Isi Nama)* | *(Isi NIM)* | *(Isi Peran)* |
| `@Rifkyrahmat2006` | *(Isi Nama)* | *(Isi NIM)* | *(Isi Peran)* |

## Struktur Repositori
```text
capstone-dwh-uas/
├── README.md
├── sql/
│   ├── 01_bronze_ingestion.sql       # Mg 11: Ingestion data mentah ke lapisan bronze
│   ├── 02_silver_cdc_merge.sql       # Mg 9 & 11: Cleaning bronze -> silver (+ petunjuk alur CDC)
│   ├── pg/
│   │   └── 02_cdc_merge_postgresql.sql # Mg 9: MERGE (CDC) di PostgreSQL, hasil diunggah ke BigQuery
│   ├── 03_optimasi_benchmark.sql     # Mg 10: Benchmark bytes processed sebelum vs sesudah partisi & klaster
│   ├── 04_governance_masking.sql     # Mg 12: View bermasking untuk kolom PII (email, nama, alamat)
│   ├── 05_gold_olap.sql              # Mg 11 & 13: Lapisan gold + kueri OLAP ROLLUP & Window Functions
│   └── 06_bqml_predict.sql           # Mg 14: Training, evaluasi, dan penyimpanan prediksi BigQuery ML
├── diagrams/                         # Diagram orkestrasi ETL (Mg 9) & Data Lineage (Mg 12)
└── deliverables/                     # Laporan PDF & Slide Capstone Pertemuan 15
```

## Urutan Eksekusi di BigQuery
1. Pastikan dataset `bronze`, `silver`, dan `gold` di project `praktikum-dwh-rifky` berada pada lokasi **`US` (Multi-region)**.
2. Jalankan skrip SQL secara berurutan dari `sql/01_bronze_ingestion.sql` hingga `sql/06_bqml_predict.sql`.
   - **Mg 9 (MERGE/DML):** BigQuery Sandbox menolak DML, sehingga setelah `sql/02` bagian cleaning, ekspor `silver.orders` ke CSV,
     jalankan `sql/pg/02_cdc_merge_postgresql.sql` di PostgreSQL 15+, lalu unggah `orders_merged.csv` kembali sebagai `silver.orders`
     (langkah rinci ada di komentar `sql/02`). Setelah itu jalankan `sql/05` agar mart gold mengikuti.
3. Hubungkan Looker Studio **hanya ke lapisan `gold`** (minimal 2 halaman, akses publik).
