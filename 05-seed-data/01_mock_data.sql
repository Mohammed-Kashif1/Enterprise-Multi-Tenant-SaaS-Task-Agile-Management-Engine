-- ==============================================================================
-- File: 01_mock_data.sql
-- Purpose: Insert deterministic mock data to test Multi-Tenancy and ltree.
-- Run this as the database superuser (e.g., 'postgres') to bypass RLS during setup.
-- ==============================================================================

-- 1. Insert Tenants (Organizations) -> 'a' and 'b' are valid hex
INSERT INTO identity.tenants (tenant_id, name, subdomain) VALUES
('a0000000-0000-0000-0000-000000000001', 'Acme Corp', 'acme'),
('b0000000-0000-0000-0000-000000000001', 'Stark Industries', 'stark')
ON CONFLICT DO NOTHING;

-- 2. Insert Users (Global) -> Changed 'u' to '1'
INSERT INTO identity.users (user_id, email, password_hash, full_name) VALUES
('10000000-0000-0000-0000-000000000001', 'alice@acme.com', crypt('password123', gen_salt('bf')), 'Alice Admin'),
('10000000-0000-0000-0000-000000000002', 'bob@acme.com', crypt('password123', gen_salt('bf')), 'Bob Builder'),
('10000000-0000-0000-0000-000000000003', 'tony@stark.com', crypt('password123', gen_salt('bf')), 'Tony Stark')
ON CONFLICT DO NOTHING;

-- 3. Insert Memberships (Connecting Users to Tenants)
INSERT INTO identity.tenant_memberships (tenant_id, user_id, role) VALUES
('a0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'admin'),  -- Alice in Acme
('a0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000002', 'member'), -- Bob in Acme
('b0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000003', 'owner')   -- Tony in Stark
ON CONFLICT DO NOTHING;

-- 4. Insert Projects -> Changed 'p' to '2'
INSERT INTO core.projects (project_id, tenant_id, name, project_key) VALUES
('20000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'Frontend Rewrite', 'WEB'),
('20000000-0000-0000-0000-000000000002', 'b0000000-0000-0000-0000-000000000001', 'Mark VII Armor', 'MK7')
ON CONFLICT DO NOTHING;


-- 5. Insert Custom Field Definitions (For Acme's WEB project)
INSERT INTO core.custom_field_definitions (tenant_id, project_id, field_name, field_key, field_type) VALUES
('a0000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', 'Story Points', 'story_points', 'number'),
('a0000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', 'Browser', 'browser', 'dropdown')
ON CONFLICT DO NOTHING;

-- 6. Insert Sprints -> Changed 's' to '3'
INSERT INTO core.sprints (sprint_id, tenant_id, project_id, name, start_date, end_date, status) VALUES
('30000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', 'Sprint 1 - Foundations', CURRENT_DATE, CURRENT_DATE + INTERVAL '14 days', 'active')
ON CONFLICT DO NOTHING;

-- 7. Insert Issues -> Changed 'i' to '4'
INSERT INTO core.issues (issue_id, tenant_id, project_id, sprint_id, issue_key, title, issue_type, status, path, custom_fields) VALUES

-- Epic
('40000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', NULL, 
 'WEB-1', 'Migrate to React', 'epic', 'in_progress', 
 'WEB_1'::ltree, '{}'::jsonb),

-- Task
('40000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', '30000000-0000-0000-0000-000000000001', 
 'WEB-2', 'Build Navigation Bar', 'task', 'done', 
 'WEB_1.WEB_2'::ltree, '{"story_points": 5, "browser": "Chrome"}'::jsonb),

-- Subtask
('40000000-0000-0000-0000-000000000003', 'a0000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', '30000000-0000-0000-0000-000000000001', 
 'WEB-3', 'Fix CSS on Mobile Nav', 'subtask', 'backlog', 
 'WEB_1.WEB_2.WEB_3'::ltree, '{"story_points": 2}'::jsonb),
 
-- Stark Industries Task
('40000000-0000-0000-0000-000000000004', 'b0000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000002', NULL, 
 'MK7-1', 'Calibrate Thrusters', 'task', 'backlog', 
 'MK7_1'::ltree, '{}'::jsonb)
ON CONFLICT DO NOTHING;