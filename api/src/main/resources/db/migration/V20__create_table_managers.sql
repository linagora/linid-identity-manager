CREATE TABLE managers
(
    mgr_id        UUID PRIMARY KEY     DEFAULT gen_random_uuid(),
    act_id        UUID        NOT NULL REFERENCES accounts (act_id) ON DELETE CASCADE,
    oun_id        UUID REFERENCES organizational_units (oun_id) ON DELETE CASCADE,
    grp_id        UUID REFERENCES groups (grp_id) ON DELETE CASCADE,
    app_id        UUID REFERENCES applications (app_id) ON DELETE CASCADE,
    resource_type VARCHAR(30) GENERATED ALWAYS AS (CASE
                                                       WHEN oun_id IS NOT NULL THEN 'ORGANIZATIONAL_UNIT'
                                                       WHEN grp_id IS NOT NULL THEN 'GROUP'
                                                       WHEN app_id IS NOT NULL THEN 'APPLICATION'
        END) STORED,
    resource_id   UUID GENERATED ALWAYS AS (COALESCE(oun_id, grp_id, app_id)) STORED,
    created_by    UUID        NOT NULL,
    updated_by    UUID        NOT NULL,
    insert_date   TIMESTAMPTZ NOT NULL DEFAULT now(),
    update_date   TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT ck_managers_one_resource CHECK (num_nonnulls(oun_id, grp_id, app_id) = 1),
    CONSTRAINT uk_managers_resource_type_resource_id_act_id UNIQUE (resource_type, resource_id, act_id)
);

CREATE INDEX idx_managers_act_id ON managers (act_id);
CREATE INDEX idx_managers_oun_id ON managers (oun_id) WHERE oun_id IS NOT NULL;
CREATE INDEX idx_managers_grp_id ON managers (grp_id) WHERE grp_id IS NOT NULL;
CREATE INDEX idx_managers_app_id ON managers (app_id) WHERE app_id IS NOT NULL;

CREATE TRIGGER tg_managers_set_update_date
    BEFORE UPDATE
    ON managers
    FOR EACH ROW
EXECUTE FUNCTION update_timestamp();

GRANT SELECT ON managers TO audit_trigger_role;

CREATE TRIGGER tg_managers_audit
    AFTER INSERT OR UPDATE OR DELETE
    ON managers
    FOR EACH ROW
EXECUTE FUNCTION f_audit('organizational_unit=oun_id', 'group=grp_id', 'application=app_id', 'account=act_id');

COMMENT ON TABLE managers IS 'Stores the managers of the organizational units, groups and applications: one row per (managed resource, account) pair. Exactly one of oun_id, grp_id and app_id is set, each with its own foreign key. A manager does not need to be attached to the organizational unit or to be a member of the group.';

COMMENT ON COLUMN managers.mgr_id IS 'Primary key (UUID) of the manager.';
COMMENT ON COLUMN managers.act_id IS 'Identifier of the manager account.';
COMMENT ON COLUMN managers.oun_id IS 'Identifier of the managed organizational unit. NULL when the managed resource is a group or an application.';
COMMENT ON COLUMN managers.grp_id IS 'Identifier of the managed group. NULL when the managed resource is an organizational unit or an application.';
COMMENT ON COLUMN managers.app_id IS 'Identifier of the managed application. NULL when the managed resource is an organizational unit or a group.';
COMMENT ON COLUMN managers.resource_type IS 'Type of the managed resource (ORGANIZATIONAL_UNIT, GROUP or APPLICATION), generated from the one of oun_id, grp_id and app_id that is set.';
COMMENT ON COLUMN managers.resource_id IS 'Identifier of the managed resource, generated from the one of oun_id, grp_id and app_id that is set.';
COMMENT ON COLUMN managers.created_by IS 'Identifier of the creator of this record (user, service, or system).';
COMMENT ON COLUMN managers.updated_by IS 'Identifier of the last updater of this record (user, service, or system).';
COMMENT ON COLUMN managers.insert_date IS 'Date and time when the manager was added. Default is now(). Stored in UTC (TIMESTAMPTZ).';
COMMENT ON COLUMN managers.update_date IS 'Date and time when the manager record was last updated. Default is now(). Stored in UTC (TIMESTAMPTZ).';

COMMENT ON CONSTRAINT ck_managers_one_resource ON managers IS 'Ensures that a manager manages exactly one resource: one and only one of oun_id, grp_id and app_id is set.';
COMMENT ON CONSTRAINT uk_managers_resource_type_resource_id_act_id ON managers IS 'Ensures that an account can only be a manager once of a given resource. It includes the resource type, so that an organizational unit, a group and an application sharing an identifier chosen by hand (scripts, seeds) keep their own managers. Its index also serves the lookups by managed resource.';

COMMENT ON INDEX idx_managers_act_id IS 'Index on account identifier to optimize lookups of the resources managed by an account.';
COMMENT ON INDEX idx_managers_oun_id IS 'Partial index on organizational unit identifier to optimize the joins on the managed organizational units and the cascade on their deletion.';
COMMENT ON INDEX idx_managers_grp_id IS 'Partial index on group identifier to optimize the joins on the managed groups and the cascade on their deletion.';
COMMENT ON INDEX idx_managers_app_id IS 'Partial index on application identifier to optimize the joins on the managed applications and the cascade on their deletion.';

COMMENT ON TRIGGER tg_managers_set_update_date ON managers IS 'Trigger that invokes the update_timestamp() function before each UPDATE to automatically set update_date to NOW().';
COMMENT ON TRIGGER tg_managers_audit ON managers IS 'Trigger that invokes f_audit() after every INSERT, UPDATE or DELETE on managers to record the change, with the related organizational unit, group or application and account, in the audit table. The two resources that are not set appear as null in the payload.';

-- ROWS 10: without it, PostgreSQL estimates 1000 rows for each of these functions, and the policies that call them make
-- every list query look costly enough to be JIT-compiled, which takes far longer than the query itself.
CREATE OR REPLACE FUNCTION managed_organizational_units()
    RETURNS SETOF UUID
    STABLE
    SECURITY DEFINER
    ROWS 10
    SET search_path = public, pg_temp
AS
$$
SELECT c.descendant_id
FROM managers m
         JOIN organizational_unit_closures c ON c.ancestor_id = m.oun_id
WHERE m.act_id = current_account_id()
$$ LANGUAGE sql;

COMMENT ON FUNCTION managed_organizational_units() IS 'Returns the ids of the organizational units managed by the account calling the API, with all their descendants; none when no context is set. An organizational unit reached through several managed ancestors is returned once per ancestor. Used by the row-level security policies.';

-- By default, PUBLIC can execute a function: any database account could read through this SECURITY DEFINER function
-- what the row-level security policies hide. Only the API database user, a member of linid_runtime_role, needs it.
REVOKE EXECUTE ON FUNCTION managed_organizational_units() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION managed_organizational_units() TO linid_runtime_role;

CREATE OR REPLACE FUNCTION managed_groups()
    RETURNS SETOF UUID
    STABLE
    SECURITY DEFINER
    ROWS 10
    SET search_path = public, pg_temp
AS
$$
SELECT c.descendant_id
FROM group_closures c
WHERE c.ancestor_id IN (SELECT grp_id
                        FROM managers
                        WHERE act_id = current_account_id()
                          AND grp_id IS NOT NULL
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

-- The parents of the managed groups are read, without being changed, so that a manager updates a group whose parent
-- they do not manage: the API checks that the caller reads the parent of the group it saves.
CREATE OR REPLACE FUNCTION parents_of_managed_groups()
    RETURNS SETOF UUID
    STABLE
    SECURITY DEFINER
    ROWS 10
    SET search_path = public, pg_temp
AS
$$
SELECT g.parent_id
FROM groups g
WHERE g.grp_id IN (SELECT managed_groups())
  AND g.parent_id IS NOT NULL
$$ LANGUAGE sql;

COMMENT ON FUNCTION parents_of_managed_groups() IS 'Returns the ids of the parents of the groups managed by the account calling the API; none when no context is set. Used by the row-level security policies.';

-- By default, PUBLIC can execute a function: any database account could read through this SECURITY DEFINER function
-- what the row-level security policies hide. Only the API database user, a member of linid_runtime_role, needs it.
REVOKE EXECUTE ON FUNCTION parents_of_managed_groups() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION parents_of_managed_groups() TO linid_runtime_role;

CREATE OR REPLACE FUNCTION managed_applications()
    RETURNS SETOF UUID
    STABLE
    SECURITY DEFINER
    ROWS 10
    SET search_path = public, pg_temp
AS
$$
SELECT app_id
FROM managers
WHERE act_id = current_account_id()
  AND app_id IS NOT NULL
$$ LANGUAGE sql;

COMMENT ON FUNCTION managed_applications() IS 'Returns the ids of the applications managed by the account calling the API; none when no context is set. Used by the row-level security policies.';

-- By default, PUBLIC can execute a function: any database account could read through this SECURITY DEFINER function
-- what the row-level security policies hide. Only the API database user, a member of linid_runtime_role, needs it.
REVOKE EXECUTE ON FUNCTION managed_applications() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION managed_applications() TO linid_runtime_role;
