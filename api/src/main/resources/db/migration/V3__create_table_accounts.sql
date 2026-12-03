CREATE TABLE IF NOT EXISTS accounts
(
    act_id           UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    external_id      VARCHAR(128) NOT NULL,
    email            VARCHAR(320) NOT NULL UNIQUE,
    lastname         VARCHAR(255) NOT NULL,
    firstname        VARCHAR(255) NOT NULL,
    extra_parameters JSONB        NOT NULL DEFAULT '{}'::JSONB,
    created_by       UUID         NOT NULL,
    updated_by       UUID         NOT NULL,
    insert_date      TIMESTAMPTZ  NOT NULL DEFAULT now(),
    update_date      TIMESTAMPTZ  NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX idx_accounts_external_id ON accounts (external_id);

CREATE TRIGGER tg_accounts_set_update_date
    BEFORE UPDATE
    ON accounts
    FOR EACH ROW
EXECUTE FUNCTION update_timestamp();

GRANT SELECT ON accounts TO audit_trigger_role;

CREATE TRIGGER tg_accounts_audit
    AFTER INSERT OR UPDATE OR DELETE
    ON accounts
    FOR EACH ROW
EXECUTE FUNCTION f_audit();

COMMENT ON TABLE accounts IS 'Table storing account-related information, including internal and external identifiers, contact email, and audit data.';

COMMENT ON COLUMN accounts.act_id IS 'Primary key. UUID automatically generated for each account.';
COMMENT ON COLUMN accounts.external_id IS 'External identifier for the account, such as an OIDC sub or external system ID.';
COMMENT ON COLUMN accounts.email IS 'Email address associated with the account. Unique constraint enforced.';
COMMENT ON COLUMN accounts.lastname IS 'Last name of the account holder.';
COMMENT ON COLUMN accounts.firstname IS 'First name of the account holder.';
COMMENT ON COLUMN accounts.extra_parameters IS 'JSONB column containing custom attributes and metadata defined by the deployment. Intended for customer-specific or integration-specific extensions that are not part of the standard data model.';
COMMENT ON COLUMN accounts.created_by IS 'Identifier of the creator of this record (user, service, or system).';
COMMENT ON COLUMN accounts.updated_by IS 'Identifier of the last updater of this record (user, service, or system).';
COMMENT ON COLUMN accounts.insert_date IS 'Date and time when the account record was created. Default is now(). Stored in UTC (TIMESTAMPTZ).';
COMMENT ON COLUMN accounts.update_date IS 'Date and time when the account record was last updated. Default is now(). Stored in UTC (TIMESTAMPTZ).';

COMMENT ON INDEX idx_accounts_external_id IS 'Unique index on external_id to enforce uniqueness and improve query performance when searching by external_id.';

COMMENT ON TRIGGER tg_accounts_set_update_date ON accounts IS 'Trigger that invokes the update_timestamp() function before each UPDATE to automatically set update_date to NOW().';
COMMENT ON TRIGGER tg_accounts_audit ON accounts IS 'Trigger that invokes f_audit() after every INSERT, UPDATE or DELETE on accounts to record the change in the audit table.';

-- Read at authentication, before the identity of the caller is known: no row-level security context exists yet.
CREATE OR REPLACE FUNCTION find_account_by_external_id(subject TEXT)
    RETURNS SETOF accounts
    STABLE
    SECURITY DEFINER
    SET search_path = public, pg_temp
AS
$$
SELECT *
FROM accounts
WHERE external_id = subject
$$ LANGUAGE sql;

COMMENT ON FUNCTION find_account_by_external_id(TEXT) IS 'Returns the account whose external_id, the sub claim of its access tokens, equals the given subject, compared as is; none when no account carries it. Runs with the rights of its owner, whatever the row-level security policies of accounts, since the API calls it to authenticate a caller not known yet.';

-- By default, PUBLIC can execute a function: any database account could read through this SECURITY DEFINER function
-- what the row-level security policies hide. Only the API database user, a member of linid_runtime_role, needs it.
REVOKE EXECUTE ON FUNCTION find_account_by_external_id(TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION find_account_by_external_id(TEXT) TO linid_runtime_role;
