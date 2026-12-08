-- Row-level security of the managers of the organizational units, groups and applications, stored in one table: each
-- policy combines the rights of the domain of each managed resource. The policies call the helpers without argument
-- in a subquery, so that PostgreSQL evaluates them once per query, not once per row. An UPDATE policy without WITH
-- CHECK applies its USING clause to the new row too: a row cannot leave the caller's scope.

ALTER TABLE managers ENABLE ROW LEVEL SECURITY;

CREATE POLICY managers_select ON managers
    FOR SELECT
    USING ((SELECT is_super_admin())
        OR act_id = (SELECT current_account_id())
        OR (oun_id IS NOT NULL
            AND ((SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN', 'ORGANIZATIONAL_UNITS_AUDITOR'))
                OR oun_id IN (SELECT managed_organizational_units())))
        OR (grp_id IS NOT NULL
            AND ((SELECT has_global_role('GROUPS_ADMIN', 'GROUPS_AUDITOR'))
                OR grp_id IN (SELECT managed_groups())))
        OR (app_id IS NOT NULL
            AND ((SELECT has_global_role('APPLICATIONS_ADMIN', 'APPLICATIONS_AUDITOR'))
                OR app_id IN (SELECT managed_applications()))));

COMMENT ON POLICY managers_select ON managers IS 'The SUPER_ADMIN reads every manager and any user their own rows; the OU administrators and auditors read the managers of every organizational unit, an OU manager those of the organizational units they manage, with their descendants; the groups administrators and auditors read the managers of every group, a manager those of the groups they manage, directly or through an organizational unit, with their descendants; the applications administrators and auditors read the managers of every application, a manager those of the applications they manage.';

CREATE POLICY managers_insert ON managers
    FOR INSERT
    WITH CHECK ((SELECT is_super_admin())
        OR (oun_id IS NOT NULL
            AND ((SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN'))
                OR oun_id IN (SELECT managed_organizational_units())))
        OR (grp_id IS NOT NULL
            AND ((SELECT has_global_role('GROUPS_ADMIN'))
                OR grp_id IN (SELECT managed_groups())))
        OR (app_id IS NOT NULL
            AND ((SELECT has_global_role('APPLICATIONS_ADMIN'))
                OR app_id IN (SELECT managed_applications()))));

COMMENT ON POLICY managers_insert ON managers IS 'The SUPER_ADMIN names every manager; the OU administrators name the managers of every organizational unit, an OU manager those of the organizational units they manage, with their descendants; the groups administrators name the managers of every group, a manager those of the groups they manage, directly or through an organizational unit, with their descendants; the applications administrators name the managers of every application, a manager those of the applications they manage.';

CREATE POLICY managers_update ON managers
    FOR UPDATE
    USING ((SELECT is_super_admin())
        OR (oun_id IS NOT NULL AND (SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN')))
        OR (grp_id IS NOT NULL AND (SELECT has_global_role('GROUPS_ADMIN')))
        OR (app_id IS NOT NULL AND (SELECT has_global_role('APPLICATIONS_ADMIN'))));

COMMENT ON POLICY managers_update ON managers IS 'Only the SUPER_ADMIN, the OU administrators for the organizational units, the groups administrators for the groups and the applications administrators for the applications change a manager.';

CREATE POLICY managers_delete ON managers
    FOR DELETE
    USING ((SELECT is_super_admin())
        OR (oun_id IS NOT NULL
            AND ((SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN'))
                OR oun_id IN (SELECT managed_organizational_units())))
        OR (grp_id IS NOT NULL
            AND ((SELECT has_global_role('GROUPS_ADMIN'))
                OR grp_id IN (SELECT managed_groups())))
        OR (app_id IS NOT NULL
            AND ((SELECT has_global_role('APPLICATIONS_ADMIN'))
                OR app_id IN (SELECT managed_applications()))));

COMMENT ON POLICY managers_delete ON managers IS 'The SUPER_ADMIN removes every manager; the OU administrators remove the managers of every organizational unit, an OU manager those of the organizational units they manage, with their descendants; the groups administrators remove the managers of every group, a manager those of the groups they manage, directly or through an organizational unit, with their descendants; the applications administrators remove the managers of every application, a manager those of the applications they manage; themselves and the last manager included.';
