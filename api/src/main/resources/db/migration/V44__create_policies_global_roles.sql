-- Row-level security of the global roles: only the SUPER_ADMIN and the administrators managers grant and revoke them,
-- and every other user only reads their own. has_global_role() and holds_administrator_role() are SECURITY DEFINER:
-- they keep reading every row for the other policies. The policies call the helpers without argument in a subquery, so
-- that PostgreSQL evaluates them once per query, not once per row.

ALTER TABLE global_roles ENABLE ROW LEVEL SECURITY;

CREATE POLICY global_roles_select ON global_roles
    FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('ADMINISTRATORS_MANAGER'))
        OR act_id = (SELECT current_account_id()));

COMMENT ON POLICY global_roles_select ON global_roles IS 'The SUPER_ADMIN and the administrators managers read every global role; any user reads their own.';

CREATE POLICY global_roles_insert ON global_roles
    FOR INSERT
    WITH CHECK ((SELECT is_super_admin())
        OR (SELECT has_global_role('ADMINISTRATORS_MANAGER')));

COMMENT ON POLICY global_roles_insert ON global_roles IS 'Only the SUPER_ADMIN and the administrators managers grant a global role, to themselves too.';

CREATE POLICY global_roles_update ON global_roles
    FOR UPDATE
    USING ((SELECT is_super_admin()));

COMMENT ON POLICY global_roles_update ON global_roles IS 'Only the SUPER_ADMIN changes a global role.';

CREATE POLICY global_roles_delete ON global_roles
    FOR DELETE
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('ADMINISTRATORS_MANAGER')));

COMMENT ON POLICY global_roles_delete ON global_roles IS 'Only the SUPER_ADMIN and the administrators managers revoke a global role, their own too.';
