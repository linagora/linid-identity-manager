Feature: Test sync-api setup

  ################## Database ##########################
  ## 101 Should connect sync-api to the linid database with the sync_api_linid_user account
  ## 102 Should let the sync_api_linid_user account read <relation>
  ## 103 Should let the sync_api_linid_user account read every row of the tables with row-level security

  ####################################################
  ################## Database ##########################
  ####################################################

  Scenario: 101 - Should connect sync-api to the linid database with the sync_api_linid_user account
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SELECT pid FROM pg_stat_activity WHERE datname = '{{env.E2E_DATABASE_NAME}}' AND usename = '{{env.E2E_DATABASE_SYNC_API_USER}}' LIMIT 1"
    Then  I expect 1 database results

  Scenario Outline: 102 - Should let the sync_api_linid_user account read <relation>
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_SYNC_API_USER}}" password "{{env.E2E_DATABASE_SYNC_API_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SELECT count(to_jsonb(r)) FROM <relation> r"
    Then  I expect 1 database results

    Examples:
      | relation                     |
      | accounts                     |
      | applications                 |
      | application_roles            |
      | account_payloads             |
      | computed_rights              |
      | account_computed_rights_view |
      | account_payload_view         |

  Scenario: 103 - Should let the sync_api_linid_user account read every row of the tables with row-level security
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SET idle_in_transaction_session_timeout = '10s'"
    And   I execute sql request "BEGIN"
    And   I execute sql request "ALTER TABLE accounts ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "ALTER TABLE organizational_units ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "ALTER TABLE groups ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "ALTER TABLE applications ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "SET LOCAL ROLE {{env.E2E_DATABASE_SYNC_API_USER}}"
    And   I execute sql request "SELECT (SELECT count(*) FROM accounts) > 0 AS accounts, (SELECT count(*) FROM applications) > 0 AS applications, (SELECT count(*) FROM account_payload_view WHERE organizational_units <> '{}' AND groups <> '{}') > 0 AS payloads"
    Then  I expect '{{ctx.dbResults[0].accounts}}' is 'true'
    And   I expect '{{ctx.dbResults[0].applications}}' is 'true'
    And   I expect '{{ctx.dbResults[0].payloads}}' is 'true'
    When  I execute sql request "ROLLBACK"
