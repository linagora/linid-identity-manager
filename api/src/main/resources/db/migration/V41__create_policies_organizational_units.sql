-- Row-level security of the organizational units and of their status, relations and accounts; the policies of their
-- managers are in V42__create_policies_managers.sql. The OU administrator creates and deletes the organizational units
-- and is the only one, with the SUPER_ADMIN, to change their hierarchy; an OU manager updates the organizational units
-- they manage, with their descendants, changes their status and attaches accounts to them. The policies call the
-- helpers without argument in a subquery, so that PostgreSQL evaluates them once per query, not once per row. An UPDATE
-- policy without WITH CHECK applies its USING clause to the new row too: a row cannot leave the caller's scope.

ALTER TABLE organizational_units ENABLE ROW LEVEL SECURITY;

CREATE POLICY organizational_units_select ON organizational_units
    FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN', 'ORGANIZATIONAL_UNITS_AUDITOR'))
        OR oun_id IN (SELECT managed_organizational_units())
        OR oun_id IN (SELECT oun_id
                      FROM organizational_unit_accounts
                      WHERE act_id = (SELECT current_account_id()))
        OR oun_id IN (SELECT oun_id
                      FROM groups
                      WHERE (SELECT has_global_role('GROUPS_ADMIN', 'GROUPS_AUDITOR'))
                         OR grp_id IN (SELECT managed_groups()))
        OR ((SELECT has_global_role('ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR'))
            AND EXISTS (SELECT 1
                        FROM organizational_unit_accounts oua
                        WHERE oua.oun_id = organizational_units.oun_id))
        OR ((SELECT has_global_role('ROLES_ADMIN', 'ROLES_AUDITOR'))
            AND EXISTS (SELECT 1
                        FROM organizational_unit_accounts oua
                        WHERE oua.oun_id = organizational_units.oun_id
                          AND oua.rol_id IS NOT NULL)));

COMMENT ON POLICY organizational_units_select ON organizational_units IS 'The SUPER_ADMIN and the OU administrators and auditors read every organizational unit; an OU manager reads the organizational units they manage, with their descendants; the accounts administrators and auditors read the organizational units holding accounts; the roles administrators and auditors those giving a functional role to an account; the groups administrators and auditors and the group managers those of the groups they can read; any user reads the organizational units they belong to.';

CREATE POLICY organizational_units_insert ON organizational_units
    FOR INSERT
    WITH CHECK ((SELECT is_super_admin())
        OR (SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN')));

COMMENT ON POLICY organizational_units_insert ON organizational_units IS 'Only the SUPER_ADMIN and the OU administrators create an organizational unit.';

CREATE POLICY organizational_units_update ON organizational_units
    FOR UPDATE
    USING ((SELECT is_super_admin())
        OR oun_id IN (SELECT managed_organizational_units()));

COMMENT ON POLICY organizational_units_update ON organizational_units IS 'The SUPER_ADMIN updates every organizational unit; an OU manager those they manage, with their descendants.';

CREATE POLICY organizational_units_delete ON organizational_units
    FOR DELETE
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN')));

COMMENT ON POLICY organizational_units_delete ON organizational_units IS 'Only the SUPER_ADMIN and the OU administrators delete an organizational unit.';

ALTER TABLE organizational_unit_status ENABLE ROW LEVEL SECURITY;

CREATE POLICY organizational_unit_status_select ON organizational_unit_status
    FOR SELECT
    USING (oun_id IN (SELECT oun_id
                      FROM organizational_units));

COMMENT ON POLICY organizational_unit_status_select ON organizational_unit_status IS 'A user reads the status of the organizational units they can read.';

-- The initial status is created by the SECURITY DEFINER trigger f_init_organizational_unit_status().
CREATE POLICY organizational_unit_status_insert ON organizational_unit_status
    FOR INSERT
    WITH CHECK ((SELECT is_super_admin()));

COMMENT ON POLICY organizational_unit_status_insert ON organizational_unit_status IS 'Only the SUPER_ADMIN creates a status directly; the initial status is created by the trigger of organizational_units.';

CREATE POLICY organizational_unit_status_update ON organizational_unit_status
    FOR UPDATE
    USING ((SELECT is_super_admin())
        OR oun_id IN (SELECT managed_organizational_units()));

COMMENT ON POLICY organizational_unit_status_update ON organizational_unit_status IS 'The SUPER_ADMIN suspends and reactivates every organizational unit; an OU manager those they manage, with their descendants.';

CREATE POLICY organizational_unit_status_delete ON organizational_unit_status
    FOR DELETE
    USING ((SELECT is_super_admin()));

COMMENT ON POLICY organizational_unit_status_delete ON organizational_unit_status IS 'Only the SUPER_ADMIN deletes a status directly; it is deleted with its organizational unit.';

ALTER TABLE organizational_unit_relations ENABLE ROW LEVEL SECURITY;

CREATE POLICY organizational_unit_relations_select ON organizational_unit_relations
    FOR SELECT
    USING (child_id IN (SELECT oun_id
                        FROM organizational_units));

COMMENT ON POLICY organizational_unit_relations_select ON organizational_unit_relations IS 'A user reads the relations whose child organizational unit they can read.';

CREATE POLICY organizational_unit_relations_insert ON organizational_unit_relations
    FOR INSERT
    WITH CHECK ((SELECT is_super_admin())
        OR (SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN')));

COMMENT ON POLICY organizational_unit_relations_insert ON organizational_unit_relations IS 'Only the SUPER_ADMIN and the OU administrators change the hierarchy.';

CREATE POLICY organizational_unit_relations_update ON organizational_unit_relations
    FOR UPDATE
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN')));

COMMENT ON POLICY organizational_unit_relations_update ON organizational_unit_relations IS 'Only the SUPER_ADMIN and the OU administrators change the hierarchy.';

CREATE POLICY organizational_unit_relations_delete ON organizational_unit_relations
    FOR DELETE
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN')));

COMMENT ON POLICY organizational_unit_relations_delete ON organizational_unit_relations IS 'Only the SUPER_ADMIN and the OU administrators change the hierarchy.';

ALTER TABLE organizational_unit_accounts ENABLE ROW LEVEL SECURITY;

CREATE POLICY organizational_unit_accounts_select ON organizational_unit_accounts
    FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN', 'ORGANIZATIONAL_UNITS_AUDITOR',
                                   'ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR',
                                   'ROLES_ADMIN', 'ROLES_AUDITOR'))
        OR oun_id IN (SELECT managed_organizational_units())
        OR act_id = (SELECT current_account_id()));

COMMENT ON POLICY organizational_unit_accounts_select ON organizational_unit_accounts IS 'The SUPER_ADMIN, the OU, accounts and roles administrators and auditors read every attachment; an OU manager reads those of the organizational units they manage, with their descendants; any user reads their own.';

CREATE POLICY organizational_unit_accounts_insert ON organizational_unit_accounts
    FOR INSERT
    WITH CHECK ((SELECT is_super_admin())
        OR (SELECT has_global_role('ACCOUNTS_ADMIN'))
        OR oun_id IN (SELECT managed_organizational_units()));

COMMENT ON POLICY organizational_unit_accounts_insert ON organizational_unit_accounts IS 'The SUPER_ADMIN and the accounts administrators attach an account to every organizational unit, so that an accounts administrator creates an account in any organizational unit; an OU manager to those they manage, with their descendants.';

CREATE POLICY organizational_unit_accounts_update ON organizational_unit_accounts
    FOR UPDATE
    USING ((SELECT is_super_admin())
        OR oun_id IN (SELECT managed_organizational_units()));

COMMENT ON POLICY organizational_unit_accounts_update ON organizational_unit_accounts IS 'The SUPER_ADMIN changes every attachment; an OU manager those of the organizational units they manage, with their descendants, without moving them out of these units.';

CREATE POLICY organizational_unit_accounts_delete ON organizational_unit_accounts
    FOR DELETE
    USING ((SELECT is_super_admin())
        OR oun_id IN (SELECT managed_organizational_units()));

COMMENT ON POLICY organizational_unit_accounts_delete ON organizational_unit_accounts IS 'The SUPER_ADMIN detaches an account from every organizational unit; an OU manager from those they manage, with their descendants.';

-- Only the SECURITY DEFINER closure functions of V5__create_table_organizational_units.sql write the closures, which
-- decide the scope of the managers: with a single SELECT policy, every reader keeps reading them, and the API user
-- writes none of them.
ALTER TABLE organizational_unit_closures ENABLE ROW LEVEL SECURITY;

CREATE POLICY organizational_unit_closures_select ON organizational_unit_closures
    FOR SELECT
    USING (true);

COMMENT ON POLICY organizational_unit_closures_select ON organizational_unit_closures IS 'Any user reads the closures of the organizational units; only the closure functions, which run with the rights of their owner, write them.';

-- Same for the precomputed hierarchy paths: only the SECURITY DEFINER path functions of
-- V5__create_table_organizational_units.sql write them. organizational_units_view joins them to the units the caller
-- can read, so a policy on the units would only be evaluated a second time.
ALTER TABLE organizational_unit_paths ENABLE ROW LEVEL SECURITY;

CREATE POLICY organizational_unit_paths_select ON organizational_unit_paths
    FOR SELECT
    USING (true);

COMMENT ON POLICY organizational_unit_paths_select ON organizational_unit_paths IS 'Any user reads the hierarchy paths of the organizational units; only the path functions, which run with the rights of their owner, write them.';
