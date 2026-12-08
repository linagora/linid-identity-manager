-- ============================================================================
-- Database creation
-- ============================================================================
-- Create one dedicated database per application.
-- This provides logical isolation between LinID, sync-api, LemonLDAP and Superset.
-- ============================================================================

CREATE DATABASE linid;
CREATE DATABASE lemon;
CREATE DATABASE superset;
CREATE DATABASE datalake;
CREATE DATABASE sync_api;

-- ============================================================================
-- Application roles
-- ============================================================================
-- Create dedicated PostgreSQL users for each application.
-- In production, passwords should be managed through secrets.
-- ============================================================================

CREATE ROLE linid_user WITH LOGIN PASSWORD 'password';
CREATE ROLE lemon_user WITH LOGIN PASSWORD 'password';
CREATE ROLE superset_user WITH LOGIN PASSWORD 'password';
CREATE ROLE datalake_user WITH LOGIN PASSWORD 'password';
CREATE ROLE sync_api_user WITH LOGIN PASSWORD 'password';

-- Role of the API database user in the linid database: only its members may run
-- the SECURITY DEFINER functions that read what the row-level security policies
-- hide. The migrations create it when it does not exist, but do not know the
-- name of the API database user: the membership is given here.
CREATE ROLE linid_runtime_role NOLOGIN;
GRANT linid_runtime_role TO linid_user;

-- Account of sync-api in the linid database, limited to the tables it reads
-- and writes: its grants are given by scripts/init_sync_api_linid_user.sql,
-- once the linid tables are created by the API migrations.
-- BYPASSRLS: sync-api computes the rights of every account, whatever the
-- row-level security policies of the linid tables. Set here and not by the
-- migrations, which do not know the name of this account.
CREATE ROLE sync_api_linid_user WITH LOGIN BYPASSRLS PASSWORD 'password';

-- ============================================================================
-- Database ownership
-- ============================================================================
-- Assign each database to its corresponding application user.
-- This allows each application to manage objects in its own database.
-- The sync_api database stays owned by the administrator: the owner of a database
-- owns its public schema, so sync_api_user could create tables in it.
-- ============================================================================

ALTER DATABASE linid OWNER TO linid_user;
ALTER DATABASE lemon OWNER TO lemon_user;
ALTER DATABASE superset OWNER TO superset_user;
ALTER DATABASE datalake OWNER TO datalake_user;

-- Only the LinID accounts connect to the linid database, a second barrier
-- besides the migrations, which already revoke EXECUTE from PUBLIC on the
-- SECURITY DEFINER functions, such as search_accounts(), that read the
-- identity of the accounts. The administrator, a superuser, still connects.
REVOKE CONNECT ON DATABASE linid FROM PUBLIC;
GRANT CONNECT ON DATABASE linid TO linid_user, sync_api_linid_user;

-- ============================================================================
-- LinID database configuration
-- ============================================================================

\connect linid

-- Enable UUID generation functions used by LinID.
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- Grant access to the public schema.
GRANT USAGE ON SCHEMA public TO linid_user;

-- Grant CRUD permissions on existing tables.
GRANT SELECT, INSERT, UPDATE, DELETE
    ON ALL TABLES IN SCHEMA public
    TO linid_user;

-- Grant access to existing sequences.
GRANT USAGE
    ON ALL SEQUENCES IN SCHEMA public
    TO linid_user;

-- Automatically grant permissions on future tables.
ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT SELECT, INSERT, UPDATE, DELETE
    ON TABLES
    TO linid_user;

-- Automatically grant permissions on future sequences.
ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT USAGE
    ON SEQUENCES
    TO linid_user;

-- ============================================================================
-- LemonLDAP database configuration
-- ============================================================================

\connect lemon

-- Enable UUID generation functions if required.
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

GRANT USAGE ON SCHEMA public TO lemon_user;

GRANT SELECT, INSERT, UPDATE, DELETE
    ON ALL TABLES IN SCHEMA public
    TO lemon_user;

GRANT USAGE
    ON ALL SEQUENCES IN SCHEMA public
    TO lemon_user;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT SELECT, INSERT, UPDATE, DELETE
    ON TABLES
    TO lemon_user;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT USAGE
    ON SEQUENCES
    TO lemon_user;

-- ============================================================================
-- Superset database configuration
-- ============================================================================
-- This database is used only for Superset metadata:
-- dashboards, charts, users, roles, datasets, etc.
-- Business data remains stored elsewhere.
-- ============================================================================

\connect superset

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

GRANT USAGE ON SCHEMA public TO superset_user;

GRANT SELECT, INSERT, UPDATE, DELETE
    ON ALL TABLES IN SCHEMA public
    TO superset_user;

GRANT USAGE
    ON ALL SEQUENCES IN SCHEMA public
    TO superset_user;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT SELECT, INSERT, UPDATE, DELETE
    ON TABLES
    TO superset_user;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT USAGE
    ON SEQUENCES
    TO superset_user;

-- ============================================================================
-- Datalake database configuration
-- ============================================================================
-- This database is dedicated to analytical and business data consumed by
-- Apache Superset.
--
-- Superset metadata (dashboards, charts, users, roles, datasets, etc.)
-- is stored separately in the "superset" database.
-- ============================================================================

\connect datalake

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

GRANT USAGE ON SCHEMA public TO datalake_user;

GRANT SELECT, INSERT, UPDATE, DELETE
    ON ALL TABLES IN SCHEMA public
    TO datalake_user;

GRANT USAGE, SELECT, UPDATE
    ON ALL SEQUENCES IN SCHEMA public
    TO datalake_user;

ALTER DEFAULT PRIVILEGES
    IN SCHEMA public
    GRANT SELECT, INSERT, UPDATE, DELETE
    ON TABLES
    TO datalake_user;

ALTER DEFAULT PRIVILEGES
    IN SCHEMA public
    GRANT USAGE, SELECT, UPDATE
    ON SEQUENCES
    TO datalake_user;

-- ============================================================================
-- sync-api database configuration
-- ============================================================================
-- The Spring Batch tables are created by the Flyway migrations of sync-api,
-- run with the administrator account: the default privileges below apply to
-- them, so sync_api_user reads and writes them without creating any table.
-- ============================================================================

\connect sync_api

GRANT USAGE ON SCHEMA public TO sync_api_user;

GRANT SELECT, INSERT, UPDATE, DELETE
    ON ALL TABLES IN SCHEMA public
    TO sync_api_user;

GRANT USAGE, SELECT
    ON ALL SEQUENCES IN SCHEMA public
    TO sync_api_user;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT SELECT, INSERT, UPDATE, DELETE
    ON TABLES
    TO sync_api_user;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT USAGE, SELECT
    ON SEQUENCES
    TO sync_api_user;
