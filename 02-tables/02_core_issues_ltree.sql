-- ==============================================================================
-- File: 02_core_issues_ltree.sql
-- Purpose: Create Projects, Sprints, and Hierarchical Issues.
-- Schema: core
-- ==============================================================================

-- 1. Projects Table
CREATE TABLE core.projects (
    project_id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    -- Denormalizing tenant_id onto every table makes RLS policies much faster
    tenant_id UUID NOT NULL REFERENCES identity.tenants(tenant_id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    project_key VARCHAR(10) NOT NULL, -- e.g., 'ENG', 'MKTG'
    description TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    
    -- Project keys must be unique per organization, but can repeat globally
    CONSTRAINT uq_tenant_project_key UNIQUE (tenant_id, project_key)
);

-- 2. Sprints Table
CREATE TABLE core.sprints (
    sprint_id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    tenant_id UUID NOT NULL REFERENCES identity.tenants(tenant_id) ON DELETE CASCADE,
    project_id UUID NOT NULL REFERENCES core.projects(project_id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    status VARCHAR(20) DEFAULT 'planned' CHECK (status IN ('planned', 'active', 'completed')),
    
    CONSTRAINT chk_dates CHECK (end_date >= start_date)
);

-- 3. Issues Table (The core ticket engine)
CREATE TABLE core.issues (
    issue_id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    tenant_id UUID NOT NULL REFERENCES identity.tenants(tenant_id) ON DELETE CASCADE,
    project_id UUID NOT NULL REFERENCES core.projects(project_id) ON DELETE CASCADE,
    sprint_id UUID REFERENCES core.sprints(sprint_id) ON DELETE SET NULL,
    
    issue_key VARCHAR(50) NOT NULL, -- e.g., 'ENG-123'
    title VARCHAR(255) NOT NULL,
    description TEXT,
    status VARCHAR(50) DEFAULT 'backlog',
    issue_type VARCHAR(50) NOT NULL CHECK (issue_type IN ('epic', 'story', 'task', 'bug', 'subtask')),
    
    -- THE MAGIC COLUMN: stores the hierarchical path. 
    -- e.g., '0001_epic.0045_story.0992_task' (we use underscores instead of hyphens for ltree compatibility)
    path ltree, 
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT uq_tenant_issue_key UNIQUE (tenant_id, issue_key)
);

-- ==============================================================================
-- Indexing for Performance
-- ==============================================================================

-- GiST (Generalized Search Tree) index is mandatory for ltree performance.
-- It allows blazing fast queries like: "Find all subtasks under this Epic"
CREATE INDEX idx_issues_path_gist ON core.issues USING GIST (path);

-- B-Tree indexes for standard lookups
CREATE INDEX idx_issues_tenant_project ON core.issues (tenant_id, project_id);
CREATE INDEX idx_issues_sprint ON core.issues (sprint_id);

-- ==============================================================================
-- Row-Level Security (RLS)
-- ==============================================================================

ALTER TABLE core.projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE core.sprints ENABLE ROW LEVEL SECURITY;
ALTER TABLE core.issues ENABLE ROW LEVEL SECURITY;

-- Apply the same tenant isolation policy to all core tables
CREATE POLICY project_isolation_policy ON core.projects
    FOR ALL TO saas_api_user USING (tenant_id = identity.get_current_tenant_id());

CREATE POLICY sprint_isolation_policy ON core.sprints
    FOR ALL TO saas_api_user USING (tenant_id = identity.get_current_tenant_id());

CREATE POLICY issue_isolation_policy ON core.issues
    FOR ALL TO saas_api_user USING (tenant_id = identity.get_current_tenant_id());

GRANT SELECT, INSERT, UPDATE, DELETE ON core.projects TO saas_api_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON core.sprints TO saas_api_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON core.issues TO saas_api_user;