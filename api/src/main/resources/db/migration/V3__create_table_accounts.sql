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

GRANT SELECT ON accounts TO linid_audit_trigger_role;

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
