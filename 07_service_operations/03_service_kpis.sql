/* =====================================================================
   ALUMNI SERVICE KPIs  - the "Services" row of the KPI table in the
   LUMS Connect Requirements Specification (section 8): requests
   submitted, open backlog, completed, processing time, plus % within
   target and feedback.
   Every KPI below has a direct HSE / NHS twin, noted on each query.
   Turnaround is measured in WORKING days with dim_date (weekends and
   public holidays do not count), from the day the application is complete
   (clock start) to the day it is couriered / ready (clock stop).
   Run 01 and 02 in this folder first.
   ===================================================================== */

-- K0. Working-day turnaround per request, saved as a view so every KPI
--     uses the same definition. (Run this block on its own.)
CREATE OR ALTER VIEW vw_service_turnaround AS
SELECT
    r.request_id, r.reference_no, r.service_type, r.current_status, r.hold_reason,
    r.submitted_at, r.complete_at, r.closed_at, r.sla_working_days,
    DATEFROMPARTS(YEAR(r.submitted_at), MONTH(r.submitted_at), 1) AS submitted_month,
    wd.working_days_to_close,
    wo.working_days_open,
    CASE WHEN r.closed_at IS NULL THEN NULL
         WHEN wd.working_days_to_close <= r.sla_working_days THEN 1 ELSE 0 END AS within_target
FROM service_request r
OUTER APPLY (   -- working days between clock start and clock stop
    SELECT COUNT(*) AS working_days_to_close
    FROM dim_date d
    WHERE r.closed_at IS NOT NULL
      AND d.is_working_day = 1
      AND d.calendar_date >  CAST(COALESCE(r.complete_at, r.submitted_at) AS DATE)
      AND d.calendar_date <= CAST(r.closed_at AS DATE)
) wd
OUTER APPLY (   -- for open requests: working days waited so far
    SELECT COUNT(*) AS working_days_open
    FROM dim_date d
    WHERE r.closed_at IS NULL
      AND d.is_working_day = 1
      AND d.calendar_date >  CAST(r.submitted_at AS DATE)
      AND d.calendar_date <= '2026-11-27'          -- extract date
) wo;

-- K1. Monthly activity: received, completed, % within target.
--     HSE twin: monthly referrals received / patients treated / % within
--     the target time.
WITH received AS (
    SELECT submitted_month AS month_start, service_type, COUNT(*) AS received
    FROM vw_service_turnaround GROUP BY submitted_month, service_type
),
completed AS (
    SELECT DATEFROMPARTS(YEAR(closed_at), MONTH(closed_at), 1) AS month_start, service_type,
           COUNT(*) AS completed,
           AVG(CAST(within_target AS DECIMAL(5,2))) AS pct_within_target
    FROM vw_service_turnaround
    WHERE closed_at IS NOT NULL
    GROUP BY DATEFROMPARTS(YEAR(closed_at), MONTH(closed_at), 1), service_type
)
SELECT
    COALESCE(r.month_start, c.month_start)   AS month_start,
    COALESCE(r.service_type, c.service_type) AS service_type,
    ISNULL(r.received, 0)                    AS received,
    ISNULL(c.completed, 0)                   AS completed,
    CAST(100 * c.pct_within_target AS DECIMAL(5,1)) AS pct_within_target,
    ISNULL(r.received, 0) - LAG(ISNULL(r.received, 0)) OVER (
        PARTITION BY COALESCE(r.service_type, c.service_type)
        ORDER BY COALESCE(r.month_start, c.month_start))                AS change_vs_last_month
FROM received r
FULL OUTER JOIN completed c
       ON c.month_start = r.month_start AND c.service_type = r.service_type
ORDER BY service_type, month_start;

-- K2. Open backlog by time waiting (the "waiting list" view).
--     HSE twin: NTPF outpatient waiting list by time band (0-3, 3-6 ...
--     months) - here in working-day bands against a 5-day target.
SELECT
    service_type,
    SUM(CASE WHEN working_days_open <= 5                THEN 1 ELSE 0 END) AS [0-5 days],
    SUM(CASE WHEN working_days_open BETWEEN 6 AND 10    THEN 1 ELSE 0 END) AS [6-10 days],
    SUM(CASE WHEN working_days_open BETWEEN 11 AND 20   THEN 1 ELSE 0 END) AS [11-20 days],
    SUM(CASE WHEN working_days_open > 20                THEN 1 ELSE 0 END) AS [over 20 days],
    COUNT(*)                                                                AS total_open
FROM vw_service_turnaround
WHERE closed_at IS NULL AND current_status <> 'Cancelled'
GROUP BY service_type
ORDER BY service_type;

-- K3. Turnaround distribution: average, median and 90th percentile.
--     Median and P90 matter more than the average - a few very late
--     requests pull the average up. HSE twin: median wait, 90th percentile.
SELECT DISTINCT
    service_type,
    COUNT(*)                         OVER (PARTITION BY service_type) AS completed,
    AVG(1.0 * working_days_to_close) OVER (PARTITION BY service_type) AS avg_days,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY working_days_to_close)
                                     OVER (PARTITION BY service_type) AS median_days,
    PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY working_days_to_close)
                                     OVER (PARTITION BY service_type) AS p90_days
FROM vw_service_turnaround
WHERE closed_at IS NOT NULL;
-- PERCENTILE_CONT is a window function in T-SQL, hence DISTINCT.

-- K4. Why requests wait: hold reasons and the extra time they add.
--     HSE twin: reasons for cancellation / DNA (did not attend) analysis.
SELECT
    ISNULL(hold_reason, 'No hold')                     AS hold_reason,
    COUNT(*)                                           AS requests,
    CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,1)) AS pct_of_requests,
    AVG(DATEDIFF(DAY, submitted_at, complete_at) * 1.0) AS avg_days_on_hold
FROM vw_service_turnaround
GROUP BY ISNULL(hold_reason, 'No hold')
ORDER BY requests DESC;

-- K5. Breach list for today's follow-up: open longer than target.
--     HSE twin: "long waiters" list for validation and escalation.
SELECT reference_no, service_type, current_status, hold_reason,
       submitted_at, working_days_open, sla_working_days,
       working_days_open - sla_working_days AS days_over_target
FROM vw_service_turnaround
WHERE closed_at IS NULL
  AND working_days_open > sla_working_days
ORDER BY days_over_target DESC;

-- K6. Feedback: rating by whether the request met the target.
--     HSE twin: patient experience score (e.g. National Care Experience
--     Programme) split by a service measure, to show what drives it.
SELECT
    CASE t.within_target WHEN 1 THEN 'Within target' ELSE 'Late' END AS turnaround,
    COUNT(*)                                       AS responses,
    CAST(AVG(1.0 * f.rating) AS DECIMAL(3,2))      AS avg_rating,
    CAST(100.0 * SUM(CASE WHEN f.rating >= 4 THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1))
                                                   AS pct_satisfied_4_or_5
FROM service_feedback f
JOIN vw_service_turnaround t ON t.request_id = f.request_id
GROUP BY t.within_target;

-- K7. Time spent in each stage (from the status history).
--     Skill: LEAD() to get the next status time.  HSE twin: time from
--     referral to triage, triage to appointment, etc.
WITH steps AS (
    SELECT request_id, status, changed_at,
           LEAD(changed_at) OVER (PARTITION BY request_id ORDER BY changed_at, history_id) AS next_at
    FROM service_status_history
)
SELECT status,
       COUNT(*) AS times_entered,
       CAST(AVG(DATEDIFF(HOUR, changed_at, next_at) / 24.0) AS DECIMAL(6,1)) AS avg_calendar_days_in_stage
FROM steps
WHERE next_at IS NOT NULL
GROUP BY status
ORDER BY MIN(changed_at);
