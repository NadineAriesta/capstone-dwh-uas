# Skrip Demo Capstone (15 menit)

Aturan dosen: 3 mnt konteks & arsitektur · 7 mnt live demo · 5 mnt audit & tanya jawab.
Demo wajib live di BigQuery & Looker Studio; screenshot hanya cadangan.

## 0. Harus selesai sebelum hari demo
- [ ] `orders_merged.csv` diunggah ke BigQuery sebagai `silver.orders` (Overwrite), lalu `sql/05` dijalankan ulang
- [ ] Dashboard Looker Studio 2 halaman, akses "Anyone with the link", dites di Incognito
- [ ] README: nama, NIM, peran, link dashboard
- [ ] Latihan penuh dengan stopwatch minimal sekali

## 1. Persiapan 15 menit sebelum tampil
**BigQuery (browser)** — buka semua tab ini lebih dulu:
- Explorer dengan dataset `bronze`, `silver`, `gold` terbuka
- Tab benchmark Mg 10: dua kueri sudah ditempel, *Use cached results* **dimatikan**
- Tab view bermasking (`sql/04`), tab OLAP (`sql/05`), tab `ML.EVALUATE` (`sql/06`)

**Terminal**
```
cd "/home/rifkyprakoso/College/Semester_5/Data Warehouse/pg_work"
psql -d capstone_dwh -f "/home/rifkyprakoso/College/Semester_5/Data Warehouse/capstone-dwh-uas/sql/pg/02_cdc_merge_postgresql.sql"
```
(letakkan perintah kedua di riwayat terminal; `orders_silver.csv` harus ada di folder `pg_work`)

**Looker Studio:** link publik dibuka di jendela Incognito, kedua halaman tampil.

**Cadangan:** screenshot tiap butir di satu folder.

## 2. Pembukaan — 3 menit (3 slide)
1. Judul dan tim (nama + peran)
2. Masalah dan dataset thelook
3. Diagram `diagrams/etl_orchestration.png`: bronze → silver → gold → Looker

## 3. Live demo — 7 menit

| # | Waktu | Layar | Aksi dan penjelasan |
|---|---|---|---|
| 1 | 0:30 | **Mg 11** Explorer | Tunjuk dataset bronze/silver/gold dan tabelnya. Looker hanya membaca `gold`. |
| 2 | 1:30 | **Mg 9** Terminal | Jalankan skrip PostgreSQL. Tunjuk snapshot sebelum (124.489) → `MERGE 150` → snapshot sesudah (Shipped +100, total +50 = 124.539) → `MERGE 0` (idempoten). Jelaskan: Sandbox menolak DML, jadi DML di PostgreSQL lalu diunggah ke BigQuery. Tutup dengan `SELECT COUNT(*), COUNT(DISTINCT order_id) FROM silver.orders`. |
| 3 | 1:30 | **Mg 10** Tab benchmark | Kueri sebelum (**58,05 MB**) lalu sesudah (**1,92 MB**), penghematan ±96,7%. Partition key `created_at` (filter berbasis tanggal); cluster `event_type, traffic_source`. |
| 4 | 1:00 | **Mg 12** Tab view | Data asli vs `v_users_masked`; email tersamar. Tampilkan `diagrams/data_lineage.png`. |
| 5 | 0:45 | **Mg 13** Tab OLAP | Jalankan `ROLLUP`; baris `NULL` = subtotal/grand total. |
| 6 | 0:45 | **Mg 14** Tab ML + Looker | `ML.EVALUATE` (ROC AUC 0,5009 ≈ acak, jelaskan sebagai hasil negatif pada data sintetis); buka dashboard Incognito, klik filter di halaman 1, lalu halaman 2 (skor risiko order, segmen aksi). Sebut skor bersifat ilustratif. |

## 4. Tanya jawab — 5 menit
Tiap anggota hafal bagiannya dan siap menjalankan kuerinya. Jawaban lengkap di `kerangka_slide.md`. Yang paling mungkin:
- **Mengapa MERGE di PostgreSQL?** Sandbox tidak mendukung DML; itu arahan dosen. Hasil MERGE diunggah ke BigQuery.
- **Mengapa metrik model ≈ 0,5?** Prediksi sesi memberi 1,0 (leakage/pola sintetis), target diganti ke batal/retur order; tingkat batal/retur per kategori seragam sehingga tidak ada sinyal. Itu sifat data thelook.
- **Mengapa `created_at` partition key?** Kueri analitik memfilter rentang tanggal sehingga hanya partisi relevan yang dibaca.
- **Mencegah duplikasi?** Kunci `order_id`; hanya versi `updated_at` terbaru yang masuk; MERGE kedua melapor 0 baris.
- **Menyembunyikan email dari staf magang?** View `v_users_masked` + akses hanya ke view (Authorized View).

## 5. Tips anti-macet
- Jangan mengetik kueri panjang saat tampil; tempel dari tab yang sudah disiapkan.
- Kueri benchmark menampilkan 0 B → cache aktif; ubah satu karakter (tambah komentar) lalu jalankan lagi.
- Waktu mepet → persingkat penjelasan, bukan butirnya. Keenam butir harus tampil.
- Skrip PostgreSQL bisa diulang kapan saja; ia memuat ulang dari `orders_silver.csv` setiap dijalankan.
