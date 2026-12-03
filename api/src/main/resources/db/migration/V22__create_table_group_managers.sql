CREATE TABLE group_managers
(
    grm_id      UUID PRIMARY KEY     DEFAULT gen_random_uuid(),
    grp_id      UUID        NOT NULL REFERENCES groups (grp_id) ON DELETE CASCADE,
    act_id      UUID        NOT NULL REFERENCES accounts (act_id) ON DELETE CASCADE,
    created_by  UUID        NOT NULL,
    updated_by  UUID        NOT NULL,
    insert_date TIMESTAMPTZ NOT NULL DEFAULT now(),
    update_date TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uk_group_managers_grp_id_act_id UNIQUE (grp_id, act_id)
);

CREATE INDEX idx_group_managers_act_id ON group_managers (act_id);

CREATE TRIGGER tg_group_managers_set_update_date
    BEFORE UPDATE
    ON group_managers
    FOR EACH ROW
EXECUTE FUNCTION update_timestamp();

GRANT SELECT ON group_managers TO audit_trigger_role;

CREATE TRIGGER tg_group_managers_audit
    AFTER INSERT OR UPDATE OR DELETE
    ON group_managers
    FOR EACH ROW
EXECUTE FUNCTION f_audit('group=grp_id', 'account=act_id');

COMMENT ON TABLE group_managers IS 'Stores the managers of each group. A manager does not need to be a member of the group.';

COMMENT ON COLUMN group_managers.grm_id IS 'Primary key (UUID) of the group manager.';
COMMENT ON COLUMN group_managers.grp_id IS 'Identifier of the managed group.';
COMMENT ON COLUMN group_managers.act_id IS 'Identifier of the manager account.';
COMMENT ON COLUMN group_managers.created_by IS 'Identifier of the creator of this record (user, service, or system).';
COMMENT ON COLUMN group_managers.updated_by IS 'Identifier of the last updater of this record (user, service, or system).';
COMMENT ON COLUMN group_managers.insert_date IS 'Date and time when the manager was added. Default is now(). Stored in UTC (TIMESTAMPTZ).';
COMMENT ON COLUMN group_managers.update_date IS 'Date and time when the manager record was last updated. Default is now(). Stored in UTC (TIMESTAMPTZ).';

COMMENT ON CONSTRAINT uk_group_managers_grp_id_act_id ON group_managers IS 'Ensures that an account can only be a manager once of a given group. Its index also serves the lookups by group.';

COMMENT ON INDEX idx_group_managers_act_id IS 'Index on account identifier to optimize lookups of the groups managed by an account.';

COMMENT ON TRIGGER tg_group_managers_set_update_date ON group_managers IS 'Trigger that invokes the update_timestamp() function before each UPDATE to automatically set update_date to NOW().';
COMMENT ON TRIGGER tg_group_managers_audit ON group_managers IS 'Trigger that invokes f_audit() after every INSERT, UPDATE or DELETE on group_managers to record the change, with the related group and account, in the audit table.';

CREATE OR REPLACE FUNCTION managed_groups()
    RETURNS SETOF UUID
    STABLE
    SECURITY DEFINER
    SET search_path = public, pg_temp
AS
$$
SELECT c.descendant_id
FROM group_closures c
WHERE c.ancestor_id IN (SELECT grp_id
                        FROM group_managers
                        WHERE act_id = current_account_id()
                        UNION
                        SELECT grp_id
                        FROM groups
                        WHERE oun_id IN (SELECT managed_organizational_units()))
$$ LANGUAGE sql;

COMMENT ON FUNCTION managed_groups() IS 'Returns the ids of the groups managed by the account calling the API, directly or through a managed organizational unit, with all their descendants; none when no context is set. A group reached through several managed ancestors is returned once per ancestor. Used by the row-level security policies.';

-- By default, PUBLIC can execute a function: any database account could read through this SECURITY DEFINER function
-- what the row-level security policies hide. Only the API database user, a member of linid_runtime_role, needs it.
REVOKE EXECUTE ON FUNCTION managed_groups() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION managed_groups() TO linid_runtime_role;
