/* =====================================================================
   REQUEST : "How healthy is our alumni database?" (Jul 2026). My own
             analysis for the alumni team, sent with two segmented lists
             (request 22).
   APPROACH: 1. Completeness score per person over five key contact and
                career fields: email, mobile, LinkedIn, company, country.
             2. Headline numbers: total and active alumni, gender split,
                Pakistan vs abroad, LinkedIn coverage.
             3. Records missing 3+ key fields flagged for an enrichment push,
                broken down by cohort so the team knows where to start.
   QUALITY : "Active" = not deceased. Percentages carry their
             denominators. Job data is LinkedIn/self-reported and the email
             said so: fit for planning, not for official statistics.
   RESULT  : Figures sent to the team, from the 21,472-record CRM extract
             (the practice set is a different extract, so re-runs differ): 87.7 % average completeness,
             61 % male / 39 % female, 9,768 in Pakistan vs 8,100 abroad,
             LinkedIn coverage 87.7 %, and 1,680 records missing 3+ key
             fields recommended for enrichment.
   SKILLS  : CROSS APPLY scoring, conditional aggregation, percentages
             with NULLIF, ROLLUP, banding with CASE.
   HEALTH  : A data-quality dashboard: completeness by field and by
             cohort is how NHS/HSE datasets are assessed before use.
   ===================================================================== */

DROP TABLE IF EXISTS #completeness;
SELECT  a.roll_number,
        a.gender,
        a.deceased,
        e.graduation_year,
        c.residence,
        k.has_email, k.has_mobile, k.has_linkedin, k.has_company, k.has_country,
        k.has_email + k.has_mobile + k.has_linkedin + k.has_company + k.has_country AS fields_present
INTO #completeness
FROM dbo.alumni a
JOIN dbo.education e ON e.roll_number = a.roll_number
JOIN dbo.contact   c ON c.roll_number = a.roll_number
LEFT JOIN dbo.employment m ON m.roll_number = a.roll_number
CROSS APPLY (SELECT
    CASE WHEN COALESCE(c.personal_email, c.official_email, c.alternate_email) IS NOT NULL THEN 1 ELSE 0 END AS has_email,
    CASE WHEN COALESCE(c.mobile, c.alternate_mobile) IS NOT NULL THEN 1 ELSE 0 END                         AS has_mobile,
    CASE WHEN c.linkedin_url IS NOT NULL THEN 1 ELSE 0 END                                               AS has_linkedin,
    CASE WHEN COALESCE(m.current_company, m.last_experience_company) IS NOT NULL THEN 1 ELSE 0 END       AS has_company,
    CASE WHEN c.country IS NOT NULL THEN 1 ELSE 0 END                                                    AS has_country) k;

-- 1. Headline numbers
SELECT  COUNT(*)                                                                AS total_alumni,
        SUM(CASE WHEN ISNULL(deceased, N'No') <> N'Yes' THEN 1 ELSE 0 END)      AS active_alumni,
        CAST(100.0 * SUM(CASE WHEN gender = N'Male'   THEN 1 ELSE 0 END) / NULLIF(COUNT(gender), 0) AS DECIMAL(4,1)) AS pct_male,
        CAST(100.0 * SUM(CASE WHEN gender = N'Female' THEN 1 ELSE 0 END) / NULLIF(COUNT(gender), 0) AS DECIMAL(4,1)) AS pct_female,
        SUM(CASE WHEN residence = N'Pakistan' THEN 1 ELSE 0 END)                AS in_pakistan,
        SUM(CASE WHEN residence = N'Abroad'   THEN 1 ELSE 0 END)                AS abroad,
        CAST(100.0 * SUM(has_linkedin) / COUNT(*) AS DECIMAL(4,1))              AS pct_linkedin,
        CAST(100.0 * AVG(fields_present * 1.0) / 5 AS DECIMAL(4,1))             AS avg_completeness_pct,
        SUM(CASE WHEN fields_present <= 2 THEN 1 ELSE 0 END)                    AS missing_3plus_fields
FROM #completeness;

-- 2. Fill rate per field (which field to fix first)
SELECT field, CAST(100.0 * filled / total AS DECIMAL(4,1)) AS fill_pct, total - filled AS missing
FROM (SELECT COUNT(*) AS total, SUM(has_email) AS e, SUM(has_mobile) AS mo, SUM(has_linkedin) AS li,
             SUM(has_company) AS co, SUM(has_country) AS cn FROM #completeness) s
CROSS APPLY (VALUES (N'Email', e), (N'Mobile', mo), (N'LinkedIn', li),
                    (N'Company', co), (N'Country', cn)) v(field, filled)
ORDER BY fill_pct;

-- 3. Enrichment target: records missing 3+ key fields, by decade of graduation
SELECT  COALESCE(CAST(graduation_year / 10 * 10 AS NVARCHAR(4)) + N's', N'All') AS decade,
        COUNT(*)                                                           AS alumni,
        SUM(CASE WHEN fields_present <= 2 THEN 1 ELSE 0 END)               AS missing_3plus,
        CAST(100.0 * SUM(CASE WHEN fields_present <= 2 THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(4,1)) AS pct
FROM #completeness
WHERE ISNULL(deceased, N'No') <> N'Yes'
GROUP BY ROLLUP(graduation_year / 10 * 10)
ORDER BY GROUPING(graduation_year / 10 * 10), graduation_year / 10 * 10;
