-- Row-level security of the functional roles. Only the roles administrators manage them; the roles auditors and the OU
-- administrators, auditors and managers read them all, the latter to choose the role of an account in an
-- organizational unit; the accounts administrators and auditors read the roles held by an account, and any other user
-- the roles they hold. The policies call the helpers without argument in a subquery, so that PostgreSQL evaluates them
-- once per query, not once per row.

ALTER TABLE roles ENABLE ROW LEVEL SECURITY;

CREATE POLICY roles_select ON roles
    FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('ROLES_ADMIN', 'ROLES_AUDITOR',
                                   'ORGANIZATIONAL_UNITS_ADMIN', 'ORGANIZATIONAL_UNITS_AUDITOR'))
        OR EXISTS (SELECT managed_organizational_units())
        OR rol_id IN (SELECT rol_id
                      FROM organizational_unit_accounts
                      WHERE act_id = (SELECT current_account_id()))
        OR ((SELECT has_global_role('ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR'))
            AND EXISTS (SELECT 1
                        FROM organizational_unit_accounts oua
                        WHERE oua.rol_id = roles.rol_id)));

COMMENT ON POLICY roles_select ON roles IS 'The SUPER_ADMIN, the roles and OU administrators and auditors and any manager of an organizational unit read every functional role; the accounts administrators and auditors read the roles held by an account; any user reads the roles they hold.';

CREATE POLICY roles_insert ON roles
    FOR INSERT
    WITH CHECK ((SELECT is_super_admin())
        OR (SELECT has_global_role('ROLES_ADMIN')));

COMMENT ON POLICY roles_insert ON roles IS 'Only the SUPER_ADMIN and the roles administrators create a functional role.';

CREATE POLICY roles_update ON roles
    FOR UPDATE
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('ROLES_ADMIN')));

COMMENT ON POLICY roles_update ON roles IS 'Only the SUPER_ADMIN and the roles administrators update a functional role.';

CREATE POLICY roles_delete ON roles
    FOR DELETE
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('ROLES_ADMIN')));

COMMENT ON POLICY roles_delete ON roles IS 'Only the SUPER_ADMIN and the roles administrators delete a functional role. The foreign key of organizational_unit_accounts still refuses the deletion of a role held by an account, whatever the caller can read.';
