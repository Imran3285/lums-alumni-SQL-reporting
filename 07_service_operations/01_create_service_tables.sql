/* =====================================================================
   ALUMNI SERVICE REQUESTS - TABLE DESIGN
   Why: Smart Card and car sticker requests are the alumni service I run
   every day (application on register.lums.edu.pk -> fee check with
   Finance -> photo / CNIC check -> printing -> courier or pickup at the
   Security In-Gate). Today they are tracked in email threads. The LUMS
   Connect Requirements Specification I wrote for IST (Oct 2026, sections
   5.2 and 8) asks for a reference number, status stages, timestamps and
   KPIs: requests submitted, open backlog, completed, average processing
   time. These tables are that design, so the KPIs can be built in SQL.

   Service rules used (from daily work):
     Smart Card  - 5 working days from a complete application
     Car sticker - 2 working days (requires a valid Smart Card)
     Common holds - fee voucher shows unpaid, photo not white-background,
                    CNIC missing, card printed but not dispatched.

   Healthcare link: this is a referral -> waiting list -> treatment ->
   discharge model. Same columns (received, clock start, clock stop,
   status history, reason for delay), same KPIs (backlog by weeks waiting,
   % seen within target, median wait) as HSE/NTPF waiting-list reporting.
   Run after 01_create_tables.sql and 05_lookup_tables.sql.
   ===================================================================== */

DROP TABLE IF EXISTS service_feedback;
DROP TABLE IF EXISTS service_status_history;
DROP TABLE IF EXISTS service_request;

CREATE TABLE service_request (
    request_id      INT IDENTITY(1,1) PRIMARY KEY,
    -- computed column; FORMAT() is not allowed here because it is not deterministic
    reference_no    AS CONCAT('SR-', RIGHT('000000' + CAST(request_id AS VARCHAR(6)), 6)) PERSISTED,
    roll_number     NVARCHAR(20) NOT NULL,
    service_type    NVARCHAR(30) NOT NULL
        CONSTRAINT ck_service_type CHECK (service_type IN ('Smart Card', 'Card Renewal', 'Car Sticker')),
    submitted_at    DATETIME2(0) NOT NULL,      -- application received
    complete_at     DATETIME2(0) NULL,          -- clock start: fee + photo + CNIC all OK
    printed_at      DATETIME2(0) NULL,
    closed_at       DATETIME2(0) NULL,          -- clock stop: couriered / ready for pickup
    fulfilment      NVARCHAR(30) NULL
        CONSTRAINT ck_fulfilment CHECK (fulfilment IN ('Courier', 'Pickup - Security In-Gate')),
    current_status  NVARCHAR(30) NOT NULL
        CONSTRAINT ck_status CHECK (current_status IN
            ('Submitted', 'On hold', 'In printing', 'Ready / dispatched', 'Cancelled')),
    hold_reason     NVARCHAR(60) NULL,          -- why it is waiting, if on hold
    sla_working_days INT NOT NULL,
    CONSTRAINT fk_service_alumni FOREIGN KEY (roll_number) REFERENCES alumni(roll_number),
    CONSTRAINT ck_dates CHECK (closed_at IS NULL OR closed_at >= submitted_at)
);

-- Every status change, so the time spent in each stage can be measured.
CREATE TABLE service_status_history (
    history_id   INT IDENTITY(1,1) PRIMARY KEY,
    request_id   INT NOT NULL REFERENCES service_request(request_id),
    status       NVARCHAR(30) NOT NULL,
    changed_at   DATETIME2(0) NOT NULL,
    note         NVARCHAR(200) NULL
);

-- Short post-service survey (RS 5.3 "post-event feedback" applied to services).
CREATE TABLE service_feedback (
    request_id   INT PRIMARY KEY REFERENCES service_request(request_id),
    rating       TINYINT NOT NULL CONSTRAINT ck_rating CHECK (rating BETWEEN 1 AND 5),
    theme        NVARCHAR(40) NULL,     -- e.g. Speed, Communication, Courier, Process clarity
    responded_at DATETIME2(0) NOT NULL
);

CREATE INDEX ix_sr_status    ON service_request(current_status);
CREATE INDEX ix_sr_submitted ON service_request(submitted_at);
CREATE INDEX ix_sr_roll      ON service_request(roll_number);
