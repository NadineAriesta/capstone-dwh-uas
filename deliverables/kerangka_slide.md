# Kerangka Slide Capstone (15 menit)

Alokasi dari dosen: **3 mnt konteks & arsitektur · 7 mnt live demo · 5 mnt audit & tanya jawab**.
Live demo wajib langsung di BigQuery & Looker Studio (bukan screenshot statis).
Screenshot hanya sebagai cadangan jika koneksi bermasalah.

## Bagian 1 — Konteks & Arsitektur (3 mnt, 3 slide)
1. **Judul & tim**: judul proyek, nama + peran tiap anggota.
2. **Masalah & dataset**: thelook_ecommerce (5 tabel), tujuan: pipeline DWH + prediksi pembelian.
3. **Arsitektur medallion**: tempel `diagrams/etl_orchestration.png`; sebut alur bronze → silver → gold → Looker.

## Bagian 2 — Live Demo (7 mnt, ±1 mnt per butir)
Urutan mengikuti checklist dosen. Siapkan tab BigQuery & Looker sebelum mulai, matikan cache di tab benchmark.

| # | Materi | Yang ditunjukkan | Catatan |
|---|---|---|---|
| 1 | Mg 9 CDC | Jalankan `psql -d capstone_dwh -f sql/pg/02_cdc_merge_postgresql.sql` | Snapshot sebelum → `MERGE 150` → sesudah (Shipped +100, total +50) → `MERGE 0`. Jelaskan Sandbox menolak DML, jadi MERGE di PostgreSQL lalu diunggah ke BigQuery |
| 2 | Mg 10 | Dua kueri benchmark | 58,05 MB → 1,92 MB (±96,7%) |
| 3 | Mg 11 | Explorer: dataset bronze / silver / gold | Tunjukkan tabel di tiap lapisan |
| 4 | Mg 12 | `v_users_masked` vs `users` | Email tersamar; tunjukkan `data_lineage.png` |
| 5 | Mg 13–14 | `ML.EVALUATE` + dashboard 2 halaman | ROC AUC 0,5009 ≈ acak: jelaskan sebagai hasil negatif pada data sintetis; tabel tingkat batal/retur per kategori sebagai bukti |
| 6 | Audit | Siap menjalankan kueri apa pun atas permintaan penguji | Tiap anggota hafal bagiannya |

Cadangan demo: screenshot di `deliverables/` bila ada kendala.

## Bagian 3 — Audit & Tanya Jawab (5 mnt)
Siapkan jawaban singkat:
- **Mengapa `created_at` sebagai partition key?** Kueri analitik memfilter rentang tanggal; partisi harian membuat BigQuery hanya membaca partisi relevan. Cluster pada `event_type, traffic_source` untuk kolom yang sering difilter/dikelompokkan.
- **Bagaimana mencegah duplikasi saat data berubah?** Kunci `order_id`; hanya versi dengan `updated_at` terbaru yang disimpan; proses idempoten.
- **Bagaimana menyembunyikan email dari staf magang?** View `v_users_masked` (email, nama, alamat disamarkan); beri akses hanya ke view/Authorized View.
- **Keputusan bisnis apa dari prediksi?** Skor risiko batal/retur dapat memprioritaskan konfirmasi order Processing/Shipped. Karena model setara acak, ini contoh penerapan, bukan klaim dampak.
- **Mengapa metrik model ≈ 0,5?** Prediksi sesi pembelian menghasilkan 1,0 (leakage dan pola sintetis), sehingga target diganti ke batal/retur order. Tingkat batal/retur per kategori hampir seragam (0,48–0,51), jadi tidak ada sinyal yang dapat dipelajari; itu sifat data thelook.
- **Mengapa MERGE di PostgreSQL, bukan BigQuery?** Sandbox tidak mendukung DML; atas arahan dosen, DML dikerjakan di PostgreSQL lalu hasilnya diunggah ke BigQuery.

## Checklist Persiapan
- [ ] Nama, NIM, peran, link dashboard terisi di README dan slide
- [ ] Dashboard 2 halaman dibuka di Incognito tanpa login
- [ ] Tab BigQuery sudah terbuka untuk tiap butir demo; cache dimatikan untuk benchmark
- [ ] Latihan demo 7 menit dengan stopwatch
- [ ] Setiap anggota tahu bagian yang dijelaskan dan bisa menjawab pertanyaannya
