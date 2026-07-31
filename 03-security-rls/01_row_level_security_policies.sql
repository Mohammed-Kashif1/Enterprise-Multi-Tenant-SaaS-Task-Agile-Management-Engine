-- ==============================================================================
-- File: 01_row_level_security_policies.sql
-- Purpose: Enforce strict multi-tenant data isolation.
-- Schema: identity
-- ==============================================================================

-- 1. Helper Functions to extract Session Variables safely
-- We use STABLE so PostgreSQL only evaluates this once per query, not row-by-row.
-- The 'TRUE' parameter means "don't throw an error if the variable is missing, return NULL".

CREATE OR REPLACE FUNCTION identity.get_current_tenant_id()
RETURNS UUID AS $$
BEGIN
    RETURN NULLIF(current_setting('app.current_tenant_id', TRUE), '')::UUID;
EXCEPTION WHEN OTHERS THEN
    RETURN NULL;
END;
$$ LANGUAGE plpgsql STABLE;


CREATE OR REPLACE FUNCTION identity.get_current_user_id()
RETURNS UUID AS $$
BEGIN
    RETURN NULLIF(current_setting('app.current_user_id', TRUE), '')::UUID;
EXCEPTION WHEN OTHERS THEN
    RETURN NULL;
END;
$$ LANGUAGE plpgsql STABLE;

-- ==============================================================================
-- 2. Define Policies
-- ==============================================================================

-- Tenants Policy: A user can only see/modify the tenant if it matches their active session.
CREATE POLICY tenant_isolation_policy ON identity.tenants
    FOR ALL
    TO saas_api_user
    USING (tenant_id = identity.get_current_tenant_id());

-- Tenant Memberships Policy: Isolate to the active tenant.
CREATE POLICY membership_isolation_policy ON identity.tenant_memberships
    FOR ALL
    TO saas_api_user
    USING (tenant_id = identity.get_current_tenant_id());

-- Users Policy (SELECT): 
-- You can see your OWN profile, OR you can see the profiles of people 
-- who belong to the tenant you are currently logged into.
CREATE POLICY user_select_policy ON identity.users
    FOR SELECT
    TO saas_api_user
    USING (
        user_id = identity.get_current_user_id()
        OR
        user_id IN (
            SELECT user_id 
            FROM identity.tenant_memberships 
            WHERE tenant_id = identity.get_current_tenant_id()
        )
    );

-- Users Policy (UPDATE/DELETE): 
-- You can ONLY modify your own profile record, regardless of tenant.
CREATE POLICY user_modify_policy ON identity.users
    FOR UPDATE
    TO saas_api_user
    USING (user_id = identity.get_current_user_id());