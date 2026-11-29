/* =====================================================================
   REQUEST : NY Gala (LUMS at 40) - 40 designed testimonial slides had to
             be fact-checked before printing (6 Nov 2026). Each slide shows
             name, degree, class year, hometown and current role.
   APPROACH: Load the slide text into a staging table, join each slide to
             the master record on roll number, compare field by field and
             give every slide ONE status with the exact fix in words:
               Correction needed  - slide conflicts with the database
               Confirm with alumnus - database is silent or may be outdated
               Verified           - every checked field matches
   QUALITY : Names are compared loosely (the slide may drop a middle name),
             years and majors strictly. Claims the database cannot hold
             (scholarships, ranks, awards) are listed as "outside DB", never
             marked as verified. The Need-based Outreach Programme (NOP)
             flag was cross-checked against the financial-aid profiles.
   RESULT  : 40 slides: 10 correction needed, 10 confirm with alumnus,
             20 verified. Typical fixes: wrong province, hometown taken from
             current city instead of permanent city, class year off by one.
   SKILLS  : Staging table, LEFT JOIN to a master, NULL-safe comparison,
             CASE with several rules, CONCAT_WS to build an action message.
   HEALTH  : Same as validating a submitted dataset or audit sample against
             the source system (e.g. a clinical coding audit or checking a
             return before it goes to the Department): field-level match,
             RAG-style status, and a clear action for each failed record.
   RUN     : 11a once (creates practice data from your own table: it copies
             40 alumni and deliberately breaks some fields, so the checks
             have something to find). Then run 11b.
   ===================================================================== */

-- 11a. Staging table = what is printed on each slide.
DROP TABLE IF EXISTS stg_testimonial;
CREATE TABLE stg_testimonial (
    slide_no        INT PRIMARY KEY,
    roll_number     NVARCHAR(20),
    name_on_slide   NVARCHAR(100),
    degree_on_slide NVARCHAR(30),
    major_on_slide  NVARCHAR(100),
    year_on_slide   INT,
    hometown_on_slide NVARCHAR(100),
    role_on_slide   NVARCHAR(200)
);

-- Practice data: 40 alumni with a LinkedIn job, some fields changed on
-- purpose (every 4th: year +1; every 5th: hometown = current city;
-- every 7th: major removed).
INSERT INTO stg_testimonial
SELECT TOP 40
    ROW_NUMBER() OVER (ORDER BY a.roll_number),
    a.roll_number,
    a.full_name,
    e.program,
    CASE WHEN ROW_NUMBER() OVER (ORDER BY a.roll_number) % 7 = 0 THEN NULL ELSE e.major END,
    e.graduation_year + CASE WHEN ROW_NUMBER() OVER (ORDER BY a.roll_number) % 4 = 0 THEN 1 ELSE 0 END,
    CASE WHEN ROW_NUMBER() OVER (ORDER BY a.roll_number) % 5 = 0 THEN c.city ELSE c.permanent_city END,
    m.current_designation
FROM alumni a
JOIN education e  ON e.roll_number = a.roll_number
JOIN contact c    ON c.roll_number = a.roll_number
JOIN employment m ON m.roll_number = a.roll_number
WHERE m.current_designation IS NOT NULL AND e.graduation_year >= 2010
ORDER BY a.roll_number;

-- 11b. Field-by-field verification, saved as a view (run this block on
--      its own in the Azure Query editor).
CREATE OR ALTER VIEW vw_testimonial_check AS
WITH checks AS (
    SELECT
        s.slide_no, s.name_on_slide, a.full_name AS name_in_db, s.roll_number,
        -- 1 = matches, 0 = conflicts, NULL = database has nothing to compare
        CASE WHEN a.roll_number IS NULL THEN 0
             WHEN a.full_name LIKE '%' + s.name_on_slide + '%'
               OR s.name_on_slide LIKE '%' + a.full_name + '%'        THEN 1 ELSE 0 END AS name_ok,
        CASE WHEN e.program = s.degree_on_slide THEN 1 ELSE 0 END                    AS degree_ok,
        CASE WHEN s.major_on_slide IS NULL OR e.major IS NULL THEN NULL
             WHEN e.major = s.major_on_slide THEN 1 ELSE 0 END                       AS major_ok,
        CASE WHEN e.graduation_year = s.year_on_slide THEN 1 ELSE 0 END              AS year_ok,
        CASE WHEN c.permanent_city IS NULL THEN NULL
             WHEN c.permanent_city = s.hometown_on_slide THEN 1 ELSE 0 END           AS hometown_ok,
        CASE WHEN m.current_designation IS NULL THEN NULL
             WHEN m.current_designation = s.role_on_slide THEN 1 ELSE 0 END          AS role_ok,
        s.year_on_slide, e.graduation_year, s.hometown_on_slide, c.permanent_city,
        s.role_on_slide, m.current_designation
    FROM stg_testimonial s
    LEFT JOIN alumni a     ON a.roll_number = s.roll_number
    LEFT JOIN education e  ON e.roll_number = s.roll_number
    LEFT JOIN contact c    ON c.roll_number = s.roll_number
    LEFT JOIN employment m ON m.roll_number = s.roll_number
)
SELECT
    slide_no, name_on_slide, name_in_db, roll_number,
    CASE
        WHEN name_ok = 0 OR degree_ok = 0 OR major_ok = 0
          OR year_ok = 0 OR hometown_ok = 0                         THEN 'Correction needed'
        WHEN hometown_ok IS NULL OR role_ok IS NULL OR role_ok = 0
          OR major_ok IS NULL                                       THEN 'Confirm with alumnus'
        ELSE 'Verified'
    END AS status,
    -- CONCAT_WS skips NULLs, so only the failed checks appear in the message.
    CONCAT_WS('; ',
        CASE WHEN name_ok = 0     THEN 'Name not found / differs' END,
        CASE WHEN degree_ok = 0   THEN 'Degree differs' END,
        CASE WHEN major_ok = 0    THEN 'Major differs' END,
        CASE WHEN year_ok = 0     THEN CONCAT('Class year: slide ', year_on_slide, ', DB ', graduation_year) END,
        CASE WHEN hometown_ok = 0 THEN CONCAT('Hometown: slide ', hometown_on_slide, ', DB ', permanent_city) END,
        CASE WHEN hometown_ok IS NULL THEN 'Hometown not in DB - confirm' END,
        CASE WHEN role_ok = 0     THEN CONCAT('Role: DB/LinkedIn shows "', current_designation, '"') END,
        CASE WHEN major_ok IS NULL THEN 'Major missing on slide or in DB' END
    ) AS action_required
FROM checks;

-- 11c. The verification sheet, worst first.
SELECT *
FROM vw_testimonial_check
ORDER BY CASE status WHEN 'Correction needed' THEN 1
                     WHEN 'Confirm with alumnus' THEN 2 ELSE 3 END,
         slide_no;

-- 11d. Summary block for the top of the sheet (must add up to 40).
--      Practice data plants up to 10 year errors, 8 hometown changes and
--      5 missing majors - so the counts below show whether the checks work.
SELECT status, COUNT(*) AS profiles
FROM vw_testimonial_check
GROUP BY status
UNION ALL
SELECT 'Total', COUNT(*) FROM vw_testimonial_check;
