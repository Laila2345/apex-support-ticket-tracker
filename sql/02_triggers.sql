-- =====================================================================
-- 02_triggers.sql : business rules enforced in the database
-- =====================================================================

-- Keep updated_at / resolved_at consistent with the status
CREATE OR REPLACE TRIGGER tickets_biu
    BEFORE INSERT OR UPDATE ON tickets
    FOR EACH ROW
BEGIN
    :new.updated_at := SYSTIMESTAMP;

    -- moving to RESOLVED/CLOSED: stamp the resolution time if missing
    IF :new.status IN ('RESOLVED','CLOSED') AND :new.resolved_at IS NULL THEN
        :new.resolved_at := SYSTIMESTAMP;
    END IF;

    -- reopened ticket: the SLA clock is running again
    IF UPDATING AND :old.status IN ('RESOLVED','CLOSED')
       AND :new.status NOT IN ('RESOLVED','CLOSED') THEN
        :new.resolved_at := NULL;
    END IF;

    -- assigning an agent to a NEW ticket moves it to ASSIGNED
    IF :new.assigned_agent_id IS NOT NULL AND :new.status = 'NEW' THEN
        :new.status := 'ASSIGNED';
    END IF;
END;
/

-- Record every status change (and the creation) in the history table
CREATE OR REPLACE TRIGGER tickets_status_hist_aiu
    AFTER INSERT OR UPDATE OF status ON tickets
    FOR EACH ROW
DECLARE
    l_old_status tickets.status%TYPE;
    l_user       VARCHAR2(100);
BEGIN
    IF UPDATING THEN
        l_old_status := :old.status;
    END IF;

    IF INSERTING OR NVL(l_old_status, '#') <> :new.status THEN
        l_user := COALESCE(SYS_CONTEXT('APEX$SESSION', 'APP_USER'), USER);

        INSERT INTO ticket_status_history (ticket_id, old_status, new_status, changed_by)
        VALUES (:new.ticket_id, l_old_status, :new.status, l_user);
    END IF;
END;
/

-- The first public agent reply counts as the "first response" for the SLA
CREATE OR REPLACE TRIGGER comments_first_response_ai
    AFTER INSERT ON ticket_comments
    FOR EACH ROW
    WHEN (new.author_type = 'AGENT' AND new.is_internal = 'N')
BEGIN
    UPDATE tickets
       SET first_response_at = :new.created_at
     WHERE ticket_id = :new.ticket_id
       AND first_response_at IS NULL;
END;
/
