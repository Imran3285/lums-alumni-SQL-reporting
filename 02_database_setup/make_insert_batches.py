"""
Generate the INSERT batches that load the alumni master into Azure SQL Database.

Usage
    python make_insert_batches.py path/to/master.xlsx            # first sheet
    python make_insert_batches.py path/to/master.csv
    python make_insert_batches.py master.xlsx --sheet "Master" --rows-per-file 4000

Output (never committed - data/ is in .gitignore)
    data/load_batches/00_load_order.txt
    data/load_batches/01_alumni_001.sql, 01_alumni_002.sql, ...
    data/load_batches/02_education_001.sql ...
    data/load_batches/03_contact_001.sql ...
    data/load_batches/04_employment_001.sql ...

Run 02_database_setup/01_create_tables.sql first, then the batch files in name order
in the Azure portal Query editor (or Azure Data Studio / sqlcmd). Parents load before
children so the foreign keys are satisfied.

Rules
- Each INSERT has at most 1,000 rows (the T-SQL limit for a VALUES list).
- Each file is kept small enough for the Query editor's 5-minute limit.
- Blanks and placeholders ('', '0', '-', '.', 'N/A') become NULL.
- Text is sent as N'...' so Urdu/Arabic names and accents survive.
- The script reads column headers case-insensitively and accepts the aliases below;
  it prints any master column it did not use, so nothing is silently dropped.
"""
import argparse
import csv
import datetime as dt
import os
import re
import sys

PLACEHOLDERS = {"", "0", "-", "--", ".", "n/a", "na", "nil", "none", "null"}

# table -> [(db_column, sql_type, [accepted master headers])]
# sql_type: 'text', 'int', 'date'
SCHEMA = {
    "alumni": [
        ("roll_number", "text", ["roll number", "roll_number", "campus id"]),
        ("full_name", "text", ["full name", "full_name", "name"]),
        ("first_name", "text", ["first name", "first_name"]),
        ("last_name", "text", ["last name", "last_name"]),
        ("gender", "text", ["gender"]),
        ("date_of_birth", "date", ["date of birth", "dob", "date_of_birth"]),
        ("nationality", "text", ["nationality"]),
        ("marital_status", "text", ["marital status", "marital_status"]),
        ("cnic", "text", ["cnic", "national id"]),
        ("nop", "text", ["nop"]),
        ("css", "text", ["css"]),
        ("deceased", "text", ["deceased"]),
        ("profile_strength", "int", ["profile strength", "profile_strength"]),
    ],
    "education": [
        ("roll_number", "text", ["roll number", "roll_number", "campus id"]),
        ("program", "text", ["program", "programme"]),
        ("major", "text", ["major"]),
        ("minor", "text", ["minor"]),
        ("graduation_year", "int", ["graduation year", "grad year", "graduation_year"]),
        ("school", "text", ["lums academic school", "school"]),
        ("other_institution", "text", ["other institution", "other_institution"]),
        ("other_degree", "text", ["other degree", "other_degree"]),
        ("other_field", "text", ["other field", "other_field"]),
        ("linkedin_school_name", "text", ["linkedinschoolname", "linkedin school name", "linkedin_school_name"]),
        ("linkedin_school_degree", "text", ["linkedinschooldegree", "linkedin school degree", "linkedin_school_degree"]),
        ("linkedin_school_field", "text", ["linkedinschoolfield", "linkedin school field", "linkedin_school_field"]),
    ],
    "contact": [
        ("roll_number", "text", ["roll number", "roll_number", "campus id"]),
        ("personal_email", "text", ["personal email", "personal_email"]),
        ("official_email", "text", ["official email", "official_email"]),
        ("campus_email", "text", ["campus email", "campus_email"]),
        ("alternate_email", "text", ["alternate email", "alternate_email"]),
        ("mobile", "text", ["mobile", "mobile number"]),
        ("alternate_mobile", "text", ["alternate mobile", "alternate_mobile"]),
        ("landline", "text", ["landline"]),
        ("alternate_landline", "text", ["alternate landline", "alternate_landline"]),
        ("current_address", "text", ["current address", "current_address"]),
        ("city", "text", ["current city", "city"]),
        ("state", "text", ["current state", "state"]),
        ("country", "text", ["current country", "country"]),
        ("residence", "text", ["residence"]),
        ("permanent_address", "text", ["permanent address", "permanent_address"]),
        ("permanent_city", "text", ["permanent city", "permanent_city"]),
        ("permanent_state", "text", ["permanent state", "permanent_state"]),
        ("permanent_country", "text", ["permanent country", "permanent_country"]),
        ("linkedin_url", "text", ["linkedin profile", "linkedin url", "linkedin_url"]),
        ("linkedin_first_name", "text", ["linkedinfirstname", "linkedin first name", "linkedin_first_name"]),
        ("linkedin_last_name", "text", ["linkedinlastname", "linkedin last name", "linkedin_last_name"]),
        ("linkedin_location", "text", ["location", "linkedin location", "linkedin_location"]),
    ],
    "employment": [  # employment_id is IDENTITY, so it is not inserted
        ("roll_number", "text", ["roll number", "roll_number", "campus id"]),
        ("current_designation", "text", ["linkedinjobtitle", "current designation", "current_designation", "job title"]),
        ("current_company", "text", ["companyname", "linkedincompanyname", "current company", "current_company", "company"]),
        ("industry", "text", ["companyindustry", "industry"]),
        ("job_location", "text", ["linkedinjoblocation", "job location", "job_location"]),
        ("last_experience_company", "text", ["last experience company", "last_experience_company"]),
        ("last_experience_designation", "text", ["last experience designation", "last_experience_designation"]),
    ],
}
LOAD_ORDER = ["alumni", "education", "contact", "employment"]
MAX_ROWS_PER_INSERT = 1000


def norm(h):
    return re.sub(r"\s+", " ", str(h or "").strip().lower())


def read_rows(path, sheet):
    if path.lower().endswith((".xlsx", ".xlsm")):
        import openpyxl
        wb = openpyxl.load_workbook(path, read_only=True, data_only=True)
        ws = wb[sheet] if sheet else wb.worksheets[0]
        it = ws.iter_rows(values_only=True)
        headers = [norm(h) for h in next(it)]
        for r in it:
            yield headers, r
    else:
        with open(path, newline="", encoding="utf-8-sig") as f:
            rd = csv.reader(f)
            headers = [norm(h) for h in next(rd)]
            for r in rd:
                yield headers, r


def sql_value(v, kind):
    if v is None:
        return "NULL"
    if isinstance(v, (dt.datetime, dt.date)):
        return "'" + v.strftime("%Y-%m-%d") + "'" if kind == "date" else "N'" + v.strftime("%Y-%m-%d") + "'"
    s = str(v).strip()
    if s.lower() in PLACEHOLDERS:
        return "NULL"
    if kind == "int":
        try:
            return str(int(float(s)))
        except ValueError:
            return "NULL"
    if kind == "date":
        for fmt in ("%Y-%m-%d", "%d/%m/%Y", "%m/%d/%Y", "%d-%b-%Y"):
            try:
                return "'" + dt.datetime.strptime(s[:11], fmt).strftime("%Y-%m-%d") + "'"
            except ValueError:
                pass
        return "NULL"
    if isinstance(v, float) and v.is_integer():   # Excel turns roll numbers / phones into floats
        s = str(int(v))
    return "N'" + s.replace("'", "''") + "'"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("master")
    ap.add_argument("--sheet")
    ap.add_argument("--rows-per-file", type=int, default=4000)
    ap.add_argument("--out", default=os.path.join("data", "load_batches"))
    a = ap.parse_args()

    os.makedirs(a.out, exist_ok=True)
    buckets = {t: [] for t in LOAD_ORDER}
    seen, dupes, used, headers = set(), 0, set(), None

    for headers, r in read_rows(a.master, a.sheet):
        idx = {h: i for i, h in enumerate(headers)}
        get = lambda names: next((r[idx[n]] for n in names if n in idx and idx[n] < len(r)), None)
        roll = sql_value(get(SCHEMA["alumni"][0][2]), "text")
        if roll == "NULL":
            continue
        if roll in seen:          # one row per roll number, as the primary keys require
            dupes += 1
            continue
        seen.add(roll)
        for t in LOAD_ORDER:
            vals = []
            for col, kind, names in SCHEMA[t]:
                vals.append(sql_value(get(names), kind))
                used.update(n for n in names if n in idx)
            # employment: only insert a row when at least one job field is present
            if t == "employment" and all(v == "NULL" for v in vals[1:]):
                continue
            buckets[t].append("(" + ", ".join(vals) + ")")

    order_lines = ["Run 01_create_tables.sql first, then:"]
    for n, t in enumerate(LOAD_ORDER, 1):
        cols = ", ".join(c for c, _, _ in SCHEMA[t])
        rows = buckets[t]
        for f_no, start in enumerate(range(0, len(rows), a.rows_per_file), 1):
            chunk = rows[start:start + a.rows_per_file]
            name = f"{n:02d}_{t}_{f_no:03d}.sql"
            with open(os.path.join(a.out, name), "w", encoding="utf-8") as f:
                f.write(f"-- {t}: rows {start + 1}-{start + len(chunk)} of {len(rows)}\nSET NOCOUNT ON;\n")
                for s in range(0, len(chunk), MAX_ROWS_PER_INSERT):
                    f.write(f"INSERT INTO dbo.{t} ({cols}) VALUES\n")
                    f.write(",\n".join(chunk[s:s + MAX_ROWS_PER_INSERT]) + ";\n")
                f.write(f"PRINT '{name} loaded';\n")
            order_lines.append(name)
        print(f"{t:<11} {len(rows):>6} rows")

    with open(os.path.join(a.out, "00_load_order.txt"), "w") as f:
        f.write("\n".join(order_lines) + "\n")

    unused = [h for h in (headers or []) if h and h not in used]
    print(f"duplicate roll numbers skipped: {dupes}")
    print("master columns not loaded:", ", ".join(unused) if unused else "none")
    print(f"files written to {a.out}")


if __name__ == "__main__":
    sys.exit(main())
