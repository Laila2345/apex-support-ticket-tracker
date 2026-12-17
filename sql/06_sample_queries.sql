-- =====================================================================
-- 06_sample_queries.sql : queries to try after install
-- =====================================================================

-- Dashboard numbers
SELECT * FROM v_dashboard_kpis;

-- Open tickets, most urgent first
SELECT ticket_id, title, priority, status, agent_name, sla_state, hours_remaining
  FROM v_ticket_sla
 WHERE is_open = 'Y'
 ORDER BY CASE sla_state WHEN 'BREACHED' THEN 1 WHEN 'AT_RISK' THEN 2 ELSE 3 END,
          priority_order, hours_remaining;

-- Tickets that missed the first-response SLA
SELECT ticket_id, title, priority, response_due, first_response_at
  FROM v_ticket_sla
 WHERE response_breached = 'Y';

-- Agent workload
SELECT * FROM v_agent_workload ORDER BY open_tickets DESC;

-- Full history of one ticket
SELECT h.changed_at, h.old_status, h.new_status, h.changed_by
  FROM ticket_status_history h
 WHERE h.ticket_id = 1
 ORDER BY h.changed_at;

-- Use the API: assign the unassigned HIGH ticket and start working on it
DECLARE
    l_ticket NUMBER;
    l_agent  NUMBER;
BEGIN
    SELECT ticket_id INTO l_ticket FROM tickets WHERE title LIKE 'Cannot upload files%';
    SELECT agent_id  INTO l_agent  FROM agents  WHERE email = 'rachid.berrada@support.example';

    ticket_api.assign_ticket(l_ticket, l_agent);            -- NEW -> ASSIGNED
    ticket_api.change_status(l_ticket, 'IN_PROGRESS');      -- ASSIGNED -> IN_PROGRESS
    ticket_api.add_comment(l_ticket, 'AGENT', 'Rachid Berrada',
        'Please try a multipart upload for files over 100 MB and tell me if the timeout persists.');
    ticket_api.change_status(l_ticket, 'WAITING_CUSTOMER');
    COMMIT;
END;
/

-- This one must FAIL with ORA-20020 (a NEW ticket cannot jump to RESOLVED)
DECLARE
    l_ticket NUMBER;
BEGIN
    SELECT ticket_id INTO l_ticket FROM tickets WHERE title = 'Question about REST pagination';
    ticket_api.change_status(l_ticket, 'RESOLVED');
END;
/
