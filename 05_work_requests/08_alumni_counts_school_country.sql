/* =====================================================================
   REQUEST : Head of Alumni Relations - "How many alumni do we have, by
             school and by current country?" (12 Nov 2026). Answer sent the
             same day as two small tables in the email body.
   APPROACH: One GROUP BY per table. Countries below the top 10 are folded
             into one "Other countries (n)" row so the table fits in an email,
             and both tables must add up to the same grand total.
   QUALITY : Country text is not clean ("UNITED STATES", "United States",
             "USA"), so it is standardised before counting. Blank country is
             reported as its own row, never dropped - otherwise the total
             would not reconcile.
   RESULT  : 22,794 alumni. SDSB 7,928 · MGSHSS 7,424 · SBASSE 6,266 ·
             SAHSOL 777 · SOE 375. Pakistan 11,065 · USA 2,612 ·
             Canada 1,200 · UAE 1,103 · UK 1,027 · 63 other countries 806.
   SKILLS  : GROUP BY, UNION ALL total row, CASE, window COUNT/ROW_NUMBER, reconciliation.
   HEALTH  : Same shape as "activity by hospital group / by county of
             residence" with a reconciled total - the first table in most
             HSE/NHS monthly performance packs.
   ===================================================================== */

-- 08a. School-wise, with share of total and a total row.
WITH by_school AS (
    SELECT COALESCE(e.school, 'Not recorded') AS school, COUNT(*) AS alumni
    FROM alumni AS a
    JOIN education AS e ON e.roll_number = a.roll_number
    GROUP BY COALESCE(e.school, 'Not recorded')
)
SELECT school, alumni,
       CAST(100.0 * alumni / SUM(alumni) OVER () AS DECIMAL(5,1)) AS pct,
       1 AS sort_key
FROM by_school
UNION ALL
SELECT 'Total', SUM(alumni), 100.0, 2 FROM by_school
ORDER BY sort_key, alumni DESC;
-- Alternative: GROUP BY ROLLUP (e.school) adds the total row for you,
-- but then the % column needs care (the total row is inside SUM() OVER ()).

-- 08b. Country-wise: standardise, rank, then fold the tail into "Other".
WITH clean AS (
    SELECT
        CASE
            WHEN c.country IS NULL OR LTRIM(RTRIM(c.country)) = ''     THEN 'Not recorded'
            WHEN c.country IN ('USA', 'US', 'United States of America') THEN 'United States'
            WHEN c.country IN ('UK', 'Great Britain', 'England')        THEN 'United Kingdom'
            WHEN c.country IN ('UAE')                                   THEN 'United Arab Emirates'
            ELSE LTRIM(RTRIM(c.country))
        END AS country
    FROM contact AS c
),
counted AS (
    SELECT country, COUNT(*) AS alumni,
           ROW_NUMBER() OVER (ORDER BY COUNT(*) DESC) AS rn
    FROM clean
    GROUP BY country
),
folded AS (
    SELECT
        CASE WHEN rn <= 10 OR country = 'Not recorded' THEN country
             ELSE 'Other countries' END AS country_group,
        alumni, country
    FROM counted
)
SELECT
    CASE WHEN country_group = 'Other countries'
         THEN CONCAT('Other countries (', COUNT(*), ')') ELSE country_group END AS country,
    SUM(alumni) AS alumni
FROM folded
GROUP BY country_group
ORDER BY CASE country_group WHEN 'Other countries' THEN 2 WHEN 'Not recorded' THEN 3 ELSE 1 END,
         SUM(alumni) DESC;
-- Note: Azure's default collation is case-insensitive, so "UNITED STATES"
-- and "United States" already group together. Spelling variants (USA, UK)
-- do not - check the output for any country that appears twice and add it
-- to the CASE list. That is the real-world cleaning step.

-- 08c. Reconciliation: both tables must equal the alumni count.
SELECT
    (SELECT COUNT(*) FROM alumni)    AS alumni_rows,
    (SELECT COUNT(*) FROM education) AS school_table_total,
    (SELECT COUNT(*) FROM contact)   AS country_table_total;
