-- ==============================================================================
-- File: 01_sprint_velocity.sql
-- Purpose: Analytical Views for Agile Metrics (Velocity & Burndown foundations)
-- Schema: analytics
-- ==============================================================================

-- 1. Sprint Velocity View
-- Calculates total issues and total story points completed per sprint.
-- We use WITH (security_invoker = true) to ensure the view evaluates RLS policies 
-- against the API user calling it, NOT the superuser who created the view.

CREATE OR REPLACE VIEW analytics.sprint_velocity WITH (security_invoker = true) AS
SELECT 
    s.tenant_id,
    s.project_id,
    s.sprint_id,
    s.name AS sprint_name,
    s.start_date,
    s.end_date,
    s.status AS sprint_status,
    
    -- Count total issues in this sprint
    COUNT(i.issue_id) AS total_issues,
    
    -- Count only completed issues
    COUNT(i.issue_id) FILTER (WHERE i.status = 'done') AS completed_issues,
    
    -- Extract 'story_points' from JSONB, cast to numeric, and sum them up.
    -- COALESCE ensures if the key is missing, it counts as 0 instead of NULL.
    SUM(COALESCE((i.custom_fields->>'story_points')::NUMERIC, 0)) AS total_story_points,
    
    -- Sum story points only for completed issues
    SUM(COALESCE((i.custom_fields->>'story_points')::NUMERIC, 0)) 
        FILTER (WHERE i.status = 'done') AS completed_story_points

FROM core.sprints s
LEFT JOIN core.issues i ON s.sprint_id = i.sprint_id
GROUP BY 
    s.tenant_id, 
    s.project_id, 
    s.sprint_id, 
    s.name, 
    s.start_date, 
    s.end_date, 
    s.status;

-- ==============================================================================
-- 2. Daily Burndown Data Preparation View
-- ==============================================================================
-- To draw a burndown chart, the frontend needs to know the total remaining 
-- story points for EVERY single day of the sprint. 

CREATE OR REPLACE VIEW analytics.sprint_daily_burndown WITH (security_invoker = true) AS
WITH sprint_days AS (
    -- generate_series creates a virtual table with one row per day of the sprint
    SELECT 
        sprint_id,
        tenant_id,
        project_id,
        generate_series(start_date::timestamp, end_date::timestamp, '1 day'::interval)::DATE AS sprint_date
    FROM core.sprints
)
SELECT 
    sd.tenant_id,
    sd.project_id,
    sd.sprint_id,
    sd.sprint_date,
    
    -- We join against the issues table to see what the state of the sprint was ON THAT DAY.
    -- (In a true enterprise system, this would join against audit.issue_history 
    -- to get the exact historical state, but for current state approximations, we use the issues table).
    SUM(COALESCE((i.custom_fields->>'story_points')::NUMERIC, 0)) AS total_points,
    SUM(COALESCE((i.custom_fields->>'story_points')::NUMERIC, 0)) 
        FILTER (WHERE i.status != 'done' AND i.created_at::DATE <= sd.sprint_date) AS points_remaining
        
FROM sprint_days sd
LEFT JOIN core.issues i ON sd.sprint_id = i.sprint_id
GROUP BY 
    sd.tenant_id,
    sd.project_id,
    sd.sprint_id,
    sd.sprint_date;

-- Grant API access to read the views
GRANT SELECT ON analytics.sprint_velocity TO saas_api_user;
GRANT SELECT ON analytics.sprint_daily_burndown TO saas_api_user;