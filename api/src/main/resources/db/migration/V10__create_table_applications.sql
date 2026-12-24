CREATE TABLE IF NOT EXISTS applications
(
    app_id                   UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    code                     VARCHAR(100) NOT NULL UNIQUE,
    name                     VARCHAR(255) NOT NULL,
    description              TEXT,
    type                     VARCHAR(255) NOT NULL,
    extra_parameters         JSONB        NOT NULL DEFAULT '{}'::JSONB,
    scopes                   TEXT[]       NOT NULL DEFAULT ARRAY ['openid']::TEXT[],
    claims_template          TEXT         NOT NULL DEFAULT '{}',
    claims_template_checksum TEXT         NOT NULL,
    script                   TEXT,
    script_checksum          TEXT,
    deployed_at              TIMESTAMPTZ,
    configuration            JSONB,
    domain                   VARCHAR(255),
    created_by               UUID,
    updated_by               UUID,
    insert_date              TIMESTAMPTZ  NOT NULL DEFAULT now(),
    update_date              TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT ck_applications_scopes CHECK (scopes <@ ARRAY ['openid', 'profile', 'email', 'address', 'phone']::TEXT[]
        AND 'openid' = ANY (scopes))
);

CREATE UNIQUE INDEX idx_applications_code ON applications (code);

CREATE TRIGGER tg_applications_set_update_date
    BEFORE UPDATE
    ON applications
    FOR EACH ROW
EXECUTE FUNCTION update_timestamp();

GRANT SELECT ON applications TO linid_audit_trigger_role;

CREATE TRIGGER tg_applications_audit
    AFTER INSERT OR UPDATE OR DELETE
    ON applications
    FOR EACH ROW
EXECUTE FUNCTION f_audit();

COMMENT ON TABLE applications IS 'Table storing application definitions, including identification, scopes and specific claims template, optional provisioning script and configuration, and audit data.';

COMMENT ON COLUMN applications.app_id IS 'Primary key. UUID automatically generated for each application.';
COMMENT ON COLUMN applications.code IS 'Functional unique identifier of the application. Unique constraint enforced.';
COMMENT ON COLUMN applications.name IS 'Human-readable name of the application.';
COMMENT ON COLUMN applications.description IS 'Optional free-text description of the application.';
COMMENT ON COLUMN applications.type IS 'Type of the application.';
COMMENT ON COLUMN applications.extra_parameters IS 'JSONB column containing custom attributes and metadata defined by the deployment. Intended for customer-specific or integration-specific extensions that are not part of the standard data model.';
COMMENT ON COLUMN applications.scopes IS 'Standard OpenID Connect scopes of the application (openid, profile, email, address, phone), in order. Each scope adds its standard claims, whose templates are defined in the sync-api configuration. Always holds openid, which gives the sub.';
COMMENT ON COLUMN applications.claims_template IS 'Template of the specific claims of the application, rendered after the claims of the scopes: its keys override them. ''{}'' when the application has no specific claim.';
COMMENT ON COLUMN applications.claims_template_checksum IS 'SHA-256 checksum (lowercase hexadecimal) computed by the API from the scopes joined by a newline, then a newline, ---, a newline, then the claims template. Used to detect changes to the claims of the application.';
COMMENT ON COLUMN applications.script IS 'Optional OPA Rego policy script stored to compute the access rights of the application.';
COMMENT ON COLUMN applications.script_checksum IS 'Deterministic hash (e.g. SHA-256) computed from the script. Used to detect changes to the script. NULL when no script is defined.';
COMMENT ON COLUMN applications.deployed_at IS 'Optional date and time when the application script was deployed on OPA. Stored in UTC (TIMESTAMPTZ). NULL when the application has not yet been deployed or requires redeployment.';
COMMENT ON COLUMN applications.configuration IS 'JSONB column storing the application-specific configuration.';
COMMENT ON COLUMN applications.domain IS 'Optional domain associated with the application.';
COMMENT ON COLUMN applications.created_by IS 'Identifier of the creator of this record (user, service, or system).';
COMMENT ON COLUMN applications.updated_by IS 'Identifier of the last updater of this record (user, service, or system).';
COMMENT ON COLUMN applications.insert_date IS 'Date and time when the application record was created. Default is now(). Stored in UTC (TIMESTAMPTZ).';
COMMENT ON COLUMN applications.update_date IS 'Date and time when the application record was last updated. Default is now(). Stored in UTC (TIMESTAMPTZ).';

COMMENT ON CONSTRAINT ck_applications_scopes ON applications IS 'Ensures that the scopes are standard OpenID Connect scopes and that they hold openid.';

COMMENT ON INDEX idx_applications_code IS 'Unique index on code to enforce uniqueness and improve query performance when searching by code.';

COMMENT ON TRIGGER tg_applications_set_update_date ON applications IS 'Trigger that invokes the update_timestamp() function before each UPDATE to automatically set update_date to NOW().';
COMMENT ON TRIGGER tg_applications_audit ON applications IS 'Trigger that invokes f_audit() after every INSERT, UPDATE or DELETE on applications to record the change in the audit table.';
