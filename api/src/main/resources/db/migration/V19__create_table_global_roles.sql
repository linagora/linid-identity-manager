CREATE TABLE global_roles
(
    gro_id      UUID PRIMARY KEY     DEFAULT gen_random_uuid(),
    act_id      UUID        NOT NULL REFERENCES accounts (act_id) ON DELETE CASCADE,
    role        VARCHAR(50) NOT NULL,
    created_by  UUID        NOT NULL,
    updated_by  UUID        NOT NULL,
    insert_date TIMESTAMPTZ NOT NULL DEFAULT now(),
    update_date TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uk_global_roles_act_id_role UNIQUE (act_id, role),
    CONSTRAINT ck_global_roles_role CHECK (role IN ('ADMINISTRATORS_MANAGER',
                                                    'ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR',
                                                    'ORGANIZATIONAL_UNITS_ADMIN', 'ORGANIZATIONAL_UNITS_AUDITOR',
                                                    'GROUPS_ADMIN', 'GROUPS_AUDITOR',
                                                    'ROLES_ADMIN', 'ROLES_AUDITOR',
                                                    'APPLICATIONS_ADMIN', 'APPLICATIONS_AUDITOR'))
);

CREATE TRIGGER tg_global_roles_set_update_date
    BEFORE UPDATE
    ON global_roles
    FOR EACH ROW
EXECUTE FUNCTION update_timestamp();

GRANT SELECT ON global_roles TO linid_audit_trigger_role;

CREATE TRIGGER tg_global_roles_audit
    AFTER INSERT OR UPDATE OR DELETE
    ON global_roles
    FOR EACH ROW
EXECUTE FUNCTION f_audit('account=act_id');

COMMENT ON TABLE global_roles IS 'Stores the global roles held by accounts. An account can hold several roles and gets the union of their rights. The SUPER_ADMIN is declared by configuration and never stored here.';

COMMENT ON COLUMN global_roles.gro_id IS 'Primary key (UUID) of the global role assignment.';
COMMENT ON COLUMN global_roles.act_id IS 'Identifier of the account holding the role.';
COMMENT ON COLUMN global_roles.role IS 'Global role held by the account (ADMINISTRATORS_MANAGER, or the ADMIN and AUDITOR roles of accounts, organizational units, groups, roles and applications).';
COMMENT ON COLUMN global_roles.created_by IS 'Identifier of the creator of this record (user, service, or system).';
COMMENT ON COLUMN global_roles.updated_by IS 'Identifier of the last updater of this record (user, service, or system).';
COMMENT ON COLUMN global_roles.insert_date IS 'Date and time when the role was assigned. Default is now(). Stored in UTC (TIMESTAMPTZ).';
COMMENT ON COLUMN global_roles.update_date IS 'Date and time when the record was last updated. Default is now(). Stored in UTC (TIMESTAMPTZ).';

COMMENT ON CONSTRAINT uk_global_roles_act_id_role ON global_roles IS 'Ensures that an account holds a given global role only once.';
COMMENT ON CONSTRAINT ck_global_roles_role ON global_roles IS 'Restricts the role to the known global roles; SUPER_ADMIN is excluded because it is declared by configuration.';

COMMENT ON TRIGGER tg_global_roles_set_update_date ON global_roles IS 'Trigger that invokes the update_timestamp() function before each UPDATE to automatically set update_date to NOW().';
COMMENT ON TRIGGER tg_global_roles_audit ON global_roles IS 'Trigger that invokes f_audit() after every INSERT, UPDATE or DELETE on global_roles to record the change, with the related account, in the audit table.';

CREATE OR REPLACE FUNCTION has_global_role(VARIADIC expected TEXT[])
    RETURNS BOOLEAN
    STABLE
    SECURITY DEFINER
    SET search_path = public, pg_temp
AS
$$
SELECT EXISTS (SELECT 1
               FROM global_roles
               WHERE act_id = current_account_id()
                 AND role = ANY (expected))
$$ LANGUAGE sql;

COMMENT ON FUNCTION has_global_role(TEXT[]) IS 'Returns true when the account calling the API holds one of the given global roles, false when it holds none of them or when no context is set. Used by the row-level security policies.';

-- By default, PUBLIC can execute a function: any database account could read through this SECURITY DEFINER function
-- what the row-level security policies hide. Only the API database user, a member of linid_runtime_role, needs it.
REVOKE EXECUTE ON FUNCTION has_global_role(TEXT[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION has_global_role(TEXT[]) TO linid_runtime_role;

-- Not for auditors: they read, they do not administer.
CREATE OR REPLACE FUNCTION administrator_accounts()
    RETURNS SETOF UUID
    STABLE
    SECURITY DEFINER
    ROWS 10
    SET search_path = public, pg_temp
AS
$$
SELECT act_id
FROM accounts
WHERE external_id = NULLIF(current_setting('linid.super_admin_sub', true), '')
UNION
SELECT act_id
FROM global_roles
WHERE role = 'ADMINISTRATORS_MANAGER'
   OR role LIKE '%\_ADMIN'
$$ LANGUAGE sql;

COMMENT ON FUNCTION administrator_accounts() IS 'Returns the ids of the accounts holding an administrator role: the SUPER_ADMIN declared by the linid.super_admin_sub variable, and the holders of ADMINISTRATORS_MANAGER or of a *_ADMIN global role; not the auditors. A query testing many accounts calls it once, as act_id IN (SELECT administrator_accounts()), instead of holds_administrator_role() on each row.';

-- By default, PUBLIC can execute a function: any database account could read through this SECURITY DEFINER function
-- what the row-level security policies hide. Only the API database user, a member of linid_runtime_role, needs it.
REVOKE EXECUTE ON FUNCTION administrator_accounts() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION administrator_accounts() TO linid_runtime_role;

CREATE OR REPLACE FUNCTION holds_administrator_role(target UUID)
    RETURNS BOOLEAN
    STABLE
    SECURITY DEFINER
    SET search_path = public, pg_temp
AS
$$
SELECT EXISTS (SELECT 1
               FROM administrator_accounts() AS administrator(act_id)
               WHERE administrator.act_id = target)
$$ LANGUAGE sql;

COMMENT ON FUNCTION holds_administrator_role(UUID) IS 'Returns true when the given account is one of administrator_accounts(): the SUPER_ADMIN declared by the linid.super_admin_sub variable, or a holder of ADMINISTRATORS_MANAGER or of a *_ADMIN global role; false for the auditors and the other accounts. Used by the row-level security policies.';

-- By default, PUBLIC can execute a function: any database account could read through this SECURITY DEFINER function
-- what the row-level security policies hide. Only the API database user, a member of linid_runtime_role, needs it.
REVOKE EXECUTE ON FUNCTION holds_administrator_role(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION holds_administrator_role(UUID) TO linid_runtime_role;
