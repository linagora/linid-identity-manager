CREATE TABLE IF NOT EXISTS lifecycles
(
    lfc_id                 UUID PRIMARY KEY      DEFAULT gen_random_uuid(),
    act_id                 UUID UNIQUE REFERENCES accounts (act_id) ON DELETE CASCADE,
    oun_id                 UUID UNIQUE REFERENCES organizational_units (oun_id) ON DELETE CASCADE,
    validity_period        TSTZRANGE,
    suspension_period      TSTZRANGE,
    activation_at          TIMESTAMPTZ,
    suspension_reason      VARCHAR(250),
    suspension_subreason   VARCHAR(250),
    suspension_comment     TEXT,
    deactivation_reason    VARCHAR(250),
    deactivation_subreason VARCHAR(250),
    deactivation_comment   TEXT,
    reactivation_comment   TEXT,
    created_by             UUID         NOT NULL,
    updated_by             UUID         NOT NULL,
    insert_date            TIMESTAMPTZ  NOT NULL DEFAULT now(),
    update_date            TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT ck_lifecycles_one_resource CHECK (num_nonnulls(act_id, oun_id) = 1),
    CONSTRAINT ck_lifecycles_account_fields CHECK (
        oun_id IS NULL
            OR num_nonnulls(validity_period, activation_at, deactivation_reason, deactivation_subreason,
                            deactivation_comment) = 0)
);

CREATE INDEX idx_lifecycles_validity ON lifecycles USING GIST (validity_period);
CREATE INDEX idx_lifecycles_suspension ON lifecycles USING GIST (suspension_period);

CREATE TRIGGER tg_lifecycles_set_update_date
    BEFORE UPDATE
    ON lifecycles
    FOR EACH ROW
EXECUTE FUNCTION update_timestamp();

GRANT SELECT ON lifecycles TO linid_audit_trigger_role;

CREATE TRIGGER tg_lifecycles_audit
    AFTER INSERT OR UPDATE OR DELETE
    ON lifecycles
    FOR EACH ROW
EXECUTE FUNCTION f_audit('account=act_id', 'organizational_unit=oun_id');

-- ---------------------------------------------------------------------------
-- Automatic lifecycle initialization of the organizational units
-- ---------------------------------------------------------------------------
-- A lifecycle row must exist for every organizational unit. It is created at the
-- database level so it is consistent whether the unit is inserted through the
-- application layer or through direct SQL (migrations, demo / e2e seeds).
-- suspension_period is left NULL (no suspension) by default. The audit fields
-- fall back to a constant system UUID when the source unit has no creator /
-- updater (e.g. the bootstrap 'root' unit), since organizational_units allows
-- NULL there while lifecycles requires NOT NULL.
-- The lifecycle of an account is created by the API with the account, since it
-- needs the validity period given at the creation.
-- SECURITY DEFINER: the lifecycle is created for any caller allowed to create the
-- organizational unit, while row-level security keeps the direct creation of a
-- lifecycle of an organizational unit to the SUPER_ADMIN. EXECUTE is revoked from
-- PUBLIC, otherwise any database account could attach the function to its own
-- table and forge lifecycle rows; firing the trigger does not need this privilege.
CREATE OR REPLACE FUNCTION f_init_organizational_unit_lifecycle()
    RETURNS TRIGGER
    SECURITY DEFINER
    SET search_path = public, pg_temp
AS
$$
BEGIN
    INSERT INTO lifecycles (oun_id, created_by, updated_by)
    VALUES (NEW.oun_id,
            COALESCE(NEW.created_by, NEW.updated_by, '00000000-0000-0000-0000-000000000000'),
            COALESCE(NEW.updated_by, NEW.created_by, '00000000-0000-0000-0000-000000000000'))
    ON CONFLICT (oun_id) DO NOTHING;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

REVOKE EXECUTE ON FUNCTION f_init_organizational_unit_lifecycle() FROM PUBLIC;

CREATE TRIGGER tg_organizational_unit_lifecycle_init
    AFTER INSERT
    ON organizational_units
    FOR EACH ROW
EXECUTE FUNCTION f_init_organizational_unit_lifecycle();

COMMENT ON TABLE lifecycles IS 'Table storing the lifecycle of an account or of an organizational unit: validity and suspension time ranges, activation timestamp, per-action reason / sub-reason / comment (suspension, deactivation, reactivation), along with audit information (created_by, updated_by, insert_date, update_date). Each row belongs to exactly one account or one organizational unit, and each account and organizational unit has at most one row. The validity period, the activation timestamp and the deactivation fields only apply to an account and stay NULL for an organizational unit.';

COMMENT ON COLUMN lifecycles.lfc_id IS 'Primary key. UUID automatically generated for each lifecycle record.';
COMMENT ON COLUMN lifecycles.act_id IS 'Foreign key referencing accounts(act_id). Links this lifecycle record to its account; NULL for the lifecycle of an organizational unit. The UNIQUE constraint enforces a one-to-one relationship. ON DELETE CASCADE ensures the lifecycle is removed if the account is deleted.';
COMMENT ON COLUMN lifecycles.oun_id IS 'Foreign key referencing organizational_units(oun_id). Links this lifecycle record to its organizational unit; NULL for the lifecycle of an account. The UNIQUE constraint enforces a one-to-one relationship. ON DELETE CASCADE ensures the lifecycle is removed if the organizational unit is deleted.';
COMMENT ON COLUMN lifecycles.validity_period IS 'Account only. Time range during which the account is active. Lower bound represents the activation timestamp, and upper bound represents the deactivation timestamp. Stored as tstzrange (TIMESTAMPTZ range) in UTC. NULL for an organizational unit.';
COMMENT ON COLUMN lifecycles.suspension_period IS 'Time range during which the account or the organizational unit is suspended. Lower bound represents the suspension start timestamp, and upper bound represents the suspension end timestamp. NULL when no suspension is configured. Stored as tstzrange (TIMESTAMPTZ range) in UTC.';
COMMENT ON COLUMN lifecycles.activation_at IS 'Account only. Timestamp when the account was activated or reactivated. Stored in UTC (TIMESTAMPTZ). NULL for an organizational unit.';
COMMENT ON COLUMN lifecycles.suspension_reason IS 'High-level reason explaining a suspension.';
COMMENT ON COLUMN lifecycles.suspension_subreason IS 'More detailed classification of the suspension reason.';
COMMENT ON COLUMN lifecycles.suspension_comment IS 'Optional free-text comment providing additional context about the suspension.';
COMMENT ON COLUMN lifecycles.deactivation_reason IS 'Account only. High-level reason explaining a deactivation.';
COMMENT ON COLUMN lifecycles.deactivation_subreason IS 'Account only. More detailed classification of the deactivation reason.';
COMMENT ON COLUMN lifecycles.deactivation_comment IS 'Account only. Optional free-text comment providing additional context about the deactivation.';
COMMENT ON COLUMN lifecycles.reactivation_comment IS 'Optional free-text comment providing additional context about a reactivation.';
COMMENT ON COLUMN lifecycles.created_by IS 'Identifier of the creator of this record (user, service, or system).';
COMMENT ON COLUMN lifecycles.updated_by IS 'Identifier of the last updater of this record (user, service, or system).';
COMMENT ON COLUMN lifecycles.insert_date IS 'Date and time when the lifecycle record was created. Default is now(). Stored in UTC (TIMESTAMPTZ).';
COMMENT ON COLUMN lifecycles.update_date IS 'Date and time when the lifecycle record was last updated. Default is now(). Stored in UTC (TIMESTAMPTZ).';

COMMENT ON CONSTRAINT ck_lifecycles_one_resource ON lifecycles IS 'Ensures that each lifecycle record belongs to exactly one account or one organizational unit.';
COMMENT ON CONSTRAINT ck_lifecycles_account_fields ON lifecycles IS 'Ensures that the validity period, the activation timestamp and the deactivation fields, which only apply to an account, stay NULL for an organizational unit.';

COMMENT ON INDEX idx_lifecycles_validity IS 'GIST index on validity_period to speed up range containment and overlap queries.';
COMMENT ON INDEX idx_lifecycles_suspension IS 'GIST index on suspension_period to speed up range containment and overlap queries.';

COMMENT ON TRIGGER tg_lifecycles_set_update_date ON lifecycles IS 'Trigger that sets update_date to the current timestamp (NOW()) whenever a row in lifecycles is updated.';
COMMENT ON TRIGGER tg_lifecycles_audit ON lifecycles IS 'Trigger that invokes f_audit() after every INSERT, UPDATE or DELETE on lifecycles to record the change, with the related account or organizational unit, in the audit table.';

COMMENT ON FUNCTION f_init_organizational_unit_lifecycle() IS 'Trigger function that automatically inserts a default lifecycles row (no suspension) whenever an organizational unit is created, falling back to a constant system UUID for audit fields when the source unit has no creator / updater.';

COMMENT ON TRIGGER tg_organizational_unit_lifecycle_init ON organizational_units IS 'Trigger that invokes f_init_organizational_unit_lifecycle() after every INSERT on organizational_units to guarantee a lifecycle row exists for each organizational unit.';
