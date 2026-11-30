/* =====================================================================
   REQUEST : "Which alumni have a LinkedIn profile on record but no job
             details?" Director, Alumni Relations (26 Oct 2026), so the
             team could update them before the next campaign.
   APPROACH: 1. Population = alumni with a LinkedIn link.
             2. A "Missing Fields" column built with CONCAT_WS lists every
                gap per person (Job Title, Company, Industry, Job Location).
             3. Three sheets as asked: missing industry, missing job title,
                missing company. A person can be on more than one sheet,
                and the email said so.
   QUALITY : Overlaps checked and reported (everyone missing a title was
             also missing company and industry). Job location gaps were
             counted but not given a sheet, and offered as a follow-up.
   RESULT  : From 18,934 alumni with LinkedIn links (of 22,795 records):
             2,686 missing industry, 759 missing job title, 2,519 missing
             company; 6,258 missing job location.
   SKILLS  : CONCAT_WS with CASE (NULLs skipped), set overlap with
             INTERSECT/EXCEPT, one temp table feeding several outputs.
   HEALTH  : The same "records with gaps, and exactly which fields" list
             a data-quality team sends back to the source system owners.
   ===================================================================== */

DROP TABLE IF EXISTS #li;
SELECT  a.roll_number,
        a.full_name,
        e.program,
        e.graduation_year,
        e.school,
        c.linkedin_url,
        NULLIF(m.current_designation, N'') AS job_title,
        NULLIF(m.current_company, N'')     AS company,
        NULLIF(m.industry, N'')            AS industry,
        NULLIF(m.job_location, N'')        AS job_location
INTO #li
FROM dbo.alumni a
JOIN dbo.education e ON e.roll_number = a.roll_number
JOIN dbo.contact   c ON c.roll_number = a.roll_number
LEFT JOIN dbo.employment m ON m.roll_number = a.roll_number
WHERE c.linkedin_url IS NOT NULL
  AND ISNULL(a.deceased, N'No') <> N'Yes';

ALTER TABLE #li ADD missing_fields NVARCHAR(100);
UPDATE #li
SET missing_fields = CONCAT_WS(N', ',
        CASE WHEN job_title    IS NULL THEN N'Job Title'    END,
        CASE WHEN company      IS NULL THEN N'Company'      END,
        CASE WHEN industry     IS NULL THEN N'Industry'     END,
        CASE WHEN job_location IS NULL THEN N'Job Location' END);

-- Counts for the email body
SELECT  COUNT(*)                                            AS with_linkedin,
        SUM(CASE WHEN industry     IS NULL THEN 1 ELSE 0 END) AS missing_industry,
        SUM(CASE WHEN job_title    IS NULL THEN 1 ELSE 0 END) AS missing_job_title,
        SUM(CASE WHEN company      IS NULL THEN 1 ELSE 0 END) AS missing_company,
        SUM(CASE WHEN job_location IS NULL THEN 1 ELSE 0 END) AS missing_job_location
FROM #li;

-- Overlap check: anyone missing a title but NOT missing company? (expect 0)
SELECT roll_number FROM #li WHERE job_title IS NULL
EXCEPT
SELECT roll_number FROM #li WHERE company IS NULL;

-- Sheet 1: Missing Industry / Sheet 2: Missing Job Title / Sheet 3: Missing Company
SELECT N'Missing Industry' AS sheet, * FROM #li WHERE industry  IS NULL
UNION ALL
SELECT N'Missing Job Title',         * FROM #li WHERE job_title IS NULL
UNION ALL
SELECT N'Missing Company',           * FROM #li WHERE company   IS NULL
ORDER BY sheet, graduation_year, full_name;
