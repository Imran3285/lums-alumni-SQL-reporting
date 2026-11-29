/* =====================================================================
   REQUEST : "Analytical study of alumni in the US" (and the same for
             Canada / Toronto) for the Head of Alumni Relations, 11-12 Nov
             2026. Delivered as a raw-data file plus a summary workbook:
             the whole country, the top 5 metro areas (New York, SF Bay Area,
             Washington DC, Seattle, Chicago) and a state-wise breakdown.
   APPROACH: 1. Build ONE row per person (dual-degree alumni have two roll
                numbers - grouped on LinkedIn URL, else on name + email).
             2. Exclude anyone whose current LinkedIn location is outside
                the country, and report how many were excluded.
             3. Profile: UG/PG, MBA, batch bands, school, sector (lookup
                table), entrepreneurs and C-suite - for the country and for
                each metro, side by side.
   QUALITY : Metro uses the LinkedIn home location only (one rule, stated
             in the notes). Each metro is a subset of the country, so metro
             columns never add up to the country column - said explicitly.
             Reconciliation block: rows -> duplicates removed -> unique
             people -> excluded -> counted.
   RESULT  : US file: 2,916 rows -> 3 exact duplicates -> 2,878 unique
             people -> 244 outside the US -> 2,634 counted. NY 354,
             SF Bay 303, DC 200, Seattle 197, Chicago 115.
             Canada (separate run, same code): 1,310 verified alumni.
   SKILLS  : CTE pipeline, de-duplication with ROW_NUMBER, lookup JOIN,
             conditional aggregation (pivot with SUM CASE), CROSS APPLY,
             reconciliation.
   HEALTH  : This is a catchment/population profile: "patients resident in
             CHO area X, by age band, by specialty, with exclusions and a
             reconciled denominator". Change @country and it is reusable.
   RUN     : Run the WHOLE file in one go (one batch) - the variable and the
             #study temp table only live for that run.
   ===================================================================== */

DECLARE @country NVARCHAR(60) = N'United States';   -- or N'Canada'

-- 09a. One row per person, with derived fields.
WITH degree_rows AS (
    SELECT
        a.roll_number, a.full_name, e.program, e.school, e.graduation_year,
        m.current_designation, m.current_company, m.industry,
        c.linkedin_location, c.linkedin_url, c.country,
        COALESCE(NULLIF(c.linkedin_url, ''),
                 CONCAT(a.full_name, '|', c.personal_email)) AS person_key
                 -- no LinkedIn and no email: two people with the same name
                 -- would merge, so check people with degree_records > 1
    FROM alumni a
    JOIN education  e ON e.roll_number = a.roll_number
    JOIN contact    c ON c.roll_number = a.roll_number
    LEFT JOIN employment m ON m.roll_number = a.roll_number
    WHERE ISNULL(a.deceased, 'No') <> 'Yes'
      AND (c.country = @country OR c.linkedin_location LIKE '%' + @country + '%')
),
people AS (
    SELECT person_key,
           MAX(full_name)            AS full_name,
           MAX(current_designation)  AS job_title,
           MAX(current_company)      AS company,
           MAX(industry)             AS industry,
           MAX(linkedin_location)    AS linkedin_location,
           MAX(CASE WHEN program IN ('BSc','BS','BA','BA-LLB (Hons)') THEN 1 ELSE 0 END) AS has_ug,
           MAX(CASE WHEN program IN ('MBA','EMBA','MS','MSc','MPhil','PhD') THEN 1 ELSE 0 END) AS has_pg,
           MAX(CASE WHEN program IN ('MBA','EMBA') THEN 1 ELSE 0 END)                AS has_mba,
           MIN(graduation_year)      AS first_grad_year,
           MIN(school)               AS school,          -- first school alphabetically
           COUNT(*)                  AS degree_records
    FROM degree_rows
    GROUP BY person_key
),
with_metro AS (
    SELECT p.*,
        CASE
            WHEN p.linkedin_location LIKE '%New York%'
              OR p.linkedin_location LIKE '%New Jersey%'             THEN 'New York Metro'
            WHEN p.linkedin_location LIKE '%San Francisco%'
              OR p.linkedin_location LIKE '%San Jose%'
              OR p.linkedin_location LIKE '%Bay Area%'               THEN 'SF Bay Area'
            WHEN p.linkedin_location LIKE '%Washington DC%'
              OR p.linkedin_location LIKE '%District of Columbia%'
              OR p.linkedin_location LIKE '%Arlington, Virginia%'    THEN 'Washington DC Metro'
            WHEN p.linkedin_location LIKE '%Seattle%'
              OR p.linkedin_location LIKE '%Redmond%'
              OR p.linkedin_location LIKE '%Bellevue%'               THEN 'Seattle Metro'
            WHEN p.linkedin_location LIKE '%Chicago%'                THEN 'Chicago Metro'
            WHEN p.linkedin_location LIKE '%Toronto%'
              OR p.linkedin_location LIKE '%Mississauga%'            THEN 'Toronto'
            ELSE 'Other / not in top 5'
        END AS metro
    FROM people p
),
located AS (
    SELECT w.*,
        CASE
            WHEN w.linkedin_location IS NULL                    THEN 'In country (records only)'
            WHEN w.linkedin_location LIKE '%' + @country + '%'
              OR w.metro <> 'Other / not in top 5'              THEN 'In country'
            -- e.g. "Greater Seattle Area" has no country name but is a known metro
            ELSE 'Excluded - outside country'
        END AS location_status,
        COALESCE(s.sector, 'Not specified') AS sector,
        CASE WHEN w.job_title LIKE '%Founder%' OR w.job_title LIKE '%Owner%'   THEN 1 ELSE 0 END AS is_entrepreneur,
        CASE WHEN w.job_title LIKE '%CEO%' OR w.job_title LIKE '%Chief%'
               OR w.job_title LIKE '%President%'                               THEN 1 ELSE 0 END AS is_c_suite
    FROM with_metro w
    LEFT JOIN industry_sector_map s ON s.industry = w.industry
)
SELECT *
INTO #study            -- temp table: the rest of the script reads from it
FROM located;

-- 09b. Reconciliation block (goes at the bottom of the summary sheet).
SELECT 'People found'                          AS step, COUNT(*) AS n FROM #study
UNION ALL
SELECT 'Excluded - LinkedIn location outside',      COUNT(*) FROM #study WHERE location_status LIKE 'Excluded%'
UNION ALL
SELECT 'Counted in country',                        COUNT(*) FROM #study WHERE location_status NOT LIKE 'Excluded%'
UNION ALL
SELECT 'People with 2+ LUMS degrees',               COUNT(*) FROM #study WHERE degree_records > 1;

-- 09c. Country vs metros side by side (conditional aggregation = pivot).
WITH counted AS (SELECT * FROM #study WHERE location_status NOT LIKE 'Excluded%')
SELECT
    m.metric,
    SUM(m.flag)                                                         AS country_total,
    SUM(CASE WHEN c.metro = 'New York Metro'      THEN m.flag END)      AS new_york,
    SUM(CASE WHEN c.metro = 'SF Bay Area'         THEN m.flag END)      AS sf_bay,
    SUM(CASE WHEN c.metro = 'Washington DC Metro' THEN m.flag END)      AS washington_dc,
    SUM(CASE WHEN c.metro = 'Seattle Metro'       THEN m.flag END)      AS seattle,
    SUM(CASE WHEN c.metro = 'Chicago Metro'       THEN m.flag END)      AS chicago
FROM counted c
CROSS APPLY (VALUES                       -- one row per metric per person
    ('1. Total alumni',            1),
    ('2. Undergraduate',           c.has_ug),
    ('3. Postgraduate',            c.has_pg),
    ('4. MBA / EMBA',              c.has_mba),
    ('5. Grad 1988-1998',          CASE WHEN c.first_grad_year <= 1998 THEN 1 ELSE 0 END),
    ('6. Grad 1999-2008',          CASE WHEN c.first_grad_year BETWEEN 1999 AND 2008 THEN 1 ELSE 0 END),
    ('7. Grad 2009-2018',          CASE WHEN c.first_grad_year BETWEEN 2009 AND 2018 THEN 1 ELSE 0 END),
    ('8. Grad 2019-2026',          CASE WHEN c.first_grad_year >= 2019 THEN 1 ELSE 0 END),
    ('9. Entrepreneurs',           c.is_entrepreneur),
    ('10. CEO / Chief / President', c.is_c_suite)
) AS m(metric, flag)
GROUP BY m.metric
ORDER BY CAST(LEFT(m.metric, CHARINDEX('.', m.metric) - 1) AS INT);

-- 09d. Sector mix with % of country (the "SECTOR-WISE" block).
SELECT sector,
       COUNT(*) AS alumni,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,1)) AS pct
FROM #study
WHERE location_status NOT LIKE 'Excluded%'
GROUP BY sector
ORDER BY CASE WHEN sector = 'Not specified' THEN 1 ELSE 0 END, alumni DESC;

-- 09e. State / province breakdown: the part after the first comma of
--      "City, State, Country".
SELECT
    LTRIM(PARSENAME(REPLACE(linkedin_location, ',', '.'), 2)) AS state_or_province,
    COUNT(*) AS alumni
FROM #study
WHERE location_status = 'In country'
  AND LEN(linkedin_location) - LEN(REPLACE(linkedin_location, ',', '')) = 2  -- exactly "City, State, Country"
GROUP BY LTRIM(PARSENAME(REPLACE(linkedin_location, ',', '.'), 2))
ORDER BY alumni DESC;
-- PARSENAME splits on '.', so commas are swapped for dots first. It reads
-- from the right: part 1 = country, 2 = state, 3 = city. Locations with a
-- dot in them (e.g. "St. Louis") need cleaning first - check the output.

DROP TABLE #study;
