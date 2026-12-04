CREATE OR REPLACE VIEW managers_view WITH (security_invoker = true) AS
SELECT
    managers.mgr_id,
    managers.resource_type,
    managers.resource_id,
    managers.act_id,
    accounts.email,
    accounts.lastname,
    accounts.firstname,
    NULLIF(CONCAT_WS(' ', creator.firstname, creator.lastname), '') AS created_by,
    NULLIF(CONCAT_WS(' ', updater.firstname, updater.lastname), '') AS updated_by,
    managers.insert_date,
    managers.update_date
FROM
    managers
JOIN accounts
    ON accounts.act_id = managers.act_id
LEFT OUTER JOIN accounts creator
    ON creator.act_id = managers.created_by
LEFT OUTER JOIN accounts updater
    ON updater.act_id = managers.updated_by;

COMMENT ON VIEW managers_view IS 'Provides the managers of each organizational unit, group and application, enriched with the identity attributes of the manager account and the audit information of the record. Holds one row per (managed resource, account) pair. It reads the accounts table rather than accounts_view, which emits one row per organizational unit of an account.';

COMMENT ON COLUMN managers_view.mgr_id IS 'Unique identifier of the manager.';
COMMENT ON COLUMN managers_view.resource_type IS 'Type of the managed resource (ORGANIZATIONAL_UNIT, GROUP or APPLICATION).';
COMMENT ON COLUMN managers_view.resource_id IS 'Identifier of the managed organizational unit, group or application.';
COMMENT ON COLUMN managers_view.act_id IS 'Identifier of the manager account.';
COMMENT ON COLUMN managers_view.email IS 'Email address of the manager account.';
COMMENT ON COLUMN managers_view.lastname IS 'Last name of the manager.';
COMMENT ON COLUMN managers_view.firstname IS 'First name of the manager.';
COMMENT ON COLUMN managers_view.created_by IS 'Full name of the account that added the manager, formatted as "firstname lastname". NULL when the referenced account no longer exists.';
COMMENT ON COLUMN managers_view.updated_by IS 'Full name of the account that last updated the manager record, formatted as "firstname lastname". NULL when the referenced account no longer exists.';
COMMENT ON COLUMN managers_view.insert_date IS 'Date and time when the manager was added. Stored in UTC (TIMESTAMPTZ).';
COMMENT ON COLUMN managers_view.update_date IS 'Date and time when the manager record was last updated. Stored in UTC (TIMESTAMPTZ).';
