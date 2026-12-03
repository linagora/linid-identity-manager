Feature: Test the row-level security of the global roles

  # Note: each scenario grants the global roles it needs as the administrator, in a transaction, then runs its queries
  #       as the API database user (SET LOCAL ROLE) with the RLS context of each caller, and rolls everything back.
  #       pg_temp.run() returns the number of rows a statement changed, or its SQL state when it fails: a write that
  #       a USING clause filters out changes 0 rows, a row that a WITH CHECK clause rejects fails with 42501.
  # Callers: the SUPER_ADMIN (admin), an administrators manager (user1), an administrator (user2, GROUPS_ADMIN),
  #          an auditor (user3, GROUPS_AUDITOR) and a user without role (00000000-0000-4000-8000-00000000a005).

  ################## No context ##################
  ## 101 Should return no global role when no context is set

  ################## SUPER_ADMIN ##################
  ## 201 Should let the SUPER_ADMIN read every global role
  ## 202 Should let the SUPER_ADMIN grant, update and revoke any global role, including to itself

  ################## Administrators manager ##################
  ## 301 Should let an administrators manager read every global role
  ## 302 Should let an administrators manager grant and revoke any global role, including to themselves
  ## 303 Should not let an administrators manager update a global role

  ################## Other users ##################
  ## 401 Should let an administrator, an auditor and a user without role read only their own global roles
  ## 402 Should deny every write on the global roles to an administrator, an auditor and a user without role

  Background:
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SET idle_in_transaction_session_timeout = '10s'"
    And   I execute sql request "BEGIN"
    And   I execute sql request "INSERT INTO global_roles (act_id, role, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a002', 'ADMINISTRATORS_MANAGER', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001'), ('00000000-0000-4000-8000-00000000a003', 'GROUPS_ADMIN', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001'), ('00000000-0000-4000-8000-00000000a004', 'GROUPS_AUDITOR', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001') ON CONFLICT (act_id, role) DO NOTHING"
    And   I execute sql request "DELETE FROM global_roles WHERE act_id = '00000000-0000-4000-8000-00000000a005'"
    And   I execute sql request "SELECT count(*) AS total FROM global_roles"
    And   I store 'total' as '{{ctx.dbResults[0].total}}' in context
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_USER}}"
    And   I execute sql request "CREATE FUNCTION pg_temp.run(statement TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$ DECLARE changed BIGINT; BEGIN EXECUTE statement; GET DIAGNOSTICS changed = ROW_COUNT; RETURN changed::TEXT; EXCEPTION WHEN OTHERS THEN RETURN SQLSTATE; END $$"

  ######################################################################
  ################## No context ########################################
  ######################################################################

  Scenario: 101 - Should return no global role when no context is set
    When  I execute sql request "SELECT count(*) AS visible FROM global_roles"
    Then  I expect '{{ctx.dbResults[0].visible}}' is '0'
    When  I execute sql request "SELECT count(*) AS visible FROM global_roles_view"
    Then  I expect '{{ctx.dbResults[0].visible}}' is '0'
    When  I execute sql request "SELECT pg_temp.run('INSERT INTO global_roles (act_id, role, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000a005'', ''GROUPS_ADMIN'', ''00000000-0000-4000-8000-00000000a005'', ''00000000-0000-4000-8000-00000000a005'')') AS inserted, pg_temp.run('DELETE FROM global_roles') AS deleted"
    Then  I expect '{{ctx.dbResults[0].inserted}}' is '42501'
    And   I expect '{{ctx.dbResults[0].deleted}}' is '0'
    When  I execute sql request "ROLLBACK"

  ######################################################################
  ################## SUPER_ADMIN #######################################
  ######################################################################

  Scenario: 201 - Should let the SUPER_ADMIN read every global role
    When  I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a001', true), set_config('linid.is_super_admin', 'true', true)"
    And   I execute sql request "SELECT count(*) AS visible FROM global_roles"
    Then  I expect '{{ctx.dbResults[0].visible}}' is '{{ctx.total}}'
    When  I execute sql request "SELECT count(*) AS visible FROM global_roles_view"
    Then  I expect '{{ctx.dbResults[0].visible}}' is '{{ctx.total}}'
    When  I execute sql request "ROLLBACK"

  Scenario: 202 - Should let the SUPER_ADMIN grant, update and revoke any global role, including to itself
    When  I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a001', true), set_config('linid.is_super_admin', 'true', true)"
    And   I execute sql request "SELECT pg_temp.run('INSERT INTO global_roles (act_id, role, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000a005'', ''ACCOUNTS_ADMIN'', ''00000000-0000-4000-8000-00000000a001'', ''00000000-0000-4000-8000-00000000a001'')') AS other, pg_temp.run('INSERT INTO global_roles (act_id, role, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000a001'', ''ACCOUNTS_AUDITOR'', ''00000000-0000-4000-8000-00000000a001'', ''00000000-0000-4000-8000-00000000a001'')') AS itself"
    Then  I expect '{{ctx.dbResults[0].other}}' is '1'
    And   I expect '{{ctx.dbResults[0].itself}}' is '1'
    When  I execute sql request "SELECT pg_temp.run('UPDATE global_roles SET role = ''ROLES_ADMIN'' WHERE act_id = ''00000000-0000-4000-8000-00000000a005'' AND role = ''ACCOUNTS_ADMIN''') AS updated"
    Then  I expect '{{ctx.dbResults[0].updated}}' is '1'
    When  I execute sql request "SELECT pg_temp.run('DELETE FROM global_roles WHERE act_id IN (''00000000-0000-4000-8000-00000000a001'', ''00000000-0000-4000-8000-00000000a002'', ''00000000-0000-4000-8000-00000000a005'')') AS deleted"
    Then  I expect '{{ctx.dbResults[0].deleted}}' is not '0'
    When  I execute sql request "SELECT count(*) AS remaining FROM global_roles WHERE act_id IN ('00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a005')"
    Then  I expect '{{ctx.dbResults[0].remaining}}' is '0'
    When  I execute sql request "ROLLBACK"

  ######################################################################
  ################## Administrators manager ############################
  ######################################################################

  Scenario: 301 - Should let an administrators manager read every global role
    When  I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a002', true)"
    And   I execute sql request "SELECT count(*) AS visible FROM global_roles"
    Then  I expect '{{ctx.dbResults[0].visible}}' is '{{ctx.total}}'
    When  I execute sql request "SELECT count(*) AS visible FROM global_roles_view"
    Then  I expect '{{ctx.dbResults[0].visible}}' is '{{ctx.total}}'
    When  I execute sql request "ROLLBACK"

  Scenario: 302 - Should let an administrators manager grant and revoke any global role, including to themselves
    When  I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a002', true)"
    And   I execute sql request "SELECT pg_temp.run('INSERT INTO global_roles (act_id, role, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000a005'', ''ADMINISTRATORS_MANAGER'', ''00000000-0000-4000-8000-00000000a002'', ''00000000-0000-4000-8000-00000000a002'')') AS other, pg_temp.run('INSERT INTO global_roles (act_id, role, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000a002'', ''APPLICATIONS_ADMIN'', ''00000000-0000-4000-8000-00000000a002'', ''00000000-0000-4000-8000-00000000a002'')') AS themselves"
    Then  I expect '{{ctx.dbResults[0].other}}' is '1'
    And   I expect '{{ctx.dbResults[0].themselves}}' is '1'
    When  I execute sql request "SELECT pg_temp.run('DELETE FROM global_roles WHERE act_id IN (''00000000-0000-4000-8000-00000000a003'', ''00000000-0000-4000-8000-00000000a005'')') AS other, pg_temp.run('DELETE FROM global_roles WHERE act_id = ''00000000-0000-4000-8000-00000000a002'' AND role = ''APPLICATIONS_ADMIN''') AS themselves"
    Then  I expect '{{ctx.dbResults[0].other}}' is not '0'
    And   I expect '{{ctx.dbResults[0].themselves}}' is '1'
    When  I execute sql request "SELECT pg_temp.run('DELETE FROM global_roles WHERE act_id = ''00000000-0000-4000-8000-00000000a002'' AND role = ''ADMINISTRATORS_MANAGER''') AS last_role"
    Then  I expect '{{ctx.dbResults[0].last_role}}' is '1'
    When  I execute sql request "RESET ROLE"
    And   I execute sql request "SELECT count(*) AS remaining FROM global_roles WHERE act_id IN ('00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a003', '00000000-0000-4000-8000-00000000a005')"
    Then  I expect '{{ctx.dbResults[0].remaining}}' is '0'
    When  I execute sql request "ROLLBACK"

  Scenario: 303 - Should not let an administrators manager update a global role
    When  I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a002', true)"
    And   I execute sql request "SELECT pg_temp.run('UPDATE global_roles SET role = ''ROLES_ADMIN'' WHERE act_id = ''00000000-0000-4000-8000-00000000a003''') AS other, pg_temp.run('UPDATE global_roles SET updated_by = act_id WHERE act_id = ''00000000-0000-4000-8000-00000000a002''') AS themselves"
    Then  I expect '{{ctx.dbResults[0].other}}' is '0'
    And   I expect '{{ctx.dbResults[0].themselves}}' is '0'
    When  I execute sql request "ROLLBACK"

  ######################################################################
  ################## Other users #######################################
  ######################################################################

  Scenario: 401 - Should let an administrator, an auditor and a user without role read only their own global roles
    When  I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a003', true)"
    And   I execute sql request "SELECT act_id::TEXT AS act_id, role FROM global_roles"
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].act_id}}' is '00000000-0000-4000-8000-00000000a003'
    And   I expect '{{ctx.dbResults[0].role}}' is 'GROUPS_ADMIN'
    When  I execute sql request "SELECT act_id::TEXT AS act_id FROM global_roles_view"
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].act_id}}' is '00000000-0000-4000-8000-00000000a003'
    When  I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a004', true)"
    And   I execute sql request "SELECT act_id::TEXT AS act_id, role FROM global_roles"
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].act_id}}' is '00000000-0000-4000-8000-00000000a004'
    And   I expect '{{ctx.dbResults[0].role}}' is 'GROUPS_AUDITOR'
    When  I execute sql request "SELECT act_id::TEXT AS act_id FROM global_roles_view"
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].act_id}}' is '00000000-0000-4000-8000-00000000a004'
    When  I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a005', true)"
    And   I execute sql request "SELECT act_id FROM global_roles"
    Then  I expect 0 database results
    When  I execute sql request "SELECT act_id FROM global_roles_view"
    Then  I expect 0 database results
    When  I execute sql request "ROLLBACK"

  Scenario: 402 - Should deny every write on the global roles to an administrator, an auditor and a user without role
    When  I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a003', true)"
    And   I execute sql request "SELECT pg_temp.run('INSERT INTO global_roles (act_id, role, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000a003'', ''GROUPS_AUDITOR'', ''00000000-0000-4000-8000-00000000a003'', ''00000000-0000-4000-8000-00000000a003'')') AS inserted, pg_temp.run('UPDATE global_roles SET updated_by = act_id') AS updated, pg_temp.run('DELETE FROM global_roles') AS deleted"
    Then  I expect '{{ctx.dbResults[0].inserted}}' is '42501'
    And   I expect '{{ctx.dbResults[0].updated}}' is '0'
    And   I expect '{{ctx.dbResults[0].deleted}}' is '0'
    When  I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a004', true)"
    And   I execute sql request "SELECT pg_temp.run('INSERT INTO global_roles (act_id, role, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000a005'', ''GROUPS_ADMIN'', ''00000000-0000-4000-8000-00000000a004'', ''00000000-0000-4000-8000-00000000a004'')') AS inserted, pg_temp.run('UPDATE global_roles SET updated_by = act_id') AS updated, pg_temp.run('DELETE FROM global_roles') AS deleted"
    Then  I expect '{{ctx.dbResults[0].inserted}}' is '42501'
    And   I expect '{{ctx.dbResults[0].updated}}' is '0'
    And   I expect '{{ctx.dbResults[0].deleted}}' is '0'
    When  I execute sql request "SELECT set_config('linid.account_id', '00000000-0000-4000-8000-00000000a005', true)"
    And   I execute sql request "SELECT pg_temp.run('INSERT INTO global_roles (act_id, role, created_by, updated_by) VALUES (''00000000-0000-4000-8000-00000000a005'', ''ADMINISTRATORS_MANAGER'', ''00000000-0000-4000-8000-00000000a005'', ''00000000-0000-4000-8000-00000000a005'')') AS inserted, pg_temp.run('DELETE FROM global_roles') AS deleted"
    Then  I expect '{{ctx.dbResults[0].inserted}}' is '42501'
    And   I expect '{{ctx.dbResults[0].deleted}}' is '0'
    When  I execute sql request "RESET ROLE"
    And   I execute sql request "SELECT count(*) AS total FROM global_roles"
    Then  I expect '{{ctx.dbResults[0].total}}' is '{{ctx.total}}'
    When  I execute sql request "ROLLBACK"
