-- Grants of sync_api_linid_user, the account of sync-api in the linid database.
-- sync-api reads the account data and writes the payloads and the computed
-- rights: it cannot change the other tables, nor create or alter a table.
-- The audit table is written by the SECURITY DEFINER trigger function f_audit() and needs no grant.
GRANT USAGE ON SCHEMA public TO sync_api_linid_user;

GRANT SELECT
    ON accounts, applications, application_roles, account_computed_rights_view, account_payload_view
    TO sync_api_linid_user;

-- The views run with the rights of their caller (security_invoker), so that the row-level security of their tables
-- applies: reading account_payload_view also needs SELECT on everything it reads. organizational_units_view reads
-- lifecycles, which also holds the lifecycles of the accounts: with BYPASSRLS, sync-api can read them too.
GRANT SELECT
    ON account_organizational_units_view, account_groups_view, organizational_units_view, groups_view,
    organizational_units, lifecycles, organizational_unit_relations, organizational_unit_paths,
    organizational_unit_accounts,
    roles, groups, group_accounts
    TO sync_api_linid_user;

GRANT SELECT, INSERT, UPDATE
    ON account_payloads, computed_rights
    TO sync_api_linid_user;
