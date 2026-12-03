CREATE TABLE application_managers
(
    apm_id      UUID PRIMARY KEY     DEFAULT gen_random_uuid(),
    app_id      UUID        NOT NULL REFERENCES applications (app_id) ON DELETE CASCADE,
    act_id      UUID        NOT NULL REFERENCES accounts (act_id) ON DELETE CASCADE,
    created_by  UUID        NOT NULL,
    updated_by  UUID        NOT NULL,
    insert_date TIMESTAMPTZ NOT NULL DEFAULT now(),
    update_date TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uk_application_managers_app_id_act_id UNIQUE (app_id, act_id)
);

CREATE INDEX idx_application_managers_act_id ON application_managers (act_id);

CREATE TRIGGER tg_application_managers_set_update_date
    BEFORE UPDATE
    ON application_managers
    FOR EACH ROW
EXECUTE FUNCTION update_timestamp();

GRANT SELECT ON application_managers TO audit_trigger_role;

CREATE TRIGGER tg_application_managers_audit
    AFTER INSERT OR UPDATE OR DELETE
    ON application_managers
    FOR EACH ROW
EXECUTE FUNCTION f_audit('application=app_id', 'account=act_id');

COMMENT ON TABLE application_managers IS 'Stores the managers of each application.';

COMMENT ON COLUMN application_managers.apm_id IS 'Primary key (UUID) of the application manager.';
COMMENT ON COLUMN application_managers.app_id IS 'Identifier of the managed application.';
COMMENT ON COLUMN application_managers.act_id IS 'Identifier of the manager account.';
COMMENT ON COLUMN application_managers.created_by IS 'Identifier of the creator of this record (user, service, or system).';
COMMENT ON COLUMN application_managers.updated_by IS 'Identifier of the last updater of this record (user, service, or system).';
COMMENT ON COLUMN application_managers.insert_date IS 'Date and time when the manager was added. Default is now(). Stored in UTC (TIMESTAMPTZ).';
COMMENT ON COLUMN application_managers.update_date IS 'Date and time when the manager record was last updated. Default is now(). Stored in UTC (TIMESTAMPTZ).';

COMMENT ON CONSTRAINT uk_application_managers_app_id_act_id ON application_managers IS 'Ensures that an account can only be a manager once of a given application. Its index also serves the lookups by application.';

COMMENT ON INDEX idx_application_managers_act_id IS 'Index on account identifier to optimize lookups of the applications managed by an account.';

COMMENT ON TRIGGER tg_application_managers_set_update_date ON application_managers IS 'Trigger that invokes the update_timestamp() function before each UPDATE to automatically set update_date to NOW().';
COMMENT ON TRIGGER tg_application_managers_audit ON application_managers IS 'Trigger that invokes f_audit() after every INSERT, UPDATE or DELETE on application_managers to record the change, with the related application and account, in the audit table.';

CREATE OR REPLACE FUNCTION managed_applications()
    RETURNS SETOF UUID
    STABLE
    SECURITY DEFINER
    SET search_path = public, pg_temp
AS
$$
SELECT app_id
FROM application_managers
WHERE act_id = current_account_id()
$$ LANGUAGE sql;

COMMENT ON FUNCTION managed_applications() IS 'Returns the ids of the applications managed by the account calling the API; none when no context is set. Used by the row-level security policies.';

-- By default, PUBLIC can execute a function: any database account could read through this SECURITY DEFINER function
-- what the row-level security policies hide. Only the API database user, a member of linid_runtime_role, needs it.
REVOKE EXECUTE ON FUNCTION managed_applications() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION managed_applications() TO linid_runtime_role;
