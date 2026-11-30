/* =====================================================================
   REQUEST : International outreach (Aug 2026): alumni in Kenya,
             Bangladesh, Sri Lanka and Azerbaijan.
   APPROACH: 1. Countries passed in a table variable with the spellings
                and city names seen in the data (e.g. "Dhaka" with no
                country, "Ceylon", "Baku").
             2. Each person matched on four fields: home country, home
                city, job location and LinkedIn location. The field that
                matched is kept as evidence.
             3. One row per person, choosing the strongest evidence
                (home address beats job location beats LinkedIn).
   QUALITY : Patterns tested against real values before use (city names
             can belong to more than one country). Deceased excluded.
   RESULT  : File with the four countries sent on 4 Aug 2026.
   SKILLS  : Parameter table with aliases, JOIN on LIKE patterns,
             evidence ranking with ROW_NUMBER, PIVOT-style summary.
   HEALTH  : Same as finding a patient cohort when address fields are
             incomplete and must be combined with a confidence label.
   ===================================================================== */

DECLARE @targets TABLE (country NVARCHAR(60), pattern NVARCHAR(60));
INSERT INTO @targets VALUES
 (N'Kenya',      N'%Kenya%'),      (N'Kenya',      N'%Nairobi%'),   (N'Kenya',      N'%Mombasa%'),
 (N'Bangladesh', N'%Bangladesh%'), (N'Bangladesh', N'%Dhaka%'),     (N'Bangladesh', N'%Chittagong%'),
 (N'Sri Lanka',  N'%Sri Lanka%'),  (N'Sri Lanka',  N'%Colombo%'),   (N'Sri Lanka',  N'%Ceylon%'),
 (N'Azerbaijan', N'%Azerbaijan%'), (N'Azerbaijan', N'%Baku%');

WITH evidence AS (
    SELECT  a.roll_number, t.country, f.source, f.strength
    FROM dbo.alumni a
    JOIN dbo.contact c ON c.roll_number = a.roll_number
    LEFT JOIN dbo.employment m ON m.roll_number = a.roll_number
    CROSS APPLY (VALUES
        (N'Home country',      1, c.country),
        (N'Home city',         2, c.city),
        (N'Job location',      3, m.job_location),
        (N'LinkedIn location', 4, c.linkedin_location)) f(source, strength, value)
    JOIN @targets t ON f.value LIKE t.pattern
    WHERE ISNULL(a.deceased, N'No') <> N'Yes'
),
best AS (
    SELECT  *, ROW_NUMBER() OVER (PARTITION BY roll_number ORDER BY strength) AS rn
    FROM evidence
)
SELECT  b.country,
        a.full_name,
        e.program,
        e.graduation_year,
        COALESCE(m.current_designation, m.last_experience_designation) AS job_title,
        COALESCE(m.current_company,     m.last_experience_company)     AS company,
        b.source                                                       AS matched_on,
        CASE WHEN b.strength <= 2 THEN N'High' ELSE N'Check' END       AS confidence
INTO #outreach
FROM best b
JOIN dbo.alumni a    ON a.roll_number = b.roll_number
JOIN dbo.education e ON e.roll_number = b.roll_number
LEFT JOIN dbo.employment m ON m.roll_number = b.roll_number
WHERE b.rn = 1;

-- The list, grouped by country
SELECT * FROM #outreach ORDER BY country, confidence, graduation_year;

-- Summary for the email body
SELECT  country,
        COUNT(*)                                              AS alumni,
        SUM(CASE WHEN confidence = N'High' THEN 1 ELSE 0 END) AS high_confidence
FROM #outreach
GROUP BY ROLLUP(country);

DROP TABLE #outreach;
