/* =====================================================================
   REQUEST : ABF-LUMS Thought Leadership Session (American Business Forum,
             24 Oct 2026, at LUMS) - build the alumni invitation list.
             Asked in stages by the Head of Alumni Relations and the Leads:
               25 Sep  ABF list with verified location and email
               12 Oct  top 200 Lahore alumni by position
               20 Oct  top 3,000 Lahore alumni ranked by designation,
                       plus a top-500 sheet for personal invitations
   APPROACH: 1. Keep alumni who are in Lahore now (city, job location or
                LinkedIn location) and can be reached by email.
             2. Give every job title a seniority level with one CASE rule
                (the same 5 levels used in the US/Canada studies).
             3. Rank with ROW_NUMBER (level first, then sector relevance to
                an economic-policy audience, then most recent cohort), and
                cut the list into tiers: top 200 / top 500 / top 3,000.
   QUALITY : One row per person (dual-degree alumni grouped on email).
             Deceased excluded. "Lahore" also matched as "Lahore Cantt" and
             "Greater Lahore". Titles like "Assistant to CEO" are pushed
             down by testing "Assistant" before "CEO".
   RESULT  : Top 3,000 ranked list, top-500 sheet and top-200 shortlist
             delivered; an Alumni Achievement Award winner was added to the
             VIP invites on request.
   SKILLS  : CTE pipeline, CASE ordering traps, ROW_NUMBER, tiering with
             CASE on rank, de-duplication, lookup JOIN.
   HEALTH  : Ranking a population and cutting it into capacity-limited
             tiers - e.g. inviting the highest-priority patients first when
             clinic slots are limited, with the rule written down.
   ===================================================================== */

WITH lahore AS (
    SELECT
        a.roll_number, a.full_name, e.program, e.graduation_year,
        m.current_designation, m.current_company,
        COALESCE(s.sector, 'Not specified') AS sector,
        COALESCE(c.personal_email, c.official_email, c.alternate_email) AS email,
        ROW_NUMBER() OVER (PARTITION BY COALESCE(c.personal_email, a.roll_number)
                           ORDER BY e.graduation_year DESC) AS person_row   -- 1 row per person
    FROM alumni a
    JOIN education e  ON e.roll_number = a.roll_number
    JOIN contact c    ON c.roll_number = a.roll_number
    JOIN employment m ON m.roll_number = a.roll_number
    LEFT JOIN industry_sector_map s ON s.industry = m.industry
    WHERE ISNULL(a.deceased, 'No') <> 'Yes'
      AND (c.city LIKE '%Lahore%' OR m.job_location LIKE '%Lahore%' OR c.linkedin_location LIKE '%Lahore%')
      AND COALESCE(c.personal_email, c.official_email, c.alternate_email) IS NOT NULL
),
levelled AS (
    SELECT *,
        CASE    -- order matters: the first matching line wins
            WHEN current_designation LIKE '%Assistant%' OR current_designation LIKE '%Intern%'
              OR current_designation LIKE '%Trainee%'                               THEN 5
            WHEN current_designation LIKE '%CEO%'      OR current_designation LIKE '%Chief%'
              OR current_designation LIKE '%Founder%'  OR current_designation LIKE '%Owner%'
              OR current_designation LIKE '%Chairman%' OR current_designation LIKE '%Partner%'
              OR current_designation LIKE '%Managing Director%'                     THEN 1
            WHEN current_designation LIKE '%President%' OR current_designation LIKE '%VP%'
              OR current_designation LIKE '%Country Manager%'
              OR current_designation LIKE '%General Manager%'                       THEN 2
            WHEN current_designation LIKE '%Director%' OR current_designation LIKE '%Head%' THEN 3
            WHEN current_designation LIKE '%Manager%'  OR current_designation LIKE '%Lead%' THEN 4
            ELSE 5
        END AS seniority_level
    FROM lahore
    WHERE person_row = 1
),
ranked AS (
    SELECT *,
        ROW_NUMBER() OVER (ORDER BY
            seniority_level,
            CASE WHEN sector IN ('Banking, Finance & Insurance', 'Government, Non-profit & Public Sector',
                                 'Technology & Telecom', 'Consulting & Professional Services')
                 THEN 0 ELSE 1 END,                 -- sectors closest to the session's theme
            graduation_year) AS invite_rank
    FROM levelled
)
SELECT
    invite_rank,
    CASE WHEN invite_rank <= 200 THEN 'A. Top 200 - personal call'
         WHEN invite_rank <= 500 THEN 'B. Top 500 - personal email'
         ELSE                         'C. Top 3,000 - e-invite' END   AS invite_tier,
    CASE seniority_level WHEN 1 THEN '1. CEO / C-suite / Founder / Owner / Partner'
                         WHEN 2 THEN '2. President / VP / GM'
                         WHEN 3 THEN '3. Director / Head'
                         WHEN 4 THEN '4. Manager / Lead'
                         ELSE        '5. Other professional' END     AS seniority,
    full_name, program, graduation_year, current_designation, current_company, sector, email
FROM ranked
WHERE invite_rank <= 3000
ORDER BY invite_rank;

-- Check: how the 3,000 split by tier and level (goes in the cover email).
--   Wrap the query above in a CTE and:
--   SELECT invite_tier, seniority, COUNT(*) FROM ... GROUP BY invite_tier, seniority;
