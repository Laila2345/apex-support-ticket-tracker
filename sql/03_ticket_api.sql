-- =====================================================================
-- 03_ticket_api.sql : PL/SQL package used by the APEX pages
-- All ticket actions go through here so the rules live in one place.
-- =====================================================================

CREATE OR REPLACE PACKAGE ticket_api AS

    FUNCTION create_ticket (
        p_title        IN tickets.title%TYPE,
        p_description  IN tickets.description%TYPE,
        p_customer_id  IN tickets.customer_id%TYPE,
        p_product_id   IN tickets.product_id%TYPE,
        p_priority     IN tickets.priority%TYPE DEFAULT 'MEDIUM'
    ) RETURN tickets.ticket_id%TYPE;

    PROCEDURE assign_ticket (
        p_ticket_id IN tickets.ticket_id%TYPE,
        p_agent_id  IN agents.agent_id%TYPE
    );

    PROCEDURE change_status (
        p_ticket_id  IN tickets.ticket_id%TYPE,
        p_new_status IN tickets.status%TYPE
    );

    PROCEDURE add_comment (
        p_ticket_id   IN ticket_comments.ticket_id%TYPE,
        p_author_type IN ticket_comments.author_type%TYPE,
        p_author_name IN ticket_comments.author_name%TYPE,
        p_body        IN ticket_comments.body%TYPE,
        p_is_internal IN ticket_comments.is_internal%TYPE DEFAULT 'N'
    );

    -- TRUE if a ticket may go from p_from to p_to
    FUNCTION is_valid_transition (
        p_from IN VARCHAR2,
        p_to   IN VARCHAR2
    ) RETURN BOOLEAN;

END ticket_api;
/

CREATE OR REPLACE PACKAGE BODY ticket_api AS

    FUNCTION create_ticket (
        p_title        IN tickets.title%TYPE,
        p_description  IN tickets.description%TYPE,
        p_customer_id  IN tickets.customer_id%TYPE,
        p_product_id   IN tickets.product_id%TYPE,
        p_priority     IN tickets.priority%TYPE DEFAULT 'MEDIUM'
    ) RETURN tickets.ticket_id%TYPE
    IS
        l_id tickets.ticket_id%TYPE;
    BEGIN
        INSERT INTO tickets (title, description, customer_id, product_id, priority)
        VALUES (p_title, p_description, p_customer_id, p_product_id, p_priority)
        RETURNING ticket_id INTO l_id;
        RETURN l_id;
    END create_ticket;

    FUNCTION is_valid_transition (
        p_from IN VARCHAR2,
        p_to   IN VARCHAR2
    ) RETURN BOOLEAN
    IS
    BEGIN
        IF p_from IS NULL OR p_to IS NULL THEN
            RETURN FALSE;
        END IF;

        RETURN CASE p_from
            WHEN 'NEW'              THEN p_to IN ('ASSIGNED','IN_PROGRESS','CLOSED')
            WHEN 'ASSIGNED'         THEN p_to IN ('IN_PROGRESS','WAITING_CUSTOMER','RESOLVED')
            WHEN 'IN_PROGRESS'      THEN p_to IN ('WAITING_CUSTOMER','RESOLVED')
            WHEN 'WAITING_CUSTOMER' THEN p_to IN ('IN_PROGRESS','RESOLVED','CLOSED')
            WHEN 'RESOLVED'         THEN p_to IN ('CLOSED','IN_PROGRESS')   -- reopen
            WHEN 'CLOSED'           THEN p_to IN ('IN_PROGRESS')            -- reopen
            ELSE FALSE
        END;
    END is_valid_transition;

    PROCEDURE assign_ticket (
        p_ticket_id IN tickets.ticket_id%TYPE,
        p_agent_id  IN agents.agent_id%TYPE
    )
    IS
        l_active agents.active%TYPE;
    BEGIN
        SELECT active INTO l_active FROM agents WHERE agent_id = p_agent_id;
        IF l_active <> 'Y' THEN
            raise_application_error(-20010, 'Agent ' || p_agent_id || ' is not active.');
        END IF;

        UPDATE tickets
           SET assigned_agent_id = p_agent_id   -- trigger moves NEW -> ASSIGNED
         WHERE ticket_id = p_ticket_id;

        IF SQL%ROWCOUNT = 0 THEN
            raise_application_error(-20011, 'Ticket ' || p_ticket_id || ' not found.');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            raise_application_error(-20012, 'Agent ' || p_agent_id || ' not found.');
    END assign_ticket;

    PROCEDURE change_status (
        p_ticket_id  IN tickets.ticket_id%TYPE,
        p_new_status IN tickets.status%TYPE
    )
    IS
        l_current tickets.status%TYPE;
    BEGIN
        SELECT status INTO l_current
          FROM tickets
         WHERE ticket_id = p_ticket_id
           FOR UPDATE;

        IF NOT is_valid_transition(l_current, p_new_status) THEN
            raise_application_error(-20020,
                'Invalid status change: ' || l_current || ' -> ' || p_new_status);
        END IF;

        UPDATE tickets SET status = p_new_status WHERE ticket_id = p_ticket_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            raise_application_error(-20011, 'Ticket ' || p_ticket_id || ' not found.');
    END change_status;

    PROCEDURE add_comment (
        p_ticket_id   IN ticket_comments.ticket_id%TYPE,
        p_author_type IN ticket_comments.author_type%TYPE,
        p_author_name IN ticket_comments.author_name%TYPE,
        p_body        IN ticket_comments.body%TYPE,
        p_is_internal IN ticket_comments.is_internal%TYPE DEFAULT 'N'
    )
    IS
    BEGIN
        INSERT INTO ticket_comments (ticket_id, author_type, author_name, body, is_internal)
        VALUES (p_ticket_id, p_author_type, p_author_name, p_body, p_is_internal);

        -- customer answered while we were waiting on them: back to the agent
        IF p_author_type = 'CUSTOMER' THEN
            UPDATE tickets
               SET status = 'IN_PROGRESS'
             WHERE ticket_id = p_ticket_id
               AND status = 'WAITING_CUSTOMER';
        END IF;
    END add_comment;

END ticket_api;
/
