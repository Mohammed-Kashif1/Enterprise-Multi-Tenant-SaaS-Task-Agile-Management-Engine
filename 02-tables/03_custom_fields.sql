-- ==============================================================================
-- File: 03_custom_fields.sql
-- Purpose: Dynamic JSONB Architecture for Customer-Specific Fields
-- Schema: core
-- ==============================================================================

-- 1. Custom Field Definitions (The "Schema" for the JSONB)
-- This tells the frontend what UI components to render (e.g., Calendar vs Textbox)
CREATE TABLE core.custom_field_definitions (
    field_id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    tenant_id UUID NOT NULL REFERENCES identity.tenants(tenant_id) ON DELETE CASCADE,
    project_id UUID NOT NULL REFERENCES core.projects(project_id) ON DELETE CASCADE,
    
    field_name VARCHAR(100) NOT NULL, -- e.g., 'Story Points', 'Customer Name'
    field_key VARCHAR(50) NOT NULL,   -- e.g., 'story_points', 'customer_name' (used as JSON key)
    
    field_type VARCHAR(20) NOT NULL CHECK (field_type IN ('text', 'number', 'date', 'boolean', 'dropdown')),
    is_required BOOLEAN DEFAULT FALSE,
    dropdown_options JSONB, -- Stores array of allowed values if field_type is 'dropdown'
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    
    -- A project cannot have two fields with the same key
    CONSTRAINT uq_project_field_key UNIQUE (project_id, field_key)
);

-- 2. Alter the Core Issues Table to hold the dynamic data
ALTER TABLE core.issues 
ADD COLUMN custom_fields JSONB DEFAULT '{}'::jsonb NOT NULL;

-- ==============================================================================
-- Indexing for Performance (The GIN Index)
-- ==============================================================================

-- A GIN (Generalized Inverted Index) allows us to query inside the JSONB object 
-- almost as fast as if they were native SQL columns.
CREATE INDEX idx_issues_custom_fields_gin ON core.issues USING GIN (custom_fields);

-- ==============================================================================
-- Row-Level Security (RLS)
-- ==============================================================================

ALTER TABLE core.custom_field_definitions ENABLE ROW LEVEL SECURITY;

CREATE POLICY field_def_isolation_policy ON core.custom_field_definitions
    FOR ALL TO saas_api_user USING (tenant_id = identity.get_current_tenant_id());

GRANT SELECT, INSERT, UPDATE, DELETE ON core.custom_field_definitions TO saas_api_user;