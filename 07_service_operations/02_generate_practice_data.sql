/* =====================================================================
   PRACTICE DATA FOR THE SERVICE TABLES  (SYNTHETIC - not real requests)
   Builds ~1,200 made-up Smart Card / renewal / car sticker requests for
   Jul-Nov 2026 against random alumni already in your database, with the
   patterns seen in real work: about 1 in 4 requests is put on hold (fee
   unpaid, wrong photo, CNIC missing), some Smart Cards miss the 5-day
   target, and requests near the end of November are still open.
   Every run gives different numbers (NEWID). Nothing here is real data.
   Skills: tally table, set-based random data (CHECKSUM(NEWID())),
   CROSS APPLY to reuse calculated values, INSERT ... SELECT.
   Run the whole file in one go, after 01_create_service_tables.sql.
   ===================================================================== */

DECLARE @start DATETIME2(0) = '2026-07-01 09:00';
DECLARE @today DATETIME2(0) = '2026-11-27 17:00';   -- "data extracted" date

-- Step 1: draw the random numbers ONCE into a temp table. (If NEWID()
-- stays inside a CTE, SQL Server may re-run it each time the column is
-- used, and one row could get two different dates.)
DROP TABLE IF EXISTS #draws;
WITH tally AS (                      -- numbers 1..1200
    SELECT TOP (1200) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
),
people AS (                          -- 1200 random living alumni
    SELECT TOP (1200) roll_number, ROW_NUMBER() OVER (ORDER BY NEWID()) AS n
    FROM alumni
    WHERE ISNULL(deceased, 'No') <> 'Yes'
    ORDER BY n                       -- TOP + ORDER BY NEWID() = random sample
)
SELECT t.n, p.roll_number,
       ABS(CHECKSUM(NEWID(), t.n)) % 100 AS r_type,
       ABS(CHECKSUM(NEWID(), t.n)) % 100 AS r_hold,
       ABS(CHECKSUM(NEWID(), t.n)) % 100 AS r_speed,
       ABS(CHECKSUM(NEWID(), t.n)) % (149 * 24 * 60) AS r_minute   -- up to 27 Nov 09:00
INTO #draws
FROM tally t
JOIN people p ON p.n = t.n;

-- Step 2: turn the numbers into requests.
WITH shaped AS (
    SELECT d.*,
        CASE WHEN r_type < 60 THEN 'Smart Card'
             WHEN r_type < 70 THEN 'Card Renewal'
             ELSE 'Car Sticker' END                                        AS service_type,
        CASE WHEN r_hold < 10 THEN 'Fee voucher shows unpaid'
             WHEN r_hold < 18 THEN 'Photo not white background'
             WHEN r_hold < 24 THEN 'CNIC copy missing' END                 AS hold_reason,
        DATEADD(MINUTE, r_minute, @start)                                  AS submitted_at
    FROM #draws d
),
timed AS (
    SELECT s.*,
        CASE WHEN s.service_type = 'Car Sticker' THEN 2 ELSE 5 END         AS sla_days,
        -- days on hold before the application is complete (0 if no hold)
        CASE WHEN s.hold_reason IS NULL THEN 0 ELSE 1 + r_speed % 7 END    AS hold_days,
        -- working days to process once complete: most on time, a tail late
        CASE WHEN s.service_type = 'Car Sticker' THEN 1 + r_speed % 4      -- 1-4
             ELSE 2 + r_speed % 7 END                                      AS work_days  -- 2-8
    FROM shaped s
),
dated AS (
    SELECT t.*,
        DATEADD(DAY, hold_days, submitted_at)                              AS complete_at_raw,
        -- working days -> calendar days (roughly 7 calendar per 5 working)
        DATEADD(DAY, hold_days + (work_days * 7 + 4) / 5, submitted_at)   AS closed_at_raw
    FROM timed t
)
INSERT INTO service_request
    (roll_number, service_type, submitted_at, complete_at, printed_at, closed_at,
     fulfilment, current_status, hold_reason, sla_working_days)
SELECT
    roll_number, service_type, submitted_at,
    CASE WHEN complete_at_raw <= @today THEN complete_at_raw END,
    CASE WHEN service_type <> 'Car Sticker' AND DATEADD(DAY, -1, closed_at_raw) <= @today
         THEN DATEADD(DAY, -1, closed_at_raw) END,
    CASE WHEN closed_at_raw <= @today THEN closed_at_raw END,
    CASE WHEN closed_at_raw > @today THEN NULL
         WHEN r_speed % 2 = 0 THEN 'Courier' ELSE 'Pickup - Security In-Gate' END,
    CASE WHEN closed_at_raw <= @today                                     THEN 'Ready / dispatched'
         WHEN complete_at_raw > @today                                    THEN 'On hold'
         WHEN service_type <> 'Car Sticker'
          AND DATEADD(DAY, -1, closed_at_raw) <= @today                   THEN 'In printing'
         ELSE 'Submitted' END,
    hold_reason,
    sla_days
FROM dated;

-- Status history: one row per timestamp that exists.
INSERT INTO service_status_history (request_id, status, changed_at, note)
SELECT r.request_id, v.status, v.changed_at, v.note
FROM service_request r
CROSS APPLY (VALUES
    ('Submitted',          r.submitted_at, NULL),
    ('On hold',            CASE WHEN r.hold_reason IS NOT NULL THEN DATEADD(HOUR, 4, r.submitted_at) END, r.hold_reason),
    ('Complete',           r.complete_at,  NULL),
    ('In printing',        r.printed_at,   NULL),
    ('Ready / dispatched', r.closed_at,    r.fulfilment)
) AS v(status, changed_at, note)
WHERE v.changed_at IS NOT NULL;

-- Feedback: about 40% of closed requests answer a 1-5 survey. Late
-- requests tend to score lower - so the analysis has a pattern to find.
-- (The random number is stored first for the same reason as #draws.)
DROP TABLE IF EXISTS #fb;
SELECT request_id, ABS(CHECKSUM(NEWID(), request_id)) % 100 AS rnd
INTO #fb
FROM service_request
WHERE closed_at IS NOT NULL;

INSERT INTO service_feedback (request_id, rating, theme, responded_at)
SELECT r.request_id,
       CASE WHEN x.late = 1 THEN 1 + x.rnd % 3 ELSE 3 + x.rnd % 3 END,   -- late 1-3, on time 3-5
       CASE x.rnd % 4 WHEN 0 THEN 'Speed' WHEN 1 THEN 'Communication'
                      WHEN 2 THEN 'Courier' ELSE 'Process clarity' END,
       DATEADD(DAY, 2, r.closed_at)
FROM service_request r
JOIN #fb f ON f.request_id = r.request_id
CROSS APPLY (SELECT f.rnd AS rnd,
                    CASE WHEN DATEDIFF(DAY, ISNULL(r.complete_at, r.submitted_at), r.closed_at)
                              > r.sla_working_days * 7 / 5 THEN 1 ELSE 0 END AS late) x
WHERE r.closed_at IS NOT NULL
  AND x.rnd < 40;

DROP TABLE #draws;
DROP TABLE #fb;

-- Check what was created.
SELECT service_type, current_status, COUNT(*) AS requests
FROM service_request
GROUP BY service_type, current_status
ORDER BY service_type, current_status;
