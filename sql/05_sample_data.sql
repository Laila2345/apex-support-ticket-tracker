-- =====================================================================
-- 05_sample_data.sql : demo data
-- Dates are relative to "now", so the dashboard always shows a mix of
-- on-track, at-risk, overdue and resolved tickets.
-- =====================================================================

INSERT INTO sla_policies (priority, response_hours, resolution_hours, sort_order) VALUES ('CRITICAL',  1,   4, 1);
INSERT INTO sla_policies (priority, response_hours, resolution_hours, sort_order) VALUES ('HIGH',      4,  24, 2);
INSERT INTO sla_policies (priority, response_hours, resolution_hours, sort_order) VALUES ('MEDIUM',    8,  72, 3);
INSERT INTO sla_policies (priority, response_hours, resolution_hours, sort_order) VALUES ('LOW',      24, 120, 4);

INSERT INTO customers (name, email, company) VALUES ('Youssef Amrani', 'y.amrani@atlasretail.example',  'Atlas Retail');
INSERT INTO customers (name, email, company) VALUES ('Sara Bennani',   's.bennani@sudlogistics.example', 'Sud Logistics');
INSERT INTO customers (name, email, company) VALUES ('Karim Idrissi',  'k.idrissi@medbank.example',     'MedBank');
INSERT INTO customers (name, email, company) VALUES ('Nadia Ouali',    'n.ouali@agritech.example',      'AgriTech Souss');
INSERT INTO customers (name, email, company) VALUES ('Omar Tazi',      'o.tazi@hotelocean.example',     'Hotel Ocean');

INSERT INTO products (name, version) VALUES ('Oracle Database',           '23ai');
INSERT INTO products (name, version) VALUES ('Oracle APEX',               '24.2');
INSERT INTO products (name, version) VALUES ('OCI Object Storage',        NULL);
INSERT INTO products (name, version) VALUES ('Oracle REST Data Services', '24.4');

INSERT INTO agents (full_name, email, team) VALUES ('Amine Alaoui',  'amine.alaoui@support.example',  'Database');
INSERT INTO agents (full_name, email, team) VALUES ('Hind Chraibi',  'hind.chraibi@support.example',  'APEX');
INSERT INTO agents (full_name, email, team) VALUES ('Rachid Berrada','rachid.berrada@support.example','Cloud');
INSERT INTO agents (full_name, email, team) VALUES ('Salma Kettani', 'salma.kettani@support.example', 'Database');

DECLARE
    FUNCTION cust (p_email VARCHAR2) RETURN NUMBER IS
        l NUMBER;
    BEGIN
        SELECT customer_id INTO l FROM customers WHERE email = p_email;
        RETURN l;
    END;

    FUNCTION prod (p_name VARCHAR2) RETURN NUMBER IS
        l NUMBER;
    BEGIN
        SELECT product_id INTO l FROM products WHERE name = p_name;
        RETURN l;
    END;

    FUNCTION agent (p_email VARCHAR2) RETURN NUMBER IS
        l NUMBER;
    BEGIN
        IF p_email IS NULL THEN RETURN NULL; END IF;
        SELECT agent_id INTO l FROM agents WHERE email = p_email;
        RETURN l;
    END;

    -- p_age_h      : ticket opened this many hours ago
    -- p_resp_h     : first agent reply this many hours after opening (NULL = no reply yet)
    -- p_resolved_h : resolved this many hours after opening (NULL = still open)
    PROCEDURE add_ticket (
        p_title      VARCHAR2,
        p_desc       VARCHAR2,
        p_cust       VARCHAR2,
        p_prod       VARCHAR2,
        p_priority   VARCHAR2,
        p_status     VARCHAR2,
        p_agent      VARCHAR2,
        p_age_h      NUMBER,
        p_resp_h     NUMBER,
        p_resolved_h NUMBER,
        p_customer_reply VARCHAR2 DEFAULT NULL
    ) IS
        l_created TIMESTAMP WITH TIME ZONE := SYSTIMESTAMP - NUMTODSINTERVAL(p_age_h, 'HOUR');
        l_id      NUMBER;
        l_cust    NUMBER := cust(p_cust);   -- local functions cannot be called inside SQL,
        l_prod    NUMBER := prod(p_prod);   -- so look the ids up in PL/SQL first
        l_agent   NUMBER := agent(p_agent);
        l_author  agents.full_name%TYPE := 'Support Team';
    BEGIN
        INSERT INTO tickets (title, description, customer_id, product_id, priority,
                             status, assigned_agent_id, created_at, resolved_at)
        VALUES (p_title, p_desc, l_cust, l_prod, p_priority,
                p_status, l_agent, l_created,
                CASE WHEN p_resolved_h IS NOT NULL
                     THEN l_created + NUMTODSINTERVAL(p_resolved_h, 'HOUR') END)
        RETURNING ticket_id INTO l_id;

        IF l_agent IS NOT NULL THEN
            SELECT full_name INTO l_author FROM agents WHERE agent_id = l_agent;
        END IF;

        IF p_resp_h IS NOT NULL THEN
            INSERT INTO ticket_comments (ticket_id, author_type, author_name, body, created_at)
            VALUES (l_id, 'AGENT', l_author,
                    'Thank you for reporting this. I am looking into it and will update you shortly.',
                    l_created + NUMTODSINTERVAL(p_resp_h, 'HOUR'));
        END IF;

        IF p_customer_reply IS NOT NULL THEN
            INSERT INTO ticket_comments (ticket_id, author_type, author_name, body, created_at)
            SELECT l_id, 'CUSTOMER', c.name, p_customer_reply,
                   l_created + NUMTODSINTERVAL(NVL(p_resp_h, 0) + 0.5, 'HOUR')
              FROM customers c
             WHERE c.email = p_cust;
        END IF;
    END add_ticket;
BEGIN
    add_ticket('Production database not starting after patch',
               'After applying the quarterly patch the instance fails with ORA-01034.',
               'k.idrissi@medbank.example', 'Oracle Database', 'CRITICAL', 'IN_PROGRESS',
               'amine.alaoui@support.example', 1.5, 0.5, NULL,
               'Alert log attached. We are fully down.');

    add_ticket('APEX application returns 404 for all pages',
               'Since this morning every page of our order app returns 404 through ORDS.',
               'y.amrani@atlasretail.example', 'Oracle REST Data Services', 'CRITICAL', 'IN_PROGRESS',
               'hind.chraibi@support.example', 3.5, 0.75, NULL);

    add_ticket('Slow query on sales report',
               'Monthly sales report takes 12 minutes instead of 30 seconds.',
               's.bennani@sudlogistics.example', 'Oracle Database', 'HIGH', 'WAITING_CUSTOMER',
               'salma.kettani@support.example', 30, 2, NULL);

    add_ticket('Cannot upload files larger than 100 MB',
               'Upload to the bucket fails with a timeout for large files.',
               'n.ouali@agritech.example', 'OCI Object Storage', 'HIGH', 'NEW',
               NULL, 2, NULL, NULL);

    add_ticket('Interactive Grid not saving changes',
               'Edits in the IG are lost after clicking Save.',
               'o.tazi@hotelocean.example', 'Oracle APEX', 'HIGH', 'RESOLVED',
               'hind.chraibi@support.example', 50, 1, 10,
               'Confirmed, it works now. Thank you!');

    add_ticket('ORA-01555 snapshot too old during batch job',
               'Nightly batch fails intermittently with ORA-01555.',
               'k.idrissi@medbank.example', 'Oracle Database', 'MEDIUM', 'IN_PROGRESS',
               'amine.alaoui@support.example', 60, 6, NULL);

    add_ticket('Login page shows wrong language',
               'The APEX login page appears in English instead of French.',
               'y.amrani@atlasretail.example', 'Oracle APEX', 'MEDIUM', 'ASSIGNED',
               'hind.chraibi@support.example', 80, 12, NULL);

    add_ticket('Pre-authenticated request expired too early',
               'PAR links stop working after one day instead of seven.',
               'n.ouali@agritech.example', 'OCI Object Storage', 'MEDIUM', 'CLOSED',
               'rachid.berrada@support.example', 120, 3, 90);

    add_ticket('Question about REST pagination',
               'How do we change the default page size of ORDS REST endpoints?',
               's.bennani@sudlogistics.example', 'Oracle REST Data Services', 'LOW', 'NEW',
               NULL, 10, NULL, NULL);

    add_ticket('Request for documentation on backup retention',
               'Which retention policy is recommended for our environment?',
               'o.tazi@hotelocean.example', 'Oracle Database', 'LOW', 'RESOLVED',
               'salma.kettani@support.example', 200, 20, 48);

    add_ticket('Email notifications not sent from APEX',
               'APEX_MAIL.SEND runs without error but no email is received.',
               'o.tazi@hotelocean.example', 'Oracle APEX', 'MEDIUM', 'RESOLVED',
               'hind.chraibi@support.example', 40, 2, 20);

    add_ticket('Tablespace full on reporting database',
               'Inserts failing with ORA-01653 unable to extend table.',
               'y.amrani@atlasretail.example', 'Oracle Database', 'CRITICAL', 'CLOSED',
               'amine.alaoui@support.example', 30, 0.5, 3);
END;
/

-- an internal note (not visible to the customer, does not count as first response)
INSERT INTO ticket_comments (ticket_id, author_type, author_name, body, is_internal)
SELECT ticket_id, 'AGENT', 'Amine Alaoui',
       'Looks like the patch changed the SPFILE location. Checking with the DBA team.', 'Y'
  FROM tickets
 WHERE title = 'Production database not starting after patch';

COMMIT;
