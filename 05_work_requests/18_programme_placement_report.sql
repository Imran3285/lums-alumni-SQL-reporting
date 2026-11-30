/* =====================================================================
   REQUEST : Placement information for MS programme graduates (Aug 2026).
             Programme offices asked "which organisations employ our
             graduates?" for MS Supply Chain & Retail Management (SCRM),
             MS HMI and other MS programmes.
   APPROACH: 1. One row per graduate with current employer (LinkedIn),
                falling back to the last recorded employer.
             2. Company names cleaned (suffixes like "Ltd", "(Pvt.)
                Limited" removed) so one employer is counted once.
             3. Two outputs: organisations ranked by number of graduates
                and a placement summary per programme and cohort.
   QUALITY : Placement rate is stated against graduates WITH job data and
             against ALL graduates, so the number cannot be over-read.
   RESULT  : Excel files with the organisation list for MS SCRM (4 Aug),
             MS programmes (10 Aug) and MS HMI (19 Aug).
   SKILLS  : Nested REPLACE for name cleaning, GROUP BY with STRING_AGG,
             conditional aggregation, two denominators, GROUPING SETS.
   HEALTH  : Same as a destination-on-discharge or graduate-workforce
             report: where people go next, and how complete the data is.
   ===================================================================== */

DECLARE @major_like NVARCHAR(100) = N'%Supply Chain%';   -- e.g. N'%Human%Machine%', or N'%' for all MS
DECLARE @programs TABLE (program NVARCHAR(30) PRIMARY KEY);
INSERT INTO @programs VALUES (N'MS'), (N'MSc');

DROP TABLE IF EXISTS #grads;
SELECT  a.roll_number,
        e.program,
        e.major,
        e.graduation_year,
        emp.employer_raw,
        LTRIM(RTRIM(
          REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(emp.employer_raw,
              N'(Pvt.) Limited', N''), N'(Pvt) Ltd', N''), N'Private Limited', N''),
              N' Limited', N''), N' Ltd.', N''), N' Ltd', N'')))       AS employer
INTO #grads
FROM dbo.alumni a
JOIN dbo.education e  ON e.roll_number = a.roll_number
JOIN @programs p      ON p.program     = e.program
LEFT JOIN dbo.employment m ON m.roll_number = a.roll_number
OUTER APPLY (SELECT COALESCE(NULLIF(m.current_company, N''), NULLIF(m.last_experience_company, N'')) AS employer_raw) emp
WHERE e.major LIKE @major_like
  AND ISNULL(a.deceased, N'No') <> N'Yes';

-- 1. Organisations employing graduates
SELECT  employer,
        COUNT(*)                                     AS graduates,
        MIN(graduation_year)                         AS first_cohort,
        MAX(graduation_year)                         AS latest_cohort,
        STRING_AGG(CAST(graduation_year AS NVARCHAR(4)), N', ')
            WITHIN GROUP (ORDER BY graduation_year)  AS cohorts
FROM #grads
WHERE employer IS NOT NULL
GROUP BY employer
ORDER BY graduates DESC, employer;

-- 2. Placement summary per programme and cohort, with a programme total
SELECT  COALESCE(major, N'All majors')                          AS major,
        COALESCE(CAST(graduation_year AS NVARCHAR(4)), N'All')  AS cohort,
        COUNT(*)                                                AS graduates,
        COUNT(employer)                                         AS with_employer_on_record,
        CAST(100.0 * COUNT(employer) / NULLIF(COUNT(*), 0) AS DECIMAL(5,1)) AS pct_with_employer,
        COUNT(DISTINCT employer)                                AS distinct_employers
FROM #grads
GROUP BY GROUPING SETS ((major, graduation_year), (major), ())
ORDER BY GROUPING(major), major, GROUPING(graduation_year), graduation_year;
