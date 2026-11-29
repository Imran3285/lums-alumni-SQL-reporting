/* =====================================================================
   REQUEST : Clean up the "LUMS Alumni Canada" WhatsApp group (6 Nov 2026).
             Members had joined with Pakistani numbers; the group should
             hold Canadian (+1) numbers. A Google Form collected current
             numbers. Task: tell the Head exactly what to do for each person.
   APPROACH: 1. Normalise every phone number to digits with country code
                (+, spaces, dashes removed; 03xx -> 923xx; 00 prefix dropped).
             2. Classify each number by its prefix: 1 = Canada/US (treated
                the same, as agreed), 92 = Pakistan, anything else = other.
             3. Compare three sources - the form, the group member list and
                the master sheet - and give each person ONE action with a
                "what to do" sentence.
   QUALITY : Never remove anyone without a confirmed replacement number.
             People who may already be in the group under a hidden number
             are marked "check first" so nobody is added twice. Group
             members who are not on the form and not in the master sheet go
             to a separate reminder list - contact before removing.
   RESULT  : 95 form responses: Action 1 add new + remove old 35 ·
             Action 2 ask before removing 21 · Action 3 Canadian number found
             in master 4 · Action 4 ask for Canadian number 1 · Action 5
             WhatsApp on non-Canadian number 11 · No action 23.
   SKILLS  : String cleaning (TRANSLATE, REPLACE, LEFT), CASE rules, EXISTS
             and NOT EXISTS across three tables, a decision table in SQL.
   HEALTH  : Patient contact-detail data quality: standardising phone
             numbers before SMS appointment reminders, matching a patient
             list against the PAS, and a "do not remove without
             confirmation" rule - the kind of cleanse done before a
             text-message reminder campaign.
   RUN     : 12a builds practice data from your own Canada alumni. Then 12b-c.
   ===================================================================== */

-- 12a. Staging tables: form responses and current group members.
DROP TABLE IF EXISTS stg_wa_form;
DROP TABLE IF EXISTS stg_wa_group;
CREATE TABLE stg_wa_form  (response_id INT IDENTITY PRIMARY KEY,
                           roll_number NVARCHAR(20), number_given NVARCHAR(30));
CREATE TABLE stg_wa_group (member_number NVARCHAR(30) PRIMARY KEY);

-- Practice data: Canada-based alumni. Odd rows answered the form with their
-- mobile; every 3rd person's alternate mobile is "in the group".
INSERT INTO stg_wa_form (roll_number, number_given)
SELECT TOP 95 c.roll_number, c.mobile
FROM contact c
WHERE c.country = 'Canada' AND c.mobile IS NOT NULL
ORDER BY c.roll_number;

INSERT INTO stg_wa_group (member_number)
SELECT DISTINCT TOP 120 COALESCE(c.alternate_mobile, c.mobile)
FROM contact c
WHERE c.country = 'Canada' AND COALESCE(c.alternate_mobile, c.mobile) IS NOT NULL
ORDER BY COALESCE(c.alternate_mobile, c.mobile);

-- 12b. Decision table.
WITH form AS (
    SELECT f.response_id, f.roll_number,
           -- digits only, then fix the two common local formats
           CASE
               WHEN d.digits LIKE '00%' THEN SUBSTRING(d.digits, 3, 30)
               WHEN d.digits LIKE '03%' THEN '92' + SUBSTRING(d.digits, 2, 30)
               ELSE d.digits
           END AS form_number
    FROM stg_wa_form f
    CROSS APPLY (SELECT REPLACE(TRANSLATE(ISNULL(f.number_given, ''), '+-()./', '      '), ' ', '') AS digits) d
),
master AS (     -- any North American number already on file for the person
    SELECT c.roll_number,
           CASE WHEN c.mobile LIKE '1%'           THEN c.mobile
                WHEN c.alternate_mobile LIKE '1%' THEN c.alternate_mobile END AS master_ca_number,
           c.mobile, c.alternate_mobile
    FROM contact c
),
facts AS (
    SELECT
        f.response_id, a.full_name, f.roll_number, f.form_number,
        CASE WHEN f.form_number LIKE '1%'  THEN 'Canada/US'
             WHEN f.form_number LIKE '92%' THEN 'Pakistan'
             WHEN f.form_number = ''       THEN 'None'
             ELSE 'Other country' END                                AS form_number_type,
        m.master_ca_number,
        -- which of this person's numbers is in the group now?
        (SELECT TOP 1 g.member_number FROM stg_wa_group g
          WHERE g.member_number IN (f.form_number, m.mobile, m.alternate_mobile)
          ORDER BY CASE WHEN g.member_number LIKE '1%' THEN 0 ELSE 1 END)  AS number_in_group
    FROM form f
    LEFT JOIN alumni a ON a.roll_number = f.roll_number
    LEFT JOIN master m ON m.roll_number = f.roll_number
),
decided AS (
    SELECT *,
        CASE
            WHEN number_in_group LIKE '1%'                                   THEN 'No action'
            WHEN number_in_group IS NOT NULL AND form_number_type = 'Canada/US'
             AND number_in_group LIKE '92%'                                  THEN 'Action 1'
            WHEN number_in_group LIKE '92%' AND master_ca_number IS NOT NULL THEN 'Action 3'
            WHEN number_in_group LIKE '92%'                                  THEN 'Action 2'
            WHEN number_in_group IS NOT NULL                                 THEN 'Action 5'
            WHEN form_number_type = 'Canada/US'                              THEN 'Action 1'
            WHEN form_number_type = 'Pakistan'                               THEN 'Action 4'
            ELSE 'Action 5'
        END AS action_code
    FROM facts
)
SELECT
    action_code,
    full_name, roll_number, form_number, number_in_group, master_ca_number,
    CASE action_code
        WHEN 'No action' THEN 'Already in the group with a Canadian number.'
        WHEN 'Action 1'  THEN CASE WHEN number_in_group IS NULL
                                   THEN 'Add the Canadian number. Check first - may already be in the group with a hidden number.'
                                   ELSE 'Add the Canadian number first, then remove the old number.' END
        WHEN 'Action 2'  THEN 'Ask for a Canadian number before removing the Pakistani one.'
        WHEN 'Action 3'  THEN 'Canadian number is in the master sheet: confirm it is on WhatsApp, add it, then remove the old number.'
        WHEN 'Action 4'  THEN 'Not in the group and gave only a Pakistani number: ask for a Canadian number before adding.'
        WHEN 'Action 5'  THEN CASE WHEN form_number_type = 'Canada/US' THEN 'Confirm the Canadian number is on WhatsApp, then add it.'
                                   WHEN form_number_type = 'Pakistan'  THEN 'Ask for a Canadian number.'
                                   ELSE 'Number from another country: remove.' END
    END AS what_to_do
FROM decided
ORDER BY action_code, full_name;

-- 12c. Reminder list: group members not on the form and not in the master
--      sheet. Contact them before removing anyone.
SELECT g.member_number
FROM stg_wa_group g
WHERE g.member_number LIKE '92%'
  AND NOT EXISTS (SELECT 1 FROM stg_wa_form f WHERE f.number_given LIKE '%' + RIGHT(g.member_number, 10))
  AND NOT EXISTS (SELECT 1 FROM contact c
                  WHERE g.member_number IN (c.mobile, c.alternate_mobile));
-- RIGHT(..., 10) compares the last 10 digits, so "+92 300..." on the form
-- still matches "92300..." in the group list.
