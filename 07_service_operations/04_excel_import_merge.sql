/* =====================================================================
   EXCEL BULK UPDATE - PREVIEW, CONFIRM, APPLY, LOG
   Section 7 of the LUMS Connect Requirements Specification I wrote for IST
   (Oct 2026) sets the rules for updating alumni records from an Excel file:
     1. match on the unique ID (roll number) - never create a second record
     2. show a preview: new records, changed fields, unchanged, problems
     3. apply only after an authorised person confirms
     4. a BLANK cell means "keep the existing value", never "erase it"
     5. keep an import log: who, when, file, counts, errors, status
   This script is those rules in T-SQL, for the employment table.
   Healthcare link: the same pattern as loading a monthly extract into a
   data warehouse (staging -> validation -> MERGE -> load log), which HSE
   data roles describe as "data pipelines and transformations".
   Run blocks in order. Load the Excel sheet into stg_employment_upload
   with the Azure Data Studio / SSMS "Import Flat File" wizard (save as CSV).
   ===================================================================== */

-- I1. Staging table (same columns as the upload template) and import log.
DROP TABLE IF EXISTS stg_employment_upload;
CREATE TABLE stg_employment_upload (
    row_no              INT IDENTITY(1,1) PRIMARY KEY,
    roll_number         NVARCHAR(20),
    current_designation NVARCHAR(200),
    current_company     NVARCHAR(200),
    industry            NVARCHAR(100),
    job_location        NVARCHAR(200)
);

IF OBJECT_ID('import_log') IS NULL
CREATE TABLE import_log (
    import_id      INT IDENTITY(1,1) PRIMARY KEY,
    file_name      NVARCHAR(200) NOT NULL,
    uploaded_by    NVARCHAR(100) NOT NULL DEFAULT SUSER_SNAME(),
    started_at     DATETIME2(0)  NOT NULL DEFAULT SYSDATETIME(),
    rows_in_file   INT, rows_updated INT, rows_inserted INT,
    rows_unchanged INT, rows_rejected INT,
    status         NVARCHAR(20)
);

-- Practice upload (this WILL change your practice employment table when
-- @confirmed = 1 - use the practice database, never the live one):
-- 5 real roll numbers with a new job title, one with a
-- blank title (must NOT erase), one unknown roll number (must be rejected).
INSERT INTO stg_employment_upload (roll_number, current_designation, current_company, industry, job_location)
SELECT TOP 5 roll_number, CONCAT('Senior ', current_designation), current_company, industry, NULL
FROM employment WHERE current_designation IS NOT NULL ORDER BY roll_number;
INSERT INTO stg_employment_upload (roll_number, current_designation, current_company)
SELECT TOP 1 roll_number, '', 'Updated Company Ltd' FROM employment ORDER BY roll_number DESC;
INSERT INTO stg_employment_upload (roll_number, current_designation) VALUES ('NOT-A-ROLL', 'Manager');

-- I2. Validation: rows that cannot be applied, with the reason.
SELECT s.row_no, s.roll_number,
       CASE WHEN s.roll_number IS NULL OR LTRIM(s.roll_number) = '' THEN 'Missing roll number'
            WHEN a.roll_number IS NULL                              THEN 'Roll number not in database'
            WHEN d.dup_count > 1                                    THEN 'Roll number repeated in file'
       END AS problem
FROM stg_employment_upload s
LEFT JOIN alumni a ON a.roll_number = s.roll_number
CROSS APPLY (SELECT COUNT(*) AS dup_count FROM stg_employment_upload s2
             WHERE s2.roll_number = s.roll_number) d
WHERE s.roll_number IS NULL OR LTRIM(s.roll_number) = ''
   OR a.roll_number IS NULL OR d.dup_count > 1;

-- I3. PREVIEW: one row per field that would change (old -> new).
--     NULLIF(x, '') turns a blank cell into NULL; COALESCE then keeps the
--     existing value - rule 4.
WITH valid AS (
    SELECT s.* FROM stg_employment_upload s
    JOIN alumni a ON a.roll_number = s.roll_number
)
SELECT v.roll_number, f.field, f.old_value, f.new_value,
       CASE WHEN m.roll_number IS NULL THEN 'New employment record' ELSE 'Change' END AS change_type
FROM valid v
LEFT JOIN employment m ON m.roll_number = v.roll_number
CROSS APPLY (VALUES
    ('current_designation', m.current_designation, COALESCE(NULLIF(v.current_designation, ''), m.current_designation)),
    ('current_company',     m.current_company,     COALESCE(NULLIF(v.current_company, ''),     m.current_company)),
    ('industry',            m.industry,            COALESCE(NULLIF(v.industry, ''),            m.industry)),
    ('job_location',        m.job_location,        COALESCE(NULLIF(v.job_location, ''),        m.job_location))
) AS f(field, old_value, new_value)
WHERE ISNULL(f.old_value, '') <> ISNULL(f.new_value, '')
ORDER BY v.roll_number, f.field;

-- I4. APPLY - only after the preview is approved. One transaction: either
--     every valid row is applied and logged, or nothing is.
DECLARE @confirmed BIT = 0;                 -- set to 1 after approval
DECLARE @file NVARCHAR(200) = N'employment_update_Nov2026.xlsx';
DECLARE @changes TABLE (action NVARCHAR(10));

IF @confirmed = 1
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;

        MERGE employment AS t
        USING (
            SELECT s.roll_number,
                   NULLIF(s.current_designation, '') AS current_designation,
                   NULLIF(s.current_company, '')     AS current_company,
                   NULLIF(s.industry, '')            AS industry,
                   NULLIF(s.job_location, '')        AS job_location
            FROM stg_employment_upload s
            JOIN alumni a ON a.roll_number = s.roll_number
            WHERE s.roll_number IN (SELECT roll_number FROM stg_employment_upload
                                    GROUP BY roll_number HAVING COUNT(*) = 1)
        ) AS src
        ON t.roll_number = src.roll_number
        WHEN MATCHED AND (
               ISNULL(COALESCE(src.current_designation, t.current_designation), '') <> ISNULL(t.current_designation, '')
            OR ISNULL(COALESCE(src.current_company, t.current_company), '')         <> ISNULL(t.current_company, '')
            OR ISNULL(COALESCE(src.industry, t.industry), '')                       <> ISNULL(t.industry, '')
            OR ISNULL(COALESCE(src.job_location, t.job_location), '')               <> ISNULL(t.job_location, ''))
        THEN UPDATE SET
            current_designation = COALESCE(src.current_designation, t.current_designation),
            current_company     = COALESCE(src.current_company,     t.current_company),
            industry            = COALESCE(src.industry,            t.industry),
            job_location        = COALESCE(src.job_location,        t.job_location)
        WHEN NOT MATCHED BY TARGET THEN
            INSERT (roll_number, current_designation, current_company, industry, job_location)
            VALUES (src.roll_number, src.current_designation, src.current_company, src.industry, src.job_location)
        OUTPUT $action INTO @changes;
        -- no WHEN NOT MATCHED BY SOURCE: records missing from the file are left alone

        INSERT INTO import_log (file_name, rows_in_file, rows_updated, rows_inserted,
                                rows_unchanged, rows_rejected, status)
        SELECT @file,
               (SELECT COUNT(*) FROM stg_employment_upload),
               (SELECT COUNT(*) FROM @changes WHERE action = 'UPDATE'),
               (SELECT COUNT(*) FROM @changes WHERE action = 'INSERT'),
               (SELECT COUNT(*) FROM stg_employment_upload s JOIN alumni a ON a.roll_number = s.roll_number)
                 - (SELECT COUNT(*) FROM @changes),
               (SELECT COUNT(*) FROM stg_employment_upload s
                 WHERE NOT EXISTS (SELECT 1 FROM alumni a WHERE a.roll_number = s.roll_number)),
               'Completed';

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;   -- recovery: nothing half-applied
        INSERT INTO import_log (file_name, status) VALUES (@file, 'Failed');
        THROW;
    END CATCH
END
ELSE
    PRINT 'Preview only - set @confirmed = 1 after the preview is approved.';

SELECT TOP 10 * FROM import_log ORDER BY import_id DESC;
