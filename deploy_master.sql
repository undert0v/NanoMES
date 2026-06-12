-- ============================================================

-- MASTER DEPLOYMENT SCRIPT : Nano-MES

-- ============================================================

-- ============================================================
--  Nano-MES  |  Database Initialization
--  DBMS      : Microsoft SQL Server 2019+
--  Collation : SQL_Latin1_General_CP1_CI_AS (default)
-- ============================================================

USE master;
GO

-- Drop and recreate for a clean deployment
IF EXISTS (SELECT name FROM sys.databases WHERE name = N'NanoMES')
BEGIN
    ALTER DATABASE NanoMES SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE NanoMES;
END
GO

CREATE DATABASE NanoMES
    COLLATE SQL_Latin1_General_CP1_CI_AS;
GO

USE NanoMES;
GO


-- ============================================================
--  TABLE: Department
--  Tier  : 2 — Factory Floor Support
--  Notes : Created before Manager and Machine (both FK here)
-- ============================================================
CREATE TABLE Department (
    DepartmentID   INT          IDENTITY(1,1) NOT NULL,
    DepartmentName VARCHAR(100) NOT NULL,
    FloorSection   VARCHAR(50)  NOT NULL,

    CONSTRAINT PK_Department PRIMARY KEY (DepartmentID),
    CONSTRAINT UQ_Department_Name UNIQUE (DepartmentName)
);
GO

-- ============================================================
--  TABLE: Shift
--  Tier  : 2 — Factory Floor Support
--  Notes : Created before Operator (FK here)
-- ============================================================
CREATE TABLE Shift (
    ShiftID   INT         IDENTITY(1,1) NOT NULL,
    ShiftName VARCHAR(50) NOT NULL,
    StartTime TIME        NOT NULL,
    EndTime   TIME        NOT NULL,

    CONSTRAINT PK_Shift PRIMARY KEY (ShiftID),
    CONSTRAINT UQ_Shift_Name UNIQUE (ShiftName)
);
GO

-- ============================================================
--  TABLE: MachineType
--  Tier  : 2 — Factory Floor Support
--  Notes : Created before Machine, JobTicket, OperatorLicense
-- ============================================================
CREATE TABLE MachineType (
    MachineTypeID INT          IDENTITY(1,1) NOT NULL,
    TypeName      VARCHAR(100) NOT NULL,

    CONSTRAINT PK_MachineType PRIMARY KEY (MachineTypeID),
    CONSTRAINT UQ_MachineType_Name UNIQUE (TypeName)
);
GO


-- ============================================================
--  TABLE: Machine
--  Tier  : 2 — Factory Floor Core
--  Notes : Depends on MachineType and Department
-- ============================================================
CREATE TABLE Machine (
    MachineID           INT          IDENTITY(1,1) NOT NULL,
    SerialNumber        VARCHAR(100) NOT NULL,
    MachineName         VARCHAR(100) NOT NULL,
    MachineTypeID       INT          NOT NULL,
    DepartmentID        INT          NOT NULL,
    Status              VARCHAR(20)  NOT NULL CONSTRAINT DF_Machine_Status DEFAULT 'Idle',
    LastMaintenanceDate DATE         NULL,

    CONSTRAINT PK_Machine PRIMARY KEY (MachineID),
    CONSTRAINT UQ_Machine_Serial UNIQUE (SerialNumber),
    CONSTRAINT FK_Machine_MachineType FOREIGN KEY (MachineTypeID)
        REFERENCES MachineType (MachineTypeID),
    CONSTRAINT FK_Machine_Department FOREIGN KEY (DepartmentID)
        REFERENCES Department (DepartmentID),
    CONSTRAINT CK_Machine_Status CHECK (Status IN ('Idle', 'Running', 'Maintenance'))
);
GO


-- ============================================================
--  TABLE: Personnel  (TPT Base)
--  Tier  : 1 — Inheritance Base
-- ============================================================
CREATE TABLE Personnel (
    PersonnelID INT          IDENTITY(1,1) NOT NULL,
    FirstName   VARCHAR(100) NOT NULL,
    LastName    VARCHAR(100) NOT NULL,
    Email       VARCHAR(255) NOT NULL,
    PhoneNumber VARCHAR(20)  NULL,
    HireDate    DATE         NOT NULL,
    IsActive    BIT          NOT NULL CONSTRAINT DF_Personnel_IsActive DEFAULT 1,
    Role        VARCHAR(20)  NOT NULL,

    CONSTRAINT PK_Personnel PRIMARY KEY (PersonnelID),
    CONSTRAINT UQ_Personnel_Email UNIQUE (Email),
    CONSTRAINT CK_Personnel_Role CHECK (Role IN ('Operator', 'Manager'))
);
GO

-- ============================================================
--  TABLE: Operator  (TPT Sub-type of Personnel)
--  Tier  : 1 — Inheritance Sub-type
-- ============================================================
CREATE TABLE Operator (
    PersonnelID INT         NOT NULL,
    BadgeNumber VARCHAR(50) NOT NULL,
    ShiftID     INT         NOT NULL,

    CONSTRAINT PK_Operator PRIMARY KEY (PersonnelID),
    CONSTRAINT FK_Operator_Personnel FOREIGN KEY (PersonnelID)
        REFERENCES Personnel (PersonnelID)
        ON DELETE CASCADE,
    CONSTRAINT FK_Operator_Shift FOREIGN KEY (ShiftID)
        REFERENCES Shift (ShiftID),
    CONSTRAINT UQ_Operator_Badge UNIQUE (BadgeNumber)
);
GO

-- ============================================================
--  TABLE: Manager  (TPT Sub-type of Personnel)
--  Tier  : 1 — Inheritance Sub-type
-- ============================================================
CREATE TABLE Manager (
    PersonnelID  INT      NOT NULL,
    DepartmentID INT      NOT NULL,
    AccessLevel  TINYINT  NOT NULL,

    CONSTRAINT PK_Manager PRIMARY KEY (PersonnelID),
    CONSTRAINT FK_Manager_Personnel FOREIGN KEY (PersonnelID)
        REFERENCES Personnel (PersonnelID)
        ON DELETE CASCADE,
    CONSTRAINT FK_Manager_Department FOREIGN KEY (DepartmentID)
        REFERENCES Department (DepartmentID),
    CONSTRAINT CK_Manager_AccessLevel CHECK (AccessLevel IN (1, 2, 3))
        -- 1 = Supervisor | 2 = Floor Manager | 3 = Admin
);
GO


-- ============================================================
--  TABLE: JobTicket
--  Tier  : 3 — Job Execution
--  Notes : Depends on MachineType and Manager
-- ============================================================
CREATE TABLE JobTicket (
    JobTicketID           INT           IDENTITY(1,1) NOT NULL,
    Title                 VARCHAR(200)  NOT NULL,
    Description           VARCHAR(MAX)  NULL,
    RequiredMachineTypeID INT           NOT NULL,
    CreatedByManagerID    INT           NOT NULL,
    Status                VARCHAR(20)   NOT NULL CONSTRAINT DF_JobTicket_Status DEFAULT 'Pending',
    CreatedAt             DATETIME2     NOT NULL CONSTRAINT DF_JobTicket_CreatedAt DEFAULT GETDATE(),
    EstimatedDuration     INT           NOT NULL,   -- minutes

    CONSTRAINT PK_JobTicket PRIMARY KEY (JobTicketID),
    CONSTRAINT FK_JobTicket_MachineType FOREIGN KEY (RequiredMachineTypeID)
        REFERENCES MachineType (MachineTypeID),
    CONSTRAINT FK_JobTicket_Manager FOREIGN KEY (CreatedByManagerID)
        REFERENCES Manager (PersonnelID),
    CONSTRAINT CK_JobTicket_Status CHECK (
        Status IN ('Pending', 'Claimed', 'Running', 'Complete', 'Cancelled')
    ),
    CONSTRAINT CK_JobTicket_Duration CHECK (EstimatedDuration > 0)
);
GO

-- ============================================================
--  TABLE: OperatorLicense
--  Tier  : 3 — Junction / Certification
--  Notes : Composite candidate key on (OperatorID, MachineTypeID)
-- ============================================================
CREATE TABLE OperatorLicense (
    LicenseID     INT  IDENTITY(1,1) NOT NULL,
    OperatorID    INT  NOT NULL,
    MachineTypeID INT  NOT NULL,
    IssuedDate    DATE NOT NULL,

    CONSTRAINT PK_OperatorLicense PRIMARY KEY (LicenseID),
    CONSTRAINT FK_License_Operator FOREIGN KEY (OperatorID)
        REFERENCES Operator (PersonnelID),
    CONSTRAINT FK_License_MachineType FOREIGN KEY (MachineTypeID)
        REFERENCES MachineType (MachineTypeID),
    CONSTRAINT UQ_License_OperatorType UNIQUE (OperatorID, MachineTypeID)
        -- enforces composite candidate key from Phase 1 FD analysis
);
GO

-- ============================================================
--  TABLE: JobExecution
--  Tier  : 3 — Job Execution Core
--  Notes : UNIQUE on JobTicketID enforces 1-to-1 with JobTicket
--          This is the primary target for triggers and transactions
-- ============================================================
CREATE TABLE JobExecution (
    ExecutionID  INT          IDENTITY(1,1) NOT NULL,
    JobTicketID  INT          NOT NULL,
    OperatorID   INT          NOT NULL,
    MachineID    INT          NOT NULL,
    ClaimedAt    DATETIME2    NOT NULL CONSTRAINT DF_JobExecution_ClaimedAt DEFAULT GETDATE(),
    StartedAt    DATETIME2    NULL,
    CompletedAt  DATETIME2    NULL,
    Notes        VARCHAR(MAX) NULL,

    CONSTRAINT PK_JobExecution PRIMARY KEY (ExecutionID),
    CONSTRAINT UQ_JobExecution_Ticket UNIQUE (JobTicketID),
        -- one execution record per ticket — enforces 1:1
    CONSTRAINT FK_Execution_JobTicket FOREIGN KEY (JobTicketID)
        REFERENCES JobTicket (JobTicketID),
    CONSTRAINT FK_Execution_Operator FOREIGN KEY (OperatorID)
        REFERENCES Operator (PersonnelID),
    CONSTRAINT FK_Execution_Machine FOREIGN KEY (MachineID)
        REFERENCES Machine (MachineID)
);
GO


-- Reconstruct a complete Operator record from the TPT hierarchy
SELECT
    p.PersonnelID,
    p.FirstName,
    p.LastName,
    p.Email,
    p.PhoneNumber,
    p.HireDate,
    p.IsActive,
    o.BadgeNumber,
    s.ShiftName,
    s.StartTime,
    s.EndTime
FROM       Personnel p
INNER JOIN Operator  o ON o.PersonnelID = p.PersonnelID
INNER JOIN Shift     s ON s.ShiftID     = o.ShiftID
WHERE p.Role = 'Operator'
  AND p.IsActive = 1;
GO


SELECT
    p.PersonnelID,
    p.FirstName,
    p.LastName,
    p.Email,
    p.HireDate,
    p.IsActive,
    m.AccessLevel,
    d.DepartmentName,
    d.FloorSection
FROM       Personnel p
INNER JOIN Manager    m ON m.PersonnelID  = p.PersonnelID
INNER JOIN Department d ON d.DepartmentID = m.DepartmentID
WHERE p.Role = 'Manager'
  AND p.IsActive = 1;
GO


-- Step 1: Insert into base table
INSERT INTO Personnel (FirstName, LastName, Email, PhoneNumber, HireDate, IsActive, Role)
VALUES ('Ahmet', 'Yilmaz', 'ahmet.yilmaz@nmes.com', '555-0101', '2023-03-15', 1, 'Operator');

-- Step 2: Insert into sub-type table using the generated PK
INSERT INTO Operator (PersonnelID, BadgeNumber, ShiftID)
VALUES (SCOPE_IDENTITY(), 'OP-2023-001', 1);
GO


-- ============================================================
--  ROLES
-- ============================================================
USE NanoMES;
GO

CREATE ROLE ManagerRole;
GO

CREATE ROLE OperatorRole;
GO


-- ── ManagerRole: SELECT on all tables ──────────────────────
GRANT SELECT ON Personnel       TO ManagerRole;
GRANT SELECT ON Operator        TO ManagerRole;
GRANT SELECT ON Manager         TO ManagerRole;
GRANT SELECT ON Department      TO ManagerRole;
GRANT SELECT ON Shift           TO ManagerRole;
GRANT SELECT ON MachineType     TO ManagerRole;
GRANT SELECT ON Machine         TO ManagerRole;
GRANT SELECT ON JobTicket       TO ManagerRole;
GRANT SELECT ON OperatorLicense TO ManagerRole;
GRANT SELECT ON JobExecution    TO ManagerRole;

-- ── ManagerRole: DML on personnel & operational tables ─────
GRANT INSERT, UPDATE ON Personnel       TO ManagerRole;
GRANT INSERT, UPDATE ON Operator        TO ManagerRole;
GRANT INSERT, UPDATE ON Manager         TO ManagerRole;
GRANT INSERT, UPDATE ON Department      TO ManagerRole;
GRANT INSERT, UPDATE ON Shift           TO ManagerRole;
GRANT INSERT, UPDATE ON MachineType     TO ManagerRole;
GRANT INSERT, UPDATE ON Machine         TO ManagerRole;
GRANT INSERT, UPDATE ON JobTicket       TO ManagerRole;
GRANT INSERT, UPDATE ON OperatorLicense TO ManagerRole;

-- ── ManagerRole: UPDATE on JobExecution for reporting only ─
--    (Managers can annotate; they cannot claim or start jobs)
GRANT UPDATE (Notes) ON JobExecution TO ManagerRole;

-- ── ManagerRole: DELETE explicitly denied on Personnel ──────
--    Soft-delete trigger enforces this, but DENY adds a
--    second layer of defence
DENY DELETE ON Personnel TO ManagerRole;
GO


-- ── OperatorRole: SELECT on operational read tables ────────
GRANT SELECT ON Shift           TO OperatorRole;
GRANT SELECT ON MachineType     TO OperatorRole;
GRANT SELECT ON Machine         TO OperatorRole;
GRANT SELECT ON JobTicket       TO OperatorRole;
GRANT SELECT ON OperatorLicense TO OperatorRole;
GRANT SELECT ON JobExecution    TO OperatorRole;

-- ── OperatorRole: SELECT own record only ───────────────────
--    The application WHERE clause filters to their PersonnelID;
--    column-level SELECT is granted here
GRANT SELECT ON Personnel TO OperatorRole;
GRANT SELECT ON Operator  TO OperatorRole;

-- ── OperatorRole: DML on JobExecution only ─────────────────
--    Operators may INSERT a new execution (claim a job)
--    and UPDATE StartedAt, CompletedAt, Notes on their own row
GRANT INSERT         ON JobExecution TO OperatorRole;
GRANT UPDATE (StartedAt, CompletedAt, Notes) ON JobExecution TO OperatorRole;

-- ── OperatorRole: all other DML explicitly denied ──────────
DENY INSERT, UPDATE, DELETE ON Personnel       TO OperatorRole;
DENY INSERT, UPDATE, DELETE ON Operator        TO OperatorRole;
DENY INSERT, UPDATE, DELETE ON Manager         TO OperatorRole;
DENY INSERT, UPDATE, DELETE ON Department      TO OperatorRole;
DENY INSERT, UPDATE, DELETE ON Shift           TO OperatorRole;
DENY INSERT, UPDATE, DELETE ON MachineType     TO OperatorRole;
DENY INSERT, UPDATE, DELETE ON Machine         TO OperatorRole;
DENY INSERT, UPDATE, DELETE ON JobTicket       TO OperatorRole;
DENY INSERT, UPDATE, DELETE ON OperatorLicense TO OperatorRole;
GO


-- ── Create SQL Server logins ────────────────────────────────
USE master;
GO

IF NOT EXISTS (SELECT name FROM sys.server_principals WHERE name = 'NanoMES_Manager')
    CREATE LOGIN NanoMES_Manager WITH PASSWORD = 'Mgr$ecure2024!';

IF NOT EXISTS (SELECT name FROM sys.server_principals WHERE name = 'NanoMES_Operator')
    CREATE LOGIN NanoMES_Operator WITH PASSWORD = 'Op$ecure2024!';
GO

-- ── Map logins to database users ────────────────────────────
USE NanoMES;
GO

CREATE USER NanoMES_Manager FOR LOGIN NanoMES_Manager;
CREATE USER NanoMES_Operator FOR LOGIN NanoMES_Operator;
GO

-- ── Assign users to roles ───────────────────────────────────
ALTER ROLE ManagerRole  ADD MEMBER NanoMES_Manager;
ALTER ROLE OperatorRole ADD MEMBER NanoMES_Operator;
GO


-- ============================================================
--  VIEW: vw_ActivePersonnel
--  Module : Personnel Directory
--  Pattern: TPT reconstruction via UNION (Operator + Manager)
-- ============================================================
CREATE VIEW vw_ActivePersonnel
AS
    -- Branch 1: Active Operators
    SELECT
        p.PersonnelID,
        p.FirstName,
        p.LastName,
        p.Email,
        p.PhoneNumber,
        p.HireDate,
        p.Role,
        o.BadgeNumber                       AS SubTypeIdentifier,
        s.ShiftName                         AS AssignmentContext,
        CAST(NULL AS VARCHAR(100))          AS DepartmentName,
        CAST(NULL AS VARCHAR(20))           AS AccessLevelLabel
    FROM       Personnel p
    INNER JOIN Operator  o ON o.PersonnelID = p.PersonnelID
    INNER JOIN Shift     s ON s.ShiftID     = o.ShiftID
    WHERE p.IsActive = 1

    UNION ALL

    -- Branch 2: Active Managers
    SELECT
        p.PersonnelID,
        p.FirstName,
        p.LastName,
        p.Email,
        p.PhoneNumber,
        p.HireDate,
        p.Role,
        CAST(NULL AS VARCHAR(50))           AS SubTypeIdentifier,
        CAST(NULL AS VARCHAR(50))           AS AssignmentContext,
        d.DepartmentName,
        CASE m.AccessLevel
            WHEN 1 THEN 'Supervisor'
            WHEN 2 THEN 'Floor Manager'
            WHEN 3 THEN 'Admin'
        END                                 AS AccessLevelLabel
    FROM       Personnel p
    INNER JOIN Manager    m ON m.PersonnelID  = p.PersonnelID
    INNER JOIN Department d ON d.DepartmentID = m.DepartmentID
    WHERE p.IsActive = 1;
GO


SELECT * FROM vw_ActivePersonnel ORDER BY Role, LastName;


-- ============================================================
--  VIEW: vw_LiveMachineDashboard
--  Module : Live Machine Dashboard
--  Pattern: Machine LEFT JOIN JobExecution (idle machines appear)
-- ============================================================
CREATE VIEW vw_LiveMachineDashboard
AS
    SELECT
        m.MachineID,
        m.SerialNumber,
        m.MachineName,
        mt.TypeName                         AS MachineType,
        d.DepartmentName,
        d.FloorSection,
        m.Status,
        m.LastMaintenanceDate,
        -- Active execution details (NULL when machine is Idle)
        je.ExecutionID,
        jt.JobTicketID,
        jt.Title                            AS ActiveJobTitle,
        jt.EstimatedDuration,
        je.StartedAt,
        -- Operator on this machine right now
        p.FirstName + ' ' + p.LastName      AS OperatorName,
        o.BadgeNumber
    FROM            Machine     m
    INNER JOIN      MachineType mt ON mt.MachineTypeID = m.MachineTypeID
    INNER JOIN      Department  d  ON d.DepartmentID   = m.DepartmentID
    -- LEFT JOIN: idle machines (no active execution) still appear
    LEFT JOIN       JobExecution je ON je.MachineID    = m.MachineID
                                    AND je.CompletedAt IS NULL
    LEFT JOIN       JobTicket    jt ON jt.JobTicketID  = je.JobTicketID
    LEFT JOIN       Operator     o  ON o.PersonnelID   = je.OperatorID
    LEFT JOIN       Personnel    p  ON p.PersonnelID   = o.PersonnelID;
GO


-- All machines currently running
SELECT * FROM vw_LiveMachineDashboard WHERE Status = 'Running';

-- All idle machines with no active job
SELECT * FROM vw_LiveMachineDashboard WHERE Status = 'Idle' AND ExecutionID IS NULL;


-- ============================================================
--  VIEW: vw_PendingJobTickets
--  Module : Job Dispatcher
--  Pattern: JobTicket INNER JOIN Manager (via Personnel) + MachineType
-- ============================================================
CREATE VIEW vw_PendingJobTickets
AS
    SELECT
        jt.JobTicketID,
        jt.Title,
        jt.Description,
        jt.Status,
        jt.CreatedAt,
        jt.EstimatedDuration,
        mt.TypeName                             AS RequiredMachineType,
        mt.MachineTypeID                        AS RequiredMachineTypeID,
        p.FirstName + ' ' + p.LastName          AS CreatedByManager,
        p.Email                                 AS ManagerEmail
    FROM       JobTicket  jt
    INNER JOIN MachineType mt ON mt.MachineTypeID = jt.RequiredMachineTypeID
    INNER JOIN Manager      m  ON m.PersonnelID   = jt.CreatedByManagerID
    INNER JOIN Personnel    p  ON p.PersonnelID   = m.PersonnelID
    WHERE jt.Status IN ('Pending', 'Claimed');
GO


-- Jobs pending assignment to a machine, for a specific type
SELECT * FROM vw_PendingJobTickets
WHERE RequiredMachineType = 'CNC Lathe'
ORDER BY CreatedAt ASC;


-- ============================================================
--  VIEW: vw_OperatorTerminal
--  Module : Operator Terminal
--  Pattern: Operator → License → JobTicket match
-- ============================================================
CREATE VIEW vw_OperatorTerminal
AS
    SELECT
        p.PersonnelID                           AS OperatorID,
        p.FirstName,
        p.LastName,
        p.Email,
        o.BadgeNumber,
        s.ShiftName,
        mt.MachineTypeID,
        mt.TypeName                             AS LicensedMachineType,
        ol.IssuedDate                           AS LicenseIssuedDate,
        -- Matching available job tickets
        jt.JobTicketID,
        jt.Title                                AS AvailableJobTitle,
        jt.Description,
        jt.EstimatedDuration,
        jt.CreatedAt
    FROM       Personnel     p
    INNER JOIN Operator      o   ON o.PersonnelID   = p.PersonnelID
    INNER JOIN Shift         s   ON s.ShiftID        = o.ShiftID
    INNER JOIN OperatorLicense ol ON ol.OperatorID   = o.PersonnelID
    INNER JOIN MachineType   mt  ON mt.MachineTypeID = ol.MachineTypeID
    -- Only show job tickets that match this operator's license type
    INNER JOIN JobTicket     jt  ON jt.RequiredMachineTypeID = mt.MachineTypeID
                                 AND jt.Status = 'Pending'
    WHERE p.IsActive = 1;
GO


-- What jobs can operator with PersonnelID = 3 claim?
SELECT AvailableJobTitle, LicensedMachineType, EstimatedDuration
FROM vw_OperatorTerminal
WHERE OperatorID = 3
ORDER BY CreatedAt ASC;


-- ============================================================
--  VIEW: vw_ShiftEndReport
--  Module : Shift-End Reporting
--  Pattern: Full execution history with operator + machine details
-- ============================================================
CREATE VIEW vw_ShiftEndReport
AS
    SELECT
        je.ExecutionID,
        jt.JobTicketID,
        jt.Title                                AS JobTitle,
        jt.EstimatedDuration,
        jt.Status                               AS TicketStatus,
        -- Operator details
        p.PersonnelID                           AS OperatorID,
        p.FirstName + ' ' + p.LastName          AS OperatorName,
        o.BadgeNumber,
        s.ShiftName,
        -- Machine details
        m.MachineID,
        m.MachineName,
        m.SerialNumber,
        mt.TypeName                             AS MachineType,
        d.DepartmentName,
        -- Execution timeline
        je.ClaimedAt,
        je.StartedAt,
        je.CompletedAt,
        -- Derived: actual elapsed minutes (NULL if not yet complete)
        DATEDIFF(MINUTE, je.StartedAt, je.CompletedAt)  AS ActualDurationMinutes,
        -- Derived: overrun flag
        CASE
            WHEN je.CompletedAt IS NOT NULL
             AND DATEDIFF(MINUTE, je.StartedAt, je.CompletedAt) > jt.EstimatedDuration
            THEN CAST(1 AS BIT)
            ELSE CAST(0 AS BIT)
        END                                     AS IsOverrun,
        je.Notes
    FROM       JobExecution je
    INNER JOIN JobTicket    jt  ON jt.JobTicketID  = je.JobTicketID
    INNER JOIN Operator     o   ON o.PersonnelID   = je.OperatorID
    INNER JOIN Personnel    p   ON p.PersonnelID   = o.PersonnelID
    INNER JOIN Shift        s   ON s.ShiftID       = o.ShiftID
    INNER JOIN Machine      m   ON m.MachineID     = je.MachineID
    INNER JOIN MachineType  mt  ON mt.MachineTypeID = m.MachineTypeID
    INNER JOIN Department   d   ON d.DepartmentID  = m.DepartmentID;
GO


-- Today's shift-end summary
SELECT * FROM vw_ShiftEndReport
WHERE CAST(ClaimedAt AS DATE) = CAST(GETDATE() AS DATE)
ORDER BY ClaimedAt DESC;

-- All overrun jobs this week
SELECT JobTitle, OperatorName, EstimatedDuration, ActualDurationMinutes
FROM vw_ShiftEndReport
WHERE IsOverrun = 1
  AND ClaimedAt >= DATEADD(DAY, -7, GETDATE());


-- ============================================================
--  TRIGGER: trg_ValidateLicenseOnClaim
--  Table  : JobExecution
--  Event  : AFTER INSERT
-- ============================================================
CREATE TRIGGER trg_ValidateLicenseOnClaim
ON JobExecution
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- Check: does the inserted operator hold a license
    -- for the machine type required by the claimed ticket?
    IF EXISTS (
        SELECT 1
        FROM   inserted i
        -- Get the required machine type from the ticket
        INNER JOIN JobTicket jt ON jt.JobTicketID = i.JobTicketID
        -- Get the actual machine type being used
        INNER JOIN Machine   m  ON m.MachineID    = i.MachineID
        -- The machine type on the ticket must match the machine assigned
        -- AND the operator must hold a license for that type
        WHERE NOT EXISTS (
            SELECT 1
            FROM   OperatorLicense ol
            WHERE  ol.OperatorID    = i.OperatorID
              AND  ol.MachineTypeID = jt.RequiredMachineTypeID
        )
    )
    BEGIN
        ROLLBACK TRANSACTION;
        RAISERROR (
            'CLAIM REJECTED: Operator does not hold a valid license for the required machine type.',
            16,  -- severity
            1    -- state
        );
        RETURN;
    END;

    -- Additional check: operator must not already have an active (non-completed) execution
    IF EXISTS (
        SELECT 1
        FROM   inserted i
        INNER JOIN JobExecution je ON je.OperatorID   = i.OperatorID
                                   AND je.ExecutionID <> i.ExecutionID
                                   AND je.CompletedAt IS NULL
    )
    BEGIN
        ROLLBACK TRANSACTION;
        RAISERROR (
            'CLAIM REJECTED: Operator is already clocked into an active job. Complete the current job first.',
            16,
            1
        );
        RETURN;
    END;
END;
GO


-- ============================================================
--  TRIGGER: trg_SetMachineRunningOnStart
--  Table  : JobExecution
--  Event  : AFTER UPDATE (StartedAt)
-- ============================================================
CREATE TRIGGER trg_SetMachineRunningOnStart
ON JobExecution
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Only fire when StartedAt transitions NULL → a value
    IF NOT UPDATE(StartedAt) RETURN;

    -- Update Machine status to Running
    UPDATE Machine
    SET    Status = 'Running'
    FROM   Machine m
    INNER JOIN inserted i ON i.MachineID = m.MachineID
    WHERE  i.StartedAt  IS NOT NULL
      AND  EXISTS (
               SELECT 1 FROM deleted d
               WHERE d.ExecutionID = i.ExecutionID
                 AND d.StartedAt IS NULL
           );

    -- Update JobTicket status to Running
    UPDATE JobTicket
    SET    Status = 'Running'
    FROM   JobTicket jt
    INNER JOIN inserted i ON i.JobTicketID = jt.JobTicketID
    WHERE  i.StartedAt IS NOT NULL
      AND  EXISTS (
               SELECT 1 FROM deleted d
               WHERE d.ExecutionID = i.ExecutionID
                 AND d.StartedAt IS NULL
           );
END;
GO


-- ============================================================
--  TRIGGER: trg_SetMachineIdleOnComplete
--  Table  : JobExecution
--  Event  : AFTER UPDATE (CompletedAt)
-- ============================================================
CREATE TRIGGER trg_SetMachineIdleOnComplete
ON JobExecution
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Only fire when CompletedAt transitions NULL → a value
    IF NOT UPDATE(CompletedAt) RETURN;

    -- Revert Machine status to Idle
    UPDATE Machine
    SET    Status = 'Idle'
    FROM   Machine m
    INNER JOIN inserted i ON i.MachineID = m.MachineID
    WHERE  i.CompletedAt IS NOT NULL
      AND  EXISTS (
               SELECT 1 FROM deleted d
               WHERE d.ExecutionID = i.ExecutionID
                 AND d.CompletedAt IS NULL
           );

    -- Set JobTicket status to Complete
    UPDATE JobTicket
    SET    Status = 'Complete'
    FROM   JobTicket jt
    INNER JOIN inserted i ON i.JobTicketID = jt.JobTicketID
    WHERE  i.CompletedAt IS NOT NULL
      AND  EXISTS (
               SELECT 1 FROM deleted d
               WHERE d.ExecutionID = i.ExecutionID
                 AND d.CompletedAt IS NULL
           );
END;
GO


-- ============================================================
--  TRIGGER: trg_ValidateJobTicketMachineType
--  Table  : JobTicket
--  Event  : AFTER INSERT
-- ============================================================
CREATE TRIGGER trg_ValidateJobTicketMachineType
ON JobTicket
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- Warn if no machine of the required type is currently available
    -- (not in Maintenance and not actively running another job)
    IF EXISTS (
        SELECT 1
        FROM   inserted i
        WHERE NOT EXISTS (
            SELECT 1
            FROM   Machine m
            WHERE  m.MachineTypeID = i.RequiredMachineTypeID
              AND  m.Status        <> 'Maintenance'
        )
    )
    BEGIN
        -- Do NOT rollback — the ticket is still valid (a machine could
        -- come back online). Log a warning instead.
        RAISERROR (
            'WARNING: No non-maintenance machines of the required type currently exist. Ticket created but may not be schedulable.',
            10,  -- severity 10 = informational (does not abort)
            1
        );
    END;
END;
GO


-- ============================================================
--  TRIGGER: trg_SoftDeletePersonnel
--  Table  : Personnel
--  Event  : INSTEAD OF DELETE
-- ============================================================
CREATE TRIGGER trg_SoftDeletePersonnel
ON Personnel
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- Soft-delete: set IsActive = 0 instead of removing the row
    UPDATE Personnel
    SET    IsActive = 0
    FROM   Personnel p
    INNER JOIN deleted d ON d.PersonnelID = p.PersonnelID;

    RAISERROR (
        'INFO: Personnel record(s) deactivated (soft-delete). Hard deletes are not permitted to preserve execution history.',
        10,
        1
    );
END;
GO


-- ============================================================
--  TRANSACTION TX-1: Claim a Job Ticket
--  Isolation : SERIALIZABLE
--  Atomicity : JobExecution INSERT + JobTicket UPDATE
-- ============================================================

-- Parameters (supplied by C# application layer)
DECLARE @OperatorID   INT = 3;      -- PersonnelID of the claiming operator
DECLARE @JobTicketID  INT = 1;      -- The ticket being claimed
DECLARE @MachineID    INT = 1;      -- The machine the operator selects

-- Working variables
DECLARE @RequiredTypeID   INT;
DECLARE @MachineTypeID    INT;
DECLARE @CurrentStatus    VARCHAR(20);
DECLARE @HasLicense       INT;
DECLARE @ActiveJobCount   INT;
DECLARE @ErrorMessage     NVARCHAR(500);

SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;

BEGIN TRY
    BEGIN TRANSACTION ClaimJob;

    -- ── Step 1: Read and lock the JobTicket row ─────────────
    -- HOLDLOCK (equivalent to SERIALIZABLE at row level) ensures
    -- no other transaction can read or modify this row until we commit.
    SELECT
        @CurrentStatus  = jt.Status,
        @RequiredTypeID = jt.RequiredMachineTypeID
    FROM JobTicket jt WITH (HOLDLOCK)
    WHERE jt.JobTicketID = @JobTicketID;

    -- ── Step 2: Business rule — ticket must be Pending ───────
    IF @CurrentStatus <> 'Pending'
    BEGIN
        SET @ErrorMessage = CONCAT(
            'CLAIM FAILED: Job Ticket #', @JobTicketID,
            ' is no longer available. Current status: ', @CurrentStatus
        );
        RAISERROR(@ErrorMessage, 16, 1);
    END;

    -- ── Step 3: Business rule — machine type must match ──────
    SELECT @MachineTypeID = MachineTypeID
    FROM   Machine
    WHERE  MachineID = @MachineID;

    IF @MachineTypeID <> @RequiredTypeID
    BEGIN
        RAISERROR(
            'CLAIM FAILED: The selected machine type does not match the job ticket requirement.',
            16, 1
        );
    END;

    -- ── Step 4: Business rule — operator license check ───────
    SELECT @HasLicense = COUNT(*)
    FROM   OperatorLicense
    WHERE  OperatorID    = @OperatorID
      AND  MachineTypeID = @RequiredTypeID;

    IF @HasLicense = 0
    BEGIN
        RAISERROR(
            'CLAIM FAILED: Operator does not hold a valid license for the required machine type.',
            16, 1
        );
    END;

    -- ── Step 5: Business rule — operator not already active ──
    SELECT @ActiveJobCount = COUNT(*)
    FROM   JobExecution
    WHERE  OperatorID   = @OperatorID
      AND  CompletedAt  IS NULL;

    IF @ActiveJobCount > 0
    BEGIN
        RAISERROR(
            'CLAIM FAILED: Operator is already clocked into an active job. Complete the current job first.',
            16, 1
        );
    END;

    -- ── Step 6: Insert the execution record ──────────────────
    -- trg_ValidateLicenseOnClaim fires here as a second safety net
    INSERT INTO JobExecution (JobTicketID, OperatorID, MachineID, ClaimedAt)
    VALUES (@JobTicketID, @OperatorID, @MachineID, GETDATE());

    -- ── Step 7: Flip the ticket status to Claimed ────────────
    UPDATE JobTicket
    SET    Status = 'Claimed'
    WHERE  JobTicketID = @JobTicketID;

    COMMIT TRANSACTION ClaimJob;

    -- Success signal back to C# layer
    SELECT
        'SUCCESS'                   AS Result,
        'Job claimed successfully.' AS Message,
        SCOPE_IDENTITY()            AS NewExecutionID;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION ClaimJob;

    -- Return structured error to C# layer
    SELECT
        'ERROR'                     AS Result,
        ERROR_MESSAGE()             AS Message,
        ERROR_NUMBER()              AS ErrorCode,
        ERROR_SEVERITY()            AS Severity;
END CATCH;

-- Reset isolation level to default after transaction
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
GO


-- ============================================================
--  TRANSACTION TX-2: Start a Job
--  Isolation : READ COMMITTED + UPDLOCK hint
--  Atomicity : JobExecution.StartedAt UPDATE
--              (Triggers handle Machine + JobTicket updates)
-- ============================================================

DECLARE @OperatorID   INT = 3;
DECLARE @ExecutionID  INT = 1;   -- The execution record to start

DECLARE @ExecOperatorID INT;
DECLARE @StartedAt      DATETIME2;
DECLARE @MachineID      INT;
DECLARE @MachineStatus  VARCHAR(20);

BEGIN TRY
    BEGIN TRANSACTION StartJob;

    -- ── Step 1: Read and UPDATE-lock the execution row ───────
    -- UPDLOCK prevents any other session from acquiring an UPDLOCK
    -- or XLOCK on this row. A second "Start" click from another
    -- session will block here until this transaction commits.
    SELECT
        @ExecOperatorID = je.OperatorID,
        @StartedAt      = je.StartedAt,
        @MachineID      = je.MachineID
    FROM JobExecution je WITH (UPDLOCK, ROWLOCK)
    WHERE je.ExecutionID = @ExecutionID;

    -- ── Step 2: Business rule — must be the claiming operator ─
    IF @ExecOperatorID <> @OperatorID
    BEGIN
        RAISERROR(
            'START FAILED: This execution record belongs to a different operator.',
            16, 1
        );
    END;

    -- ── Step 3: Business rule — job not already started ──────
    IF @StartedAt IS NOT NULL
    BEGIN
        RAISERROR(
            'START FAILED: This job has already been started.',
            16, 1
        );
    END;

    -- ── Step 4: Business rule — machine must be Idle ─────────
    SELECT @MachineStatus = Status
    FROM   Machine WITH (ROWLOCK)
    WHERE  MachineID = @MachineID;

    IF @MachineStatus <> 'Idle'
    BEGIN
        RAISERROR(
            'START FAILED: The assigned machine is not currently Idle. Check the machine status before starting.',
            16, 1
        );
    END;

    -- ── Step 5: Set StartedAt — trigger fires automatically ──
    -- trg_SetMachineRunningOnStart fires here:
    --   → Machine.Status = 'Running'
    --   → JobTicket.Status = 'Running'
    UPDATE JobExecution
    SET    StartedAt = GETDATE()
    WHERE  ExecutionID = @ExecutionID;

    COMMIT TRANSACTION StartJob;

    SELECT
        'SUCCESS'                    AS Result,
        'Job started successfully.'  AS Message;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION StartJob;

    SELECT
        'ERROR'         AS Result,
        ERROR_MESSAGE() AS Message,
        ERROR_NUMBER()  AS ErrorCode;
END CATCH;
GO


-- ============================================================
--  TRANSACTION TX-3: Complete a Job and Release the Machine
--  Isolation : READ COMMITTED + Optimistic version check
--  Atomicity : JobExecution.CompletedAt + Notes UPDATE
--              (Triggers handle Machine + JobTicket updates)
-- ============================================================

DECLARE @OperatorID       INT           = 3;
DECLARE @ExecutionID      INT           = 1;
DECLARE @Notes            VARCHAR(MAX)  = 'Run completed. Surface finish within tolerance.';
-- Optimistic lock: C# sends back the StartedAt it read when displaying the job
DECLARE @ExpectedStartedAt DATETIME2    = '2024-12-15 08:05:00.0000000';

DECLARE @ExecOperatorID  INT;
DECLARE @ActualStartedAt DATETIME2;
DECLARE @CompletedAt     DATETIME2;

BEGIN TRY
    BEGIN TRANSACTION CompleteJob;

    -- ── Step 1: Read the execution row ───────────────────────
    SELECT
        @ExecOperatorID  = je.OperatorID,
        @ActualStartedAt = je.StartedAt,
        @CompletedAt     = je.CompletedAt
    FROM JobExecution je WITH (ROWLOCK)
    WHERE je.ExecutionID = @ExecutionID;

    -- ── Step 2: Business rule — must be the claiming operator ─
    IF @ExecOperatorID <> @OperatorID
    BEGIN
        RAISERROR(
            'COMPLETE FAILED: This execution record belongs to a different operator.',
            16, 1
        );
    END;

    -- ── Step 3: Business rule — job must have been started ───
    IF @ActualStartedAt IS NULL
    BEGIN
        RAISERROR(
            'COMPLETE FAILED: Cannot complete a job that has not been started.',
            16, 1
        );
    END;

    -- ── Step 4: Idempotency guard — not already completed ────
    IF @CompletedAt IS NOT NULL
    BEGIN
        RAISERROR(
            'COMPLETE FAILED: This job has already been completed.',
            16, 1
        );
    END;

    -- ── Step 5: Optimistic concurrency check ─────────────────
    -- If StartedAt differs from what the C# layer read, someone else
    -- modified the row between the operator opening the terminal
    -- and clicking "End Job". Reject to avoid overwriting unknown changes.
    IF @ActualStartedAt <> @ExpectedStartedAt
    BEGIN
        RAISERROR(
            'COMPLETE FAILED: Concurrency conflict detected. The execution record was modified by another process. Please refresh and try again.',
            16, 1
        );
    END;

    -- ── Step 6: Set CompletedAt — trigger fires automatically ─
    -- trg_SetMachineIdleOnComplete fires here:
    --   → Machine.Status = 'Idle'
    --   → JobTicket.Status = 'Complete'
    UPDATE JobExecution
    SET
        CompletedAt = GETDATE(),
        Notes       = @Notes
    WHERE ExecutionID = @ExecutionID;

    COMMIT TRANSACTION CompleteJob;

    SELECT
        'SUCCESS'                       AS Result,
        'Job completed successfully. Machine released to Idle.' AS Message;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION CompleteJob;

    SELECT
        'ERROR'         AS Result,
        ERROR_MESSAGE() AS Message,
        ERROR_NUMBER()  AS ErrorCode;
END CATCH;
GO


-- ── Departments ─────────────────────────────────────────────
INSERT INTO Department (DepartmentName, FloorSection) VALUES
    ('CNC Machining',    'A-Wing'),
    ('Hydraulics',       'B-Wing'),
    ('Assembly',         'C-Wing'),
    ('Quality Control',  'D-Wing');
GO

-- ── Shifts ──────────────────────────────────────────────────
INSERT INTO Shift (ShiftName, StartTime, EndTime) VALUES
    ('Morning', '06:00', '14:00'),
    ('Evening', '14:00', '22:00'),
    ('Night',   '22:00', '06:00');
GO

-- ── Machine Types ────────────────────────────────────────────
INSERT INTO MachineType (TypeName) VALUES
    ('CNC Lathe'),
    ('Hydraulic Press'),
    ('Robotic Arm'),
    ('Milling Machine'),
    ('Coordinate Measuring Machine');
GO

-- ── Machines ────────────────────────────────────────────────
INSERT INTO Machine (SerialNumber, MachineName, MachineTypeID, DepartmentID, Status, LastMaintenanceDate) VALUES
    ('CNC-001', 'Lathe Alpha',     1, 1, 'Idle',        '2024-11-01'),
    ('CNC-002', 'Lathe Beta',      1, 1, 'Idle',        '2024-10-15'),
    ('HYD-001', 'Press Station 1', 2, 2, 'Maintenance', '2024-09-20'),
    ('ROB-001', 'Arm Unit A',      3, 3, 'Idle',        '2024-12-01'),
    ('MIL-001', 'Mill Station 1',  4, 1, 'Idle',        '2024-11-20');
GO

-- ── Personnel: Managers ─────────────────────────────────────
INSERT INTO Personnel (FirstName, LastName, Email, PhoneNumber, HireDate, IsActive, Role) VALUES
    ('Kemal',  'Arslan',  'k.arslan@nmes.com',  '555-0201', '2019-01-10', 1, 'Manager'),
    ('Fatma',  'Demir',   'f.demir@nmes.com',   '555-0202', '2020-03-22', 1, 'Manager');
GO

INSERT INTO Manager (PersonnelID, DepartmentID, AccessLevel) VALUES
    (1, 1, 3),   -- Kemal Arslan | CNC Machining | Admin
    (2, 2, 2);   -- Fatma Demir  | Hydraulics    | Floor Manager
GO

-- ── Personnel: Operators ────────────────────────────────────
INSERT INTO Personnel (FirstName, LastName, Email, PhoneNumber, HireDate, IsActive, Role) VALUES
    ('Mehmet', 'Yilmaz',  'm.yilmaz@nmes.com',  '555-0101', '2021-06-01', 1, 'Operator'),
    ('Ayse',   'Kaya',    'a.kaya@nmes.com',    '555-0102', '2022-01-15', 1, 'Operator'),
    ('Ali',    'Celik',   'a.celik@nmes.com',   '555-0103', '2021-09-10', 1, 'Operator');
GO

INSERT INTO Operator (PersonnelID, BadgeNumber, ShiftID) VALUES
    (3, 'OP-2021-001', 1),   -- Mehmet | Morning
    (4, 'OP-2022-001', 2),   -- Ayse   | Evening
    (5, 'OP-2021-002', 1);   -- Ali    | Morning
GO

-- ── Operator Licenses ────────────────────────────────────────
INSERT INTO OperatorLicense (OperatorID, MachineTypeID, IssuedDate) VALUES
    (3, 1, '2021-07-01'),   -- Mehmet licensed for CNC Lathe
    (3, 4, '2022-01-10'),   -- Mehmet licensed for Milling Machine
    (4, 2, '2022-02-20'),   -- Ayse   licensed for Hydraulic Press
    (5, 1, '2022-03-05'),   -- Ali    licensed for CNC Lathe
    (5, 3, '2023-06-01');   -- Ali    licensed for Robotic Arm
GO

-- ── Job Tickets (initial pending batch) ─────────────────────
INSERT INTO JobTicket (Title, Description, RequiredMachineTypeID, CreatedByManagerID, Status, EstimatedDuration) VALUES
    ('Shaft Turning Batch A',    'Turn 50 steel shafts to 25mm diameter', 1, 1, 'Pending', 180),
    ('Housing Press Fit Run',    'Press fit 20 bearing housings',         2, 2, 'Pending', 120),
    ('Bracket Milling Run',      'Mill 30 aluminium bracket blanks',      4, 1, 'Pending', 240),
    ('Assembly Arm Calibration', 'Recalibrate robotic arm zero point',    3, 1, 'Pending',  60);
GO
