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
| 1 | Mg 9 CDC | Jalankan `sql/02` (snapshot sebelum → upsert → snapshot sesudah) | Shipped +100, total +50, tanpa duplikasi. Jelaskan Sandbox menolak `MERGE` |
| 2 | Mg 10 | Dua kueri benchmark | 58,05 MB → 1,92 MB (±96,7%) |
| 3 | Mg 11 | Explorer: dataset bronze / silver / gold | Tunjukkan tabel di tiap lapisan |
| 4 | Mg 12 | `v_users_masked` vs `users` | Email tersamar; tunjukkan `data_lineage.png` |
| 5 | Mg 13–14 | `ML.EVALUATE` + dashboard 2 halaman | Jelaskan metrik dan interpretasi bisnis |
| 6 | Audit | Siap menjalankan kueri apa pun atas permintaan penguji | Tiap anggota hafal bagiannya |

Cadangan demo: screenshot di `deliverables/` bila ada kendala.

## Bagian 3 — Audit & Tanya Jawab (5 mnt)
Siapkan jawaban singkat:
- **Mengapa `created_at` sebagai partition key?** Kueri analitik memfilter rentang tanggal; partisi harian membuat BigQuery hanya membaca partisi relevan. Cluster pada `event_type, traffic_source` untuk kolom yang sering difilter/dikelompokkan.
- **Bagaimana mencegah duplikasi saat data berubah?** Kunci `order_id`; hanya versi dengan `updated_at` terbaru yang disimpan; proses idempoten.
- **Bagaimana menyembunyikan email dari staf magang?** View `v_users_masked` (email, nama, alamat disamarkan); beri akses hanya ke view/Authorized View.
- **Keputusan bisnis apa dari prediksi?** Beri voucher retargeting hanya pada sesi berprobabilitas tinggi yang berhenti di keranjang; hemat anggaran promosi.
- **Mengapa metrik model sangat tinggi?** Awalnya 1,0 karena data leakage (`country`/`age` membedakan sesi anonim); setelah diperbaiki masih tinggi karena data thelook sintetis.
- **Mengapa tidak memakai `MERGE`?** Sandbox tidak mendukung DML; upsert set-based menghasilkan efek yang sama. `MERGE` asli ada di komentar `sql/02`.

## Checklist Persiapan
- [ ] Nama, NIM, peran, link dashboard terisi di README dan slide
- [ ] Dashboard 2 halaman dibuka di Incognito tanpa login
- [ ] Tab BigQuery sudah terbuka untuk tiap butir demo; cache dimatikan untuk benchmark
- [ ] Latihan demo 7 menit dengan stopwatch
- [ ] Setiap anggota tahu bagian yang dijelaskan dan bisa menjawab pertanyaannya
