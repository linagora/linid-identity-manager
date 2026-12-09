Feature: Test the preparation of the database for row-level security

  # Note: the scenarios read the catalog as the administrator, and run their queries as the API database user
  #       (SET LOCAL ROLE) in a transaction that they roll back.

  ################## Authentication ##################
  ## 101 Should find the account of a subject before the identity of the caller is known

  ################## Database user ##################
  ## 201 Should run the API with a database user subject to row-level security
  ## 202 Should not let the API database user create or drop tables
  ## 203 Should let only the API database user run the SECURITY DEFINER functions it needs, with a fixed search_path

  ######################################################################
  ################## Authentication ####################################
  ######################################################################

  Scenario: 101 - Should find the account of a subject before the identity of the caller is known
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "BEGIN"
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

  Scenario: 201 - Should run the API with a database user subject to row-level security
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SELECT r.rolsuper AS superuser, r.rolbypassrls AS bypass, (SELECT count(*) FROM pg_class c WHERE c.relnamespace = 'public'::regnamespace AND c.relowner = r.oid) AS owned FROM pg_roles r WHERE r.rolname = '{{env.E2E_DATABASE_USER}}'"
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].superuser}}' is 'false'
    And   I expect '{{ctx.dbResults[0].bypass}}' is 'false'
    And   I expect '{{ctx.dbResults[0].owned}}' is '0'

  Scenario: 202 - Should not let the API database user create or drop tables
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SELECT pg_has_role('{{env.E2E_DATABASE_USER}}', d.datdba, 'USAGE') AS owns_database, has_schema_privilege('{{env.E2E_DATABASE_USER}}', 'public', 'CREATE') AS can_create, pg_has_role('{{env.E2E_DATABASE_USER}}', n.nspowner, 'USAGE') AS owns_schema FROM pg_database d, pg_namespace n WHERE d.datname = current_database() AND n.nspname = 'public'"
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].owns_database}}' is 'false'
    And   I expect '{{ctx.dbResults[0].can_create}}' is 'false'
    And   I expect '{{ctx.dbResults[0].owns_schema}}' is 'false'

  Scenario: 203 - Should let only the API database user run the SECURITY DEFINER functions it needs, with a fixed search_path
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SELECT p.proname FROM pg_proc p WHERE p.prosecdef AND p.pronamespace = 'public'::REGNAMESPACE AND (p.proacl IS NULL OR EXISTS (SELECT 1 FROM aclexplode(p.proacl) a WHERE a.grantee = 0 AND a.privilege_type = 'EXECUTE'))"
    Then  I expect 0 database results
    When  I execute sql request "SELECT p.proname FROM pg_proc p WHERE p.prosecdef AND p.pronamespace = 'public'::REGNAMESPACE AND NOT COALESCE('search_path=public, pg_temp' = ANY (p.proconfig), false)"
    Then  I expect 0 database results
    When  I execute sql request "SELECT count(*) FILTER (WHERE has_function_privilege('{{env.E2E_DATABASE_USER}}', p.oid, 'EXECUTE')) AS executable, count(*) AS functions FROM pg_proc p WHERE p.pronamespace = 'public'::REGNAMESPACE AND p.proname IN ('find_account_by_external_id', 'has_global_role', 'holds_administrator_role', 'managed_organizational_units', 'managed_groups')"
    Then  I expect '{{ctx.dbResults[0].executable}}' is '5'
    And   I expect '{{ctx.dbResults[0].functions}}' is '5'
