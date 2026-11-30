/* =====================================================================
   REQUEST : Segmented lists for engagement and mentorship planning
             (Jul 2026), sent with the database health check (request 20).
             1) High-value alumni: senior roles for donor cultivation,
                speakers, corporate partnerships and advisory boards.
             2) Mentor candidates: an eligible pool for a future programme.
   APPROACH: 1. Career stage from the LinkedIn job title, falling back to
                the last recorded designation: C-Level, Founder/Owner, VP,
                Director, Manager, Professional, Entry.
             2. High-value = C-Level, Founder/Owner, VP or Director,
                sorted by seniority.
             3. Mentor pool = graduated 8+ years ago AND has LinkedIn.
                The email warned this is broad (about half the base) and
                proposed narrowing to Manager and above, shown below.
   QUALITY : Deceased excluded; career stage labelled as LinkedIn/self-
             reported. Founder tested before "Owner" to avoid "Product
             Owner"; "Assistant Director" kept out of Director, but
             "Assistant Professor" is not treated as entry level.
   RESULT  : High_Value_Alumni.xlsx: 3,620 records.
             Mentor_Candidates.xlsx: 10,310 records, with a suggested
             Manager-and-above filter to reach a workable shortlist.
   SKILLS  : Reusable CASE classification in CROSS APPLY, ordered
             categories, YEAR(GETDATE()) arithmetic, funnel counts.
   HEALTH  : Same as building a clinical-lead or mentor register from
             staff records: classify, filter on tenure, then shortlist.
   ===================================================================== */

DECLARE @mentor_min_years INT = 8;

DROP TABLE IF EXISTS #stage;
SELECT  a.roll_number,
        a.full_name,
        e.program,
        e.school,
        e.graduation_year,
        YEAR(GETDATE()) - e.graduation_year                                   AS years_since_graduation,
        t.job_title,
        COALESCE(NULLIF(m.current_company, N''), m.last_experience_company)  AS company,
        m.industry,
        c.country,
        CASE WHEN c.linkedin_url IS NOT NULL THEN 1 ELSE 0 END                AS has_linkedin,
        s.career_stage,
        s.stage_order
INTO #stage
FROM dbo.alumni a
JOIN dbo.education e ON e.roll_number = a.roll_number
JOIN dbo.contact   c ON c.roll_number = a.roll_number
LEFT JOIN dbo.employment m ON m.roll_number = a.roll_number
CROSS APPLY (SELECT COALESCE(NULLIF(m.current_designation, N''), m.last_experience_designation) AS job_title) t
CROSS APPLY (SELECT career_stage, stage_order FROM (VALUES (CASE
        WHEN t.job_title IS NULL                                                       THEN N'Unknown'
        WHEN t.job_title LIKE N'%Assistant%' AND t.job_title NOT LIKE N'%Professor%'
          OR t.job_title LIKE N'%Intern%'
          OR t.job_title LIKE N'%Trainee%' OR t.job_title LIKE N'%Junior%'             THEN N'Entry'
        WHEN t.job_title LIKE N'%CEO%' OR t.job_title LIKE N'%Chief%'
          OR t.job_title LIKE N'%CFO%' OR t.job_title LIKE N'%CTO%'
          OR t.job_title LIKE N'%Chairman%' OR t.job_title LIKE N'%President%'
             AND t.job_title NOT LIKE N'%Vice President%'                              THEN N'C-Level'
        WHEN t.job_title LIKE N'%Founder%'
          OR t.job_title LIKE N'%Owner%' AND t.job_title NOT LIKE N'%Product Owner%'   THEN N'Founder/Owner'
        WHEN t.job_title LIKE N'%Vice President%' OR t.job_title LIKE N'%VP%'
          OR t.job_title LIKE N'%EVP%' OR t.job_title LIKE N'%SVP%'                    THEN N'VP'
        WHEN t.job_title LIKE N'%Director%' OR t.job_title LIKE N'%Head%'              THEN N'Director'
        WHEN t.job_title LIKE N'%Manager%' OR t.job_title LIKE N'%Lead%'               THEN N'Manager'
        ELSE N'Professional' END)) v(career_stage)
    CROSS APPLY (SELECT CASE v.career_stage
        WHEN N'C-Level' THEN 1 WHEN N'Founder/Owner' THEN 2 WHEN N'VP' THEN 3
        WHEN N'Director' THEN 4 WHEN N'Manager' THEN 5 WHEN N'Professional' THEN 6
        WHEN N'Entry' THEN 7 ELSE 9 END AS stage_order) o) s
WHERE ISNULL(a.deceased, N'No') <> N'Yes';

-- Career-stage distribution (for the email)
SELECT career_stage, COUNT(*) AS alumni
FROM #stage
GROUP BY career_stage, stage_order
ORDER BY stage_order;

-- 1. High-value list, most senior first
SELECT  career_stage, full_name, program, graduation_year, job_title, company, industry, country
FROM #stage
WHERE career_stage IN (N'C-Level', N'Founder/Owner', N'VP', N'Director')
ORDER BY stage_order, graduation_year;

-- 2. Mentor pool and the suggested narrowing (funnel)
SELECT  N'1. Graduated ' + CAST(@mentor_min_years AS NVARCHAR(3)) + N'+ years ago' AS step,
        COUNT(*) AS alumni
FROM #stage WHERE years_since_graduation >= @mentor_min_years
UNION ALL
SELECT N'2. ... and has LinkedIn (mentor pool)', COUNT(*)
FROM #stage WHERE years_since_graduation >= @mentor_min_years AND has_linkedin = 1
UNION ALL
SELECT N'3. ... and Manager or above (suggested shortlist)', COUNT(*)
FROM #stage WHERE years_since_graduation >= @mentor_min_years AND has_linkedin = 1 AND stage_order <= 5;
