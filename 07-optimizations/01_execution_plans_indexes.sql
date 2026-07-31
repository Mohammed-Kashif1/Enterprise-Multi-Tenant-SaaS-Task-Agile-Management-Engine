-- ==============================================================================
-- File: 01_execution_plans_indexes.sql
-- Purpose: Advanced Indexing for Multi-Tenant Scale
-- Schema: core, audit
-- ==============================================================================

-- ==============================================================================
-- 1. Partial Indexes (The "Active Records" pattern)
-- ==============================================================================
-- 90% of database queries look for "Open" issues. We don't need to index 
-- millions of closed tickets. A partial index only indexes rows matching the WHERE clause,
-- making it incredibly small, lightning fast, and cheap to maintain in memory.

-- Note: CONCURRENTLY is mandatory in production. It builds the index in the background 
-- without locking the table for writes.
CREATE INDEX CONCURRENTLY idx_issues_open_tenant_project 
ON core.issues (tenant_id, project_id)
WHERE status != 'done';

-- ==============================================================================
-- 2. Composite Indexes (The "Left-to-Right" Rule)
-- ==============================================================================
-- Because Row-Level Security ALWAYS injects 'WHERE tenant_id = X' into every query, 
-- almost every index in a SaaS database should start with 'tenant_id'.
-- The B-Tree is traversed left-to-right.

CREATE INDEX CONCURRENTLY idx_issues_tenant_sprint 
ON core.issues (tenant_id, sprint_id);

-- ==============================================================================
-- 3. BRIN Indexes (For Append-Only Big Data)
-- ==============================================================================
-- Audit logs grow infinitely. A standard B-Tree index on a 1-billion-row table 
-- can consume 50GB of RAM. 
-- BRIN (Block Range INdex) stores the min/max values of physical disk blocks. 
-- It is 99% smaller than a B-Tree and perfect for time-series or append-only tables.

CREATE INDEX CONCURRENTLY idx_audit_history_changed_at_brin 
ON audit.issue_history USING BRIN (changed_at);

-- ==============================================================================
-- 4. Analyzing Execution Plans (Run these manually in psql to test)
-- ==============================================================================

/*
-- To see if your indexes are actually working, prefix your query with EXPLAIN ANALYZE.

SET LOCAL app.current_tenant_id = 'your-tenant-uuid';
SET ROLE saas_api_user;

EXPLAIN ANALYZE 
SELECT issue_key, title 
FROM core.issues 
WHERE project_id = 'some-project-uuid' AND status = 'in_progress';

-- BAD OUTPUT to look for: "Seq Scan on issues" (It searched every single row)
-- GOOD OUTPUT to look for: "Index Scan using idx_issues_open_tenant_project"
*/