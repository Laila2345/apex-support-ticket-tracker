# Support Ticket Tracker – Oracle APEX

A help-desk application built with **Oracle APEX** and **Oracle Database**.
It manages the full lifecycle of a support ticket (customers, products, priorities,
assignment, status changes and comments) and tracks **SLA deadlines and breaches**
on a dashboard.

## Features

- **Ticket lifecycle**: `NEW → ASSIGNED → IN_PROGRESS → WAITING_CUSTOMER → RESOLVED → CLOSED`, with reopening.
  Invalid status changes are rejected by the database (`ticket_api.change_status`).
- **SLA policies per priority**

  | Priority | First response | Resolution |
  |----------|---------------|------------|
  | CRITICAL | 1 h           | 4 h        |
  | HIGH     | 4 h           | 24 h       |
  | MEDIUM   | 8 h           | 72 h       |
  | LOW      | 24 h          | 120 h      |

- **SLA tracking view** (`v_ticket_sla`): response and resolution deadlines, breach flags,
  hours remaining and an SLA state per ticket: `ON_TRACK`, `AT_RISK` (less than 25% of the time left),
  `BREACHED` or `MET`.
- **Dashboard** (`v_dashboard_kpis`, `v_agent_workload`): open, overdue, at-risk, unassigned and
  resolved tickets, average resolution time, SLA compliance %, workload per agent.
- **Comments**: customer replies, public agent replies and internal notes. The first public
  agent reply automatically sets the first-response time.
- **Audit trail**: every status change is stored in `ticket_status_history`.

## Data model

```
customers ─┐
products ──┼──< tickets >── agents
sla_policies ┘     │
                   ├──< ticket_comments
                   └──< ticket_status_history
```

## Project structure

| File | Content |
|------|---------|
| `sql/00_drop.sql` | Removes all objects (to reinstall) |
| `sql/01_tables.sql` | Tables, constraints, indexes |
| `sql/02_triggers.sql` | Timestamps, auto-assignment status, status history, first response |
| `sql/03_ticket_api.sql` | PL/SQL package `ticket_api` (create, assign, change status, comment) |
| `sql/04_views.sql` | SLA view and dashboard views |
| `sql/05_sample_data.sql` | Demo data (dates relative to now) |
| `sql/06_sample_queries.sql` | Queries and API calls to try |
| `apex/` | APEX application export (`f<app_id>.sql`) |

## Installation

1. Get a free workspace on [apex.oracle.com](https://apex.oracle.com).
2. **SQL Workshop → SQL Scripts → Upload**, then run in this order:
   `01_tables.sql`, `02_triggers.sql`, `03_ticket_api.sql`, `04_views.sql`, `05_sample_data.sql`.
3. Check that each script finishes with no errors, then run `06_sample_queries.sql`.
4. Import the app: **App Builder → Import →** `apex/f<app_id>.sql`.

## APEX pages

| Page | Type | Source |
|------|------|--------|
| Dashboard | Cards + charts | `v_dashboard_kpis`, `v_ticket_sla`, `v_agent_workload` |
| Tickets | Interactive Report | `v_ticket_sla` (SLA state highlighted) |
| Ticket details | Form + comments report + history | `tickets`, `ticket_comments`, `ticket_status_history` |
| Customers / Products / Agents | Interactive Grids | base tables |

## Tech

Oracle APEX · Oracle Database (SQL, PL/SQL, views, triggers) · Universal Theme
