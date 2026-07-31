-- ==============================================================================
-- File: 01_identity_and_tenants.sql
-- Purpose: Create Tenants, Users, Memberships and enable RLS.
-- Schema: identity
-- ==============================================================================

-- 1. Tenants Table (The Organizations using our SaaS)
CREATE TABLE identity.tenants (
    tenant_id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    subdomain VARCHAR(63) UNIQUE NOT NULL, -- e.g., 'acme-corp' for acme-corp.oursaas.com
    status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active', 'suspended', 'deleted')),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 2. Users Table (The physical humans)
-- Notice there is NO tenant_id here. Users are global entities in modern SaaS.
CREATE TABLE identity.users (
    user_id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    email VARCHAR(255) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    full_name VARCHAR(255) NOT NULL,
    is_system_admin BOOLEAN DEFAULT FALSE, -- True ONLY for our company's internal super-admins
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 3. Tenant Memberships Table (The Many-to-Many join table)
-- This maps which User belongs to which Tenant, and what their Role is.
CREATE TABLE identity.tenant_memberships (
    membership_id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    tenant_id UUID NOT NULL REFERENCES identity.tenants(tenant_id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES identity.users(user_id) ON DELETE CASCADE,
    role VARCHAR(50) DEFAULT 'member' CHECK (role IN ('owner', 'admin', 'member', 'guest')),
    joined_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    
    -- A user can only have ONE membership record per tenant
    CONSTRAINT uq_tenant_user UNIQUE (tenant_id, user_id) 
);

-- ==============================================================================
-- CRITICAL STEP: Enable Row-Level Security (RLS)
-- ==============================================================================
-- By enabling RLS without adding any policies yet, these tables default to a 
-- "Default Deny" state for all standard users (like our 'saas_api_user'). 
-- If the API tries to SELECT * FROM identity.tenants right now, it will return 0 rows.

ALTER TABLE identity.tenants ENABLE ROW LEVEL SECURITY;
ALTER TABLE identity.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE identity.tenant_memberships ENABLE ROW LEVEL SECURITY;

-- Grant standard permissions to our API role so it CAN query these tables 
-- once the RLS policies are created in the next file.
GRANT SELECT, INSERT, UPDATE, DELETE ON identity.tenants TO saas_api_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON identity.users TO saas_api_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON identity.tenant_memberships TO saas_api_user;