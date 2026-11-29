/* =====================================================================
   LOOKUP TABLES  (run once, after 01_create_tables.sql)
   1. industry_sector_map - rolls ~100 LinkedIn industries into 12 sectors.
      The same mapping I used in the US and Canada analytics workbooks
      (Nov 2026), so every report groups industries the same way.
   2. dim_date - a calendar table with a working-day flag. Used to measure
      service turnaround in WORKING days (Smart Card = 5, car sticker = 2).
   Healthcare link: HSE/NHS reporting relies on exactly these two things -
   reference/lookup tables (e.g. specialty -> division) and a calendar
   table for waiting-time and KPI periods.
   Azure Query editor: run each numbered block on its own.
   ===================================================================== */

-- 1. Industry -> sector lookup ------------------------------------------
DROP TABLE IF EXISTS industry_sector_map;
CREATE TABLE industry_sector_map (
    industry NVARCHAR(100) NOT NULL PRIMARY KEY,
    sector   NVARCHAR(60)  NOT NULL
);

INSERT INTO industry_sector_map (industry, sector) VALUES
    (N'Higher Education', N'Education & Research'),
    (N'Computer Software', N'Technology & Telecom'),
    (N'Financial Services', N'Banking, Finance & Insurance'),
    (N'Information Technology & Services', N'Technology & Telecom'),
    (N'Management Consulting', N'Consulting & Professional Services'),
    (N'Hospital & Health Care', N'Healthcare & Life Sciences'),
    (N'International Trade & Development', N'Government, Non-profit & Public Sector'),
    (N'Research', N'Education & Research'),
    (N'Non-profit Organization Management', N'Government, Non-profit & Public Sector'),
    (N'Semiconductors', N'Technology & Telecom'),
    (N'Consumer Electronics', N'Technology & Telecom'),
    (N'Retail', N'Consumer, Retail, Food & Hospitality'),
    (N'Government Administration', N'Government, Non-profit & Public Sector'),
    (N'Marketing & Advertising', N'Consulting & Professional Services'),
    (N'Banking', N'Banking, Finance & Insurance'),
    (N'Biotechnology', N'Healthcare & Life Sciences'),
    (N'Food & Beverages', N'Consumer, Retail, Food & Hospitality'),
    (N'Law Practice', N'Consulting & Professional Services'),
    (N'Automotive', N'Energy, Industrial & Construction'),
    (N'Pharmaceuticals', N'Healthcare & Life Sciences'),
    (N'Chemicals', N'Energy, Industrial & Construction'),
    (N'Consumer Goods', N'Consumer, Retail, Food & Hospitality'),
    (N'Telecommunications', N'Technology & Telecom'),
    (N'Computer & Network Security', N'Technology & Telecom'),
    (N'Insurance', N'Banking, Finance & Insurance'),
    (N'International Affairs', N'Government, Non-profit & Public Sector'),
    (N'Internet', N'Technology & Telecom'),
    (N'Medical Device', N'Healthcare & Life Sciences'),
    (N'Computer Hardware', N'Technology & Telecom'),
    (N'Education Management', N'Education & Research'),
    (N'Entertainment', N'Media & Entertainment'),
    (N'Electrical & Electronic Manufacturing', N'Energy, Industrial & Construction'),
    (N'Industrial Automation', N'Energy, Industrial & Construction'),
    (N'Renewables & Environment', N'Energy, Industrial & Construction'),
    (N'Market Research', N'Consulting & Professional Services'),
    (N'Oil & Energy', N'Energy, Industrial & Construction'),
    (N'Primary/Secondary Education', N'Education & Research'),
    (N'Venture Capital & Private Equity', N'Banking, Finance & Insurance'),
    (N'Airlines/Aviation', N'Transportation & Logistics'),
    (N'Construction', N'Energy, Industrial & Construction'),
    (N'Information Services', N'Technology & Telecom'),
    (N'Investment Banking', N'Banking, Finance & Insurance'),
    (N'Mental Health Care', N'Healthcare & Life Sciences'),
    (N'Computer Games', N'Technology & Telecom'),
    (N'Health, Wellness & Fitness', N'Healthcare & Life Sciences'),
    (N'Professional Training & Coaching', N'Education & Research'),
    (N'Real Estate', N'Real Estate'),
    (N'Think Tanks', N'Education & Research'),
    (N'Transportation/Trucking/Railroad', N'Transportation & Logistics'),
    (N'Utilities', N'Energy, Industrial & Construction'),
    (N'Civic & Social Organization', N'Government, Non-profit & Public Sector'),
    (N'Consumer Services', N'Consumer, Retail, Food & Hospitality'),
    (N'E-learning', N'Education & Research'),
    (N'Environmental Services', N'Energy, Industrial & Construction'),
    (N'Food Production', N'Consumer, Retail, Food & Hospitality'),
    (N'Mechanical Or Industrial Engineering', N'Energy, Industrial & Construction'),
    (N'Accounting', N'Banking, Finance & Insurance'),
    (N'Aviation & Aerospace', N'Energy, Industrial & Construction'),
    (N'Defense & Space', N'Energy, Industrial & Construction'),
    (N'Hospitality', N'Consumer, Retail, Food & Hospitality'),
    (N'Human Resources', N'Consulting & Professional Services'),
    (N'Machinery', N'Energy, Industrial & Construction'),
    (N'Newspapers', N'Media & Entertainment'),
    (N'Apparel & Fashion', N'Consumer, Retail, Food & Hospitality'),
    (N'Broadcast Media', N'Media & Entertainment'),
    (N'Business Supplies & Equipment', N'Energy, Industrial & Construction'),
    (N'Judiciary', N'Government, Non-profit & Public Sector'),
    (N'Media Production', N'Media & Entertainment'),
    (N'Outsourcing/Offshoring', N'Consulting & Professional Services'),
    (N'Package/Freight Delivery', N'Transportation & Logistics'),
    (N'Public Relations & Communications', N'Consulting & Professional Services'),
    (N'Publishing', N'Media & Entertainment'),
    (N'Restaurants', N'Consumer, Retail, Food & Hospitality'),
    (N'Staffing & Recruiting', N'Consulting & Professional Services'),
    (N'Building Materials', N'Energy, Industrial & Construction'),
    (N'Civil Engineering', N'Energy, Industrial & Construction'),
    (N'Cosmetics', N'Consumer, Retail, Food & Hospitality'),
    (N'Libraries', N'Education & Research'),
    (N'Luxury Goods & Jewelry', N'Consumer, Retail, Food & Hospitality'),
    (N'Mining & Metals', N'Energy, Industrial & Construction'),
    (N'Printing', N'Energy, Industrial & Construction'),
    (N'Public Policy', N'Government, Non-profit & Public Sector'),
    (N'Public Safety', N'Government, Non-profit & Public Sector'),
    (N'Wholesale', N'Consumer, Retail, Food & Hospitality'),
    (N'Animation', N'Media & Entertainment'),
    (N'Architecture & Planning', N'Consulting & Professional Services'),
    (N'Capital Markets', N'Banking, Finance & Insurance'),
    (N'Design', N'Consulting & Professional Services'),
    (N'Farming', N'Energy, Industrial & Construction'),
    (N'Fundraising', N'Government, Non-profit & Public Sector'),
    (N'Gambling & Casinos', N'Consumer, Retail, Food & Hospitality'),
    (N'Government Relations', N'Government, Non-profit & Public Sector'),
    (N'Individual & Family Services', N'Government, Non-profit & Public Sector'),
    (N'Investment Management', N'Banking, Finance & Insurance'),
    (N'Legal Services', N'Consulting & Professional Services'),
    (N'Logistics & Supply Chain', N'Transportation & Logistics'),
    (N'Medical Practice', N'Healthcare & Life Sciences'),
    (N'Military', N'Government, Non-profit & Public Sector'),
    (N'Music', N'Media & Entertainment'),
    (N'Nanotechnology', N'Technology & Telecom'),
    (N'Paper & Forest Products', N'Energy, Industrial & Construction'),
    (N'Performing Arts', N'Media & Entertainment'),
    (N'Religious Institutions', N'Government, Non-profit & Public Sector'),
    (N'Writing & Editing', N'Consulting & Professional Services');

-- Check: every industry in employment should map to a sector.
-- Anything returned here is a NEW industry value to add to the lookup.
SELECT m.industry, COUNT(*) AS alumni
FROM employment AS m
LEFT JOIN industry_sector_map AS s ON s.industry = m.industry
WHERE m.industry IS NOT NULL AND s.industry IS NULL
GROUP BY m.industry
ORDER BY alumni DESC;

-- 2. Calendar table -------------------------------------------------------
DROP TABLE IF EXISTS dim_date;
CREATE TABLE dim_date (
    calendar_date  DATE        NOT NULL PRIMARY KEY,
    year_no        INT         NOT NULL,
    month_no       INT         NOT NULL,
    month_start    DATE        NOT NULL,
    weekday_name   NVARCHAR(10) NOT NULL,
    is_working_day BIT         NOT NULL
);

-- (DATEPART(WEEKDAY, d) + @@DATEFIRST) % 7 gives 0 = Saturday, 1 = Sunday
-- whatever the server's language setting - safer than DATENAME = 'Saturday'.
WITH days AS (
    SELECT CAST('2025-01-01' AS DATE) AS d
    UNION ALL
    SELECT DATEADD(DAY, 1, d) FROM days WHERE d < '2027-12-31'
)
INSERT INTO dim_date (calendar_date, year_no, month_no, month_start, weekday_name, is_working_day)
SELECT d, YEAR(d), MONTH(d), DATEFROMPARTS(YEAR(d), MONTH(d), 1), LEFT(DATENAME(WEEKDAY, d), 10),
       CASE WHEN (DATEPART(WEEKDAY, d) + @@DATEFIRST) % 7 IN (0, 1) THEN 0 ELSE 1 END
FROM days
OPTION (MAXRECURSION 0);

-- Public holidays are not working days. Add the year's gazetted list here.
UPDATE dim_date SET is_working_day = 0
WHERE calendar_date IN ('2026-02-05', '2026-03-23', '2026-05-01', '2026-08-14',
                        '2026-11-09', '2026-12-25');

-- Check: about 261 weekdays a year, minus holidays.
SELECT year_no, SUM(CAST(is_working_day AS INT)) AS working_days
FROM dim_date GROUP BY year_no ORDER BY year_no;
