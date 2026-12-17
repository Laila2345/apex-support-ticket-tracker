-- =====================================================================
-- 00_drop.sql : removes everything (run before reinstalling)
-- =====================================================================
BEGIN
    FOR o IN (
        SELECT 'VIEW v_agent_workload'           AS stmt FROM dual UNION ALL
        SELECT 'VIEW v_dashboard_kpis'                   FROM dual UNION ALL
        SELECT 'VIEW v_ticket_sla'                       FROM dual UNION ALL
        SELECT 'PACKAGE ticket_api'                      FROM dual UNION ALL
        SELECT 'TABLE ticket_status_history CASCADE CONSTRAINTS PURGE' FROM dual UNION ALL
        SELECT 'TABLE ticket_comments CASCADE CONSTRAINTS PURGE'       FROM dual UNION ALL
        SELECT 'TABLE tickets CASCADE CONSTRAINTS PURGE'               FROM dual UNION ALL
        SELECT 'TABLE agents CASCADE CONSTRAINTS PURGE'                FROM dual UNION ALL
        SELECT 'TABLE products CASCADE CONSTRAINTS PURGE'              FROM dual UNION ALL
        SELECT 'TABLE customers CASCADE CONSTRAINTS PURGE'             FROM dual UNION ALL
        SELECT 'TABLE sla_policies CASCADE CONSTRAINTS PURGE'          FROM dual
    ) LOOP
        BEGIN
            EXECUTE IMMEDIATE 'DROP ' || o.stmt;
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE NOT IN (-942, -4043) THEN RAISE; END IF;  -- ignore "does not exist"
        END;
    END LOOP;
END;
/
