-- The computed rights of an account are read by the account itself, the SUPER_ADMIN, the accounts administrators and
-- auditors and the managers of the account (managed_accounts()), as the computed_rights_select policy. This function
-- answers for one account, for the API to refuse the others; the policy keeps its own copy of the predicate, written
-- with subqueries that PostgreSQL evaluates once per query rather than once per row.
CREATE OR REPLACE FUNCTION reads_account_rights(target UUID)
    RETURNS BOOLEAN
    STABLE
    SET search_path = public, pg_temp
AS
$$
-- VARIADIC ARRAY: see can_search_accounts().
SELECT is_super_admin()
    OR target = current_account_id()
    OR has_global_role(VARIADIC ARRAY ['ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR'])
    OR target IN (SELECT managed_accounts())
$$ LANGUAGE sql;

COMMENT ON FUNCTION reads_account_rights(UUID) IS 'Returns true when the account calling the API reads the computed rights of the account: the account itself, the SUPER_ADMIN, the accounts administrators and auditors, and the managers of an organizational unit the account is attached to, or of one of its ancestors; false otherwise and when no context is set.';

-- The computed rights on an application are read, from the application side, by the SUPER_ADMIN, the applications
-- administrators and auditors and the managers of the application, as the computed_rights_select policy. This function
-- answers for one application, for the API to refuse the others; the policy keeps its own copy of the predicate,
-- written with subqueries that PostgreSQL evaluates once per query rather than once per row.
CREATE OR REPLACE FUNCTION reads_application_rights(target UUID)
    RETURNS BOOLEAN
    STABLE
    SET search_path = public, pg_temp
AS
$$
-- VARIADIC ARRAY: see can_search_accounts().
SELECT is_super_admin()
    OR has_global_role(VARIADIC ARRAY ['APPLICATIONS_ADMIN', 'APPLICATIONS_AUDITOR'])
    OR target IN (SELECT managed_applications())
$$ LANGUAGE sql;

COMMENT ON FUNCTION reads_application_rights(UUID) IS 'Returns true when the account calling the API reads the computed rights on the application from the application side: the SUPER_ADMIN, the applications administrators and auditors, and the managers of the application; false otherwise and when no context is set.';

-- Row-level security filters rows, not columns: a manager of an account reads its computed rights, but not always the
-- applications they are computed for, and nobody reads the payloads of the accounts. This function gives, for one
-- computed right, the code and name of its application and whether it is outdated, without exposing the rest of the
-- application or the payload.
CREATE OR REPLACE FUNCTION computed_right_application(account UUID, application UUID)
    RETURNS TABLE
            (
                code     VARCHAR,
                name     VARCHAR,
                outdated BOOLEAN
            )
    -- At most one row: lets the planner of the view size the per-row call correctly.
    ROWS 1
    STABLE
    SECURITY DEFINER
    SET search_path = public, pg_temp
AS
$$
SELECT a.code,
       a.name,
       computed_rights_outdated(c, p.checksum, a.script_checksum, a.claims_template_checksum)
FROM computed_rights c
JOIN applications a
    ON a.app_id = c.app_id
LEFT OUTER JOIN account_payloads p
    ON p.act_id = c.act_id
WHERE c.act_id = account
  AND c.app_id = application
  AND reads_account_rights(account)
$$ LANGUAGE sql;

COMMENT ON FUNCTION computed_right_application(UUID, UUID) IS 'Returns the code and name of the application of the computed right of the account on the application, and whether the right is outdated, when reads_account_rights() is true for the account, whether or not row-level security lets the caller read the application; no row otherwise or when the pair has no computed right. Used by account_application_rights_view.';

-- By default, PUBLIC can execute a function: any database account could read through this SECURITY DEFINER function
-- what the row-level security policies hide. Only the API database user, a member of linid_runtime_role, needs it.
REVOKE EXECUTE ON FUNCTION computed_right_application(UUID, UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION computed_right_application(UUID, UUID) TO linid_runtime_role;

CREATE OR REPLACE VIEW account_application_rights_view WITH (security_invoker = true) AS
SELECT
    computed_rights.cpr_id,
    computed_rights.act_id,
    computed_rights.app_id,
    application.code,
    application.name,
    computed_rights.allow,
    computed_rights.roles,
    computed_rights.update_date AS computed_at,
    application.outdated
FROM
    computed_rights
CROSS JOIN LATERAL computed_right_application(computed_rights.act_id, computed_rights.app_id) application;

COMMENT ON VIEW account_application_rights_view IS 'Provides the rights computed by sync-api for each account and application, with the code and name of the application and whether the rights are outdated. Holds one row per computed_rights row the caller reads, identified by cpr_id or by (act_id, app_id); an application never computed for an account is absent. It reads the application and the payload through computed_right_application(), so that the row-level security of the applications does not hide the application of a right the caller reads.';

COMMENT ON COLUMN account_application_rights_view.cpr_id IS 'Identifier of the computed rights row. Identifies the row.';
COMMENT ON COLUMN account_application_rights_view.act_id IS 'Identifier of the account.';
COMMENT ON COLUMN account_application_rights_view.app_id IS 'Identifier of the application.';
COMMENT ON COLUMN account_application_rights_view.code IS 'Functional unique identifier of the application.';
COMMENT ON COLUMN account_application_rights_view.name IS 'Human-readable name of the application.';
COMMENT ON COLUMN account_application_rights_view.allow IS 'Allow value returned by OPA for the account on the application.';
COMMENT ON COLUMN account_application_rights_view.roles IS 'JSONB array of the application roles returned by OPA for the account.';
COMMENT ON COLUMN account_application_rights_view.computed_at IS 'Date and time of the last successful computation (computed_rights.update_date). Stored in UTC (TIMESTAMPTZ).';
COMMENT ON COLUMN account_application_rights_view.outdated IS 'True when the payload of the account, the script, the scopes or the claims template of the application changed since the last successful computation (computed_rights_outdated(), as account_computed_rights_view.to_compute): the rights are those of the previous version until the next computation. False when the three checksums are unchanged.';
