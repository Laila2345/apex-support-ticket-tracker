-- =====================================================================
-- 04_views.sql : SLA tracking and dashboard views
-- =====================================================================

-- One row per ticket with its SLA deadlines and SLA state
--   ON_TRACK : open, more than 25% of the resolution window left
--   AT_RISK  : open, less than 25% of the resolution window left
--   BREACHED : open and past the deadline, or resolved late
--   MET      : resolved on time
CREATE OR REPLACE VIEW v_ticket_sla AS
WITH base AS (
    SELECT t.ticket_id,
           t.title,
           t.status,
           t.priority,
           s.sort_order                                             AS priority_order,
           c.name                                                   AS customer_name,
           c.company                                                AS customer_company,
           p.name                                                   AS product_name,
           a.full_name                                              AS agent_name,
           t.assigned_agent_id,
           t.created_at,
           t.first_response_at,
           t.resolved_at,
           s.response_hours,
           s.resolution_hours,
           t.created_at + NUMTODSINTERVAL(s.response_hours,   'HOUR') AS response_due,
           t.created_at + NUMTODSINTERVAL(s.resolution_hours, 'HOUR') AS resolution_due,
           CASE WHEN t.status IN ('RESOLVED','CLOSED') THEN 'N' ELSE 'Y' END AS is_open
      FROM tickets      t
      JOIN sla_policies s ON s.priority    = t.priority
      JOIN customers    c ON c.customer_id = t.customer_id
      JOIN products     p ON p.product_id  = t.product_id
      LEFT JOIN agents  a ON a.agent_id    = t.assigned_agent_id
)
SELECT b.*,
       -- response SLA
       CASE WHEN NVL(b.first_response_at, SYSTIMESTAMP) > b.response_due
            THEN 'Y' ELSE 'N' END                                   AS response_breached,
       -- resolution SLA
       CASE WHEN NVL(b.resolved_at, SYSTIMESTAMP) > b.resolution_due
            THEN 'Y' ELSE 'N' END                                   AS resolution_breached,
       CASE
           WHEN b.is_open = 'N' AND b.resolved_at <= b.resolution_due THEN 'MET'
           WHEN b.is_open = 'N'                                       THEN 'BREACHED'
           WHEN SYSTIMESTAMP > b.resolution_due                       THEN 'BREACHED'
           WHEN SYSTIMESTAMP > b.resolution_due
                               - NUMTODSINTERVAL(b.resolution_hours * 0.25, 'HOUR') THEN 'AT_RISK'
           ELSE 'ON_TRACK'
       END                                                          AS sla_state,
       -- hours left before the resolution deadline (negative = overdue), open tickets only
       CASE WHEN b.is_open = 'Y' THEN
           ROUND(  EXTRACT(DAY    FROM (b.resolution_due - SYSTIMESTAMP)) * 24
                 + EXTRACT(HOUR   FROM (b.resolution_due - SYSTIMESTAMP))
                 + EXTRACT(MINUTE FROM (b.resolution_due - SYSTIMESTAMP)) / 60, 1)
       END                                                          AS hours_remaining,
       -- time to resolve, closed tickets only
       CASE WHEN b.is_open = 'N' THEN
           ROUND(  EXTRACT(DAY    FROM (b.resolved_at - b.created_at)) * 24
                 + EXTRACT(HOUR   FROM (b.resolved_at - b.created_at))
                 + EXTRACT(MINUTE FROM (b.resolved_at - b.created_at)) / 60, 1)
       END                                                          AS resolution_time_hours
  FROM base b;

-- Single-row KPI view for the dashboard cards
CREATE OR REPLACE VIEW v_dashboard_kpis AS
SELECT COUNT(CASE WHEN is_open = 'Y' THEN 1 END)                              AS open_tickets,
       COUNT(CASE WHEN is_open = 'Y' AND sla_state = 'BREACHED' THEN 1 END)   AS overdue_tickets,
       COUNT(CASE WHEN is_open = 'Y' AND sla_state = 'AT_RISK'  THEN 1 END)   AS at_risk_tickets,
       COUNT(CASE WHEN is_open = 'N' THEN 1 END)                              AS resolved_tickets,
       COUNT(CASE WHEN is_open = 'Y' AND assigned_agent_id IS NULL THEN 1 END) AS unassigned_tickets,
       ROUND(AVG(resolution_time_hours), 1)                                   AS avg_resolution_hours,
       -- % of resolved tickets that met the resolution SLA
       ROUND(100 * COUNT(CASE WHEN sla_state = 'MET' THEN 1 END)
                 / NULLIF(COUNT(CASE WHEN is_open = 'N' THEN 1 END), 0), 1)   AS sla_compliance_pct
  FROM v_ticket_sla;

-- Workload per agent (for a bar chart)
CREATE OR REPLACE VIEW v_agent_workload AS
SELECT a.agent_id,
       a.full_name                                                       AS agent_name,
       a.team,
       COUNT(CASE WHEN v.is_open = 'Y' THEN 1 END)                        AS open_tickets,
       COUNT(CASE WHEN v.is_open = 'Y' AND v.sla_state = 'BREACHED' THEN 1 END) AS overdue_tickets,
       COUNT(CASE WHEN v.is_open = 'N' THEN 1 END)                        AS resolved_tickets
  FROM agents a
  LEFT JOIN v_ticket_sla v ON v.assigned_agent_id = a.agent_id
 WHERE a.active = 'Y'
 GROUP BY a.agent_id, a.full_name, a.team;
