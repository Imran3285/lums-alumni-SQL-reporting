/* =====================================================================
   REQUEST : Homecoming 2026 - find alumni who could help secure corporate
             sponsorship, and tell the team who to contact first and how
             (Aug 2026, "Alumni Sheet by Sector" / Top alumni - HC
             sponsorship / Priority 1-2-3 lists).
   APPROACH: A transparent points score, built from three ratings:
               Priority (company is a target sponsor?)  High 40 · Medium 20 · Low 0
               Decision maker (from job title)           Yes 20 · Maybe 10 · No 0
               Sponsorship potential (company tier)      Very High 50 · High 35 · Medium 20
             Score = sum (20 to 110). Contact method follows priority:
             High -> personal email + call, Medium -> email + LinkedIn,
             Low -> email. Tracker columns (outreach status, contacted,
             response) start as "Not Started" so the team can update them.
   QUALITY : The score is only as good as the title rule. Reviewing the
             August tracker showed some C-level titles (e.g. "Chief
             Financial Officer", and a misspelt "Chief Execeutive Officer")
             scored as "No" decision maker - the rule now matches '%Chief%'
             and these sit in the High band. Lesson: always read the bottom
             of a ranked list, not only the top.
   RESULT  : Tracker of about 360 alumni scored 20-110 (largest bands:
             20, 80, 95, 110), plus a "top 100" tab for the first calls.
   RUN     : Whole file in one go (the sector list is a variable).
   SKILLS  : Lookup table, CASE scoring, derived columns, NTILE, a ranked
             list with ties handled (DENSE_RANK).
   HEALTH  : This is risk stratification / prioritisation - e.g. ranking
             patients on a waiting list by clinical priority + wait time,
             or targeting a screening invite list. Points must be simple
             enough that a manager can check any row by hand.
   ===================================================================== */

-- 14a. Target sponsors - an EXAMPLE list; edit it for each campaign.
DROP TABLE IF EXISTS target_company;
CREATE TABLE target_company (
    company_pattern NVARCHAR(100) PRIMARY KEY,   -- used with LIKE
    potential       NVARCHAR(20)  NOT NULL        -- Very High / High / Medium
);
INSERT INTO target_company VALUES
    (N'%Mobilink%', N'Very High'), (N'%Jazz%', N'Very High'), (N'%Telenor%', N'Very High'),
    (N'%PTCL%', N'Very High'),     (N'%Engro%', N'Very High'), (N'%Unilever%', N'High'),
    (N'%Nestl%', N'High'),         (N'%HBL%', N'High'),        (N'%Meezan%', N'High'),
    (N'%Systems Limited%', N'High'), (N'%Packages%', N'Medium'), (N'%Interloop%', N'Medium');

-- Sectors that make a company a "Medium" priority even if not on the list.
DECLARE @target_sectors TABLE (sector NVARCHAR(60));
INSERT INTO @target_sectors VALUES (N'Technology & Telecom'), (N'Banking, Finance & Insurance'),
                                   (N'Consumer, Retail, Food & Hospitality');

-- 14b. Score every working alumnus in Pakistan.
WITH base AS (
    SELECT
        a.roll_number, a.full_name, e.program, e.graduation_year, e.school,
        c.city, m.current_company, m.current_designation, s.sector,
        (SELECT TOP 1 t.potential FROM target_company t
          WHERE m.current_company LIKE t.company_pattern
          ORDER BY CASE t.potential WHEN 'Very High' THEN 1 WHEN 'High' THEN 2 ELSE 3 END) AS company_potential
    FROM alumni a
    JOIN education e  ON e.roll_number = a.roll_number
    JOIN contact c    ON c.roll_number = a.roll_number
    JOIN employment m ON m.roll_number = a.roll_number
    LEFT JOIN industry_sector_map s ON s.industry = m.industry
    WHERE ISNULL(a.deceased, 'No') <> 'Yes'
      AND c.residence = 'Pakistan'
      AND m.current_company IS NOT NULL
),
rated AS (
    SELECT *,
        CASE WHEN company_potential IS NOT NULL                        THEN 'High'
             WHEN sector IN (SELECT sector FROM @target_sectors)       THEN 'Medium'
             ELSE 'Low' END                                            AS priority,
        CASE WHEN current_designation LIKE '%Chief%'     OR current_designation LIKE '%CEO%'
               OR current_designation LIKE '%President%' OR current_designation LIKE '%Director%'
               OR current_designation LIKE '%Head%'      OR current_designation LIKE '%Founder%'
               OR current_designation LIKE '%Partner%'   OR current_designation LIKE '%General Manager%'
                                                                       THEN 'Yes'
             WHEN current_designation LIKE '%Manager%'   OR current_designation LIKE '%Lead%'
               OR current_designation LIKE '%Principal%'               THEN 'Maybe'
             ELSE 'No' END                                             AS decision_maker,
        COALESCE(company_potential, 'Medium')                          AS sponsorship_potential
    FROM base
),
scored AS (
    SELECT *,
        CASE priority WHEN 'High' THEN 40 WHEN 'Medium' THEN 20 ELSE 0 END
      + CASE decision_maker WHEN 'Yes' THEN 20 WHEN 'Maybe' THEN 10 ELSE 0 END
      + CASE sponsorship_potential WHEN 'Very High' THEN 50 WHEN 'High' THEN 35 ELSE 20 END
            AS sponsorship_score,
        CASE priority WHEN 'High'   THEN 'Personal email + Call'
                      WHEN 'Medium' THEN 'Email + LinkedIn'
                      ELSE 'Email' END                                 AS recommended_contact
    FROM rated
)
SELECT
    DENSE_RANK() OVER (ORDER BY sponsorship_score DESC) AS score_rank,
    NTILE(3)     OVER (ORDER BY sponsorship_score DESC) AS call_list,   -- 1 = call first
    full_name, program, graduation_year, city, current_company, current_designation,
    priority, decision_maker, sponsorship_potential, sponsorship_score, recommended_contact,
    'Not Started' AS outreach_status, 'No' AS contacted, CAST(NULL AS NVARCHAR(200)) AS response
FROM scored
ORDER BY sponsorship_score DESC, current_company, full_name;

-- 14c. Sense check of the scoring: how many people in each score band,
--      and the titles at the bottom (look for senior titles scored low).
--      Re-run 14b's CTEs with this final SELECT instead:
--      SELECT sponsorship_score, decision_maker, COUNT(*) AS alumni,
--             MIN(current_designation) AS example_title
--      FROM scored GROUP BY sponsorship_score, decision_maker
--      ORDER BY sponsorship_score DESC;
