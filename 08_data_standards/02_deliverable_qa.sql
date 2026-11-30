/* =====================================================================
   08 / 02  QA I run before sending any list
   ---------------------------------------------------------------------
   Checks: duplicates, deceased in outreach lists, invalid phones/emails,
   fill rate per column, and counts that must match the email body.
   Input: #deliverable – the rows about to be exported (example below:
   a city-visit list). Replace the SELECT that fills it for any request.
   ===================================================================== */

DECLARE @city NVARCHAR(100) = N'Faisalabad';

DROP TABLE IF EXISTS #deliverable;
SELECT  a.roll_number,
        a.full_name,
        e.program,
        e.graduation_year,
        dbo.fn_clean_text(em.current_designation) AS job_title,
        dbo.fn_clean_text(em.current_company)     AS company,
        dbo.fn_clean_text(c.city)                 AS home_city,
        dbo.fn_phone_e164(c.mobile)               AS mobile_e164,
        dbo.fn_clean_text(c.personal_email)       AS email,
        dbo.fn_clean_text(c.linkedin_url)         AS linkedin_url,
        a.deceased
INTO #deliverable
FROM dbo.alumni a
JOIN dbo.education e      ON e.roll_number  = a.roll_number
JOIN dbo.contact   c      ON c.roll_number  = a.roll_number
LEFT JOIN dbo.employment em ON em.roll_number = a.roll_number
WHERE c.city = @city OR c.permanent_city = @city;

-- 1. Scorecard: one row, every check ------------------------------------
SELECT  COUNT(*)                                                   AS rows_to_send,
        COUNT(*) - COUNT(DISTINCT roll_number)                     AS duplicate_rolls,
        SUM(CASE WHEN deceased = N'Yes' THEN 1 ELSE 0 END)         AS deceased_rows,      -- must be 0
        SUM(CASE WHEN mobile_e164 IS NULL THEN 1 ELSE 0 END)       AS no_valid_mobile,
        SUM(CASE WHEN email IS NOT NULL
                  AND email NOT LIKE N'%_@_%._%' THEN 1 ELSE 0 END) AS bad_email_format,
        SUM(CASE WHEN email LIKE N'%@gamil.%'
                  OR email LIKE N'%@gmial.%'
                  OR email LIKE N'%@yahoo.co' THEN 1 ELSE 0 END)   AS likely_email_typos
FROM #deliverable;

-- 2. Fill rate per column (drop columns under ~10 % unless requested) ----
SELECT col, filled, total, CAST(100.0 * filled / NULLIF(total,0) AS DECIMAL(5,1)) AS fill_pct
FROM (
    SELECT N'job_title'    AS col, COUNT(job_title)    AS filled, COUNT(*) AS total FROM #deliverable UNION ALL
    SELECT N'company',             COUNT(company),               COUNT(*)          FROM #deliverable UNION ALL
    SELECT N'mobile_e164',         COUNT(mobile_e164),           COUNT(*)          FROM #deliverable UNION ALL
    SELECT N'email',               COUNT(email),                 COUNT(*)          FROM #deliverable UNION ALL
    SELECT N'linkedin_url',        COUNT(linkedin_url),          COUNT(*)          FROM #deliverable
) f
ORDER BY fill_pct;

-- 3. Same mobile or email on two different people (shared family numbers)
SELECT mobile_e164, COUNT(DISTINCT roll_number) AS people
FROM #deliverable
WHERE mobile_e164 IS NOT NULL
GROUP BY mobile_e164
HAVING COUNT(DISTINCT roll_number) > 1;

-- 4. Numbers for the email body (must match the file) -------------------
SELECT  home_city,
        COUNT(*) AS alumni,
        SUM(CASE WHEN job_title IS NOT NULL THEN 1 ELSE 0 END) AS with_current_role
FROM #deliverable
WHERE deceased IS NULL OR deceased <> N'Yes'
GROUP BY ROLLUP(home_city);

-- 5. Final export – outreach-safe, fixed column order --------------------
SELECT  ROW_NUMBER() OVER (ORDER BY graduation_year, full_name) AS [Sr. #],
        dbo.fn_roll_display(roll_number) AS [Roll Number],
        full_name        AS [Full Name],
        program          AS [Program],
        graduation_year  AS [Grad Year],
        job_title        AS [Job Title],
        company          AS [Company],
        home_city        AS [Home City],
        mobile_e164      AS [Mobile (E.164)],
        email            AS [Email],
        linkedin_url     AS [LinkedIn]
FROM #deliverable
WHERE deceased IS NULL OR deceased <> N'Yes';
