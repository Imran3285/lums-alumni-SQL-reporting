/* =====================================================================
   Practice session 5 - interview drill: my real requests, retold as
   HSE / NHS questions
   Learned: Nov 2026 · Practice file: Nov 2026
   How to use: read the question, cover the answer, write your own query
   in the Azure Query editor, then compare. Say the "HSE version" out loud
   - that is the sentence for the interview.
   Tables: alumni, education, employment, contact, dim_date,
   industry_sector_map, service_request, service_feedback.
   ===================================================================== */

-- Q1. How many alumni per school, with each school's % of the total?
--     HSE version: "Attendances by hospital group, with % share."
--     Target: 5 schools adding to 22,794.
-- What I learned: SUM(COUNT(*)) OVER () gives the grand total without a
-- second query.
SELECT e.school, COUNT(*) AS alumni,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,1)) AS pct
FROM education e
GROUP BY e.school
ORDER BY alumni DESC;

-- Q2. Class of 2025: how many graduates per program?
--     HSE version: "Discharges this year by specialty."
-- What I learned: filter rows in WHERE, filter groups in HAVING.
SELECT program, COUNT(*) AS graduates
FROM education
WHERE graduation_year = 2025
GROUP BY program
HAVING COUNT(*) >= 10
ORDER BY graduates DESC;

-- Q3. Alumni with no employment record at all.
--     HSE version: "Patients referred but never given an appointment."
-- What I learned: LEFT JOIN + IS NULL (anti-join); an INNER JOIN would hide them.
SELECT COUNT(*) AS no_job_record
FROM alumni a
LEFT JOIN employment m ON m.roll_number = a.roll_number
WHERE m.roll_number IS NULL;

-- Q4. Of alumni WITH a LinkedIn profile, how many have no industry?
--     (Real request, 26 Oct: 2,686 missing industry.)
--     HSE version: "Records with a missing mandatory field - data quality."
-- What I learned: count blanks AND NULLs - NULLIF(x, '') IS NULL catches both.
SELECT COUNT(*) AS missing_industry
FROM contact c
JOIN employment m ON m.roll_number = c.roll_number
WHERE c.linkedin_url IS NOT NULL
  AND NULLIF(m.industry, '') IS NULL;

-- Q5. Top 3 most senior alumni per graduating year (ROW_NUMBER).
--     HSE version: "The 3 longest waiters per specialty."
-- What I learned: PARTITION BY restarts the numbering for each group.
WITH ranked AS (
    SELECT e.graduation_year, a.full_name, m.current_designation,
           ROW_NUMBER() OVER (PARTITION BY e.graduation_year
                              ORDER BY CASE WHEN m.current_designation LIKE '%CEO%'
                                              OR m.current_designation LIKE '%Chief%' THEN 1
                                            WHEN m.current_designation LIKE '%Director%' THEN 2
                                            ELSE 3 END) AS rn
    FROM alumni a
    JOIN education e  ON e.roll_number = a.roll_number
    JOIN employment m ON m.roll_number = a.roll_number
)
SELECT * FROM ranked WHERE rn <= 3 ORDER BY graduation_year, rn;

-- Q6. Alumni count by sector using the lookup table; unmapped industries
--     must show as 'Not specified', not disappear.
--     HSE version: "Map procedure codes to specialty via a reference table."
-- What I learned: LEFT JOIN the lookup + COALESCE, then check what is unmapped.
SELECT COALESCE(s.sector, 'Not specified') AS sector, COUNT(*) AS alumni
FROM employment m
LEFT JOIN industry_sector_map s ON s.industry = m.industry
GROUP BY COALESCE(s.sector, 'Not specified')
ORDER BY alumni DESC;

-- Q7. Graduates per year and the change from the year before.
--     HSE version: "Monthly ED attendances vs previous month."
-- What I learned: LAG() looks one row back inside the ORDER BY.
SELECT graduation_year, COUNT(*) AS graduates,
       COUNT(*) - LAG(COUNT(*)) OVER (ORDER BY graduation_year) AS change
FROM education
GROUP BY graduation_year
ORDER BY graduation_year;

-- Q8. Open Smart Card requests waiting longer than 5 working days.
--     HSE version: "Patients waiting beyond the target time."
-- What I learned: count working days with a calendar table, not DATEDIFF.
SELECT reference_no, working_days_open
FROM vw_service_turnaround
WHERE service_type = 'Smart Card' AND closed_at IS NULL AND working_days_open > 5
ORDER BY working_days_open DESC;

-- Q9. % of requests completed within target, by month.
--     HSE version: "% of patients seen within 12 weeks, monthly."
-- What I learned: AVG of a 1/0 flag is a percentage.
SELECT submitted_month,
       CAST(100 * AVG(CAST(within_target AS DECIMAL(5,2))) AS DECIMAL(5,1)) AS pct_within_target
FROM vw_service_turnaround
WHERE closed_at IS NOT NULL
GROUP BY submitted_month
ORDER BY submitted_month;

-- Q10. Median turnaround per service (not just the average).
--     HSE version: "Median and 90th percentile wait."
-- What I learned: PERCENTILE_CONT is a window function in T-SQL.
SELECT DISTINCT service_type,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY working_days_to_close)
           OVER (PARTITION BY service_type) AS median_days
FROM vw_service_turnaround
WHERE closed_at IS NOT NULL;

-- Q11. Find people who appear twice (two LUMS degrees) using email.
--     HSE version: "Duplicate patient records (same name + DOB) on the PAS."
-- What I learned: GROUP BY the identifier, HAVING COUNT(*) > 1.
SELECT c.personal_email, COUNT(*) AS records
FROM contact c
WHERE c.personal_email IS NOT NULL
GROUP BY c.personal_email
HAVING COUNT(*) > 1
ORDER BY records DESC;

-- Q12. A GDPR-safe extract: no names, no phone, no CNIC - only what the
--     report needs. (vw_alumni_reporting already does this.)
--     HSE version: "Pseudonymised extract for a dashboard."
-- What I learned: share a view, not the tables; data minimisation.
SELECT TOP 20 school, program, graduation_year, industry, country, mobile_masked
FROM vw_alumni_reporting;
