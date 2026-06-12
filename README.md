# ⚙️ Nano-MES — Manufacturing Execution System

A lightweight, web-based Manufacturing Execution System (MES) built with **ASP.NET Core MVC** and **Microsoft SQL Server**. Nano-MES provides real-time visibility into factory floor operations — tracking machines, operators, job tickets, and production runs from a single dashboard.

---

## 🏭 What Is It?

Nano-MES is a **factory floor management platform** designed for small-to-medium manufacturing environments. It replaces manual clipboards and spreadsheets with a live, role-aware web application that connects managers and operators in real time.

The system manages the full lifecycle of a production job:

```
Manager creates a job ticket
        ↓
Operator claims the job (machine is allocated)
        ↓
Operator starts the run (machine flips to "Running")
        ↓
Operator completes the run (machine released back to "Idle")
        ↓
Manager reviews the shift-end report
```

---

## ✨ Features

### 👥 Personnel Directory
- View all active personnel (Managers & Operators) in a unified list
- Role-based sub-type display: operators show their badge number & shift, managers show their department & access level
- Managers can register new operators directly from the UI

### 🏭 Live Machine Dashboard
- Real-time status grid for all 15 machines on the floor
- Color-coded cards: **Running** (green), **Idle** (grey), **Maintenance** (red)
- Shows which operator is currently on each running machine
- **Idle Analysis view** — highlights unoccupied machines using a LEFT JOIN query

### 📋 Job Dispatcher
- Displays all pending job tickets with required machine type and estimated duration
- Managers can **create new job tickets** from a clean form with machine type dropdown
- **Full Status view** — RIGHT JOIN analysis showing all tickets including never-executed ones

### 💻 Operator Terminal
- Operators can **claim**, **start**, and **complete** production jobs
- Three-step workflow protected by strict database-level concurrency controls:
  - **Claim** — prevents two operators from grabbing the same job simultaneously
  - **Start** — verifies machine is Idle before flipping it to Running
  - **Complete** — uses an optimistic concurrency token to protect long-running jobs
- All transaction errors (e.g. "job already claimed") surface as clean UI alerts, no crashes

### 📊 Shift-End Reports
- Full shift production log with operator, machine, job, and duration details
- **Gap Analysis view** — FULL JOIN showing which operators ran no jobs and detects any orphaned execution records

---

## 🔐 Role-Based Access Control

The system has two roles, each with a distinct permission set enforced at both the **application layer** and the **database level** via SQL Server roles:

| Feature | Manager | Operator |
|---|---|---|
| View Personnel Directory | ✅ | ✅ |
| Add New Operator | ✅ | ❌ |
| View Machine Dashboard | ✅ | ✅ |
| Create Job Ticket | ✅ | ❌ |
| View Job Queue | ✅ | ✅ |
| Claim / Start / Complete Jobs | ❌ | ✅ |
| View Shift Reports | ✅ | ❌ |

---

## 🛡️ Concurrency & Data Integrity

Nano-MES is built around **industrial-grade concurrency controls** to handle multi-user real-time operations safely:

- **SERIALIZABLE isolation + HOLDLOCK** on job claiming — prevents double-booking at the database lock level
- **UPDLOCK + ROWLOCK hints** on job start — row-level locking to block duplicate start requests
- **Optimistic concurrency token** on job completion — detects if another process modified the record during a long run
- **5 AFTER/INSTEAD OF triggers** handle automatic state transitions:
  - Machine flips to `Running` when a job starts
  - Machine reverts to `Idle` when a job completes
  - Operator license is validated before a claim is committed
  - Personnel records are soft-deleted (never hard-deleted) to preserve audit history

---

## 🗄️ Data Model

The system manages **10 database tables** organized in three dependency tiers:

```
Tier 2 (Support):   Department │ Shift │ MachineType │ Machine
Tier 1 (Personnel): Personnel ──► Operator  (badge, shift)
                              └──► Manager   (department, access level)
Tier 3 (Execution): JobTicket │ OperatorLicense │ JobExecution
```

Personnel uses a **Table-Per-Type (TPT) inheritance** pattern — `Operator` and `Manager` are separate sub-type tables that share the primary key of the base `Personnel` table.

---

## 🛠️ Tech Stack

| Layer | Technology |
|---|---|
| Web Framework | ASP.NET Core MVC (.NET 10) |
| Language | C# |
| Database | Microsoft SQL Server (T-SQL) |
| Data Access | ADO.NET (raw SQL — no ORM) |
| UI | Razor Views + Bootstrap 5 |
| State Management | ASP.NET Core Session |

---

## 🚀 Getting Started

### Prerequisites
- [.NET 10 SDK](https://dotnet.microsoft.com/download)
- Microsoft SQL Server (Express or Developer edition)
- SQL Server Management Studio (optional)

### 1. Set up the database

Run the master deployment script against your SQL Server instance:

```sql
-- In SSMS or sqlcmd:
sqlcmd -S localhost\SQLEXPRESS -E -i deploy_master.sql
```

This script creates the `NanoMES` database, all tables, views, triggers, roles, and seed data from scratch.

### 2. Configure the connection string

Open `Project/NanoMES/appsettings.Development.json` and verify the connection strings point to your SQL Server:

```json
{
  "ConnectionStrings": {
    "ManagerConnection": "Server=localhost\\SQLEXPRESS;Database=NanoMES;Trusted_Connection=True;TrustServerCertificate=True;",
    "OperatorConnection": "Server=localhost\\SQLEXPRESS;Database=NanoMES;Trusted_Connection=True;TrustServerCertificate=True;"
  }
}
```

> Windows Authentication (`Trusted_Connection=True`) is used for local development. No SQL login setup required.

### 3. Run the application

```bash
cd Project/NanoMES
dotnet watch run
```

Navigate to `http://localhost:5143` and select your role from the home page to begin.

---

## 📁 Project Structure

```
Nano-MES/
├── Project/
│   └── NanoMES/
│       ├── Controllers/          # MVC Controllers (5 modules)
│       ├── Repostories/          # ADO.NET data access layer
│       ├── Models/               # View models
│       ├── Views/                # Razor views per module
│       ├── appsettings.json      # Production connection strings
│       └── appsettings.Development.json
├── deploy_master.sql             # Full database deployment script
├── reset_and_seed.sql            # Re-seed script for fresh mock data
└── AboutProject/                 # Phase documentation
```

---

## 📸 Modules at a Glance

| Module | Route | Access |
|---|---|---|
| Home / Role Select | `/` | All |
| Personnel Directory | `/Personnel` | All |
| Live Machine Dashboard | `/Machine` | All |
| Job Dispatcher | `/JobTicket` | All |
| Operator Terminal | `/JobExecution/Terminal` | Operator only |
| Shift-End Report | `/Report` | Manager only |

---

*Built with ASP.NET Core MVC · SQL Server · ADO.NET · Bootstrap 5*
