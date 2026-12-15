-- Row-level security of the lifecycles of the accounts and organizational units, stored in one table: each policy
-- combines the rights of the domain of the account or of the organizational unit. The lifecycle of an account is read
-- like the account, and created, updated and deleted like the account is updated and deleted: only the SUPER_ADMIN
-- changes the lifecycle of a protected account, one for which holds_administrator_role() is true. The lifecycle of an
-- organizational unit is read like the unit and updated by the SUPER_ADMIN and the managers of the unit; its initial
-- lifecycle is created by the SECURITY DEFINER trigger f_init_organizational_unit_lifecycle(). The policies call the
-- helpers without argument in a subquery, so that PostgreSQL evaluates them once per query, not once per row. An UPDATE
-- policy without WITH CHECK applies its USING clause to the new row too: a row cannot leave the caller's scope.

ALTER TABLE lifecycles ENABLE ROW LEVEL SECURITY;

CREATE POLICY lifecycles_select ON lifecycles
    FOR SELECT
    USING ((act_id IS NOT NULL
            AND act_id IN (SELECT act_id
                           FROM accounts))
        OR (oun_id IS NOT NULL
            AND oun_id IN (SELECT oun_id
                           FROM organizational_units)));

COMMENT ON POLICY lifecycles_select ON lifecycles IS 'A user reads the lifecycle of the accounts and of the organizational units they can read.';

CREATE POLICY lifecycles_insert ON lifecycles
    FOR INSERT
    WITH CHECK ((act_id IS NOT NULL
            AND ((SELECT updates_every_account())
                OR act_id IN (SELECT managed_accounts()))
            AND ((SELECT is_super_admin())
                OR NOT holds_administrator_role(act_id)))
        OR (oun_id IS NOT NULL
            AND (SELECT is_super_admin())));

COMMENT ON POLICY lifecycles_insert ON lifecycles IS 'The SUPER_ADMIN creates the lifecycle of every account; the accounts administrators that of the accounts that are not protected, and an organizational unit manager that of those attached to the organizational units they manage, with their descendants. Only the SUPER_ADMIN creates the lifecycle of an organizational unit directly; the initial lifecycle is created by the trigger of organizational_units.';

CREATE POLICY lifecycles_update ON lifecycles
    FOR UPDATE
    USING ((act_id IS NOT NULL
            AND ((SELECT updates_every_account())
                OR act_id IN (SELECT managed_accounts()))
            AND ((SELECT is_super_admin())
                OR NOT holds_administrator_role(act_id)))
        OR (oun_id IS NOT NULL
            AND ((SELECT is_super_admin())
                OR oun_id IN (SELECT managed_organizational_units()))));

COMMENT ON POLICY lifecycles_update ON lifecycles IS 'The SUPER_ADMIN suspends, deactivates and reactivates every account; the accounts administrators the accounts that are not protected, and an organizational unit manager those attached to the organizational units they manage, with their descendants. The SUPER_ADMIN suspends and reactivates every organizational unit; an OU manager those they manage, with their descendants.';

CREATE POLICY lifecycles_delete ON lifecycles
    FOR DELETE
    USING ((act_id IS NOT NULL
            AND ((SELECT is_super_admin())
                OR ((SELECT has_global_role('ACCOUNTS_ADMIN'))
                    AND NOT holds_administrator_role(act_id))))
        OR (oun_id IS NOT NULL
            AND (SELECT is_super_admin())));

COMMENT ON POLICY lifecycles_delete ON lifecycles IS 'The SUPER_ADMIN deletes the lifecycle of every account; the accounts administrators that of the accounts that are not protected. Only the SUPER_ADMIN deletes the lifecycle of an organizational unit directly; it is deleted with its organizational unit.';
