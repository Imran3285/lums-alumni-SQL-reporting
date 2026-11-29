/* =====================================================================
   REQUEST : LUMS @ 40 - "Direct PhD pathway" story: shortlist 2 men and
             2 women per cohort who went straight from a LUMS bachelor's to
             a PhD abroad (4 Nov 2026). Cohorts: first BSc classes
             (1997-2005) and BS Science & Engineering (2012-2026).
   DEFINITION (agreed and written on the sheet):
             "Direct entry" = PhD started within 1 year of the LUMS
             bachelor's graduation, with no separate master's at ANOTHER
             university in between. A master's earned en route inside the
             PhD programme still counts as direct.
   APPROACH: 1. Read the LinkedIn education fields (most recent and previous
                school, with date ranges) captured in the master sheet.
             2. Pull the PhD start year out of text like "Oct 1998 - Dec 2001".
             3. Compute the gap, apply the exclusion rules, keep a reason
                for every excluded person.
             4. ROW_NUMBER per cohort AND gender -> top 2 of each; ranks 3-4
                become the reserve list.
   QUALITY : Every pick was then checked against a public source (faculty
             page, CV, thesis record) and given a verification status.
             Excluded: grad year in records disagreed with LinkedIn dates;
             PhD listed as "ABD" (not completed); a master's elsewhere in
             between. Gender errors in the source were spotted and listed.
   RESULT  : 8 selected (2 + 2 per cohort), 8 reserves, 3 excluded with
             reasons. Sent to the Lead to verify before it went to the Head.
   SKILLS  : ALTER TABLE, PATINDEX/SUBSTRING text parsing, TRY_CAST, date
             gaps, rule-based exclusion with reasons, ROW_NUMBER with a
             two-column PARTITION BY.
   HEALTH  : This is a pathway / interval measure - "days from referral to
             first treatment", "readmitted within 30 days" - with explicit
             inclusion and exclusion criteria and an audit of exclusions.
   ===================================================================== */

-- 10a. One-off: add the LinkedIn education date columns to the table.
--      (Load them from the master sheet columns linkedinSchoolDateRange,
--       linkedinPreviousSchoolName / Degree / DateRange.)
IF COL_LENGTH('education', 'linkedin_school_date_range') IS NULL
ALTER TABLE education ADD
    linkedin_school_date_range   NVARCHAR(50)  NULL,
    linkedin_prev_school_name    NVARCHAR(200) NULL,
    linkedin_prev_school_degree  NVARCHAR(200) NULL,
    linkedin_prev_school_range   NVARCHAR(50)  NULL;

-- 10b. Save the rules as a view (run this block on its own in the
--      Azure Query editor - CREATE VIEW must be alone in its batch).
CREATE OR ALTER VIEW vw_phd_pathway AS
WITH edu AS (
    SELECT
        a.roll_number, a.full_name, a.gender,
        e.program, e.major, e.school, e.graduation_year,
        CASE WHEN e.program = 'BSc' AND e.graduation_year BETWEEN 1997 AND 2005 THEN '1997-2005 BSc'
             WHEN e.program = 'BS'  AND e.school = 'SBASSE'
                  AND e.graduation_year BETWEEN 2012 AND 2026                  THEN '2012-2026 BS (SSE)'
        END AS cohort,
        -- The PhD can sit in the "most recent" LinkedIn school, or in the
        -- "previous" one when a postdoc was added after it.
        -- Not LIKE '%Ph%D%': that would also catch "MPhil, Development".
        CASE WHEN e.linkedin_school_degree LIKE '%PhD%' OR e.linkedin_school_degree LIKE '%Ph.D%'
               OR e.linkedin_school_degree LIKE '%Doctor of Philosophy%'           THEN 'latest'
             WHEN e.linkedin_prev_school_degree LIKE '%PhD%' OR e.linkedin_prev_school_degree LIKE '%Ph.D%'
               OR e.linkedin_prev_school_degree LIKE '%Doctor of Philosophy%'      THEN 'previous'
        END AS phd_slot,
        e.linkedin_school_degree, e.linkedin_prev_school_name, e.linkedin_prev_school_degree,
        e.linkedin_school_name, e.linkedin_school_date_range, e.linkedin_prev_school_range,
        m.current_designation, m.current_company
    FROM alumni a
    JOIN education e       ON e.roll_number = a.roll_number
    LEFT JOIN employment m ON m.roll_number = a.roll_number
    WHERE ISNULL(a.deceased, 'No') <> 'Yes'
),
slotted AS (
    SELECT *,
        CASE phd_slot WHEN 'latest' THEN linkedin_school_name
                      WHEN 'previous' THEN linkedin_prev_school_name END       AS phd_university,
        CASE phd_slot WHEN 'latest' THEN linkedin_school_date_range
                      WHEN 'previous' THEN linkedin_prev_school_range END      AS phd_dates
    FROM edu
),
gaps AS (
    SELECT *,
        -- first 4-digit year in "Oct 1998 - Dec 2001" or "2003 - 2009"
        TRY_CAST(SUBSTRING(phd_dates, PATINDEX('%[12][0-9][0-9][0-9]%', phd_dates), 4) AS INT)
            AS phd_start_year
    FROM slotted
    WHERE cohort IS NOT NULL AND phd_slot IS NOT NULL
),
judged AS (
    SELECT *,
        phd_start_year - graduation_year AS gap_years,
        CASE
            WHEN phd_start_year IS NULL                          THEN 'Exclude - PhD start date missing'
            WHEN (phd_slot = 'latest'   AND (linkedin_school_degree      LIKE '%ABD%' OR linkedin_school_degree      LIKE '%all but%'))
              OR (phd_slot = 'previous' AND (linkedin_prev_school_degree LIKE '%ABD%' OR linkedin_prev_school_degree LIKE '%all but%'))         THEN 'Exclude - PhD not completed (ABD)'
            WHEN phd_start_year < graduation_year - 1            THEN 'Exclude - dates conflict with records'
            WHEN phd_start_year - graduation_year > 1            THEN 'Exclude - gap over 1 year'
            WHEN phd_slot = 'latest'
             AND linkedin_prev_school_degree LIKE '%Master%'
             AND linkedin_prev_school_name NOT LIKE '%Lahore University%'
             AND linkedin_prev_school_name <> phd_university     THEN 'Exclude - master''s elsewhere first'
            ELSE 'Direct entry'
        END AS decision
    FROM gaps
)
SELECT * FROM judged;

-- 10c. The shortlist: top 2 per cohort and gender, ranks 3-4 as reserves.
WITH ranked AS (
    SELECT *,
        ROW_NUMBER() OVER (PARTITION BY cohort, gender
                           ORDER BY graduation_year, full_name) AS pick_rank
    FROM vw_phd_pathway
    WHERE decision = 'Direct entry'
)
SELECT cohort, gender, pick_rank,
       CASE WHEN pick_rank <= 2 THEN 'Selected' ELSE 'Reserve' END AS list_type,
       full_name, roll_number, program, major, graduation_year,
       phd_university, phd_dates, gap_years,
       current_designation, current_company,
       'Check against a public source before use' AS verification_status
FROM ranked
WHERE pick_rank <= 4
ORDER BY cohort, gender, pick_rank;

-- 10d. Exclusion log: how many were dropped by each rule (the
--      "Excluded & Notes" sheet), then the names for the review.
SELECT cohort, decision, COUNT(*) AS candidates
FROM vw_phd_pathway
GROUP BY cohort, decision
ORDER BY cohort, decision;

SELECT cohort, full_name, roll_number, graduation_year, phd_university, phd_dates, decision
FROM vw_phd_pathway
WHERE decision <> 'Direct entry'
ORDER BY cohort, decision;

-- 10e. Gender values that need a manual look (expect Male / Female / NULL).
SELECT gender, COUNT(*) AS alumni FROM alumni GROUP BY gender;
