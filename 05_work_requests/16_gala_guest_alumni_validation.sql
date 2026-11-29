/* =====================================================================
   REQUEST : LUMS at 40 Gala, New York (20 Nov 2026) - the Development team
             sent the guest list in several rounds (3-20 Nov) and asked:
             "Which of these guests are LUMS alumni, and with what degree
             and year?" Name badges, seating and the VC's welcome needed
             it. The Gala had more than 500 guests.
   APPROACH: Match each guest to the database in order of confidence and
             say which rule matched:
               1. email          (exact)
               2. name + class year given by the guest
               3. name only, and only if exactly ONE alumnus has that name
             Anything else is "Not found in records" or "Several matches -
             check", never a guess. Each round only re-checks new or changed
             guests, so earlier answers stay stable.
   QUALITY : Names compared after trimming and removing "Dr." / "Mr." /
             "Ms."; two alumni with the same name, programme and year are
             reported back as ambiguous. A guest who is a spouse or a friend
             of LUMS is a valid "not alumni" answer, not an error.
   RESULT  : Validated over several rounds (3-20 Nov); in the 12 Nov round,
             3 guests were not found in the records and were flagged.
   SKILLS  : Staging table, tiered record linkage with OUTER APPLY,
             COUNT() OVER for uniqueness, string cleaning, a match-method
             column, incremental (delta) checking.
   HEALTH  : Patient matching / MPI (master patient index) work: link an
             incoming list to the master record by the strongest identifier
             first, never auto-merge on name alone, and flag duplicates.
   RUN     : 16a once (practice guest list built from your own table, with
             some names changed so they will not match). Then 16b.
   ===================================================================== */

-- 16a. Staging table for one round of the guest list.
DROP TABLE IF EXISTS stg_gala_guest;
CREATE TABLE stg_gala_guest (
    guest_id     INT IDENTITY(1,1) PRIMARY KEY,
    round_date   DATE,
    guest_name   NVARCHAR(150),
    guest_email  NVARCHAR(150),
    stated_year  INT NULL           -- class year if the guest gave one
);

-- Practice round: 60 US-based alumni (some without email, some with only
-- a name) + 5 made-up non-alumni guests.
INSERT INTO stg_gala_guest (round_date, guest_name, guest_email, stated_year)
SELECT TOP 60 '2026-11-12',
       CASE WHEN ROW_NUMBER() OVER (ORDER BY a.roll_number) % 6 = 0 THEN 'Dr. ' + a.full_name ELSE a.full_name END,
       CASE WHEN ROW_NUMBER() OVER (ORDER BY a.roll_number) % 3 = 0 THEN NULL ELSE c.personal_email END,
       CASE WHEN ROW_NUMBER() OVER (ORDER BY a.roll_number) % 2 = 0 THEN e.graduation_year END
FROM alumni a
JOIN contact c   ON c.roll_number = a.roll_number
JOIN education e ON e.roll_number = a.roll_number
WHERE c.country = 'United States'
ORDER BY a.roll_number;
INSERT INTO stg_gala_guest (round_date, guest_name) VALUES
('2026-11-12', 'Example Guest One'), ('2026-11-12', 'Example Guest Two'),
('2026-11-12', 'Example Guest Three'), ('2026-11-12', 'Example Guest Four'),
('2026-11-12', 'Example Guest Five');

-- 16b. Tiered matching.
WITH guests AS (
    SELECT g.*,
           LTRIM(RTRIM(REPLACE(REPLACE(REPLACE(g.guest_name, 'Dr. ', ''), 'Mr. ', ''), 'Ms. ', ''))) AS clean_name
    FROM stg_gala_guest g
),
alumni_names AS (
    SELECT a.roll_number, a.full_name, e.program, e.major, e.graduation_year, c.personal_email,
           COUNT(*) OVER (PARTITION BY a.full_name)                     AS same_name_count,
           COUNT(*) OVER (PARTITION BY a.full_name, e.graduation_year)  AS same_name_year_count
    FROM alumni a
    JOIN education e ON e.roll_number = a.roll_number
    JOIN contact c   ON c.roll_number = a.roll_number
)
SELECT
    g.guest_id, g.guest_name,
    COALESCE(m1.roll_number, m2.roll_number, m3.roll_number)            AS roll_number,
    COALESCE(m1.program, m2.program, m3.program)                        AS program,
    COALESCE(m1.major, m2.major, m3.major)                              AS major,
    COALESCE(m1.graduation_year, m2.graduation_year, m3.graduation_year) AS class_year,
    CASE
        WHEN m1.roll_number IS NOT NULL  THEN '1. Alumni - matched on email'
        WHEN m2.roll_number IS NOT NULL  THEN '2. Alumni - matched on name + year'
        WHEN m3.roll_number IS NOT NULL  THEN '3. Alumni - matched on unique name (please confirm)'
        WHEN amb.n > 1                   THEN '4. Several alumni with this name - check'
        ELSE                                  '5. Not found in records'
    END AS match_result
FROM guests g
OUTER APPLY (SELECT TOP 1 * FROM alumni_names x
             WHERE g.guest_email IS NOT NULL AND x.personal_email = g.guest_email) m1
OUTER APPLY (SELECT TOP 1 * FROM alumni_names x
             WHERE m1.roll_number IS NULL AND g.stated_year IS NOT NULL
               AND x.full_name = g.clean_name AND x.graduation_year = g.stated_year
               AND x.same_name_year_count = 1) m2
OUTER APPLY (SELECT TOP 1 * FROM alumni_names x
             WHERE m1.roll_number IS NULL AND m2.roll_number IS NULL
               AND x.full_name = g.clean_name AND x.same_name_count = 1) m3
OUTER APPLY (SELECT COUNT(*) AS n FROM alumni_names x WHERE x.full_name = g.clean_name) amb
ORDER BY match_result, g.guest_name;

-- 16c. Round summary for the reply email (must add up to the guest count):
--   wrap 16b in a CTE, then SELECT match_result, COUNT(*) ... GROUP BY match_result.
-- Next round: load only new or changed guests (compare on name + email with
-- the previous round, e.g. EXCEPT), so earlier answers are not re-sent.
