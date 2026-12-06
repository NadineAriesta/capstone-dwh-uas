-- ============================================================================
-- Mg 10: Optimasi Data (PARTITION BY, CLUSTER BY & Benchmark Bytes Processed)
-- Project ID : capstone-dwh (Location: US)
-- ============================================================================

-- TODO (Mg 10 - Langkah 1):
-- Catat bytes processed dari kueri SELECT berfilter tanggal pada tabel
-- `capstone-dwh.bronze.events_raw` (SEBELUM optimasi) dan dokumentasikan di Laporan PDF.

-- TODO (Mg 10 - Langkah 2):
-- Buat tabel terpartisi & terklaster di lapisan silver (misal PARTITION BY DATE(created_at)
-- dan CLUSTER BY event_type, traffic_source).

-- TODO (Mg 10 - Langkah 3):
-- Jalankan ulang kueri berfilter tanggal yang identik pada tabel teroptimasi (SESUDAH optimasi)
-- lalu bandingkan penghematan bytes processed-nya.
