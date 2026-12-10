CREATE EXTENSION IF NOT EXISTS "pgcrypto";

CREATE ROLE linid_user WITH LOGIN PASSWORD 'password';
-- Only the members of linid_runtime_role may run the SECURITY DEFINER functions
-- of the API migrations, which create it but do not know the API database user.
CREATE ROLE linid_runtime_role NOLOGIN;
GRANT linid_runtime_role TO linid_user;
GRANT USAGE ON SCHEMA public TO linid_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO linid_user;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO linid_user;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO linid_user;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT USAGE ON SEQUENCES TO linid_user;
