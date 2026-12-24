-- Row-level security filters rows, not columns: a manager of an application reads the computed rights on it, but not
-- the accounts they are computed for, and nobody reads the payloads of the accounts. This function gives, for one
-- application, the identity and the status of each account with computed rights on it, and whether these rights are
-- outdated, without exposing the rest of the account or the payload. It is called once per query, with the application
-- of the view: a call per row would cost too much on an application computed for every account.
-- shortcut: the function reads every account of the application before the view filters, sorts and pages them, about
-- 120 ms per request (page and count) at 10,000 accounts and growing linearly; filter on the application side inside
-- the function, or materialize the identities, when an application holds far more accounts.
CREATE OR REPLACE FUNCTION computed_right_accounts(application UUID)
    RETURNS TABLE
            (
                act_id      UUID,
                external_id VARCHAR,
                firstname   VARCHAR,
                lastname    VARCHAR,
                email       VARCHAR,
                status      TEXT,
                outdated    BOOLEAN
            )
    STABLE
    SECURITY DEFINER
    SET search_path = public, pg_temp
AS
$$
-- DISTINCT: accounts_view holds one row per organizational unit of an account.
SELECT DISTINCT c.act_id,
                v.external_id,
                v.firstname,
                v.lastname,
                v.email,
                v.status,
                computed_rights_outdated(c, p.checksum, a.script_checksum, a.claims_template_checksum)
FROM computed_rights c
JOIN applications a
    ON a.app_id = c.app_id
JOIN accounts_view v
    ON v.act_id = c.act_id
LEFT OUTER JOIN account_payloads p
    ON p.act_id = c.act_id
WHERE c.app_id = application
  AND reads_application_rights(application)
$$ LANGUAGE sql;

COMMENT ON FUNCTION computed_right_accounts(UUID) IS 'Returns the identifier, external identifier, first name, last name, email and lifecycle status of each account with computed rights on the application, and whether these rights are outdated, when reads_application_rights() is true for the application, whether or not row-level security lets the caller read the accounts; no row otherwise. Used by application_account_rights_view.';

-- By default, PUBLIC can execute a function: any database account could read through this SECURITY DEFINER function
-- what the row-level security policies hide. Only the API database user, a member of linid_runtime_role, needs it.
REVOKE EXECUTE ON FUNCTION computed_right_accounts(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION computed_right_accounts(UUID) TO linid_runtime_role;

CREATE OR REPLACE VIEW application_account_rights_view WITH (security_invoker = true) AS
SELECT
    computed_rights.cpr_id,
    computed_rights.app_id,
    computed_rights.act_id,
    account.external_id,
    account.firstname,
    account.lastname,
    account.email,
    account.status,
    computed_rights.allow,
    computed_rights.roles,
    computed_rights.update_date AS computed_at,
    account.outdated
FROM
    applications
CROSS JOIN LATERAL computed_right_accounts(applications.app_id) account
JOIN computed_rights
    ON computed_rights.app_id = applications.app_id
    AND computed_rights.act_id = account.act_id;

COMMENT ON VIEW application_account_rights_view IS 'Provides the accounts with rights computed by sync-api on each application, with the identity and status of the account and whether the rights are outdated, without the claims. Holds one row per computed_rights row the caller reads from the application side, identified by cpr_id or by (app_id, act_id). It reads the accounts and the payloads through computed_right_accounts(), called once per application read, so that the row-level security of the accounts does not hide the account of a right the caller reads: always filter it on app_id.';

COMMENT ON COLUMN application_account_rights_view.cpr_id IS 'Identifier of the computed rights row. Identifies the row.';
COMMENT ON COLUMN application_account_rights_view.app_id IS 'Identifier of the application.';
COMMENT ON COLUMN application_account_rights_view.act_id IS 'Identifier of the account.';
COMMENT ON COLUMN application_account_rights_view.external_id IS 'External identifier of the account.';
COMMENT ON COLUMN application_account_rights_view.firstname IS 'First name of the account holder.';
COMMENT ON COLUMN application_account_rights_view.lastname IS 'Last name of the account holder.';
COMMENT ON COLUMN application_account_rights_view.email IS 'Email address of the account.';
COMMENT ON COLUMN application_account_rights_view.status IS 'Computed lifecycle status of the account (ACTIVE, SUSPENDED or INACTIVE), as in accounts_view.';
COMMENT ON COLUMN application_account_rights_view.allow IS 'Allow value returned by OPA for the account on the application.';
COMMENT ON COLUMN application_account_rights_view.roles IS 'JSONB array of the application roles returned by OPA for the account.';
COMMENT ON COLUMN application_account_rights_view.computed_at IS 'Date and time of the last successful computation (computed_rights.update_date). Stored in UTC (TIMESTAMPTZ).';
COMMENT ON COLUMN application_account_rights_view.outdated IS 'True when the payload of the account, the script, the scopes or the claims template of the application changed since the last successful computation (computed_rights_outdated(), as account_computed_rights_view.to_compute): the rights are those of the previous version until the next computation. False when the three checksums are unchanged.';
