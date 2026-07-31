-- ==============================================================================
-- File: 01_init_db.sql
-- Purpose: Initialize SaaS database, multi-tenant schemas, and extensions.
-- Author: Principal Engineer
-- ==============================================================================

-- 1. Create the database (Run this block separately in the default 'postgres' db)
-- CREATE DATABASE saas_tracker;
-- \c saas_tracker;

-- 2. Install Required Extensions
-- UUIDs are mandatory in multi-tenant systems to prevent ID guessing across tenants.
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 'ltree' is a specialized Postgres data type for representing labels of data 
-- stored in a hierarchical tree-like structure (Epic > Story > Task > Subtask).
CREATE EXTENSION IF NOT EXISTS "ltree";

-- 'pgcrypto' for hashing passwords and generating secure API keys.
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- 3. Create Logical Schemas
CREATE SCHEMA IF NOT EXISTS identity;  -- Tenants, Users, RBAC
CREATE SCHEMA IF NOT EXISTS core;      -- Projects, Issues, Sprints
CREATE SCHEMA IF NOT EXISTS audit;     -- History of changes
CREATE SCHEMA IF NOT EXISTS analytics; -- Reporting views

-- 4. Set the search path
SET search_path TO identity, core, audit, analytics, public;

-- 5. Create a specific Database Role for the Application API
-- DO NOT skip this. Row-Level Security (RLS) often bypasses superusers (like 'postgres').
-- We must create a restricted user that our backend (Node/Python/Java) will use to connect.
DROP ROLE IF EXISTS saas_api_user;
CREATE ROLE saas_api_user WITH LOGIN PASSWORD 'saas_secure_prod_999';

-- Grant usage to the schemas
GRANT USAGE ON SCHEMA identity TO saas_api_user;
GRANT USAGE ON SCHEMA core TO saas_api_user;
GRANT USAGE ON SCHEMA audit TO saas_api_user;