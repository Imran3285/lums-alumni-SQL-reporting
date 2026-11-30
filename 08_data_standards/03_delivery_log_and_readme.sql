/* =====================================================================
   08 / 03  Delivery log, README tab, and privacy-safe views
   ---------------------------------------------------------------------
   - delivery_log: one row per file sent (who, what, when, rows, version)
   - vw_deliverable_readme: the text for the README tab of each workbook
   - vw_external_match_review: source vs master columns clearly prefixed
   - vw_smartcard_print_queue: print list WITHOUT national ID numbers
   See docs/data_deliverables_review.md (findings 7, 8, 10, 11, 13).
   ===================================================================== */

DROP TABLE IF EXISTS dbo.delivery_log;
CREATE TABLE dbo.delivery_log (
    delivery_id     INT IDENTITY PRIMARY KEY,
    sent_on         DATE          NOT NULL,
    requester_dept  NVARCHAR(60)  NOT NULL,   -- VC Office, Development, Planning (QS), IST …
    topic           NVARCHAR(120) NOT NULL,
    version_no      TINYINT       NOT NULL DEFAULT 1,
    row_count       INT           NOT NULL,
    filters_used    NVARCHAR(400) NULL,
    source_extract  DATE          NOT NULL,   -- date of the master extract used
    has_contact_pii BIT           NOT NULL,
    file_name AS (CONVERT(CHAR(10), sent_on, 23) + N'_' + REPLACE(requester_dept, N' ', N'') + N'_'
                  + REPLACE(topic, N' ', N'-') + N'_v' + RIGHT(N'0' + CAST(version_no AS NVARCHAR(3)), 2)
                  + N'.xlsx')
);

-- illustrative entries (types and sizes match real requests; no personal data)
INSERT INTO dbo.delivery_log (sent_on, requester_dept, topic, version_no, row_count, filters_used, source_extract, has_contact_pii) VALUES
 ('2026-07-30', N'Alumni Team',  N'High value alumni',          1, 3620, N'Director/VP/C-Level/Founder', '2026-07-28', 1),
 ('2026-10-26', N'Director AR',  N'Missing job info',           1, 2686, N'LinkedIn link present, job fields blank', '2026-10-26', 1),
 ('2026-11-24', N'Planning QS',  N'VC award winners OPE data',  2,   76, N'Award years 2018-2025', '2026-11-24', 1),
 ('2026-11-24', N'Development',  N'Sialkot Faisalabad visit',   1,  567, N'Home or permanent city', '2026-11-24', 1);

SELECT file_name, row_count, has_contact_pii FROM dbo.delivery_log ORDER BY sent_on;
GO

-- README tab text for the latest version of each deliverable ----------------
CREATE OR ALTER VIEW dbo.vw_deliverable_readme
AS
SELECT  d.delivery_id,
        d.file_name,
        CONCAT(
          N'Purpose: ', d.topic, N' (requested by ', d.requester_dept, N')', CHAR(10),
          N'Source: alumni master extract of ', CONVERT(CHAR(10), d.source_extract, 23), CHAR(10),
          N'Filters: ', COALESCE(d.filters_used, N'none'), CHAR(10),
          N'Rows: ', d.row_count, CHAR(10),
          N'Notes: blanks mean not on record; job data is from LinkedIn/self-report, not verified.', CHAR(10),
          CASE WHEN d.has_contact_pii = 1
               THEN N'PERSONAL DATA - internal use only. Do not forward outside LUMS.' ELSE N'' END
        ) AS readme_text
FROM dbo.delivery_log d
WHERE d.version_no = (SELECT MAX(version_no) FROM dbo.delivery_log x
                      WHERE x.requester_dept = d.requester_dept AND x.topic = d.topic);
GO

-- External list vs master: prefixed columns + one review flag ---------------
-- stg_external_list = the sheet the requester sent (award list, guest list …)
DROP TABLE IF EXISTS dbo.stg_external_list;
CREATE TABLE dbo.stg_external_list (
    src_row      INT IDENTITY PRIMARY KEY,
    src_name     NVARCHAR(150),
    src_program  NVARCHAR(40),
    src_year     INT,
    src_city     NVARCHAR(100),
    matched_roll NVARCHAR(20),        -- filled by request 06 / 16 matching
    matched_by   NVARCHAR(20)         -- Roll number / Email / Name+Year / Name / Not found
);
GO

CREATE OR ALTER VIEW dbo.vw_external_match_review
AS
SELECT  s.src_row,
        s.src_name, s.src_program, s.src_year, s.src_city,
        s.matched_by,
        a.full_name             AS master_name,
        e.program               AS master_program,
        e.graduation_year       AS master_year,
        dbo.fn_clean_text(c.city) AS master_city,
        CASE
          WHEN s.matched_roll IS NULL                         THEN N'Not found - check spelling / maiden name'
          WHEN a.deceased = N'Yes'                            THEN N'Deceased - identity fields only'
          WHEN s.src_year <> e.graduation_year                THEN N'Grad year differs - please verify'
          WHEN s.matched_by IN (N'Name', N'Name+Year')
               AND a.full_name <> s.src_name                  THEN N'PROBABLE - name differs - please verify'
          ELSE N'OK'
        END AS review_flag
FROM dbo.stg_external_list s
LEFT JOIN dbo.alumni    a ON a.roll_number = s.matched_roll
LEFT JOIN dbo.education e ON e.roll_number = s.matched_roll
LEFT JOIN dbo.contact   c ON c.roll_number = s.matched_roll;
GO

-- Smart Card print queue: request reference instead of national ID ---------
-- service_request is created in 07_service_operations/01_create_service_tables.sql
CREATE OR ALTER VIEW dbo.vw_smartcard_print_queue
AS
SELECT  sr.reference_no,
        a.full_name,
        e.program,
        e.graduation_year,
        sr.complete_at AS ready_since
FROM dbo.service_request sr
JOIN dbo.alumni    a ON a.roll_number = sr.roll_number
JOIN dbo.education e ON e.roll_number = sr.roll_number
WHERE sr.service_type = N'Smart Card'
  AND sr.current_status = N'In printing';
-- Note: no cnic column. The print team looks the ID up in the system by reference_no.
GO

SELECT TOP (10) * FROM dbo.vw_smartcard_print_queue ORDER BY ready_since;
