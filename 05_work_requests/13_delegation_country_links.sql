/* =====================================================================
   REQUEST : French Ambassador's visit to LUMS (27 Oct 2026) - "Which alumni
             studied or work in France?" for the VC's presentation. Same
             pattern was reused for the Austria and Japan delegations.
   APPROACH: A person can be linked to a country in four ways, so each is a
             separate test and the output says which link(s) were found:
               1. lives there now        (contact.country / LinkedIn location)
               2. works there            (job location)
               3. studied there          (other / LinkedIn school name)
               4. works for a company from that country, anywhere
             People living there are split into "studying or interning" and
             "working", because the delegation cares about both.
   QUALITY : No school-country field exists, so universities are matched
             by name from a short list kept at the top of the script - easy
             to review and extend. Every row shows its evidence.
   RESULT  : 49 alumni living in France, of whom 6 studying or interning;
             more added who studied in France or work for French companies
             (e.g. INSEAD graduates, L'Oreal, TotalEnergies, Societe Generale).
   SKILLS  : Table variables as editable lists, EXISTS, OR across tables,
             CONCAT_WS to show the evidence, CASE classification.
   HEALTH  : "Which patients have any contact with service X?" - a patient
             can be linked through several sources (GP, A&E, outpatients),
             so test each and keep the evidence column for audit.
   RUN     : Whole file in one go (the lists are variables).
   ===================================================================== */

DECLARE @country NVARCHAR(60) = N'France';

DECLARE @schools TABLE (pattern NVARCHAR(100));   -- universities in @country
INSERT INTO @schools VALUES (N'%INSEAD%'), (N'%HEC Paris%'), (N'%Sciences Po%'),
    (N'%Sorbonne%'), (N'%ESSEC%'), (N'%Ecole Polytechnique%'), (N'%Paris-Saclay%'),
    (N'%Grenoble%'), (N'%Toulouse%'), (N'%EDHEC%'), (N'%ESCP%'), (N'%Paris%');

DECLARE @companies TABLE (pattern NVARCHAR(100)); -- companies from @country
INSERT INTO @companies VALUES (N'%L''Or_al%'), (N'%TotalEnergies%'), (N'%Total Parco%'),
    (N'%Societe Generale%'), (N'%BNP Paribas%'), (N'%AXA%'), (N'%Sanofi%'),
    (N'%Schneider Electric%'), (N'%Capgemini%'), (N'%Danone%'), (N'%Orange%'), (N'%Lafarge%');
-- '_' in L'Or_al matches one character, so "L'Oreal" and "L'Oréal" both hit.

WITH links AS (
    SELECT
        a.roll_number, a.full_name, e.program, e.graduation_year,
        m.current_designation, m.current_company,
        CASE WHEN c.country = @country OR c.linkedin_location LIKE '%' + @country + '%'
             THEN 1 ELSE 0 END                                              AS lives_there,
        CASE WHEN m.job_location LIKE '%' + @country + '%' THEN 1 ELSE 0 END AS works_there,
        CASE WHEN EXISTS (SELECT 1 FROM @schools s
                          WHERE e.other_institution    LIKE s.pattern
                             OR e.linkedin_school_name LIKE s.pattern) THEN 1 ELSE 0 END AS studied_there,
        CASE WHEN EXISTS (SELECT 1 FROM @companies k
                          WHERE m.current_company LIKE k.pattern)      THEN 1 ELSE 0 END AS country_company
    FROM alumni a
    JOIN education e       ON e.roll_number = a.roll_number
    JOIN contact c         ON c.roll_number = a.roll_number
    LEFT JOIN employment m ON m.roll_number = a.roll_number
    WHERE ISNULL(a.deceased, 'No') <> 'Yes'
)
SELECT
    full_name, program, graduation_year, current_designation, current_company,
    CASE
        WHEN lives_there = 1 AND (current_designation LIKE '%Student%'
                               OR current_designation LIKE '%Intern%'
                               OR current_designation LIKE '%PhD Candidate%')   THEN '1. In country - studying / interning'
        WHEN lives_there = 1 OR works_there = 1                                 THEN '2. In country - working'
        WHEN studied_there = 1                                                  THEN '3. Studied there, now elsewhere'
        ELSE                                                                         '4. Works for a company from there'
    END AS link_group,
    CONCAT_WS(', ',
        CASE WHEN lives_there = 1     THEN 'lives there' END,
        CASE WHEN works_there = 1     THEN 'job location' END,
        CASE WHEN studied_there = 1   THEN 'studied there' END,
        CASE WHEN country_company = 1 THEN 'company from there' END) AS evidence
FROM links
WHERE lives_there = 1 OR works_there = 1 OR studied_there = 1 OR country_company = 1
ORDER BY link_group, graduation_year;
-- Watch for false positives and remove them from the lists: '%Paris%' also
-- matches "Paris, Texas"; '%Orange%' matches "Orange County"; '%AXA%' can
-- match inside other names. That review is part of the job.
