-- ============================================================================
-- Mg 10: Optimasi Data (PARTITION BY, CLUSTER BY & Benchmark Bytes Processed)
-- Project ID : praktikum-dwh-rifky (Location: US)
-- Catatan    : Matikan query cache (More > Query settings > Use cached results: off)
--              agar bytes processed tidak 0 saat kueri diulang.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Langkah 1: SEBELUM optimasi (tabel bronze tanpa partisi/klaster)
-- Catat "Bytes processed" dari panel hasil, atau lihat query di bagian akhir file.
-- ----------------------------------------------------------------------------
SELECT event_type, traffic_source, COUNT(*) AS jumlah_event
FROM `praktikum-dwh-rifky.bronze.events_raw`
WHERE DATE(created_at) BETWEEN '2026-11-01' AND '2026-11-30'
  AND event_type = 'purchase'
GROUP BY event_type, traffic_source;

-- ----------------------------------------------------------------------------
-- Langkah 2: Buat tabel terpartisi & terklaster di lapisan silver
-- ----------------------------------------------------------------------------
CREATE OR REPLACE TABLE `praktikum-dwh-rifky.silver.events`
PARTITION BY DATE(created_at)
CLUSTER BY event_type, traffic_source AS
SELECT
  id AS event_id,
  user_id,
  sequence_number,
  session_id,
  created_at,
  ip_address,
  city,
  state,
  postal_code,
  browser,
  COALESCE(traffic_source, 'Unknown') AS traffic_source,
  uri,
  event_type
FROM `praktikum-dwh-rifky.bronze.events_raw`
WHERE id IS NOT NULL AND created_at IS NOT NULL
QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY created_at DESC) = 1;

-- ----------------------------------------------------------------------------
-- Langkah 3: SESUDAH optimasi (kueri identik pada tabel teroptimasi)
-- Bandingkan "Bytes processed" dengan Langkah 1.
-- ----------------------------------------------------------------------------
SELECT event_type, traffic_source, COUNT(*) AS jumlah_event
FROM `praktikum-dwh-rifky.silver.events`
WHERE DATE(created_at) BETWEEN '2026-11-01' AND '2026-11-30'
  AND event_type = 'purchase'
GROUP BY event_type, traffic_source;

-- ----------------------------------------------------------------------------
-- Rekap bytes processed dari riwayat job (jalankan setelah kedua kueri selesai)
-- ----------------------------------------------------------------------------
SELECT
  creation_time,
  ROUND(total_bytes_processed / POW(1024, 2), 2) AS mib_processed,
  REGEXP_EXTRACT(query, r'FROM `([^`]+)`') AS tabel_sumber
FROM `region-us`.INFORMATION_SCHEMA.JOBS_BY_USER
WHERE job_type = 'QUERY'
  AND state = 'DONE'
  AND query LIKE "%event_type = 'purchase'%"
  AND creation_time > TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 1 HOUR)
ORDER BY creation_time DESC;
