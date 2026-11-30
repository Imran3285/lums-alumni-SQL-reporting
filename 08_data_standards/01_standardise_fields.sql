/* =====================================================================
   08 / 01  Standardise the fields I deliver most often
   ---------------------------------------------------------------------
   Why: reviewing my sent Excel files showed blanks written as 0 / . / -,
   phone numbers in three styles, program codes spelled several ways,
   and dual-degree alumni packed into one cell.
   See docs/data_deliverables_review.md (findings 1–6).
   Runs on Azure SQL Database. Run each GO-separated batch in order.
   ===================================================================== */

-- 1. Placeholder text -> NULL --------------------------------------------
CREATE OR ALTER FUNCTION dbo.fn_clean_text (@v NVARCHAR(400))
RETURNS NVARCHAR(400)
AS
BEGIN
    DECLARE @t NVARCHAR(400) = LTRIM(RTRIM(@v));
    IF @t IS NULL OR @t IN (N'', N'0', N'.', N'-', N'--', N'N/A', N'NA', N'nil', N'none')
        RETURN NULL;
    -- collapse double spaces
    WHILE CHARINDEX(N'  ', @t) > 0 SET @t = REPLACE(@t, N'  ', N' ');
    RETURN @t;
END;
GO

-- 2. Phone -> E.164 (+<country><number>) ---------------------------------
--    Pakistan rules: 03xx… (11 digits) -> +923xx…, 923xx… -> +923xx…
--    Other numbers already carrying a country code just get a '+'.
CREATE OR ALTER FUNCTION dbo.fn_phone_e164 (@v NVARCHAR(40))
RETURNS NVARCHAR(20)
AS
BEGIN
    DECLARE @d NVARCHAR(40) = dbo.fn_clean_text(@v);
    IF @d IS NULL RETURN NULL;

    -- keep digits only
    DECLARE @out NVARCHAR(40) = N'', @i INT = 1;
    WHILE @i <= LEN(@d)
    BEGIN
        IF SUBSTRING(@d, @i, 1) LIKE N'[0-9]' SET @out += SUBSTRING(@d, @i, 1);
        SET @i += 1;
    END;

    IF @out LIKE N'00%'                         SET @out = STUFF(@out, 1, 2, N'');
    IF LEN(@out) = 11 AND @out LIKE N'03%'      SET @out = N'92' + STUFF(@out, 1, 1, N'');
    IF LEN(@out) = 10 AND @out LIKE N'3%'       SET @out = N'92' + @out;

    RETURN CASE WHEN LEN(@out) BETWEEN 10 AND 15 THEN N'+' + @out END;  -- invalid -> NULL
END;
GO

-- 3. Roll number display format (YYYY-SS-NNNN) ---------------------------
--    Built from the roll number itself, never from the grad year.
--    Legacy roll numbers (e.g. 96m067, 94lbs055) are returned unchanged.
CREATE OR ALTER FUNCTION dbo.fn_roll_display (@roll NVARCHAR(20))
RETURNS NVARCHAR(20)
AS
BEGIN
    DECLARE @r NVARCHAR(20) = REPLACE(dbo.fn_clean_text(@roll), N'-', N'');
    IF @r IS NULL RETURN NULL;
    IF LEN(@r) = 10 AND @r NOT LIKE N'%[^0-9]%'
        RETURN STUFF(STUFF(@r, 7, 0, N'-'), 5, 0, N'-');
    RETURN @r;
END;
GO

-- 4. One code list for programs ------------------------------------------
DROP TABLE IF EXISTS dbo.program_code_map;
CREATE TABLE dbo.program_code_map (
    raw_value    NVARCHAR(40) NOT NULL PRIMARY KEY,
    program_code NVARCHAR(20) NOT NULL,
    level        NVARCHAR(10) NOT NULL   -- UG / PG / PhD
);
INSERT INTO dbo.program_code_map (raw_value, program_code, level) VALUES
 (N'BSC', N'BSc', N'UG'), (N'BSc', N'BSc', N'UG'), (N'B.Sc', N'BSc', N'UG'),
 (N'BS', N'BS', N'UG'),   (N'BA', N'BA', N'UG'),
 (N'BA-LLB', N'BA-LLB', N'UG'), (N'BA\LLB', N'BA-LLB', N'UG'), (N'BA-LL.B', N'BA-LLB', N'UG'),
 (N'BA-LLB (Hons)', N'BA-LLB', N'UG'), (N'BBA-LL.B', N'BA-LLB', N'UG'),
 (N'MBA', N'MBA', N'PG'), (N'EMBA', N'EMBA', N'PG'), (N'MS', N'MS', N'PG'),
 (N'MSc', N'MSc', N'PG'), (N'MPhil', N'MPhil', N'PG'), (N'PhD', N'PhD', N'PhD');

-- programs in the master that are not mapped yet (should return 0 rows)
SELECT e.program, COUNT(*) AS alumni
FROM dbo.education e
LEFT JOIN dbo.program_code_map m ON m.raw_value = LTRIM(RTRIM(e.program))
WHERE m.raw_value IS NULL
GROUP BY e.program
ORDER BY alumni DESC;
GO

-- 5. Dual-degree cells -> one row per degree -----------------------------
--    Request lists sometimes arrive as 'rollA / rollB' with 'BSc / MBA'.
--    stg_request_list is the generic staging table for an incoming sheet.
DROP TABLE IF EXISTS dbo.stg_request_list;
CREATE TABLE dbo.stg_request_list (
    row_no      INT IDENTITY PRIMARY KEY,
    roll_raw    NVARCHAR(60),
    program_raw NVARCHAR(60),
    grad_raw    NVARCHAR(30)
);
-- synthetic sample rows only
INSERT INTO dbo.stg_request_list (roll_raw, program_raw, grad_raw) VALUES
 (N'2000020001 / 2005010001', N'BSc / MBA', N'2000 / 2005'),
 (N'2010100002',              N'BS',        N'2010');
GO

CREATE OR ALTER VIEW dbo.vw_degree_long
AS
SELECT  s.row_no                                  AS person_key,
        r.ordinal                                 AS degree_no,
        dbo.fn_clean_text(r.value)                AS roll_number,
        dbo.fn_clean_text(p.value)                AS program_raw,
        TRY_CAST(dbo.fn_clean_text(g.value) AS INT) AS graduation_year
FROM dbo.stg_request_list s
CROSS APPLY STRING_SPLIT(s.roll_raw, N'/', 1)    r          -- enable_ordinal needs Azure SQL / SQL 2022
OUTER APPLY (SELECT value FROM STRING_SPLIT(s.program_raw, N'/', 1) x WHERE x.ordinal = r.ordinal) p
OUTER APPLY (SELECT value FROM STRING_SPLIT(s.grad_raw,    N'/', 1) y WHERE y.ordinal = r.ordinal) g;
GO

SELECT * FROM dbo.vw_degree_long ORDER BY person_key, degree_no;

-- 6. Quick tests ---------------------------------------------------------
SELECT dbo.fn_clean_text(N' 0 ')            AS expect_null,
       dbo.fn_phone_e164(N'0300 1234567')   AS expect_pk,       -- +923001234567
       dbo.fn_phone_e164(N'92 3001234567')  AS expect_pk2,      -- +923001234567
       dbo.fn_phone_e164(N'16475550000')    AS expect_ca,       -- +16475550000
       dbo.fn_phone_e164(N'123')            AS expect_null2,
       dbo.fn_roll_display(N'2014020582')   AS expect_2014_02_0582,
       dbo.fn_roll_display(N'96m067')       AS expect_legacy;
