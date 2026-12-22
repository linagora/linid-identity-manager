-- Row-level security of the applications and of their rules, roles and computed rights; the policies of their managers
-- are in V42__create_policies_managers.sql. The applications administrator creates the applications, manages their
-- lifecycle and deletes them, but only the SUPER_ADMIN and the managers of an application manage its rules and its
-- application roles; the computed rights of an account are read by the account itself, the accounts administrators and
-- auditors and its managers, and those on an application by the applications administrators and auditors and its
-- managers. The policies call the helpers without argument in a subquery, so that PostgreSQL evaluates them once per
-- query, not once per row. An UPDATE policy without WITH CHECK applies its USING clause to the new row too: a row
-- cannot leave the caller's scope.

ALTER TABLE applications ENABLE ROW LEVEL SECURITY;

CREATE POLICY applications_select ON applications
    FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('APPLICATIONS_ADMIN', 'APPLICATIONS_AUDITOR'))
        OR app_id IN (SELECT managed_applications())
        OR app_id IN (SELECT app_id
                      FROM computed_rights
                      WHERE act_id = (SELECT current_account_id()))
        OR ((SELECT has_global_role('ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR'))
            AND app_id IN (SELECT applications_with_accounts())));

COMMENT ON POLICY applications_select ON applications IS 'The SUPER_ADMIN and the applications administrators and auditors read every application; a manager reads the applications they manage; the accounts administrators and auditors read the applications on which an account has computed rights; any user reads the applications on which they have computed rights.';

CREATE POLICY applications_insert ON applications
    FOR INSERT
    WITH CHECK ((SELECT is_super_admin())
        OR (SELECT has_global_role('APPLICATIONS_ADMIN')));

COMMENT ON POLICY applications_insert ON applications IS 'Only the SUPER_ADMIN and the applications administrators create an application.';

CREATE POLICY applications_update ON applications
    FOR UPDATE
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('APPLICATIONS_ADMIN'))
        OR app_id IN (SELECT managed_applications()));

COMMENT ON POLICY applications_update ON applications IS 'The SUPER_ADMIN and the applications administrators update every application; a manager the applications they manage.';

CREATE POLICY applications_delete ON applications
    FOR DELETE
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('APPLICATIONS_ADMIN')));

COMMENT ON POLICY applications_delete ON applications IS 'Only the SUPER_ADMIN and the applications administrators delete an application, with its rules, application roles, managers and computed rights.';

ALTER TABLE application_rules ENABLE ROW LEVEL SECURITY;

CREATE POLICY application_rules_select ON application_rules
    FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('APPLICATIONS_ADMIN', 'APPLICATIONS_AUDITOR'))
        OR app_id IN (SELECT managed_applications()));

COMMENT ON POLICY application_rules_select ON application_rules IS 'The SUPER_ADMIN and the applications administrators and auditors read every rule; a manager reads the rules of the applications they manage.';

CREATE POLICY application_rules_insert ON application_rules
    FOR INSERT
    WITH CHECK ((SELECT is_super_admin())
        OR app_id IN (SELECT managed_applications()));

COMMENT ON POLICY application_rules_insert ON application_rules IS 'The SUPER_ADMIN creates the rules of every application; a manager those of the applications they manage. The applications administrators only read them.';

CREATE POLICY application_rules_update ON application_rules
    FOR UPDATE
    USING ((SELECT is_super_admin())
        OR app_id IN (SELECT managed_applications()));

COMMENT ON POLICY application_rules_update ON application_rules IS 'The SUPER_ADMIN updates the rules of every application; a manager those of the applications they manage.';

CREATE POLICY application_rules_delete ON application_rules
    FOR DELETE
    USING ((SELECT is_super_admin())
        OR app_id IN (SELECT managed_applications()));

COMMENT ON POLICY application_rules_delete ON application_rules IS 'The SUPER_ADMIN deletes the rules of every application; a manager those of the applications they manage.';

ALTER TABLE application_roles ENABLE ROW LEVEL SECURITY;

CREATE POLICY application_roles_select ON application_roles
    FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('APPLICATIONS_ADMIN', 'APPLICATIONS_AUDITOR'))
        OR app_id IN (SELECT managed_applications()));

COMMENT ON POLICY application_roles_select ON application_roles IS 'The SUPER_ADMIN and the applications administrators and auditors read every application role; a manager reads the roles of the applications they manage.';

CREATE POLICY application_roles_insert ON application_roles
    FOR INSERT
    WITH CHECK ((SELECT is_super_admin())
        OR app_id IN (SELECT managed_applications()));

COMMENT ON POLICY application_roles_insert ON application_roles IS 'The SUPER_ADMIN creates the roles of every application; a manager those of the applications they manage. The applications administrators only read them.';

CREATE POLICY application_roles_update ON application_roles
    FOR UPDATE
    USING ((SELECT is_super_admin())
        OR app_id IN (SELECT managed_applications()));

COMMENT ON POLICY application_roles_update ON application_roles IS 'The SUPER_ADMIN updates the roles of every application; a manager those of the applications they manage.';

CREATE POLICY application_roles_delete ON application_roles
    FOR DELETE
    USING ((SELECT is_super_admin())
        OR app_id IN (SELECT managed_applications()));

COMMENT ON POLICY application_roles_delete ON application_roles IS 'The SUPER_ADMIN deletes the roles of every application; a manager those of the applications they manage.';

-- Written only by sync-api, which has the BYPASSRLS attribute: no write policy, so every write of the API database user
-- is denied. The cascades of the foreign keys, when an application or an account is deleted, still apply.
ALTER TABLE computed_rights ENABLE ROW LEVEL SECURITY;

CREATE POLICY computed_rights_select ON computed_rights
    FOR SELECT
    USING ((SELECT is_super_admin())
        OR act_id = (SELECT current_account_id())
        OR (SELECT has_global_role('ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR', 'APPLICATIONS_ADMIN', 'APPLICATIONS_AUDITOR'))
        OR act_id IN (SELECT managed_accounts())
        OR app_id IN (SELECT managed_applications()));

COMMENT ON POLICY computed_rights_select ON computed_rights IS 'The SUPER_ADMIN and the accounts and applications administrators and auditors read every computed right; a manager of an organizational unit reads the computed rights of the accounts attached to it, with its descendants, and a manager of an application the computed rights on it; any user reads their own, whatever their global roles. Same readers as reads_account_rights() and reads_application_rights() together.';
