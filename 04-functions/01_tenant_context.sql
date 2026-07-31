-- ==============================================================================
-- File: 01_audit_triggers.sql
-- Purpose: Immutable Audit Logging via Triggers
-- Schema: audit
-- ==============================================================================

-- 1. Create the Audit Log Table
CREATE TABLE audit.issue_history (
    history_id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    
    -- We deliberately DO NOT use foreign keys here. 
    -- If an issue or tenant is hard-deleted, we still must retain the historical audit log.
    tenant_id UUID NOT NULL,
    issue_id UUID NOT NULL,
    
    -- The user who executed the query (pulled from our session variables)
    actor_user_id UUID, 
    
    action VARCHAR(10) NOT NULL CHECK (action IN ('INSERT', 'UPDATE', 'DELETE')),
    
    -- Storing the entire row state as JSONB allows us to reconstruct past states easily
    old_data JSONB,
    new_data JSONB,
    
    changed_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Index for querying history of a specific ticket quickly
CREATE INDEX idx_audit_issue_id ON audit.issue_history (issue_id);
-- Index for tenant-wide compliance exports
CREATE INDEX idx_audit_tenant_id ON audit.issue_history (tenant_id);

-- ==============================================================================
-- 2. Define the Trigger Function
-- ==============================================================================

CREATE OR REPLACE FUNCTION audit.log_issue_changes()
RETURNS TRIGGER AS $$
DECLARE 
BEGIN
    -- Read the session variable we set in our API to know WHO is making the change
    v_current_user_id := identity.get_current_user_id();

    IF TG_OP = 'INSERT' THEN
        INSERT INTO audit.issue_history (tenant_id, issue_id, actor_user_id, action, new_data)
        VALUES (NEW.tenant_id, NEW.issue_id, v_current_user_id, 'INSERT', row_to_json(NEW)::jsonb);
        RETURN NEW;
        
    ELSIF TG_OP = 'UPDATE' THEN
        -- Optimization: Only write an audit log if the data actually changed.
        -- We cast rows to JSONB to easily compare if they are identical.
        IF row_to_json(OLD)::jsonb != row_to_json(NEW)::jsonb THEN
            INSERT INTO audit.issue_history (tenant_id, issue_id, actor_user_id, action, old_data, new_data)
            VALUES (NEW.tenant_id, NEW.issue_id, v_current_user_id, 'UPDATE', row_to_json(OLD)::jsonb, row_to_json(NEW)::jsonb);
        END IF;
        RETURN NEW;
        
    ELSIF TG_OP = 'DELETE' THEN
        INSERT INTO audit.issue_history (tenant_id, issue_id, actor_user_id, action, old_data)
        VALUES (OLD.tenant_id, OLD.issue_id, v_current_user_id, 'DELETE', row_to_json(OLD)::jsonb);
        RETURN OLD;
    END IF;
    
    RETURN NULL;
END;
$$ LANGUAGE plpgsql 
SECURITY DEFINER;
-- ==============================================================================
-- 3. Attach the Trigger to the Core Issues Table
-- ==============================================================================

CREATE TRIGGER trg_audit_issue_changes
AFTER INSERT OR UPDATE OR DELETE ON core.issues
FOR EACH ROW EXECUTE FUNCTION audit.log_issue_changes();

-- ==============================================================================
-- 4. RLS Policy for Audit Logs (Read-Only)
-- ==============================================================================

ALTER TABLE audit.issue_history ENABLE ROW LEVEL SECURITY;

-- Tenants can only READ their own history. 
-- Notice there is NO policy for UPDATE or DELETE. Audit logs are immutable.
CREATE POLICY audit_read_policy ON audit.issue_history
    FOR SELECT TO saas_api_user USING (tenant_id = identity.get_current_tenant_id());

GRANT SELECT ON audit.issue_history TO saas_api_user;