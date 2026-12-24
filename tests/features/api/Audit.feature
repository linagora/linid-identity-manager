Feature: Test the generic audit trigger function f_audit()

  # Note: each scenario changes the data in a transaction rolled back at its end. The audit records of the transaction
  #       are the ones whose changed_at equals now(), the start time of the transaction.
  # The database steps keep a single connection for the whole scenario.

  ################## Author of the change ##################
  ## 101 Should credit an update to the account written in the row when no RLS context is set
  ## 102 Should credit the change to the account of the RLS context
  ## 103 Should credit a deletion to the account of the RLS context, not to the last account that updated the row
  ## 104 Should not credit a change in the system context to the last account that updated the row
  ## 105 Should not credit a deletion without RLS context to the last account that updated the row

  ################## Related rows ##################
  ## 201 Should record the related rows named by the trigger arguments, without their excluded columns
  ## 202 Should record the suspended organizational unit, and no account, in the audit of its lifecycle
  ## 203 Should record in the cascaded deletion of a manager the latest version of the deleted application
  ## 204 Should record in the cascaded deletion of a manager the latest version of the deleted organizational unit
  ## 205 Should record in the cascaded deletion of a manager the latest version of the deleted group
  ## 206 Should record in the cascaded deletion of a manager the latest version of the deleted account
  ## 207 Should record in the cascaded deletion of a manager the deleted application without any audited INSERT or UPDATE
  ## 208 Should record a deleted related row in a cascaded deletion without its excluded columns

  ################## Search path ##################
  ## 301 Should not record the changes in a temporary table named audit

  ################## Privileges ##################
  ## 401 Should not let a database account execute f_audit()
  ## 402 Should record the author and the related rows of a change hidden by the RLS policies

  ######################################################################
  ################## Author of the change ##############################
  ######################################################################

  Scenario: 101 - Should credit an update to the account written in the row when no RLS context is set
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "BEGIN"
    And   I execute sql request "UPDATE roles SET description = 'Audit 101', updated_by = $1 WHERE rol_id = $2" with values:
      """
      ["00000000-0000-4000-8000-00000000a002", "00000000-0000-4000-8000-00000000b001"]
      """
    And   I execute sql request "SELECT operation, payload->'row'->>'description' AS description, payload->'changed_by'->>'external_id' AS changed_by FROM audit WHERE table_name = 'roles' AND record_id = $1 AND changed_at = now()" with values:
      """
      ["00000000-0000-4000-8000-00000000b001"]
      """
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].operation}}' is 'UPDATE'
    And   I expect '{{ctx.dbResults[0].description}}' is 'Audit 101'
    And   I expect '{{ctx.dbResults[0].changed_by}}' is 'user1'

    When  I execute sql request "ROLLBACK"

  Scenario: 102 - Should credit the change to the account of the RLS context
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "BEGIN"
    And   I execute sql request "SELECT set_config('linid.account_id', $1, true), set_config('linid.is_super_admin', $2, true), set_config('linid.super_admin_sub', $3, true)" with values:
      """
      ["00000000-0000-4000-8000-00000000a001", "false", "jdoe"]
      """
    And   I execute sql request "UPDATE roles SET description = 'Audit 102', updated_by = $1 WHERE rol_id = $2" with values:
      """
      ["00000000-0000-4000-8000-00000000a002", "00000000-0000-4000-8000-00000000b001"]
      """
    And   I execute sql request "SELECT operation, payload->'row'->>'updated_by' AS updated_by, payload->'changed_by'->>'external_id' AS changed_by FROM audit WHERE table_name = 'roles' AND record_id = $1 AND changed_at = now()" with values:
      """
      ["00000000-0000-4000-8000-00000000b001"]
      """
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].operation}}' is 'UPDATE'
    And   I expect '{{ctx.dbResults[0].updated_by}}' is '00000000-0000-4000-8000-00000000a002'
    And   I expect '{{ctx.dbResults[0].changed_by}}' is 'admin'

    When  I execute sql request "ROLLBACK"

  Scenario: 103 - Should credit a deletion to the account of the RLS context, not to the last account that updated the row
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "BEGIN"
    # The role is last updated by user1, before the RLS context is set.
    And   I execute sql request "INSERT INTO roles (code, name, created_by, updated_by) VALUES ('AUDIT_103', 'Audit 103', $1, $1) RETURNING rol_id" with values:
      """
      ["00000000-0000-4000-8000-00000000a002"]
      """
    Then  I expect 1 database results
    And   I store 'roleId' as '{{ctx.dbResults[0].rol_id}}' in context

    When  I execute sql request "SELECT set_config('linid.account_id', $1, true), set_config('linid.is_super_admin', $2, true), set_config('linid.super_admin_sub', $3, true)" with values:
      """
      ["00000000-0000-4000-8000-00000000a001", "false", "jdoe"]
      """
    And   I execute sql request "DELETE FROM roles WHERE rol_id = $1" with values:
      """
      ["{{ctx.roleId}}"]
      """
    And   I execute sql request "SELECT payload->'row'->>'updated_by' AS updated_by, payload->'changed_by'->>'external_id' AS changed_by FROM audit WHERE table_name = 'roles' AND record_id = $1 AND operation = 'DELETE' AND changed_at = now()" with values:
      """
      ["{{ctx.roleId}}"]
      """
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].updated_by}}' is '00000000-0000-4000-8000-00000000a002'
    And   I expect '{{ctx.dbResults[0].changed_by}}' is 'admin'

    When  I execute sql request "ROLLBACK"

  Scenario: 104 - Should not credit a change in the system context to the last account that updated the row
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "BEGIN"
    # The system context of the OPA deployment scheduler, recording the deployment date of an application last updated
    # by admin.
    And   I execute sql request "SELECT set_config('linid.account_id', $1, true), set_config('linid.is_super_admin', $2, true), set_config('linid.super_admin_sub', $3, true)" with values:
      """
      ["", "true", "jdoe"]
      """
    And   I execute sql request "UPDATE applications SET deployed_at = now() WHERE app_id = $1" with values:
      """
      ["00000000-0000-4000-8000-00000000e001"]
      """
    And   I execute sql request "SELECT payload->'row'->>'updated_by' AS updated_by, jsonb_typeof(payload->'changed_by') AS changed_by FROM audit WHERE table_name = 'applications' AND record_id = $1 AND changed_at = now()" with values:
      """
      ["00000000-0000-4000-8000-00000000e001"]
      """
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].updated_by}}' is '00000000-0000-4000-8000-00000000a001'
    And   I expect '{{ctx.dbResults[0].changed_by}}' is 'null'

    When  I execute sql request "ROLLBACK"

  Scenario: 105 - Should not credit a deletion without RLS context to the last account that updated the row
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "BEGIN"
    And   I execute sql request "INSERT INTO roles (code, name, created_by, updated_by) VALUES ('AUDIT_105', 'Audit 105', $1, $1) RETURNING rol_id" with values:
      """
      ["00000000-0000-4000-8000-00000000a002"]
      """
    Then  I expect 1 database results
    And   I store 'roleId' as '{{ctx.dbResults[0].rol_id}}' in context

    When  I execute sql request "DELETE FROM roles WHERE rol_id = $1" with values:
      """
      ["{{ctx.roleId}}"]
      """
    And   I execute sql request "SELECT payload->'row'->>'updated_by' AS updated_by, jsonb_typeof(payload->'changed_by') AS changed_by FROM audit WHERE table_name = 'roles' AND record_id = $1 AND operation = 'DELETE' AND changed_at = now()" with values:
      """
      ["{{ctx.roleId}}"]
      """
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].updated_by}}' is '00000000-0000-4000-8000-00000000a002'
    And   I expect '{{ctx.dbResults[0].changed_by}}' is 'null'

    When  I execute sql request "ROLLBACK"

  ######################################################################
  ################## Related rows ######################################
  ######################################################################

  Scenario: 201 - Should record the related rows named by the trigger arguments, without their excluded columns
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "BEGIN"
    # A new account, so that no right computed by sync-api already exists for it and this application.
    And   I execute sql request "WITH account AS (INSERT INTO accounts (external_id, email, lastname, firstname, created_by, updated_by) VALUES ('ext-audit-201', 'audit-201@example.com', 'Doe', 'John', $1, $1) RETURNING act_id) INSERT INTO computed_rights (act_id, app_id, allow, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) SELECT act_id, $2, true, '{}', 'payload', 'script', 'claims', 'e2e', 0, $1, $1 FROM account RETURNING cpr_id" with values:
      """
      ["00000000-0000-4000-8000-00000000a001", "00000000-0000-4000-8000-00000000e001"]
      """
    Then  I expect 1 database results
    And   I store 'computedRightsId' as '{{ctx.dbResults[0].cpr_id}}' in context

    When  I execute sql request "SELECT operation, payload->'row'->>'allow' AS allow, payload->'account'->>'external_id' AS account, payload->'application'->>'code' AS application, payload->'application'->'script' IS NULL AS no_script, payload->'application'->'claims_template' IS NULL AS no_claims_template, payload->'application'->'configuration' IS NULL AS no_configuration, payload->'changed_by'->>'external_id' AS changed_by FROM audit WHERE table_name = 'computed_rights' AND record_id = $1" with values:
      """
      ["{{ctx.computedRightsId}}"]
      """
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].operation}}' is 'INSERT'
    And   I expect '{{ctx.dbResults[0].allow}}' is 'true'
    And   I expect '{{ctx.dbResults[0].account}}' is 'ext-audit-201'
    And   I expect '{{ctx.dbResults[0].application}}' is 'intranet'
    And   I expect '{{ctx.dbResults[0].no_script}}' is 'true'
    And   I expect '{{ctx.dbResults[0].no_claims_template}}' is 'true'
    And   I expect '{{ctx.dbResults[0].no_configuration}}' is 'true'
    And   I expect '{{ctx.dbResults[0].changed_by}}' is 'admin'

    When  I execute sql request "ROLLBACK"

  Scenario: 202 - Should record the suspended organizational unit, and no account, in the audit of its lifecycle
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "BEGIN"
    And   I execute sql request "UPDATE lifecycles SET suspension_period = tstzrange(now(), NULL), suspension_reason = 'ORGANIZATIONAL_CHANGE', updated_by = $1 WHERE oun_id = $2 RETURNING lfc_id" with values:
      """
      ["00000000-0000-4000-8000-00000000a001", "00000000-0000-4000-8000-00000000fff1"]
      """
    Then  I expect 1 database results
    And   I store 'lifecycleId' as '{{ctx.dbResults[0].lfc_id}}' in context

    When  I execute sql request "SELECT operation, payload->'row'->>'suspension_reason' AS suspension_reason, payload->'organizational_unit'->>'oun_id' AS organizational_unit_id, payload->'organizational_unit'->>'name' AS organizational_unit, jsonb_typeof(payload->'account') AS account FROM audit WHERE table_name = 'lifecycles' AND record_id = $1 AND changed_at = now()" with values:
      """
      ["{{ctx.lifecycleId}}"]
      """
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].operation}}' is 'UPDATE'
    And   I expect '{{ctx.dbResults[0].suspension_reason}}' is 'ORGANIZATIONAL_CHANGE'
    And   I expect '{{ctx.dbResults[0].organizational_unit_id}}' is '00000000-0000-4000-8000-00000000fff1'
    And   I expect '{{ctx.dbResults[0].organizational_unit}}' is 'Team Delta'
    And   I expect '{{ctx.dbResults[0].account}}' is 'null'

    When  I execute sql request "ROLLBACK"

  Scenario: 203 - Should record in the cascaded deletion of a manager the latest version of the deleted application
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "BEGIN"
    And   I execute sql request "INSERT INTO applications (code, name, type, claims_template, claims_template_checksum, created_by, updated_by) VALUES ('audit-203', 'Audit 203', 'test', '{}', 'claims', $1, $1) RETURNING app_id" with values:
      """
      ["00000000-0000-4000-8000-00000000a001"]
      """
    Then  I expect 1 database results
    And   I store 'applicationId' as '{{ctx.dbResults[0].app_id}}' in context

    When  I execute sql request "INSERT INTO managers (app_id, act_id, created_by, updated_by) VALUES ($1, $2, $3, $3)" with values:
      """
      ["{{ctx.applicationId}}", "00000000-0000-4000-8000-00000000a003", "00000000-0000-4000-8000-00000000a001"]
      """
    # Two updates in the transaction of the deletion: their audit records share changed_at, aud_seq orders them.
    And   I execute sql request "UPDATE applications SET name = 'Audit 203 v2' WHERE app_id = $1" with values:
      """
      ["{{ctx.applicationId}}"]
      """
    And   I execute sql request "UPDATE applications SET name = 'Audit 203 v3' WHERE app_id = $1" with values:
      """
      ["{{ctx.applicationId}}"]
      """
    And   I execute sql request "DELETE FROM applications WHERE app_id = $1" with values:
      """
      ["{{ctx.applicationId}}"]
      """
    And   I execute sql request "SELECT payload->'application'->>'name' AS application FROM audit WHERE table_name = 'managers' AND operation = 'DELETE' AND payload->'row'->>'app_id' = $1 AND changed_at = now()" with values:
      """
      ["{{ctx.applicationId}}"]
      """
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].application}}' is 'Audit 203 v3'

    When  I execute sql request "ROLLBACK"

  Scenario: 204 - Should record in the cascaded deletion of a manager the latest version of the deleted organizational unit
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "BEGIN"
    And   I execute sql request "INSERT INTO organizational_units (name, type, created_by, updated_by) VALUES ('Audit 204', 'test', $1, $1) RETURNING oun_id" with values:
      """
      ["00000000-0000-4000-8000-00000000a001"]
      """
    Then  I expect 1 database results
    And   I store 'organizationalUnitId' as '{{ctx.dbResults[0].oun_id}}' in context

    When  I execute sql request "INSERT INTO managers (oun_id, act_id, created_by, updated_by) VALUES ($1, $2, $3, $3)" with values:
      """
      ["{{ctx.organizationalUnitId}}", "00000000-0000-4000-8000-00000000a003", "00000000-0000-4000-8000-00000000a001"]
      """
    And   I execute sql request "UPDATE organizational_units SET name = 'Audit 204 v2' WHERE oun_id = $1" with values:
      """
      ["{{ctx.organizationalUnitId}}"]
      """
    And   I execute sql request "DELETE FROM organizational_units WHERE oun_id = $1" with values:
      """
      ["{{ctx.organizationalUnitId}}"]
      """
    And   I execute sql request "SELECT payload->'organizational_unit'->>'name' AS organizational_unit FROM audit WHERE table_name = 'managers' AND operation = 'DELETE' AND payload->'row'->>'oun_id' = $1 AND changed_at = now()" with values:
      """
      ["{{ctx.organizationalUnitId}}"]
      """
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].organizational_unit}}' is 'Audit 204 v2'

    When  I execute sql request "ROLLBACK"

  Scenario: 205 - Should record in the cascaded deletion of a manager the latest version of the deleted group
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "BEGIN"
    And   I execute sql request "INSERT INTO groups (code, name, created_by, updated_by) VALUES ('audit-205', 'Audit 205', $1, $1) RETURNING grp_id" with values:
      """
      ["00000000-0000-4000-8000-00000000a001"]
      """
    Then  I expect 1 database results
    And   I store 'groupId' as '{{ctx.dbResults[0].grp_id}}' in context

    When  I execute sql request "INSERT INTO managers (grp_id, act_id, created_by, updated_by) VALUES ($1, $2, $3, $3)" with values:
      """
      ["{{ctx.groupId}}", "00000000-0000-4000-8000-00000000a003", "00000000-0000-4000-8000-00000000a001"]
      """
    And   I execute sql request "UPDATE groups SET name = 'Audit 205 v2' WHERE grp_id = $1" with values:
      """
      ["{{ctx.groupId}}"]
      """
    And   I execute sql request "DELETE FROM groups WHERE grp_id = $1" with values:
      """
      ["{{ctx.groupId}}"]
      """
    And   I execute sql request "SELECT payload->'group'->>'name' AS group FROM audit WHERE table_name = 'managers' AND operation = 'DELETE' AND payload->'row'->>'grp_id' = $1 AND changed_at = now()" with values:
      """
      ["{{ctx.groupId}}"]
      """
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].group}}' is 'Audit 205 v2'

    When  I execute sql request "ROLLBACK"

  Scenario: 206 - Should record in the cascaded deletion of a manager the latest version of the deleted account
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "BEGIN"
    And   I execute sql request "INSERT INTO accounts (external_id, email, lastname, firstname, created_by, updated_by) VALUES ('ext-audit-206', 'audit-206@example.com', 'Doe', 'John', $1, $1) RETURNING act_id" with values:
      """
      ["00000000-0000-4000-8000-00000000a001"]
      """
    Then  I expect 1 database results
    And   I store 'accountId' as '{{ctx.dbResults[0].act_id}}' in context

    When  I execute sql request "INSERT INTO managers (app_id, act_id, created_by, updated_by) VALUES ($1, $2, $3, $3)" with values:
      """
      ["00000000-0000-4000-8000-00000000e001", "{{ctx.accountId}}", "00000000-0000-4000-8000-00000000a001"]
      """
    And   I execute sql request "UPDATE accounts SET lastname = 'Audit 206' WHERE act_id = $1" with values:
      """
      ["{{ctx.accountId}}"]
      """
    And   I execute sql request "DELETE FROM accounts WHERE act_id = $1" with values:
      """
      ["{{ctx.accountId}}"]
      """
    And   I execute sql request "SELECT payload->'account'->>'lastname' AS account, payload->'application'->>'code' AS application FROM audit WHERE table_name = 'managers' AND operation = 'DELETE' AND payload->'row'->>'act_id' = $1 AND changed_at = now()" with values:
      """
      ["{{ctx.accountId}}"]
      """
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].account}}' is 'Audit 206'
    And   I expect '{{ctx.dbResults[0].application}}' is 'intranet'

    When  I execute sql request "ROLLBACK"

  Scenario: 207 - Should record in the cascaded deletion of a manager the deleted application without any audited INSERT or UPDATE
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "BEGIN"
    # The application is created without its audit trigger, as if it predated the audit.
    And   I execute sql request "ALTER TABLE applications DISABLE TRIGGER tg_applications_audit"
    And   I execute sql request "INSERT INTO applications (code, name, type, claims_template, claims_template_checksum, created_by, updated_by) VALUES ('audit-207', 'Audit 207', 'test', '{}', 'claims', $1, $1) RETURNING app_id" with values:
      """
      ["00000000-0000-4000-8000-00000000a001"]
      """
    Then  I expect 1 database results
    And   I store 'applicationId' as '{{ctx.dbResults[0].app_id}}' in context

    When  I execute sql request "INSERT INTO managers (app_id, act_id, created_by, updated_by) VALUES ($1, $2, $3, $3)" with values:
      """
      ["{{ctx.applicationId}}", "00000000-0000-4000-8000-00000000a003", "00000000-0000-4000-8000-00000000a001"]
      """
    And   I execute sql request "ALTER TABLE applications ENABLE TRIGGER tg_applications_audit"
    And   I execute sql request "DELETE FROM applications WHERE app_id = $1" with values:
      """
      ["{{ctx.applicationId}}"]
      """
    And   I execute sql request "SELECT payload->'application'->>'name' AS application FROM audit WHERE table_name = 'managers' AND operation = 'DELETE' AND payload->'row'->>'app_id' = $1 AND changed_at = now()" with values:
      """
      ["{{ctx.applicationId}}"]
      """
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].application}}' is 'Audit 207'

    When  I execute sql request "ROLLBACK"

  Scenario: 208 - Should record a deleted related row in a cascaded deletion without its excluded columns
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "BEGIN"
    And   I execute sql request "INSERT INTO applications (code, name, type, claims_template, claims_template_checksum, script, configuration, created_by, updated_by) VALUES ('audit-208', 'Audit 208', 'test', '{}', 'claims', 'script', '{}', $1, $1) RETURNING app_id" with values:
      """
      ["00000000-0000-4000-8000-00000000a001"]
      """
    Then  I expect 1 database results
    And   I store 'applicationId' as '{{ctx.dbResults[0].app_id}}' in context

    When  I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES ($1, $2, true, '{}', 'payload', 'script', 'claims', 'e2e', 0, $3, $3)" with values:
      """
      ["00000000-0000-4000-8000-00000000a003", "{{ctx.applicationId}}", "00000000-0000-4000-8000-00000000a001"]
      """
    And   I execute sql request "DELETE FROM applications WHERE app_id = $1" with values:
      """
      ["{{ctx.applicationId}}"]
      """
    And   I execute sql request "SELECT payload->'application'->>'code' AS application, payload->'application'->'script' IS NULL AS no_script, payload->'application'->'claims_template' IS NULL AS no_claims_template, payload->'application'->'configuration' IS NULL AS no_configuration FROM audit WHERE table_name = 'computed_rights' AND operation = 'DELETE' AND payload->'row'->>'app_id' = $1 AND changed_at = now()" with values:
      """
      ["{{ctx.applicationId}}"]
      """
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].application}}' is 'audit-208'
    And   I expect '{{ctx.dbResults[0].no_script}}' is 'true'
    And   I expect '{{ctx.dbResults[0].no_claims_template}}' is 'true'
    And   I expect '{{ctx.dbResults[0].no_configuration}}' is 'true'

    When  I execute sql request "ROLLBACK"

  ######################################################################
  ################## Search path #######################################
  ######################################################################

  Scenario: 301 - Should not record the changes in a temporary table named audit
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "BEGIN"
    # The temporary tables of the session come first in the default search path, and this one accepts the inserts of
    # linid_audit_trigger_role.
    And   I execute sql request "CREATE TEMPORARY TABLE audit (LIKE public.audit INCLUDING DEFAULTS) ON COMMIT DROP"
    And   I execute sql request "GRANT INSERT ON pg_temp.audit TO PUBLIC"
    And   I execute sql request "UPDATE roles SET description = 'Audit 301' WHERE rol_id = $1" with values:
      """
      ["00000000-0000-4000-8000-00000000b001"]
      """
    And   I execute sql request "SELECT (SELECT count(*) FROM pg_temp.audit) AS temporary_records, (SELECT count(*) FROM public.audit WHERE table_name = 'roles' AND record_id = $1 AND changed_at = now()) AS audit_records" with values:
      """
      ["00000000-0000-4000-8000-00000000b001"]
      """
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].temporary_records}}' is '0'
    And   I expect '{{ctx.dbResults[0].audit_records}}' is '1'

    When  I execute sql request "ROLLBACK"

  ######################################################################
  ################## Privileges ########################################
  ######################################################################

  Scenario: 401 - Should not let a database account execute f_audit()
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    # Creating a trigger needs the EXECUTE privilege on its function: without it, the account cannot attach f_audit()
    # to its own temporary table to write forged audit records.
    When  I execute sql request "SELECT has_function_privilege($1, 'f_audit()', 'EXECUTE') AS can_execute" with values:
      """
      ["{{env.E2E_DATABASE_SYNC_API_USER}}"]
      """
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].can_execute}}' is 'false'

  Scenario: 402 - Should record the author and the related rows of a change hidden by the RLS policies
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "BEGIN"
    # Without any policy, RLS hides every row of accounts from the accounts that do not own it nor bypass RLS.
    And   I execute sql request "ALTER TABLE accounts ENABLE ROW LEVEL SECURITY"
    And   I execute sql request "UPDATE lifecycles SET updated_by = $1 WHERE act_id = $2" with values:
      """
      ["00000000-0000-4000-8000-00000000a002", "00000000-0000-4000-8000-00000000a013"]
      """
    And   I execute sql request "SELECT payload->'changed_by'->>'external_id' AS changed_by, payload->'account'->>'external_id' AS account FROM audit WHERE table_name = 'lifecycles' AND payload->'row'->>'act_id' = $1 AND changed_at = now()" with values:
      """
      ["00000000-0000-4000-8000-00000000a013"]
      """
    Then  I expect 1 database results
    And   I expect '{{ctx.dbResults[0].changed_by}}' is 'user1'
    And   I expect '{{ctx.dbResults[0].account}}' is 'norole'

    When  I execute sql request "ROLLBACK"
