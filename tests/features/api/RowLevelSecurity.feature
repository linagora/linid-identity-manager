Feature: Test the preparation of the database for row-level security

  # Note: each scenario enables RLS on the tables it needs in a transaction, as the administrator, then runs its queries
  #       as the API database user (SET LOCAL ROLE), and rolls everything back.
  #       ENABLE ROW LEVEL SECURITY locks its table until the end of the transaction: the server ends a transaction left
  #       open by a failed scenario after 10 s (idle_in_transaction_session_timeout, set for the session before BEGIN:
  #       an error would revert a SET LOCAL), so that the next features do not wait for this lock.
  #       The audit tables keep the rows of the other features: each scenario reads only those of its own transaction
  #       (changed_at = now(), the start time of the transaction).

  ################## Views ##################
  ## 101 Should filter the rows read through a view with the policies of its tables
  ## 102 Should run every view with the rights of its caller

  ################## Helper functions ##################
  ## 201 Should return no row from a table with RLS and nothing from the helpers when no context is set
  ## 202 Should tell whether the caller holds one of the given global roles
  ## 203 Should tell whether an account holds an administrator role
  ## 204 Should return the organizational units managed by the caller, with their child organizational units
  ## 205 Should return the groups managed by the caller, with their child groups and the groups of the managed organizational units
  ## 206 Should return the applications managed by the caller
  ## 207 Should return the applications having computed rights

  ################## Triggers ##################
  ## 301 Should let the closure tables be read by everyone and written only by their triggers
  ## 302 Should keep the audit, closure and status triggers working for a restricted user
  ## 303 Should not let the API database user write the closure tables nor attach the trigger functions to its own tables
  ## 304 Should keep the closure and status triggers writing the real tables when the caller has temporary tables of the same name

  ################## Audit payloads ##################
  ## 401 Should write a complete audit row when granting a global role to an account the caller cannot read
  ## 402 Should write complete audit rows when adding a manager the caller cannot read to an object the caller cannot read
  ## 403 Should write a complete audit row when sync-api writes a computed right

  ################## Authentication ##################
  ## 501 Should find the account of a subject before the identity of the caller is known

  ################## Database user ##################
  ## 601 Should run the API with a database user subject to row-level security
  ## 602 Should not let the API database user create or drop tables
  ## 603 Should let only the API database user run the SECURITY DEFINER functions it needs, with a fixed search_path

  ######################################################################
  ################## Views #############################################
  ######################################################################

  Scenario: 101 - Should filter the rows read through a view with the policies of its tables
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SET idle_in_transaction_session_timeout = '10s'"
    And   I execute sql request "BEGIN"
    And   I execute sql request "ALTER TABLE applications ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "CREATE POLICY applications_test ON applications FOR SELECT USING (code = 'intranet')"
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT code FROM applications_view"
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].code}}' is 'intranet'
    When  I execute sql request "ROLLBACK"

  Scenario: 102 - Should run every view with the rights of its caller
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SELECT relname FROM pg_class WHERE relkind = 'v' AND relnamespace = 'public'::regnamespace AND NOT COALESCE('security_invoker=true' = ANY (reloptions), false)"
    Then  I expect 0 database results

  ######################################################################
  ################## Helper functions ##################################
  ######################################################################

  Scenario: 201 - Should return no row from a table with RLS and nothing from the helpers when no context is set
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SET idle_in_transaction_session_timeout = '10s'"
    And   I execute sql request "BEGIN"
    And   I execute sql request "INSERT INTO global_roles (act_id, role, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a002', 'ADMINISTRATORS_MANAGER', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "INSERT INTO organizational_unit_managers (oun_id, act_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000000c', '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "ALTER TABLE accounts ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "CREATE POLICY accounts_test ON accounts FOR SELECT USING ((SELECT is_super_admin()) OR act_id = (SELECT current_account_id()) OR (SELECT has_global_role('ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR')) OR act_id IN (SELECT act_id FROM organizational_unit_accounts WHERE oun_id IN (SELECT managed_organizational_units())))"
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT act_id FROM accounts"
    Then  I expect 0 database results
    When  I execute sql request "SELECT has_global_role('ADMINISTRATORS_MANAGER') AS global_role, (SELECT count(*) FROM managed_organizational_units()) AS ous, (SELECT count(*) FROM managed_groups()) AS grps, (SELECT count(*) FROM managed_applications()) AS apps"
    Then  I expect '{{ctx.dbResults[0].global_role}}' is 'false'
    And   I expect '{{ctx.dbResults[0].ous}}' is '0'
    And   I expect '{{ctx.dbResults[0].grps}}' is '0'
    And   I expect '{{ctx.dbResults[0].apps}}' is '0'
    When  I execute sql request "ROLLBACK"

  Scenario: 202 - Should tell whether the caller holds one of the given global roles
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SET idle_in_transaction_session_timeout = '10s'"
    And   I execute sql request "BEGIN"
    And   I execute sql request "INSERT INTO global_roles (act_id, role, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a002', 'ACCOUNTS_AUDITOR', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "ALTER TABLE global_roles ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a002', true)"
    And   I execute sql request "SELECT has_global_role('ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR') AS held, has_global_role('ACCOUNTS_ADMIN') AS not_held"
    Then  I expect '{{ctx.dbResults[0].held}}' is 'true'
    And   I expect '{{ctx.dbResults[0].not_held}}' is 'false'
    When  I execute sql request "ROLLBACK"

  Scenario: 203 - Should tell whether an account holds an administrator role
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SET idle_in_transaction_session_timeout = '10s'"
    And   I execute sql request "BEGIN"
    And   I execute sql request "INSERT INTO global_roles (act_id, role, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a004', 'ADMINISTRATORS_MANAGER', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001'), ('00000000-0000-4000-8000-00000000a005', 'GROUPS_ADMIN', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001'), ('00000000-0000-4000-8000-00000000a006', 'GROUPS_AUDITOR', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "ALTER TABLE accounts ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "ALTER TABLE global_roles ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a002', true), set_config('linid.super_admin_sub', 'user2', true)"
    And   I execute sql request "SELECT holds_administrator_role('00000000-0000-4000-8000-00000000a003') AS super_admin, holds_administrator_role('00000000-0000-4000-8000-00000000a004') AS administrators_manager, holds_administrator_role('00000000-0000-4000-8000-00000000a005') AS admin, holds_administrator_role('00000000-0000-4000-8000-00000000a006') AS auditor, holds_administrator_role('00000000-0000-4000-8000-00000000a007') AS no_role"
    Then  I expect '{{ctx.dbResults[0].super_admin}}' is 'true'
    And   I expect '{{ctx.dbResults[0].administrators_manager}}' is 'true'
    And   I expect '{{ctx.dbResults[0].admin}}' is 'true'
    And   I expect '{{ctx.dbResults[0].auditor}}' is 'false'
    And   I expect '{{ctx.dbResults[0].no_role}}' is 'false'
    When  I execute sql request "SELECT set_config('linid.super_admin_sub', '', true)"
    And   I execute sql request "SELECT holds_administrator_role('00000000-0000-4000-8000-00000000a003') AS super_admin"
    Then  I expect '{{ctx.dbResults[0].super_admin}}' is 'false'
    When  I execute sql request "ROLLBACK"

  Scenario: 204 - Should return the organizational units managed by the caller, with their child organizational units
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SET idle_in_transaction_session_timeout = '10s'"
    And   I execute sql request "BEGIN"
    And   I execute sql request "INSERT INTO organizational_unit_managers (oun_id, act_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000000c', '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "ALTER TABLE organizational_unit_managers ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a002', true)"
    And   I execute sql request "SELECT string_agg(name, ', ' ORDER BY name) AS names FROM organizational_units WHERE oun_id IN (SELECT managed_organizational_units())"
    Then  I expect '{{ctx.dbResults[0].names}}' is 'Dept A1-1, Dept A1-2, Division A1, Team Alpha, Team Beta, Team Gamma'
    When  I execute sql request "ROLLBACK"

  Scenario: 205 - Should return the groups managed by the caller, with their child groups and the groups of the managed organizational units
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SET idle_in_transaction_session_timeout = '10s'"
    And   I execute sql request "BEGIN"
    And   I execute sql request "INSERT INTO groups (grp_id, parent_id, code, name, created_by, updated_by) VALUES ('00000000-0000-4000-8000-0000000094a1', '00000000-0000-4000-8000-000000009005', 'rls-support-child', 'RLS support child', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "INSERT INTO group_managers (grp_id, act_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-000000009004', '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "INSERT INTO organizational_unit_managers (oun_id, act_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000000c', '00000000-0000-4000-8000-00000000a003', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "ALTER TABLE group_managers ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "ALTER TABLE organizational_unit_managers ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a002', true)"
    And   I execute sql request "SELECT string_agg(code, ', ' ORDER BY code) AS codes FROM groups WHERE grp_id IN (SELECT managed_groups())"
    Then  I expect '{{ctx.dbResults[0].codes}}' is 'backend-developers, developers'
    When  I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a003', true)"
    And   I execute sql request "SELECT string_agg(code, ', ' ORDER BY code) AS codes FROM groups WHERE grp_id IN (SELECT managed_groups())"
    Then  I expect '{{ctx.dbResults[0].codes}}' is 'backend-developers, developers, rls-support-child, support'
    When  I execute sql request "ROLLBACK"

  Scenario: 206 - Should return the applications managed by the caller
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SET idle_in_transaction_session_timeout = '10s'"
    And   I execute sql request "BEGIN"
    And   I execute sql request "INSERT INTO application_managers (app_id, act_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000e001', '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "ALTER TABLE application_managers ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a002', true)"
    And   I execute sql request "SELECT app_id::TEXT AS app_id FROM managed_applications() AS m(app_id)"
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].app_id}}' is '00000000-0000-4000-8000-00000000e001'
    When  I execute sql request "ROLLBACK"

  Scenario: 207 - Should return the applications having computed rights
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SET idle_in_transaction_session_timeout = '10s'"
    And   I execute sql request "BEGIN"
    And   I execute sql request "DELETE FROM computed_rights"
    And   I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000e002', true, '{}', 'p', 's', 'c', 'rls-test', 0, '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a003', '00000000-0000-4000-8000-00000000e002', true, '{}', 'p', 's', 'c', 'rls-test', 0, '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "ALTER TABLE computed_rights ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT app_id::TEXT AS app_id FROM applications_with_accounts() AS a(app_id)"
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].app_id}}' is '00000000-0000-4000-8000-00000000e002'
    When  I execute sql request "SELECT count(*) AS visible FROM computed_rights"
    Then  I expect '{{ctx.dbResults[0].visible}}' is '0'
    When  I execute sql request "ROLLBACK"

  ######################################################################
  ################## Triggers ##########################################
  ######################################################################

  Scenario: 301 - Should let the closure tables be read by everyone and written only by their triggers
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SELECT c.relname, p.cmd, p.roles::TEXT AS roles FROM pg_class c LEFT JOIN pg_policies p ON p.tablename = c.relname WHERE c.relname IN ('organizational_unit_closures', 'group_closures') AND c.relrowsecurity ORDER BY c.relname"
    Then  I expect 2 database results
    And   I expect '{{ctx.dbResults[0].relname}}' is 'group_closures'
    And   I expect '{{ctx.dbResults[0].cmd}}' is 'SELECT'
    And   I expect '{{ctx.dbResults[0].roles}}' is '{public}'
    And   I expect '{{ctx.dbResults[1].relname}}' is 'organizational_unit_closures'
    And   I expect '{{ctx.dbResults[1].cmd}}' is 'SELECT'
    And   I expect '{{ctx.dbResults[1].roles}}' is '{public}'

  Scenario: 302 - Should keep the audit, closure and status triggers working for a restricted user
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SET idle_in_transaction_session_timeout = '10s'"
    And   I execute sql request "BEGIN"
    And   I execute sql request "ALTER TABLE organizational_units ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "CREATE POLICY organizational_units_test ON organizational_units USING (true)"
    And   I execute sql request "ALTER TABLE organizational_unit_relations ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "CREATE POLICY organizational_unit_relations_test ON organizational_unit_relations USING (true)"
    And   I execute sql request "ALTER TABLE organizational_unit_status ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "CREATE POLICY organizational_unit_status_test ON organizational_unit_status FOR SELECT USING (true)"
    And   I execute sql request "ALTER TABLE groups ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "CREATE POLICY groups_test ON groups USING (true)"
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a001', true)"
    And   I execute sql request "INSERT INTO organizational_units (oun_id, name, type, created_by, updated_by) VALUES ('00000000-0000-4000-8000-0000000093a1', 'RLS parent', 'RLS', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001'), ('00000000-0000-4000-8000-0000000093a2', 'RLS child', 'RLS', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "INSERT INTO organizational_unit_relations (parent_id, child_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-0000000093a1', '00000000-0000-4000-8000-0000000093a2', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "INSERT INTO groups (grp_id, code, name, created_by, updated_by) VALUES ('00000000-0000-4000-8000-0000000093b1', 'rls-parent', 'RLS parent', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "INSERT INTO groups (grp_id, parent_id, code, name, created_by, updated_by) VALUES ('00000000-0000-4000-8000-0000000093b2', '00000000-0000-4000-8000-0000000093b1', 'rls-child', 'RLS child', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "SELECT (SELECT count(*) FROM organizational_unit_closures WHERE descendant_id = '00000000-0000-4000-8000-0000000093a2') AS ou_paths, (SELECT count(*) FROM group_closures WHERE descendant_id = '00000000-0000-4000-8000-0000000093b2') AS group_paths, (SELECT count(*) FROM organizational_unit_status WHERE oun_id IN ('00000000-0000-4000-8000-0000000093a1', '00000000-0000-4000-8000-0000000093a2')) AS statuses, (SELECT count(*) FROM audit WHERE table_name = 'organizational_units' AND record_id IN ('00000000-0000-4000-8000-0000000093a1', '00000000-0000-4000-8000-0000000093a2')) AS ou_audits, (SELECT count(*) FROM audit WHERE table_name = 'organizational_unit_relations' AND payload -> 'row' ->> 'child_id' = '00000000-0000-4000-8000-0000000093a2') AS relation_audits, (SELECT count(*) FROM audit WHERE table_name = 'groups' AND record_id IN ('00000000-0000-4000-8000-0000000093b1', '00000000-0000-4000-8000-0000000093b2')) AS group_audits"
    Then  I expect '{{ctx.dbResults[0].ou_paths}}' is '2'
    And   I expect '{{ctx.dbResults[0].group_paths}}' is '2'
    And   I expect '{{ctx.dbResults[0].statuses}}' is '2'
    And   I expect '{{ctx.dbResults[0].ou_audits}}' is '2'
    And   I expect '{{ctx.dbResults[0].relation_audits}}' is '1'
    And   I expect '{{ctx.dbResults[0].group_audits}}' is '2'
    When  I execute sql request "UPDATE groups SET parent_id = NULL WHERE grp_id = '00000000-0000-4000-8000-0000000093b2'"
    And   I execute sql request "DELETE FROM organizational_unit_relations WHERE child_id = '00000000-0000-4000-8000-0000000093a2'"
    And   I execute sql request "SELECT (SELECT count(*) FROM organizational_unit_closures WHERE descendant_id = '00000000-0000-4000-8000-0000000093a2') AS ou_paths, (SELECT count(*) FROM group_closures WHERE descendant_id = '00000000-0000-4000-8000-0000000093b2') AS group_paths"
    Then  I expect '{{ctx.dbResults[0].ou_paths}}' is '1'
    And   I expect '{{ctx.dbResults[0].group_paths}}' is '1'
    When  I execute sql request "ROLLBACK"

  Scenario: 303 - Should not let the API database user write the closure tables nor attach the trigger functions to its own tables
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SET idle_in_transaction_session_timeout = '10s'"
    And   I execute sql request "BEGIN"
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "CREATE FUNCTION pg_temp.sql_state(statement TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$ BEGIN EXECUTE statement; RETURN 'success'; EXCEPTION WHEN OTHERS THEN RETURN SQLSTATE; END $$"
    And   I execute sql request "CREATE TEMP TABLE forged (parent_id UUID, child_id UUID, grp_id UUID, oun_id UUID)"
    And   I execute sql request "SELECT pg_temp.sql_state('INSERT INTO organizational_unit_closures (ancestor_id, descendant_id, depth) VALUES (''00000000-0000-4000-8000-00000000000c'', ''00000000-0000-4000-8000-00000000000c'', 7)') AS ou_closure, pg_temp.sql_state('DELETE FROM group_closures') AS group_closure, pg_temp.sql_state('CREATE TRIGGER t1 AFTER INSERT ON forged FOR EACH ROW EXECUTE FUNCTION organizational_unit_closures_insert()') AS ou_insert, pg_temp.sql_state('CREATE TRIGGER t2 AFTER DELETE ON forged FOR EACH ROW EXECUTE FUNCTION organizational_unit_closures_delete()') AS ou_delete, pg_temp.sql_state('CREATE TRIGGER t3 AFTER INSERT ON forged FOR EACH ROW EXECUTE FUNCTION organizational_unit_self_closures()') AS ou_self, pg_temp.sql_state('CREATE TRIGGER t4 AFTER INSERT ON forged FOR EACH ROW EXECUTE FUNCTION group_closures_refresh()') AS group_refresh, pg_temp.sql_state('CREATE TRIGGER t5 AFTER INSERT ON forged FOR EACH ROW EXECUTE FUNCTION f_init_organizational_unit_status()') AS ou_status"
    Then  I expect '{{ctx.dbResults[0].ou_closure}}' is '42501'
    And   I expect '{{ctx.dbResults[0].group_closure}}' is 'success'
    And   I expect '{{ctx.dbResults[0].ou_insert}}' is '42501'
    And   I expect '{{ctx.dbResults[0].ou_delete}}' is '42501'
    And   I expect '{{ctx.dbResults[0].ou_self}}' is '42501'
    And   I expect '{{ctx.dbResults[0].group_refresh}}' is '42501'
    And   I expect '{{ctx.dbResults[0].ou_status}}' is '42501'
    When  I execute sql request "RESET ROLE"
    And   I execute sql request "SELECT count(*) AS paths FROM group_closures"
    Then  I expect '{{ctx.dbResults[0].paths}}' is not '0'
    When  I execute sql request "ROLLBACK"

  Scenario: 304 - Should keep the closure and status triggers writing the real tables when the caller has temporary tables of the same name
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SET idle_in_transaction_session_timeout = '10s'"
    And   I execute sql request "BEGIN"
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "CREATE TEMP TABLE organizational_unit_closures (LIKE public.organizational_unit_closures INCLUDING ALL)"
    And   I execute sql request "CREATE TEMP TABLE group_closures (LIKE public.group_closures INCLUDING ALL)"
    And   I execute sql request "CREATE TEMP TABLE organizational_unit_status (LIKE public.organizational_unit_status INCLUDING ALL)"
    And   I execute sql request "INSERT INTO organizational_units (oun_id, name, type, created_by, updated_by) VALUES ('00000000-0000-4000-8000-0000000093c1', 'RLS parent', 'RLS', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001'), ('00000000-0000-4000-8000-0000000093c2', 'RLS child', 'RLS', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "INSERT INTO organizational_unit_relations (parent_id, child_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-0000000093c1', '00000000-0000-4000-8000-0000000093c2', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "INSERT INTO groups (grp_id, code, name, created_by, updated_by) VALUES ('00000000-0000-4000-8000-0000000093d1', 'rls-temp-parent', 'RLS parent', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "INSERT INTO groups (grp_id, parent_id, code, name, created_by, updated_by) VALUES ('00000000-0000-4000-8000-0000000093d2', '00000000-0000-4000-8000-0000000093d1', 'rls-temp-child', 'RLS child', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')"
    And   I execute sql request "SELECT (SELECT count(*) FROM public.organizational_unit_closures WHERE descendant_id = '00000000-0000-4000-8000-0000000093c2') AS ou_paths, (SELECT count(*) FROM public.group_closures WHERE descendant_id = '00000000-0000-4000-8000-0000000093d2') AS group_paths, (SELECT count(*) FROM public.organizational_unit_status WHERE oun_id IN ('00000000-0000-4000-8000-0000000093c1', '00000000-0000-4000-8000-0000000093c2')) AS statuses, (SELECT count(*) FROM pg_temp.organizational_unit_closures) + (SELECT count(*) FROM pg_temp.group_closures) + (SELECT count(*) FROM pg_temp.organizational_unit_status) AS temporary_rows"
    Then  I expect '{{ctx.dbResults[0].ou_paths}}' is '2'
    And   I expect '{{ctx.dbResults[0].group_paths}}' is '2'
    And   I expect '{{ctx.dbResults[0].statuses}}' is '2'
    And   I expect '{{ctx.dbResults[0].temporary_rows}}' is '0'
    When  I execute sql request "UPDATE groups SET parent_id = NULL WHERE grp_id = '00000000-0000-4000-8000-0000000093d2'"
    And   I execute sql request "DELETE FROM organizational_unit_relations WHERE child_id = '00000000-0000-4000-8000-0000000093c2'"
    And   I execute sql request "SELECT (SELECT count(*) FROM public.organizational_unit_closures WHERE descendant_id = '00000000-0000-4000-8000-0000000093c2') AS ou_paths, (SELECT count(*) FROM public.group_closures WHERE descendant_id = '00000000-0000-4000-8000-0000000093d2') AS group_paths"
    Then  I expect '{{ctx.dbResults[0].ou_paths}}' is '1'
    And   I expect '{{ctx.dbResults[0].group_paths}}' is '1'
    When  I execute sql request "ROLLBACK"

  ######################################################################
  ################## Audit payloads ####################################
  ######################################################################

  Scenario: 401 - Should write a complete audit row when granting a global role to an account the caller cannot read
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SET idle_in_transaction_session_timeout = '10s'"
    And   I execute sql request "BEGIN"
    And   I execute sql request "ALTER TABLE accounts ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "CREATE POLICY accounts_test ON accounts FOR SELECT USING (act_id = (SELECT current_account_id()))"
    And   I execute sql request "ALTER TABLE global_roles ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "CREATE POLICY global_roles_test ON global_roles USING (true)"
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a002', true)"
    And   I execute sql request "SELECT count(*) AS visible FROM accounts WHERE act_id = '00000000-0000-4000-8000-00000000a003'"
    Then  I expect '{{ctx.dbResults[0].visible}}' is '0'
    When  I execute sql request "INSERT INTO global_roles (act_id, role, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a003', 'GROUPS_ADMIN', '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a002')"
    And   I execute sql request "SELECT payload -> 'account' ->> 'act_id' AS account, payload -> 'changed_by' ->> 'act_id' AS changed_by FROM audit WHERE table_name = 'global_roles' AND changed_at = now() AND payload -> 'row' ->> 'act_id' = '00000000-0000-4000-8000-00000000a003'"
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].account}}' is '00000000-0000-4000-8000-00000000a003'
    And   I expect '{{ctx.dbResults[0].changed_by}}' is '00000000-0000-4000-8000-00000000a002'
    When  I execute sql request "ROLLBACK"

  Scenario: 402 - Should write complete audit rows when adding a manager the caller cannot read to an object the caller cannot read
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SET idle_in_transaction_session_timeout = '10s'"
    And   I execute sql request "BEGIN"
    And   I execute sql request "ALTER TABLE accounts ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "CREATE POLICY accounts_test ON accounts FOR SELECT USING (act_id = (SELECT current_account_id()))"
    And   I execute sql request "ALTER TABLE organizational_units ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "ALTER TABLE groups ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "ALTER TABLE organizational_unit_managers ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "CREATE POLICY organizational_unit_managers_test ON organizational_unit_managers USING (true)"
    And   I execute sql request "ALTER TABLE group_managers ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "CREATE POLICY group_managers_test ON group_managers USING (true)"
    And   I execute sql request "ALTER TABLE applications ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "ALTER TABLE application_managers ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "CREATE POLICY application_managers_test ON application_managers USING (true)"
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a002', true)"
    And   I execute sql request "INSERT INTO organizational_unit_managers (oun_id, act_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000000c', '00000000-0000-4000-8000-00000000a003', '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a002')"
    And   I execute sql request "INSERT INTO group_managers (grp_id, act_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-000000009004', '00000000-0000-4000-8000-00000000a003', '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a002')"
    And   I execute sql request "INSERT INTO application_managers (app_id, act_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000e001', '00000000-0000-4000-8000-00000000a003', '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a002')"
    And   I execute sql request "SELECT payload -> 'organizational_unit' ->> 'oun_id' AS object, payload -> 'account' ->> 'act_id' AS account, payload -> 'changed_by' ->> 'act_id' AS changed_by FROM audit WHERE table_name = 'organizational_unit_managers' AND changed_at = now() AND payload -> 'row' ->> 'act_id' = '00000000-0000-4000-8000-00000000a003'"
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].object}}' is '00000000-0000-4000-8000-00000000000c'
    And   I expect '{{ctx.dbResults[0].account}}' is '00000000-0000-4000-8000-00000000a003'
    And   I expect '{{ctx.dbResults[0].changed_by}}' is '00000000-0000-4000-8000-00000000a002'
    When  I execute sql request "SELECT payload -> 'group' ->> 'grp_id' AS object, payload -> 'account' ->> 'act_id' AS account, payload -> 'changed_by' ->> 'act_id' AS changed_by FROM audit WHERE table_name = 'group_managers' AND changed_at = now() AND payload -> 'row' ->> 'act_id' = '00000000-0000-4000-8000-00000000a003'"
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].object}}' is '00000000-0000-4000-8000-000000009004'
    And   I expect '{{ctx.dbResults[0].account}}' is '00000000-0000-4000-8000-00000000a003'
    And   I expect '{{ctx.dbResults[0].changed_by}}' is '00000000-0000-4000-8000-00000000a002'
    When  I execute sql request "SELECT payload -> 'application' ->> 'app_id' AS object, payload -> 'account' ->> 'act_id' AS account, payload -> 'changed_by' ->> 'act_id' AS changed_by FROM audit WHERE table_name = 'application_managers' AND changed_at = now() AND payload -> 'row' ->> 'act_id' = '00000000-0000-4000-8000-00000000a003'"
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].object}}' is '00000000-0000-4000-8000-00000000e001'
    And   I expect '{{ctx.dbResults[0].account}}' is '00000000-0000-4000-8000-00000000a003'
    And   I expect '{{ctx.dbResults[0].changed_by}}' is '00000000-0000-4000-8000-00000000a002'
    When  I execute sql request "ROLLBACK"

  Scenario: 403 - Should write a complete audit row when sync-api writes a computed right
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SET idle_in_transaction_session_timeout = '10s'"
    And   I execute sql request "BEGIN"
    And   I execute sql request "DELETE FROM computed_rights WHERE act_id = '00000000-0000-4000-8000-00000000a002' AND app_id = '00000000-0000-4000-8000-00000000e001'"
    And   I execute sql request "ALTER TABLE accounts ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "ALTER TABLE applications ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_SYNC_API_USER}}"
    And   I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000e001', true, '{}', 'p', 's', 'c', 'rls-test', 0, '00000000-0000-4000-8000-00000000a012', '00000000-0000-4000-8000-00000000a012')"
    And   I execute sql request "RESET ROLE"
    And   I execute sql request "SELECT payload -> 'application' ->> 'app_id' AS application, payload -> 'application' ? 'script' AS with_script, payload -> 'account' ->> 'act_id' AS account, payload -> 'changed_by' ->> 'act_id' AS changed_by FROM audit WHERE table_name = 'computed_rights' AND changed_at = now() AND operation = 'INSERT' AND payload -> 'row' ->> 'sync_instance_id' = 'rls-test'"
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].application}}' is '00000000-0000-4000-8000-00000000e001'
    And   I expect '{{ctx.dbResults[0].with_script}}' is 'false'
    And   I expect '{{ctx.dbResults[0].account}}' is '00000000-0000-4000-8000-00000000a002'
    And   I expect '{{ctx.dbResults[0].changed_by}}' is '00000000-0000-4000-8000-00000000a012'
    When  I execute sql request "ROLLBACK"

  ######################################################################
  ################## Authentication ####################################
  ######################################################################

  Scenario: 501 - Should find the account of a subject before the identity of the caller is known
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SET idle_in_transaction_session_timeout = '10s'"
    And   I execute sql request "BEGIN"
    And   I execute sql request "ALTER TABLE accounts ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "SELECT act_id FROM accounts"
    Then  I expect 0 database results
    When  I execute sql request "SELECT act_id::TEXT AS act_id, external_id FROM find_account_by_external_id('user1')"
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].act_id}}' is '00000000-0000-4000-8000-00000000a002'
    And   I expect '{{ctx.dbResults[0].external_id}}' is 'user1'
    When  I execute sql request "SELECT act_id FROM find_account_by_external_id('User1')"
    Then  I expect 0 database results
    When  I execute sql request "ROLLBACK"

  ######################################################################
  ################## Database user #####################################
  ######################################################################

  Scenario: 601 - Should run the API with a database user subject to row-level security
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SELECT r.rolsuper AS superuser, r.rolbypassrls AS bypass, (SELECT count(*) FROM pg_class c WHERE c.relnamespace = 'public'::regnamespace AND c.relowner = r.oid) AS owned FROM pg_roles r WHERE r.rolname = '{{env.E2E_DATABASE_USER}}'"
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].superuser}}' is 'false'
    And   I expect '{{ctx.dbResults[0].bypass}}' is 'false'
    And   I expect '{{ctx.dbResults[0].owned}}' is '0'

  Scenario: 602 - Should not let the API database user create or drop tables
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SELECT pg_has_role('{{env.E2E_DATABASE_USER}}', d.datdba, 'USAGE') AS owns_database, has_schema_privilege('{{env.E2E_DATABASE_USER}}', 'public', 'CREATE') AS can_create, pg_has_role('{{env.E2E_DATABASE_USER}}', n.nspowner, 'USAGE') AS owns_schema FROM pg_database d, pg_namespace n WHERE d.datname = current_database() AND n.nspname = 'public'"
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].owns_database}}' is 'false'
    And   I expect '{{ctx.dbResults[0].can_create}}' is 'false'
    And   I expect '{{ctx.dbResults[0].owns_schema}}' is 'false'

  Scenario: 603 - Should let only the API database user run the SECURITY DEFINER functions it needs, with a fixed search_path
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SELECT p.proname FROM pg_proc p WHERE p.prosecdef AND p.pronamespace = 'public'::REGNAMESPACE AND (p.proacl IS NULL OR EXISTS (SELECT 1 FROM aclexplode(p.proacl) a WHERE a.grantee = 0 AND a.privilege_type = 'EXECUTE'))"
    Then  I expect 0 database results
    When  I execute sql request "SELECT p.proname FROM pg_proc p WHERE p.prosecdef AND p.pronamespace = 'public'::REGNAMESPACE AND NOT COALESCE('search_path=public, pg_temp' = ANY (p.proconfig), false)"
    Then  I expect 0 database results
    When  I execute sql request "SELECT count(*) FILTER (WHERE has_function_privilege('{{env.E2E_DATABASE_USER}}', p.oid, 'EXECUTE')) AS executable, count(*) AS functions FROM pg_proc p WHERE p.pronamespace = 'public'::REGNAMESPACE AND p.proname IN ('find_account_by_external_id', 'has_global_role', 'holds_administrator_role', 'managed_organizational_units', 'managed_groups', 'managed_applications', 'applications_with_accounts')"
    Then  I expect '{{ctx.dbResults[0].executable}}' is '7'
    And   I expect '{{ctx.dbResults[0].functions}}' is '7'
    When  I execute sql request "SELECT count(*) AS executable FROM pg_proc p WHERE p.pronamespace = 'public'::REGNAMESPACE AND p.proname IN ('organizational_unit_self_closures', 'organizational_unit_closures_insert', 'organizational_unit_closures_delete', 'group_closures_refresh', 'f_init_organizational_unit_status', 'f_audit') AND has_function_privilege('{{env.E2E_DATABASE_USER}}', p.oid, 'EXECUTE')"
    Then  I expect '{{ctx.dbResults[0].executable}}' is '0'
