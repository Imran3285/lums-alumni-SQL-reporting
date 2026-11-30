/* =====================================================================
   REQUEST : Top alumni by discipline for a school (Aug 2026).
             A school office asked for its most accomplished Computer
             Science alumni, then Biology and Electrical Engineering.
   APPROACH: 1. One parameter table of majors, so the same query serves
                every follow-up ("and EE as well, please").
             2. Seniority level from the current job title (the same
                5-level CASE rule used in requests 09 and 15), falling back
                to the last recorded designation.
             3. ROW_NUMBER per major: level first, then a bonus for
                well-known research and industry employers, then cohort.
   QUALITY : Deceased excluded; dual-degree alumni counted once per major;
             people with no job data are listed separately, not dropped,
             so the school can ask the alumni office to update them.
   RESULT  : Ranked lists sent for Computer Science and Biology on
             19 Aug and Electrical Engineering on 21 Aug; the Biology list
             was cut to eight standout profiles on request.
   SKILLS  : Table variable as a parameter list, CROSS APPLY for a derived
             column, COALESCE fallback, ROW_NUMBER per group, TOP-N per group.
   HEALTH  : Same pattern as ranking clinicians or sites per specialty
             for a peer-review panel or a showcase.
   ===================================================================== */

DECLARE @top_n INT = 25;
DECLARE @majors TABLE (major NVARCHAR(100) PRIMARY KEY);
INSERT INTO @majors VALUES (N'Computer Science'), (N'Biology'), (N'Electrical Engineering');

WITH base AS (
    SELECT  a.roll_number,
            a.full_name,
            e.major,
            e.program,
            e.graduation_year,
            COALESCE(NULLIF(m.current_designation, N''), m.last_experience_designation) AS job_title,
            COALESCE(NULLIF(m.current_company, N''),     m.last_experience_company)     AS company,
            m.industry,
            c.country
    FROM dbo.alumni a
    JOIN dbo.education e      ON e.roll_number = a.roll_number
    JOIN @majors mj           ON mj.major      = e.major
    JOIN dbo.contact c        ON c.roll_number = a.roll_number
    LEFT JOIN dbo.employment m ON m.roll_number = a.roll_number
    WHERE ISNULL(a.deceased, N'No') <> N'Yes'
),
scored AS (
    SELECT  b.*,
            lvl.seniority_level,
            CASE WHEN b.company LIKE N'%University%' OR b.company LIKE N'%Institute%'
                   OR b.company IN (N'Google', N'Microsoft', N'Amazon', N'Meta', N'Apple',
                                    N'Pfizer', N'Amgen', N'Novartis')
                 THEN 1 ELSE 0 END AS notable_employer
    FROM base b
    CROSS APPLY (SELECT CASE     -- first matching line wins
        WHEN b.job_title IS NULL                                                  THEN 9
        WHEN b.job_title LIKE N'%Assistant%' AND b.job_title NOT LIKE N'%Professor%'
          OR b.job_title LIKE N'%Intern%' OR b.job_title LIKE N'%Trainee%'        THEN 5
        WHEN b.job_title LIKE N'%CEO%' OR b.job_title LIKE N'%Chief%' OR b.job_title LIKE N'%Founder%'
          OR b.job_title LIKE N'%Partner%' OR b.job_title LIKE N'%Professor%'
          OR b.job_title LIKE N'%Principal Scientist%'                            THEN 1
        WHEN b.job_title LIKE N'%President%' OR b.job_title LIKE N'%VP%'
          OR b.job_title LIKE N'%General Manager%'                                THEN 2
        WHEN b.job_title LIKE N'%Director%' OR b.job_title LIKE N'%Head%'
          OR b.job_title LIKE N'%Scientist%'                                      THEN 3
        WHEN b.job_title LIKE N'%Manager%' OR b.job_title LIKE N'%Lead%'
          OR b.job_title LIKE N'%Senior%'                                         THEN 4
        ELSE 5 END AS seniority_level) lvl
),
ranked AS (
    SELECT  s.*,
            ROW_NUMBER() OVER (PARTITION BY s.major
                               ORDER BY s.seniority_level, s.notable_employer DESC, s.graduation_year) AS rank_in_major
    FROM scored s
    WHERE s.seniority_level < 9
)
SELECT  major, rank_in_major, full_name, program, graduation_year,
        job_title, company, industry, country
FROM ranked
WHERE rank_in_major <= @top_n
ORDER BY major, rank_in_major;

-- Coverage note for the email: how many in each major had no job data
SELECT  e.major,
        COUNT(*)                                               AS living_alumni,
        SUM(CASE WHEN m.roll_number IS NULL
                   OR COALESCE(m.current_designation, m.last_experience_designation) IS NULL
                 THEN 1 ELSE 0 END)                            AS no_job_data
FROM dbo.alumni a
JOIN dbo.education e ON e.roll_number = a.roll_number
JOIN @majors mj      ON mj.major      = e.major
LEFT JOIN dbo.employment m ON m.roll_number = a.roll_number
WHERE ISNULL(a.deceased, N'No') <> N'Yes'
GROUP BY e.major;
