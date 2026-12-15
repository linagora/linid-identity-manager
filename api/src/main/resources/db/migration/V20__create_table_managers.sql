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
COMMENT ON TRIGGER tg_managers_audit ON managers IS 'Trigger that invokes f_audit() after every INSERT, UPDATE or DELETE on managers to record the change, with the related organizational unit, group or application and account, in the audit table. The two resources that are not set appear as null in the payload. When the managed resource or the account is deleted, the cascaded deletion records its latest audited version.';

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

-- The update scope of the accounts, protection apart, is (SELECT updates_every_account()) OR act_id IN (SELECT
-- managed_accounts()): written with these two functions in the update policies of the accounts and in accounts_view,
-- which tells whether an account holds an administrator role only within it. Two functions and not one listing the
-- accounts in scope: the subquery on updates_every_account() lets PostgreSQL skip the list of every account for the
-- SUPER_ADMIN and the accounts administrators, which would make each of their updates read every account.
CREATE OR REPLACE FUNCTION updates_every_account()
    RETURNS BOOLEAN
    STABLE
    SECURITY DEFINER
    SET search_path = public, pg_temp
AS
$$
-- VARIADIC ARRAY: see can_search_accounts().
SELECT is_super_admin()
    OR has_global_role(VARIADIC ARRAY ['ACCOUNTS_ADMIN'])
$$ LANGUAGE sql;

COMMENT ON FUNCTION updates_every_account() IS 'Returns true when every account is in the update scope of the account calling the API, protection apart: the SUPER_ADMIN and the accounts administrators; false otherwise and when no context is set. The update policies of the accounts keep the accounts holding an administrator role for the SUPER_ADMIN.';

CREATE OR REPLACE FUNCTION managed_accounts()
    RETURNS SETOF UUID
    STABLE
    SECURITY DEFINER
    ROWS 10
    SET search_path = public, pg_temp
AS
$$
SELECT act_id
FROM organizational_unit_accounts
WHERE oun_id IN (SELECT managed_organizational_units())
$$ LANGUAGE sql;

COMMENT ON FUNCTION managed_accounts() IS 'Returns the ids of the accounts attached to the organizational units managed by the account calling the API, with their descendants, which are in their update scope, protection apart; not the members of the groups they manage, which they only read. None when no context is set. An account attached to several of these organizational units is returned once per attachment.';

-- By default, PUBLIC can execute a function: any database account could read through these SECURITY DEFINER functions
-- what the row-level security policies hide. Only the API database user, a member of linid_runtime_role, needs them.
REVOKE EXECUTE ON FUNCTION updates_every_account() FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION managed_accounts() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION updates_every_account() TO linid_runtime_role;
GRANT EXECUTE ON FUNCTION managed_accounts() TO linid_runtime_role;

-- Row-level security filters rows, not columns: the functions below let the callers who name accounts find any of
-- them, and let the global roles and managers views show the identity of an account the caller cannot read, without
-- exposing the rest of the account.
CREATE OR REPLACE FUNCTION can_search_accounts()
    RETURNS BOOLEAN
    STABLE
    SECURITY DEFINER
    SET search_path = public, pg_temp
AS
$$
-- VARIADIC ARRAY: the call matches only the variadic signature, so that no function with five text arguments
-- created in public can stand in for has_global_role() and run with the rights of the owner.
SELECT is_super_admin()
    OR has_global_role(VARIADIC ARRAY ['ADMINISTRATORS_MANAGER', 'ACCOUNTS_ADMIN', 'ORGANIZATIONAL_UNITS_ADMIN',
                                       'GROUPS_ADMIN', 'APPLICATIONS_ADMIN'])
    OR EXISTS (SELECT 1
               FROM managers
               WHERE act_id = current_account_id())
$$ LANGUAGE sql;

COMMENT ON FUNCTION can_search_accounts() IS 'Returns true when the account calling the API names other accounts, and so may find any of them: the SUPER_ADMIN, the administrators manager, the accounts, organizational units, groups and applications administrators, and the managers of an organizational unit, a group or an application; false for the roles administrators, the auditors, the other accounts and when no context is set.';

CREATE OR REPLACE FUNCTION search_accounts(term TEXT)
    RETURNS TABLE
            (
                act_id    UUID,
                firstname VARCHAR,
                lastname  VARCHAR,
                email     VARCHAR
            )
    STABLE
    SECURITY DEFINER
    SET search_path = public, pg_temp
AS
$$
SELECT a.act_id, a.firstname, a.lastname, a.email
FROM accounts a
WHERE (SELECT can_search_accounts())
  -- ::TEXT: the call matches pg_catalog.lower(text) exactly, so that no lower(varchar) created in public can stand in
  -- for it and run with the rights of the owner.
  AND (term IS NULL
    OR position(lower(term) IN lower(a.firstname::TEXT)) > 0
    OR position(lower(term) IN lower(a.lastname::TEXT)) > 0
    OR position(lower(term) IN lower(a.email::TEXT)) > 0)
$$ LANGUAGE sql;

COMMENT ON FUNCTION search_accounts(TEXT) IS 'Returns the id, first name, last name and email of the accounts, among all of them, whose first name, last name or email contains the term, case ignored, or of every account when the term is NULL; no row when can_search_accounts() is false. The term is matched literally: % and _ are not wildcards. The caller sorts and pages the rows.';

CREATE OR REPLACE FUNCTION account_exists(target UUID)
    RETURNS BOOLEAN
    STABLE
    SECURITY DEFINER
    SET search_path = public, pg_temp
AS
$$
SELECT can_search_accounts()
    AND EXISTS (SELECT 1
                FROM accounts
                WHERE act_id = target)
$$ LANGUAGE sql;

COMMENT ON FUNCTION account_exists(UUID) IS 'Returns true when the account exists and can_search_accounts() is true, whether or not row-level security lets the caller read it: an account found by search_accounts() can then be attached or named manager. False otherwise.';

CREATE OR REPLACE FUNCTION account_identity(target UUID)
    RETURNS TABLE
            (
                firstname VARCHAR,
                lastname  VARCHAR,
                email     VARCHAR
            )
    -- At most one row: lets the planner of the views size the per-row call correctly.
    ROWS 1
    STABLE
    SECURITY DEFINER
    SET search_path = public, pg_temp
AS
$$
SELECT a.firstname, a.lastname, a.email
FROM accounts a
WHERE a.act_id = target
  AND (EXISTS (SELECT 1 FROM global_roles WHERE act_id = target)
    OR EXISTS (SELECT 1 FROM managers WHERE act_id = target))
$$ LANGUAGE sql;

COMMENT ON FUNCTION account_identity(UUID) IS 'Returns the first name, last name and email of the account when it holds a global role or manages an organizational unit, a group or an application, whether or not row-level security lets the caller read it; no row for any other account. Used by the global roles and managers views.';

-- By default, PUBLIC can execute a function: any role connected to the database could set linid.is_super_admin and
-- read the identity of every account through these SECURITY DEFINER functions. Only the API database user, a member of
-- linid_runtime_role, calls them, directly or through global_roles_view and managers_view; can_search_accounts() is
-- called by the others only.
REVOKE EXECUTE ON FUNCTION can_search_accounts() FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION search_accounts(TEXT) FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION account_exists(UUID) FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION account_identity(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION search_accounts(TEXT) TO linid_runtime_role;
GRANT EXECUTE ON FUNCTION account_exists(UUID) TO linid_runtime_role;
GRANT EXECUTE ON FUNCTION account_identity(UUID) TO linid_runtime_role;
