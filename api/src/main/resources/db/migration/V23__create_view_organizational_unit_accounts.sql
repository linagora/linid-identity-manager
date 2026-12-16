CREATE OR REPLACE VIEW organizational_unit_accounts_view WITH (security_invoker = true) AS
SELECT DISTINCT
    accounts_view.act_id,
    accounts_view.external_id,
    accounts_view.email,
    accounts_view.lastname,
    accounts_view.firstname,
    accounts_view.validity_period,
    accounts_view.suspension_period,
    accounts_view.activation_at,
    accounts_view.suspension_reason,
    accounts_view.suspension_subreason,
    accounts_view.suspension_comment,
    accounts_view.deactivation_reason,
    accounts_view.deactivation_subreason,
    accounts_view.deactivation_comment,
    accounts_view.reactivation_comment,
    accounts_view.status,
    accounts_view.days_before_deactivation,
    NULLIF(CONCAT_WS(' ', creator.firstname, creator.lastname), '') AS created_by,
    NULLIF(CONCAT_WS(' ', updater.firstname, updater.lastname), '') AS updated_by,
    organizational_unit_accounts.insert_date,
    organizational_unit_accounts.update_date,
    accounts_view.extra_parameters,
    organizational_unit_accounts.extra_parameters AS "relation_extra_parameters",
    organizational_unit_accounts.oun_id,
    organizational_unit_accounts.rol_id AS "role_id",
    roles.name AS "role_name"
FROM
    accounts_view
LEFT OUTER JOIN organizational_unit_accounts
    ON organizational_unit_accounts.act_id = accounts_view.act_id
LEFT OUTER JOIN roles
    ON roles.rol_id = organizational_unit_accounts.rol_id
LEFT OUTER JOIN accounts creator
    ON creator.act_id = organizational_unit_accounts.created_by
LEFT OUTER JOIN accounts updater
    ON updater.act_id = organizational_unit_accounts.updated_by;

COMMENT ON VIEW organizational_unit_accounts_view IS 'Provides a denormalized view of accounts enriched with their associated organizational unit identifiers, the functional role held in each organizational unit and the audit information of the relationship.';

COMMENT ON COLUMN organizational_unit_accounts_view.act_id IS 'Unique identifier of the account.';
COMMENT ON COLUMN organizational_unit_accounts_view.external_id IS 'External system identifier of the account.';
COMMENT ON COLUMN organizational_unit_accounts_view.email IS 'Email address of the account.';
COMMENT ON COLUMN organizational_unit_accounts_view.lastname IS 'Last name of the account holder.';
COMMENT ON COLUMN organizational_unit_accounts_view.firstname IS 'First name of the account holder.';
COMMENT ON COLUMN organizational_unit_accounts_view.validity_period IS 'Time period during which the account is considered valid.';
COMMENT ON COLUMN organizational_unit_accounts_view.suspension_period IS 'Time period during which the account is suspended.';
COMMENT ON COLUMN organizational_unit_accounts_view.activation_at IS 'Timestamp when the account was activated.';
COMMENT ON COLUMN organizational_unit_accounts_view.suspension_reason IS 'High-level reason code explaining the suspension (inherited from accounts_view).';
COMMENT ON COLUMN organizational_unit_accounts_view.suspension_subreason IS 'More detailed classification of the suspension reason (inherited from accounts_view).';
COMMENT ON COLUMN organizational_unit_accounts_view.suspension_comment IS 'Free-text comment about the suspension (inherited from accounts_view).';
COMMENT ON COLUMN organizational_unit_accounts_view.deactivation_reason IS 'High-level reason code explaining the deactivation (inherited from accounts_view).';
COMMENT ON COLUMN organizational_unit_accounts_view.deactivation_subreason IS 'More detailed classification of the deactivation reason (inherited from accounts_view).';
COMMENT ON COLUMN organizational_unit_accounts_view.deactivation_comment IS 'Free-text comment about the deactivation (inherited from accounts_view).';
COMMENT ON COLUMN organizational_unit_accounts_view.reactivation_comment IS 'Free-text comment about a reactivation (inherited from accounts_view).';
COMMENT ON COLUMN organizational_unit_accounts_view.status IS 'Current status of the account.';
COMMENT ON COLUMN organizational_unit_accounts_view.days_before_deactivation IS 'Number of days before the account is automatically deactivated.';
COMMENT ON COLUMN organizational_unit_accounts_view.created_by IS 'Full name of the account that attached the account to the organizational unit, formatted as "firstname lastname". NULL when the referenced account no longer exists.';
COMMENT ON COLUMN organizational_unit_accounts_view.updated_by IS 'Full name of the account that last updated the relationship, formatted as "firstname lastname". NULL when the referenced account no longer exists.';
COMMENT ON COLUMN organizational_unit_accounts_view.insert_date IS 'Date and time when the account was attached to the organizational unit. Stored in UTC (TIMESTAMPTZ).';
COMMENT ON COLUMN organizational_unit_accounts_view.update_date IS 'Date and time when the relationship was last updated. Stored in UTC (TIMESTAMPTZ).';
COMMENT ON COLUMN organizational_unit_accounts_view.oun_id IS 'Identifier of the organizational unit associated with the account.';
COMMENT ON COLUMN organizational_unit_accounts_view.role_id IS 'Identifier of the functional role held by the account within the organizational unit. NULL when the role was never assigned.';
COMMENT ON COLUMN organizational_unit_accounts_view.role_name IS 'Human-readable name of the functional role held by the account within the organizational unit. NULL when the role was never assigned.';
COMMENT ON COLUMN organizational_unit_accounts_view.extra_parameters IS 'JSONB column containing custom attributes and metadata associated with the organizational unit. Intended for customer-specific or integration-specific extensions that are not part of the standard data model.';
COMMENT ON COLUMN organizational_unit_accounts_view.relation_extra_parameters IS 'JSONB column containing custom attributes and metadata associated with the relationship between an account and an organizational unit. Intended for customer-specific or integration-specific extensions that are not part of the standard data model.';
