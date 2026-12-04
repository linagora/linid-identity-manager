Feature: Test the row-level security of the accounts

  # Note: each scenario runs its queries in a transaction as the API database user (SET LOCAL ROLE), with the RLS
  #       context of one caller, and rolls everything back. The fixtures a scenario needs are written first, as the
  #       administrator.
  #       pg_temp.run() returns the number of rows a statement changed, or its SQL state when it fails: a write that
  #       a USING clause filters out changes 0 rows, a row that a WITH CHECK clause rejects fails with 42501.
  # Callers: the SUPER_ADMIN (admin), one account per global role (rls-*, holding only this role), the manager of the
  #          organizational unit Company B (rls-ou-manager), the manager of the group IT Department (rls-group-manager)
  #          and an account without role (norole). The rls-* accounts are created by
  #          docker/init-db/scripts/init_linid.sql.
  # Protected accounts, which hold an administrator role: admin, rls-*-admin, rls-administrators-manager.
  # Company B holds Division B1. user2 is attached to Company B and Team Beta, user5 to Division B1 and Team Beta,
  # user3 to Division A1 and Team Beta. IT Department holds Developers (user3) and Support (user4); All Staff holds
  # admin and user3.

  ################## No context ##################
  ## 101 Should return no row and change nothing in the account tables when no context is set

  ################## SUPER_ADMIN ##################
  ## 201 Should let the SUPER_ADMIN read every account and account status
  ## 202 Should let the SUPER_ADMIN create, update, suspend and delete any account, protected ones included

  ################## Accounts administrator ##################
  ## 301 Should let an accounts administrator read every account and account status
  ## 302 Should let an accounts administrator create an account with its status
  ## 303 Should let an accounts administrator update, suspend and delete an account that is not protected
  ## 304 Should not let an accounts administrator change a protected account, nor the SUPER_ADMIN
  ## 305 Should take the right of an accounts administrator away when the account gets an administrator role

  ################## Readers of every account ##################
  ## 401 Should let the <caller> read every account and account status, and change none

  ################## Organizational unit manager ##################
  ## 501 Should let an organizational unit manager read only the accounts of their organizational units and their own
  ## 502 Should let an organizational unit manager update, suspend, deactivate and reactivate an account of their organizational units
  ## 503 Should not let an organizational unit manager change an account outside their organizational units or a protected account
  ## 504 Should not let an organizational unit manager create or delete an account or an account status
  ## 505 Should take the right of an organizational unit manager away as soon as the account is detached

  ################## Groups ##################
  ## 601 Should let the <caller> read only the accounts attached to a group and their own, and change none
  ## 602 Should let a group manager read only the accounts of their groups and their own, and change none

  ################## Other users ##################
  ## 701 Should let the <caller> read only their own account and account status, and change none

  ################## User preferences ##################
  ## 801 Should let a user read and change only their own preferences
  ## 802 Should let the SUPER_ADMIN read and change the preferences of every account

  ################## Account payloads ##################
  ## 901 Should not let the API database user read or write any account payload, even as SUPER_ADMIN
  ## 902 Should let sync-api read every account and write every account payload

  Background:
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SET idle_in_transaction_session_timeout = '10s'"
    And   I execute sql request "BEGIN"
    And   I execute sql request "SELECT (SELECT count(*) FROM accounts) AS accounts, (SELECT count(*) FROM account_status) AS status"
    And   I store 'accounts' as '{{ctx.dbResults[0].accounts}}' in context
    And   I store 'status' as '{{ctx.dbResults[0].status}}' in context
    And   I execute sql request "CREATE FUNCTION pg_temp.run(statement TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$ DECLARE changed BIGINT; BEGIN EXECUTE statement; GET DIAGNOSTICS changed = ROW_COUNT; RETURN changed::TEXT; EXCEPTION WHEN OTHERS THEN RETURN SQLSTATE; END $$"

  ######################################################################
  ################## No context ########################################
  ######################################################################

  Scenario: 101 - Should return no row and change nothing in the account tables when no context is set
    When  I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT (SELECT count(*) FROM accounts) AS accounts, (SELECT count(*) FROM accounts_view) AS view, (SELECT count(*) FROM account_status) AS status, (SELECT count(*) FROM user_preferences) AS preferences, (SELECT count(*) FROM account_payloads) AS payloads"
    Then  I expect '{{ctx.dbResults[0].accounts}}' is '0'
    And   I expect '{{ctx.dbResults[0].view}}' is '0'
    And   I expect '{{ctx.dbResults[0].status}}' is '0'
    And   I expect '{{ctx.dbResults[0].preferences}}' is '0'
    And   I expect '{{ctx.dbResults[0].payloads}}' is '0'
    When  I execute sql request "SELECT pg_temp.run('INSERT INTO accounts (external_id, email, lastname, firstname, created_by, updated_by) VALUES (''rls-new'', ''rls-new@example.com'', ''New'', ''RLS'', ''00000000-0000-4000-8000-00000000a001'', ''00000000-0000-4000-8000-00000000a001'')') AS inserted, pg_temp.run('UPDATE accounts SET lastname = lastname') AS updated, pg_temp.run('DELETE FROM accounts') AS deleted, pg_temp.run('UPDATE account_status SET suspension_comment = suspension_comment') AS status_updated, pg_temp.run('DELETE FROM user_preferences') AS preferences_deleted"
    Then  I expect '{{ctx.dbResults[0].inserted}}' is '42501'
    And   I expect '{{ctx.dbResults[0].updated}}' is '0'
    And   I expect '{{ctx.dbResults[0].deleted}}' is '0'
    And   I expect '{{ctx.dbResults[0].status_updated}}' is '0'
    And   I expect '{{ctx.dbResults[0].preferences_deleted}}' is '0'
    When  I execute sql request "ROLLBACK"

  ######################################################################
  ################## SUPER_ADMIN #######################################
  ######################################################################

  Scenario: 201 - Should let the SUPER_ADMIN read every account and account status
    When  I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a001', true), set_config('linid.is_super_admin', 'true', true), set_config('linid.super_admin_sub', 'admin', true)"
    And   I execute sql request "SELECT (SELECT count(*) FROM accounts) AS accounts, (SELECT count(*) FROM account_status) AS status"
    Then  I expect '{{ctx.dbResults[0].accounts}}' is '{{ctx.accounts}}'
    And   I expect '{{ctx.dbResults[0].status}}' is '{{ctx.status}}'
    When  I execute sql request "ROLLBACK"

  Scenario: 202 - Should let the SUPER_ADMIN create, update, suspend and delete any account, protected ones included
    When  I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a001', true), set_config('linid.is_super_admin', 'true', true), set_config('linid.super_admin_sub', 'admin', true)"
    And   I execute sql request "SELECT pg_temp.run('INSERT INTO accounts (act_id, external_id, email, lastname, firstname, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000c0f1'', ''rls-new'', ''rls-new@example.com'', ''New'', ''RLS'', ''00000000-0000-4000-8000-00000000a001'', ''00000000-0000-4000-8000-00000000a001'')') AS inserted, pg_temp.run('INSERT INTO account_status (act_id, validity_period, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000c0f1'', tstzrange(now(), NULL), ''00000000-0000-4000-8000-00000000a001'', ''00000000-0000-4000-8000-00000000a001'')') AS status_inserted"
    Then  I expect '{{ctx.dbResults[0].inserted}}' is '1'
    And   I expect '{{ctx.dbResults[0].status_inserted}}' is '1'
    When  I execute sql request "SELECT pg_temp.run('UPDATE accounts SET lastname = lastname WHERE act_id IN (''00000000-0000-4000-8000-00000000a001'', ''00000000-0000-4000-8000-00000000c005'')') AS updated, pg_temp.run('UPDATE account_status SET suspension_period = tstzrange(now(), NULL) WHERE act_id = ''00000000-0000-4000-8000-00000000c005''') AS suspended, pg_temp.run('UPDATE account_status SET validity_period = tstzrange(lower(validity_period), now()) WHERE act_id = ''00000000-0000-4000-8000-00000000c005''') AS deactivated"
    Then  I expect '{{ctx.dbResults[0].updated}}' is '2'
    And   I expect '{{ctx.dbResults[0].suspended}}' is '1'
    And   I expect '{{ctx.dbResults[0].deactivated}}' is '1'
    When  I execute sql request "SELECT pg_temp.run('DELETE FROM account_status WHERE act_id = ''00000000-0000-4000-8000-00000000c005''') AS status_deleted, pg_temp.run('DELETE FROM accounts WHERE act_id = ''00000000-0000-4000-8000-00000000c005''') AS deleted"
    Then  I expect '{{ctx.dbResults[0].status_deleted}}' is '1'
    And   I expect '{{ctx.dbResults[0].deleted}}' is '1'
    When  I execute sql request "ROLLBACK"

  ######################################################################
  ################## Accounts administrator ############################
  ######################################################################

  Scenario: 301 - Should let an accounts administrator read every account and account status
    When  I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000c001', true), set_config('linid.is_super_admin', 'false', true), set_config('linid.super_admin_sub', 'admin', true)"
    And   I execute sql request "SELECT (SELECT count(*) FROM accounts) AS accounts, (SELECT count(*) FROM account_status) AS status"
    Then  I expect '{{ctx.dbResults[0].accounts}}' is '{{ctx.accounts}}'
    And   I expect '{{ctx.dbResults[0].status}}' is '{{ctx.status}}'
    When  I execute sql request "ROLLBACK"

  Scenario: 302 - Should let an accounts administrator create an account with its status
    When  I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000c001', true), set_config('linid.is_super_admin', 'false', true), set_config('linid.super_admin_sub', 'admin', true)"
    And   I execute sql request "SELECT pg_temp.run('INSERT INTO accounts (act_id, external_id, email, lastname, firstname, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000c0f1'', ''rls-new'', ''rls-new@example.com'', ''New'', ''RLS'', ''00000000-0000-4000-8000-00000000c001'', ''00000000-0000-4000-8000-00000000c001'')') AS inserted, pg_temp.run('INSERT INTO account_status (act_id, validity_period, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000c0f1'', tstzrange(now(), NULL), ''00000000-0000-4000-8000-00000000c001'', ''00000000-0000-4000-8000-00000000c001'')') AS status_inserted"
    Then  I expect '{{ctx.dbResults[0].inserted}}' is '1'
    And   I expect '{{ctx.dbResults[0].status_inserted}}' is '1'
    When  I execute sql request "ROLLBACK"

  Scenario: 303 - Should let an accounts administrator update, suspend and delete an account that is not protected
    When  I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000c001', true), set_config('linid.is_super_admin', 'false', true), set_config('linid.super_admin_sub', 'admin', true)"
    And   I execute sql request "SELECT pg_temp.run('UPDATE accounts SET lastname = lastname WHERE act_id IN (''00000000-0000-4000-8000-00000000a004'', ''00000000-0000-4000-8000-00000000c006'')') AS updated, pg_temp.run('UPDATE account_status SET suspension_period = tstzrange(now(), NULL) WHERE act_id IN (''00000000-0000-4000-8000-00000000a004'', ''00000000-0000-4000-8000-00000000c006'')') AS suspended"
    Then  I expect '{{ctx.dbResults[0].updated}}' is '2'
    And   I expect '{{ctx.dbResults[0].suspended}}' is '2'
    When  I execute sql request "SELECT pg_temp.run('DELETE FROM account_status WHERE act_id = ''00000000-0000-4000-8000-00000000a005''') AS status_deleted, pg_temp.run('DELETE FROM accounts WHERE act_id = ''00000000-0000-4000-8000-00000000a005''') AS deleted"
    Then  I expect '{{ctx.dbResults[0].status_deleted}}' is '1'
    And   I expect '{{ctx.dbResults[0].deleted}}' is '1'
    When  I execute sql request "ROLLBACK"

  Scenario: 304 - Should not let an accounts administrator change a protected account, nor the SUPER_ADMIN
    When  I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000c001', true), set_config('linid.is_super_admin', 'false', true), set_config('linid.super_admin_sub', 'user3', true)"
    And   I execute sql request "SELECT pg_temp.run('UPDATE accounts SET lastname = lastname WHERE act_id IN (''00000000-0000-4000-8000-00000000a001'', ''00000000-0000-4000-8000-00000000c005'', ''00000000-0000-4000-8000-00000000c00b'', ''00000000-0000-4000-8000-00000000a004'')') AS updated, pg_temp.run('UPDATE account_status SET suspension_period = tstzrange(now(), NULL) WHERE act_id IN (''00000000-0000-4000-8000-00000000c005'', ''00000000-0000-4000-8000-00000000c00b'', ''00000000-0000-4000-8000-00000000a004'')') AS suspended"
    Then  I expect '{{ctx.dbResults[0].updated}}' is '0'
    And   I expect '{{ctx.dbResults[0].suspended}}' is '0'
    When  I execute sql request "SELECT pg_temp.run('DELETE FROM account_status WHERE act_id IN (''00000000-0000-4000-8000-00000000c005'', ''00000000-0000-4000-8000-00000000a004'')') AS status_deleted, pg_temp.run('DELETE FROM accounts WHERE act_id IN (''00000000-0000-4000-8000-00000000c005'', ''00000000-0000-4000-8000-00000000a004'')') AS deleted, pg_temp.run('INSERT INTO account_status (act_id, validity_period, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000a001'', tstzrange(now(), NULL), ''00000000-0000-4000-8000-00000000c001'', ''00000000-0000-4000-8000-00000000c001'')') AS status_inserted"
    Then  I expect '{{ctx.dbResults[0].status_deleted}}' is '0'
    And   I expect '{{ctx.dbResults[0].deleted}}' is '0'
    And   I expect '{{ctx.dbResults[0].status_inserted}}' is '42501'
    When  I execute sql request "ROLLBACK"

  Scenario: 305 - Should take the right of an accounts administrator away when the account gets an administrator role
    When  I execute sql request "INSERT INTO global_roles (act_id, role, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000c006', 'GROUPS_ADMIN', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000c001', true), set_config('linid.is_super_admin', 'false', true), set_config('linid.super_admin_sub', 'admin', true)"
    And   I execute sql request "SELECT pg_temp.run('UPDATE accounts SET lastname = lastname WHERE act_id = ''00000000-0000-4000-8000-00000000c006''') AS updated, pg_temp.run('DELETE FROM accounts WHERE act_id = ''00000000-0000-4000-8000-00000000c006''') AS deleted"
    Then  I expect '{{ctx.dbResults[0].updated}}' is '0'
    And   I expect '{{ctx.dbResults[0].deleted}}' is '0'
    When  I execute sql request "ROLLBACK"

  ######################################################################
  ################## Readers of every account ##########################
  ######################################################################

  Scenario Outline: 401 - Should let the <caller> read every account and account status, and change none
    When  I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '<account>', true), set_config('linid.is_super_admin', 'false', true), set_config('linid.super_admin_sub', 'admin', true)"
    And   I execute sql request "SELECT (SELECT count(*) FROM accounts) AS accounts, (SELECT count(*) FROM account_status) AS status"
    Then  I expect '{{ctx.dbResults[0].accounts}}' is '{{ctx.accounts}}'
    And   I expect '{{ctx.dbResults[0].status}}' is '{{ctx.status}}'
    When  I execute sql request "SELECT pg_temp.run('INSERT INTO accounts (external_id, email, lastname, firstname, created_by, updated_by) VALUES (''rls-new'', ''rls-new@example.com'', ''New'', ''RLS'', ''<account>'', ''<account>'')') AS inserted, pg_temp.run('UPDATE accounts SET lastname = lastname') AS updated, pg_temp.run('DELETE FROM accounts') AS deleted"
    Then  I expect '{{ctx.dbResults[0].inserted}}' is '42501'
    And   I expect '{{ctx.dbResults[0].updated}}' is '0'
    And   I expect '{{ctx.dbResults[0].deleted}}' is '0'
    When  I execute sql request "SELECT pg_temp.run('INSERT INTO account_status (act_id, validity_period, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000a012'', tstzrange(now(), NULL), ''<account>'', ''<account>'')') AS status_inserted, pg_temp.run('UPDATE account_status SET suspension_comment = suspension_comment') AS status_updated, pg_temp.run('DELETE FROM account_status') AS status_deleted"
    Then  I expect '{{ctx.dbResults[0].status_inserted}}' is '42501'
    And   I expect '{{ctx.dbResults[0].status_updated}}' is '0'
    And   I expect '{{ctx.dbResults[0].status_deleted}}' is '0'
    When  I execute sql request "ROLLBACK"

    Examples:
      | caller                                | account                              |
      | accounts auditor                      | 00000000-0000-4000-8000-00000000c002 |
      | organizational units administrator    | 00000000-0000-4000-8000-00000000c003 |
      | organizational units auditor          | 00000000-0000-4000-8000-00000000c004 |

  ######################################################################
  ################## Organizational unit manager #######################
  ######################################################################

  Scenario: 501 - Should let an organizational unit manager read only the accounts of their organizational units and their own
    When  I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000c00c', true), set_config('linid.is_super_admin', 'false', true), set_config('linid.super_admin_sub', 'admin', true)"
    And   I execute sql request "SELECT string_agg(external_id, ',' ORDER BY external_id) AS visible FROM accounts"
    Then  I expect '{{ctx.dbResults[0].visible}}' is 'rls-ou-manager,user2,user5'
    When  I execute sql request "SELECT (SELECT count(*) FROM account_status) AS status, (SELECT count(*) FROM accounts_view WHERE act_id = '00000000-0000-4000-8000-00000000a004') AS outside"
    Then  I expect '{{ctx.dbResults[0].status}}' is '3'
    And   I expect '{{ctx.dbResults[0].outside}}' is '0'
    When  I execute sql request "ROLLBACK"

  Scenario: 502 - Should let an organizational unit manager update, suspend, deactivate and reactivate an account of their organizational units
    When  I execute sql request "DELETE FROM account_status WHERE act_id = '00000000-0000-4000-8000-00000000a003'"
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000c00c', true), set_config('linid.is_super_admin', 'false', true), set_config('linid.super_admin_sub', 'admin', true)"
    And   I execute sql request "SELECT pg_temp.run('UPDATE accounts SET lastname = lastname WHERE act_id IN (''00000000-0000-4000-8000-00000000a003'', ''00000000-0000-4000-8000-00000000a006'')') AS updated, pg_temp.run('INSERT INTO account_status (act_id, validity_period, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000a003'', tstzrange(now(), NULL), ''00000000-0000-4000-8000-00000000c00c'', ''00000000-0000-4000-8000-00000000c00c'')') AS status_inserted"
    Then  I expect '{{ctx.dbResults[0].updated}}' is '2'
    And   I expect '{{ctx.dbResults[0].status_inserted}}' is '1'
    When  I execute sql request "SELECT pg_temp.run('UPDATE account_status SET suspension_period = tstzrange(now(), NULL) WHERE act_id = ''00000000-0000-4000-8000-00000000a006''') AS suspended, pg_temp.run('UPDATE account_status SET validity_period = tstzrange(lower(validity_period), now()), deactivation_reason = ''RLS'' WHERE act_id = ''00000000-0000-4000-8000-00000000a006''') AS deactivated, pg_temp.run('UPDATE account_status SET suspension_period = NULL, validity_period = tstzrange(lower(validity_period), NULL), reactivation_comment = ''RLS'' WHERE act_id = ''00000000-0000-4000-8000-00000000a006''') AS reactivated"
    Then  I expect '{{ctx.dbResults[0].suspended}}' is '1'
    And   I expect '{{ctx.dbResults[0].deactivated}}' is '1'
    And   I expect '{{ctx.dbResults[0].reactivated}}' is '1'
    When  I execute sql request "ROLLBACK"

  Scenario: 503 - Should not let an organizational unit manager change an account outside their organizational units or a protected account
    When  I execute sql request "INSERT INTO organizational_unit_accounts (oun_id, act_id, rol_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000000e', '00000000-0000-4000-8000-00000000c005', '00000000-0000-4000-8000-00000000f001', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "DELETE FROM account_status WHERE act_id = '00000000-0000-4000-8000-00000000c005'"
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000c00c', true), set_config('linid.is_super_admin', 'false', true), set_config('linid.super_admin_sub', 'admin', true)"
    And   I execute sql request "SELECT count(*) AS visible FROM accounts WHERE act_id = '00000000-0000-4000-8000-00000000c005'"
    Then  I expect '{{ctx.dbResults[0].visible}}' is '1'
    When  I execute sql request "SELECT pg_temp.run('UPDATE accounts SET lastname = lastname WHERE act_id IN (''00000000-0000-4000-8000-00000000a004'', ''00000000-0000-4000-8000-00000000c005'')') AS updated, pg_temp.run('UPDATE account_status SET suspension_period = tstzrange(now(), NULL) WHERE act_id = ''00000000-0000-4000-8000-00000000a004''') AS suspended"
    Then  I expect '{{ctx.dbResults[0].updated}}' is '0'
    And   I expect '{{ctx.dbResults[0].suspended}}' is '0'
    When  I execute sql request "SELECT pg_temp.run('INSERT INTO account_status (act_id, validity_period, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000c005'', tstzrange(now(), NULL), ''00000000-0000-4000-8000-00000000c00c'', ''00000000-0000-4000-8000-00000000c00c'')') AS protected_inserted, pg_temp.run('INSERT INTO account_status (act_id, validity_period, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000a012'', tstzrange(now(), NULL), ''00000000-0000-4000-8000-00000000c00c'', ''00000000-0000-4000-8000-00000000c00c'')') AS outside_inserted"
    Then  I expect '{{ctx.dbResults[0].protected_inserted}}' is '42501'
    And   I expect '{{ctx.dbResults[0].outside_inserted}}' is '42501'
    When  I execute sql request "ROLLBACK"

  Scenario: 504 - Should not let an organizational unit manager create or delete an account or an account status
    When  I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000c00c', true), set_config('linid.is_super_admin', 'false', true), set_config('linid.super_admin_sub', 'admin', true)"
    And   I execute sql request "SELECT pg_temp.run('INSERT INTO accounts (external_id, email, lastname, firstname, created_by, updated_by) VALUES (''rls-new'', ''rls-new@example.com'', ''New'', ''RLS'', ''00000000-0000-4000-8000-00000000c00c'', ''00000000-0000-4000-8000-00000000c00c'')') AS inserted, pg_temp.run('DELETE FROM account_status WHERE act_id = ''00000000-0000-4000-8000-00000000a006''') AS status_deleted, pg_temp.run('DELETE FROM accounts WHERE act_id = ''00000000-0000-4000-8000-00000000a006''') AS deleted"
    Then  I expect '{{ctx.dbResults[0].inserted}}' is '42501'
    And   I expect '{{ctx.dbResults[0].status_deleted}}' is '0'
    And   I expect '{{ctx.dbResults[0].deleted}}' is '0'
    When  I execute sql request "ROLLBACK"

  Scenario: 505 - Should take the right of an organizational unit manager away as soon as the account is detached
    When  I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000c00c', true), set_config('linid.is_super_admin', 'false', true), set_config('linid.super_admin_sub', 'admin', true)"
    And   I execute sql request "DELETE FROM organizational_unit_accounts WHERE oun_id = '00000000-0000-4000-8000-00000000000e' AND act_id = '00000000-0000-4000-8000-00000000a006'"
    And   I execute sql request "SELECT (SELECT count(*) FROM accounts WHERE act_id = '00000000-0000-4000-8000-00000000a006') AS visible, pg_temp.run('UPDATE accounts SET lastname = lastname WHERE act_id = ''00000000-0000-4000-8000-00000000a006''') AS updated"
    Then  I expect '{{ctx.dbResults[0].visible}}' is '0'
    And   I expect '{{ctx.dbResults[0].updated}}' is '0'
    When  I execute sql request "ROLLBACK"

  ######################################################################
  ################## Groups ############################################
  ######################################################################

  Scenario Outline: 601 - Should let the <caller> read only the accounts attached to a group and their own, and change none
    When  I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '<account>', true), set_config('linid.is_super_admin', 'false', true), set_config('linid.super_admin_sub', 'admin', true)"
    And   I execute sql request "SELECT string_agg(external_id, ',' ORDER BY external_id) AS visible FROM accounts"
    Then  I expect '{{ctx.dbResults[0].visible}}' is '<visible>'
    When  I execute sql request "SELECT pg_temp.run('INSERT INTO accounts (external_id, email, lastname, firstname, created_by, updated_by) VALUES (''rls-new'', ''rls-new@example.com'', ''New'', ''RLS'', ''<account>'', ''<account>'')') AS inserted, pg_temp.run('UPDATE accounts SET lastname = lastname') AS updated, pg_temp.run('DELETE FROM accounts') AS deleted, pg_temp.run('UPDATE account_status SET suspension_comment = suspension_comment') AS status_updated"
    Then  I expect '{{ctx.dbResults[0].inserted}}' is '42501'
    And   I expect '{{ctx.dbResults[0].updated}}' is '0'
    And   I expect '{{ctx.dbResults[0].deleted}}' is '0'
    And   I expect '{{ctx.dbResults[0].status_updated}}' is '0'
    When  I execute sql request "ROLLBACK"

    Examples:
      | caller               | account                              | visible                                  |
      | groups administrator | 00000000-0000-4000-8000-00000000c005 | admin,rls-groups-admin,user3,user4       |
      | groups auditor       | 00000000-0000-4000-8000-00000000c006 | admin,rls-groups-auditor,user3,user4     |

  Scenario: 602 - Should let a group manager read only the accounts of their groups and their own, and change none
    When  I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000c00d', true), set_config('linid.is_super_admin', 'false', true), set_config('linid.super_admin_sub', 'admin', true)"
    And   I execute sql request "SELECT string_agg(external_id, ',' ORDER BY external_id) AS visible FROM accounts"
    Then  I expect '{{ctx.dbResults[0].visible}}' is 'rls-group-manager,user3,user4'
    When  I execute sql request "SELECT pg_temp.run('UPDATE accounts SET lastname = lastname') AS updated, pg_temp.run('DELETE FROM accounts') AS deleted, pg_temp.run('UPDATE account_status SET suspension_comment = suspension_comment') AS status_updated"
    Then  I expect '{{ctx.dbResults[0].updated}}' is '0'
    And   I expect '{{ctx.dbResults[0].deleted}}' is '0'
    And   I expect '{{ctx.dbResults[0].status_updated}}' is '0'
    When  I execute sql request "ROLLBACK"

  ######################################################################
  ################## Other users #######################################
  ######################################################################

  Scenario Outline: 701 - Should let the <caller> read only their own account and account status, and change none
    When  I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '<account>', true), set_config('linid.is_super_admin', 'false', true), set_config('linid.super_admin_sub', 'admin', true)"
    And   I execute sql request "SELECT (SELECT string_agg(external_id, ',') FROM accounts) AS visible, (SELECT count(*) FROM account_status) AS status"
    Then  I expect '{{ctx.dbResults[0].visible}}' is '<external_id>'
    And   I expect '{{ctx.dbResults[0].status}}' is '1'
    When  I execute sql request "SELECT pg_temp.run('INSERT INTO accounts (external_id, email, lastname, firstname, created_by, updated_by) VALUES (''rls-new'', ''rls-new@example.com'', ''New'', ''RLS'', ''<account>'', ''<account>'')') AS inserted, pg_temp.run('UPDATE accounts SET lastname = lastname') AS updated, pg_temp.run('DELETE FROM accounts') AS deleted"
    Then  I expect '{{ctx.dbResults[0].inserted}}' is '42501'
    And   I expect '{{ctx.dbResults[0].updated}}' is '0'
    And   I expect '{{ctx.dbResults[0].deleted}}' is '0'
    When  I execute sql request "SELECT pg_temp.run('INSERT INTO account_status (act_id, validity_period, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000a012'', tstzrange(now(), NULL), ''<account>'', ''<account>'')') AS status_inserted, pg_temp.run('UPDATE account_status SET suspension_comment = suspension_comment') AS status_updated, pg_temp.run('DELETE FROM account_status') AS status_deleted"
    Then  I expect '{{ctx.dbResults[0].status_inserted}}' is '42501'
    And   I expect '{{ctx.dbResults[0].status_updated}}' is '0'
    And   I expect '{{ctx.dbResults[0].status_deleted}}' is '0'
    When  I execute sql request "ROLLBACK"

    Examples:
      | caller                     | account                              | external_id                |
      | roles administrator        | 00000000-0000-4000-8000-00000000c007 | rls-roles-admin            |
      | roles auditor              | 00000000-0000-4000-8000-00000000c008 | rls-roles-auditor          |
      | applications administrator | 00000000-0000-4000-8000-00000000c009 | rls-applications-admin     |
      | applications auditor       | 00000000-0000-4000-8000-00000000c00a | rls-applications-auditor   |
      | administrators manager     | 00000000-0000-4000-8000-00000000c00b | rls-administrators-manager |
      | user without role          | 00000000-0000-4000-8000-00000000a013 | norole                     |

  ######################################################################
  ################## User preferences ##################################
  ######################################################################

  Scenario: 801 - Should let a user read and change only their own preferences
    When  I execute sql request "INSERT INTO user_preferences (act_id, usp_key, usp_value, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a013', 'rls-theme', 'dark', '00000000-0000-4000-8000-00000000a013', '00000000-0000-4000-8000-00000000a013'), ('00000000-0000-4000-8000-00000000a004', 'rls-theme', 'light', '00000000-0000-4000-8000-00000000a004', '00000000-0000-4000-8000-00000000a004')"
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a013', true), set_config('linid.is_super_admin', 'false', true), set_config('linid.super_admin_sub', 'admin', true)"
    And   I execute sql request "SELECT string_agg(DISTINCT act_id::TEXT, ',') AS owners FROM user_preferences"
    Then  I expect '{{ctx.dbResults[0].owners}}' is '00000000-0000-4000-8000-00000000a013'
    When  I execute sql request "SELECT pg_temp.run('INSERT INTO user_preferences (act_id, usp_key, usp_value, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000a013'', ''rls-lang'', ''fr'', ''00000000-0000-4000-8000-00000000a013'', ''00000000-0000-4000-8000-00000000a013'')') AS own_inserted, pg_temp.run('INSERT INTO user_preferences (act_id, usp_key, usp_value, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000a004'', ''rls-lang'', ''fr'', ''00000000-0000-4000-8000-00000000a013'', ''00000000-0000-4000-8000-00000000a013'')') AS other_inserted"
    Then  I expect '{{ctx.dbResults[0].own_inserted}}' is '1'
    And   I expect '{{ctx.dbResults[0].other_inserted}}' is '42501'
    When  I execute sql request "SELECT pg_temp.run('UPDATE user_preferences SET act_id = ''00000000-0000-4000-8000-00000000a004'' WHERE usp_key = ''rls-lang''') AS moved, pg_temp.run('UPDATE user_preferences SET usp_value = usp_value WHERE usp_key LIKE ''rls-%''') AS updated, pg_temp.run('DELETE FROM user_preferences WHERE usp_key LIKE ''rls-%''') AS deleted"
    Then  I expect '{{ctx.dbResults[0].moved}}' is '42501'
    And   I expect '{{ctx.dbResults[0].updated}}' is '2'
    And   I expect '{{ctx.dbResults[0].deleted}}' is '2'
    When  I execute sql request "ROLLBACK"

  Scenario: 802 - Should let the SUPER_ADMIN read and change the preferences of every account
    When  I execute sql request "INSERT INTO user_preferences (act_id, usp_key, usp_value, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a013', 'rls-theme', 'dark', '00000000-0000-4000-8000-00000000a013', '00000000-0000-4000-8000-00000000a013'), ('00000000-0000-4000-8000-00000000a004', 'rls-theme', 'light', '00000000-0000-4000-8000-00000000a004', '00000000-0000-4000-8000-00000000a004')"
    And   I execute sql request "SELECT count(*) AS preferences FROM user_preferences"
    And   I store 'preferences' as '{{ctx.dbResults[0].preferences}}' in context
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a001', true), set_config('linid.is_super_admin', 'true', true), set_config('linid.super_admin_sub', 'admin', true)"
    And   I execute sql request "SELECT count(*) AS visible FROM user_preferences"
    Then  I expect '{{ctx.dbResults[0].visible}}' is '{{ctx.preferences}}'
    When  I execute sql request "SELECT pg_temp.run('INSERT INTO user_preferences (act_id, usp_key, usp_value, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000a004'', ''rls-lang'', ''fr'', ''00000000-0000-4000-8000-00000000a001'', ''00000000-0000-4000-8000-00000000a001'')') AS inserted, pg_temp.run('UPDATE user_preferences SET usp_value = usp_value WHERE usp_key LIKE ''rls-%''') AS updated, pg_temp.run('DELETE FROM user_preferences WHERE usp_key LIKE ''rls-%''') AS deleted"
    Then  I expect '{{ctx.dbResults[0].inserted}}' is '1'
    And   I expect '{{ctx.dbResults[0].updated}}' is '3'
    And   I expect '{{ctx.dbResults[0].deleted}}' is '3'
    When  I execute sql request "ROLLBACK"

  ######################################################################
  ################## Account payloads ##################################
  ######################################################################

  Scenario: 901 - Should not let the API database user read or write any account payload, even as SUPER_ADMIN
    When  I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a001', true), set_config('linid.is_super_admin', 'true', true), set_config('linid.super_admin_sub', 'admin', true)"
    And   I execute sql request "SELECT (SELECT count(*) FROM account_payloads) AS visible, pg_temp.run('INSERT INTO account_payloads (act_id, checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000a013'', ''rls'', ''rls'', 1, ''00000000-0000-4000-8000-00000000a001'', ''00000000-0000-4000-8000-00000000a001'')') AS inserted, pg_temp.run('UPDATE account_payloads SET checksum = checksum') AS updated, pg_temp.run('DELETE FROM account_payloads') AS deleted"
    Then  I expect '{{ctx.dbResults[0].visible}}' is '0'
    And   I expect '{{ctx.dbResults[0].inserted}}' is '42501'
    And   I expect '{{ctx.dbResults[0].updated}}' is '0'
    And   I expect '{{ctx.dbResults[0].deleted}}' is '0'
    When  I execute sql request "ROLLBACK"

  Scenario: 902 - Should let sync-api read every account and write every account payload
    When  I execute sql request "SELECT count(*) AS payloads FROM account_payloads"
    And   I store 'payloads' as '{{ctx.dbResults[0].payloads}}' in context
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_SYNC_API_USER}}"
    And   I execute sql request "SELECT (SELECT count(*) FROM accounts) AS accounts, (SELECT count(*) FROM account_payload_view) AS view, pg_temp.run('UPDATE account_payloads SET checksum = checksum') AS updated"
    Then  I expect '{{ctx.dbResults[0].accounts}}' is '{{ctx.accounts}}'
    And   I expect '{{ctx.dbResults[0].view}}' is '{{ctx.accounts}}'
    And   I expect '{{ctx.dbResults[0].updated}}' is '{{ctx.payloads}}'
    When  I execute sql request "ROLLBACK"
