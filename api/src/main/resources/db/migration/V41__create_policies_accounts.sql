-- Row-level security of the accounts and of their status, preferences and payloads. A protected account, one for
-- which holds_administrator_role() is true, is updated and deleted by the SUPER_ADMIN only. The policies call the
-- helpers without argument in a subquery, so that PostgreSQL evaluates them once per query, not once per row. An
-- UPDATE policy without WITH CHECK applies its USING clause to the new row too: a row cannot leave the caller's scope.

ALTER TABLE accounts ENABLE ROW LEVEL SECURITY;

CREATE POLICY accounts_select ON accounts
    FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR',
                                   'ORGANIZATIONAL_UNITS_ADMIN', 'ORGANIZATIONAL_UNITS_AUDITOR'))
        OR act_id = (SELECT current_account_id())
        OR act_id IN (SELECT act_id
                      FROM organizational_unit_accounts
                      WHERE oun_id IN (SELECT managed_organizational_units()))
        OR act_id IN (SELECT act_id
                      FROM group_accounts
                      WHERE grp_id IN (SELECT managed_groups()))
        OR ((SELECT has_global_role('GROUPS_ADMIN', 'GROUPS_AUDITOR'))
            AND act_id IN (SELECT act_id
                           FROM group_accounts)));

COMMENT ON POLICY accounts_select ON accounts IS 'The SUPER_ADMIN, the accounts and organizational units administrators and auditors read every account; the groups administrators and auditors read the accounts attached to a group; a manager reads the accounts attached to the organizational units or groups they manage, with their descendants; any user reads their own account.';

CREATE POLICY accounts_insert ON accounts
    FOR INSERT
    WITH CHECK ((SELECT is_super_admin())
        OR (SELECT has_global_role('ACCOUNTS_ADMIN')));

COMMENT ON POLICY accounts_insert ON accounts IS 'Only the SUPER_ADMIN and the accounts administrators create an account.';

CREATE POLICY accounts_update ON accounts
    FOR UPDATE
    USING ((SELECT is_super_admin())
        OR (((SELECT has_global_role('ACCOUNTS_ADMIN'))
                 OR act_id IN (SELECT act_id
                               FROM organizational_unit_accounts
                               WHERE oun_id IN (SELECT managed_organizational_units())))
            AND NOT holds_administrator_role(act_id)));

COMMENT ON POLICY accounts_update ON accounts IS 'The SUPER_ADMIN updates every account; the accounts administrators update the accounts that are not protected, and an organizational unit manager those attached to the organizational units they manage, with their descendants.';

CREATE POLICY accounts_delete ON accounts
    FOR DELETE
    USING ((SELECT is_super_admin())
        OR ((SELECT has_global_role('ACCOUNTS_ADMIN'))
            AND NOT holds_administrator_role(act_id)));

COMMENT ON POLICY accounts_delete ON accounts IS 'The SUPER_ADMIN deletes every account; the accounts administrators delete the accounts that are not protected.';

ALTER TABLE account_status ENABLE ROW LEVEL SECURITY;

CREATE POLICY account_status_select ON account_status
    FOR SELECT
    USING (act_id IN (SELECT act_id
                      FROM accounts));

COMMENT ON POLICY account_status_select ON account_status IS 'A user reads the status of the accounts they can read.';

CREATE POLICY account_status_insert ON account_status
    FOR INSERT
    WITH CHECK ((SELECT is_super_admin())
        OR (((SELECT has_global_role('ACCOUNTS_ADMIN'))
                 OR act_id IN (SELECT act_id
                               FROM organizational_unit_accounts
                               WHERE oun_id IN (SELECT managed_organizational_units())))
            AND NOT holds_administrator_role(act_id)));

COMMENT ON POLICY account_status_insert ON account_status IS 'The SUPER_ADMIN creates the status of every account; the accounts administrators that of the accounts that are not protected, and an organizational unit manager that of those attached to the organizational units they manage, with their descendants.';

CREATE POLICY account_status_update ON account_status
    FOR UPDATE
    USING ((SELECT is_super_admin())
        OR (((SELECT has_global_role('ACCOUNTS_ADMIN'))
                 OR act_id IN (SELECT act_id
                               FROM organizational_unit_accounts
                               WHERE oun_id IN (SELECT managed_organizational_units())))
            AND NOT holds_administrator_role(act_id)));

COMMENT ON POLICY account_status_update ON account_status IS 'The SUPER_ADMIN suspends, deactivates and reactivates every account; the accounts administrators the accounts that are not protected, and an organizational unit manager those attached to the organizational units they manage, with their descendants.';

CREATE POLICY account_status_delete ON account_status
    FOR DELETE
    USING ((SELECT is_super_admin())
        OR ((SELECT has_global_role('ACCOUNTS_ADMIN'))
            AND NOT holds_administrator_role(act_id)));

COMMENT ON POLICY account_status_delete ON account_status IS 'The SUPER_ADMIN deletes the status of every account; the accounts administrators that of the accounts that are not protected.';

ALTER TABLE user_preferences ENABLE ROW LEVEL SECURITY;

CREATE POLICY user_preferences_select ON user_preferences
    FOR SELECT
    USING ((SELECT is_super_admin())
        OR act_id = (SELECT current_account_id()));

COMMENT ON POLICY user_preferences_select ON user_preferences IS 'The SUPER_ADMIN reads every preference; any other user reads their own.';

CREATE POLICY user_preferences_insert ON user_preferences
    FOR INSERT
    WITH CHECK ((SELECT is_super_admin())
        OR act_id = (SELECT current_account_id()));

COMMENT ON POLICY user_preferences_insert ON user_preferences IS 'The SUPER_ADMIN creates a preference for every account; any other user for their own.';

CREATE POLICY user_preferences_update ON user_preferences
    FOR UPDATE
    USING ((SELECT is_super_admin())
        OR act_id = (SELECT current_account_id()));

COMMENT ON POLICY user_preferences_update ON user_preferences IS 'The SUPER_ADMIN updates every preference; any other user their own.';

CREATE POLICY user_preferences_delete ON user_preferences
    FOR DELETE
    USING ((SELECT is_super_admin())
        OR act_id = (SELECT current_account_id()));

COMMENT ON POLICY user_preferences_delete ON user_preferences IS 'The SUPER_ADMIN deletes every preference; any other user their own.';

-- No policy: every access is denied to the API database user. sync-api, the only user of this table, has the BYPASSRLS
-- attribute.
ALTER TABLE account_payloads ENABLE ROW LEVEL SECURITY;
