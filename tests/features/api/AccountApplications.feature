Feature: Test API account applications endpoints

  # Note: Background handles authentication before each Scenario.
  # The scenarios 101 to 103 create two applications, account-apps-a named "Account apps 2" and account-apps-b named
  # "Account apps 1", and give user8 computed rights on them in SQL: allowed with the roles editor and viewer on the
  # first, refused without role on the second, computed after. Their checksums match no application, so the rights are
  # outdated. The filter on the code keeps the rights that another feature computes for user8 on the seeded
  # applications out of the lists. Scenario 301 creates its own account and application, and lets sync-api compute
  # the rights.

  ################## List (GET /accounts/{id}/applications) ##############
  ## 101 Should return <total> applications of an account <case>
  ## 102 Should return the access, roles, date and outdated flag of each application, without the claims
  ## 103 Should return 404 when the account does not exist

  ################## Outdated rights ##############
  ## 301 Should flag the rights outdated after a change of the claims template or of the script, until their recomputation

  Background:
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    And   I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=superadmin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I set http header 'Authorization' with 'Bearer {{response.body.access_token}}'
    And   I set http header 'Content-Type' with 'application/json'
    And   I store 'user8Id' as '00000000-0000-4000-8000-00000000a009' in context

  ####################################################
  ################## List ############################
  ####################################################

  Scenario Outline: 101 - Should return <total> applications of an account <case>
    # Deletes the applications, and their rights, that a failed earlier run may have left
    When I execute sql request "DELETE FROM applications WHERE code LIKE 'account-apps-%'"
    And  I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "account-apps-a",
        "name": "Account apps 2",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'appAId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "account-apps-b",
        "name": "Account apps 1",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'appBId' as '{{response.body.id}}' in context
    When I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, roles, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES ($1, $2, true, '[\"editor\", \"viewer\"]', '{}', 'e2e', 'e2e', 'e2e', 'e2e', 0, $1, $1) RETURNING cpr_id" with values:
      """
      [
        "{{ctx.user8Id}}",
        "{{ctx.appAId}}"
      ]
      """
    Then I expect 1 database results
    When I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, roles, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by, update_date) VALUES ($1, $2, false, '[]', '{}', 'e2e', 'e2e', 'e2e', 'e2e', 0, $1, $1, now() + interval '1 minute') RETURNING cpr_id" with values:
      """
      [
        "{{ctx.user8Id}}",
        "{{ctx.appBId}}"
      ]
      """
    Then I expect 1 database results

    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.user8Id}}/applications?code=lk_account-apps-*<query>' with method 'GET'
    Then I expect status code is <status>
    And  I expect '{{response.body.totalElements}}' is '<total>'
    And  I expect '{{response.body.content[0].code}}' is '<first>'

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appAId}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appBId}}' with method 'DELETE'
    Then I expect status code is 204

    Examples:
      | case                                     | query                    | status | total | first          |
      | sorted by name by default                |                          | 200    | 2     | account-apps-b |
      | allowed                                  | &allow=true              | 200    | 1     | account-apps-a |
      | refused                                  | &allow=false             | 200    | 1     | account-apps-b |
      | with a name                              | &name=Account%20apps%202 | 200    | 1     | account-apps-a |
      | with outdated rights                     | &outdated=true           | 200    | 2     | account-apps-b |
      | with up-to-date rights                   | &outdated=false          | 200    | 0     |                |
      | sorted by code                           | &sort=code,asc           | 200    | 2     | account-apps-a |
      | sorted by access, allowed first          | &sort=allow,desc         | 200    | 2     | account-apps-a |
      | sorted by computation date, latest first | &sort=computedAt,desc    | 200    | 2     | account-apps-b |
      | sorted by computation date               | &sort=computedAt,asc     | 200    | 2     | account-apps-a |
      | in a partial page of 1                   | &size=1                  | 206    | 2     | account-apps-b |

  Scenario: 102 - Should return the access, roles, date and outdated flag of each application, without the claims
    When I execute sql request "DELETE FROM applications WHERE code LIKE 'account-apps-%'"
    And  I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "account-apps-a",
        "name": "Account apps 2",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'appAId' as '{{response.body.id}}' in context
    When I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, roles, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by, update_date) VALUES ($1, $2, true, '[\"editor\", \"viewer\"]', '{\"sub\": \"user8\"}', 'e2e', 'e2e', 'e2e', 'e2e', 0, $1, $1, '2026-12-16T02:00:41Z') RETURNING cpr_id" with values:
      """
      [
        "{{ctx.user8Id}}",
        "{{ctx.appAId}}"
      ]
      """
    Then I expect 1 database results

    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.user8Id}}/applications?code=account-apps-a' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.totalElements}}' is '1'
    And  I expect '{{response.body.content[0].applicationId}}' is '{{ctx.appAId}}'
    And  I expect '{{response.body.content[0].code}}' is 'account-apps-a'
    And  I expect '{{response.body.content[0].name}}' is 'Account apps 2'
    And  I expect '{{response.body.content[0].allow}}' is 'true'
    And  I expect '{{response.body.content[0].roles | dump}}' is '["editor","viewer"]'
    And  I expect '{{response.body.content[0].computedAt}}' is '2026-12-16T02:00:41Z'
    And  I expect '{{response.body.content[0].outdated}}' is 'true'
    And  I expect '{{response.body.content[0].claims}}' is empty

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appAId}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 103 - Should return 404 when the account does not exist
    When I request '{{env.E2E_API_URL}}/accounts/00000000-0000-4000-8000-000000000000/applications' with method 'GET'
    Then I expect status code is 404
    And  I expect '{{response.body.errorKey}}' is 'error.account.not_found'

  ####################################################
  ################## Outdated rights #################
  ####################################################

  Scenario: 301 - Should flag the rights outdated after a change of the claims template or of the script, until their recomputation
    # The payload of an account is rebuilt with its rights, by the same job: a change of the payload alone, made by the
    # synchronization cycle, cannot be reached through the API. The sync_api database is the one of the lock awaited
    # after each recomputation
    When  I execute sql request "DELETE FROM applications WHERE code = 'account-apps-301'"
    And   I execute sql request "DELETE FROM accounts WHERE external_id = 'ext-account-apps-301'"

    And   I request '{{env.E2E_API_URL}}/accounts' with method 'POST' with body:
      """
      {
        "externalId": "ext-account-apps-301",
        "lastname": "Doe",
        "firstname": "Jane",
        "email": "account-apps-301@example.com",
        "validityPeriod": {
          "start": "2080-01-01T00:00:00Z",
          "end": "2100-01-01T00:00:00Z"
        },
        "organizationalUnit": "00000000-0000-4000-8000-0000000000b1",
        "roleId": "00000000-0000-4000-8000-00000000f001",
        "extraParameters": {}
      }
      """
    Then  I expect status code is 201
    And   I store 'accountId' as '{{response.body.id}}' in context

    When  I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "account-apps-301",
        "name": "Account apps 301",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then  I expect status code is 201
    And   I store 'appId' as '{{response.body.id}}' in context

    # Rules are created disabled: enabling the rule adds it to the script of the application
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/rules' with method 'POST' with body:
      """
      {
        "code": "RULE_1",
        "priority": 1,
        "script": "signals contains \"allow\" if input.email == \"account-apps-301@example.com\"",
        "disabled": false
      }
      """
    Then  I expect status code is 201
    And   I store 'ruleId' as '{{response.body.id}}' in context
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/rules/{{ctx.ruleId}}' with method 'PUT' with body:
      """
      {
        "code": "RULE_1",
        "priority": 1,
        "script": "signals contains \"allow\" if input.email == \"account-apps-301@example.com\"",
        "disabled": false
      }
      """
    Then  I expect status code is 200
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/deploy' with method 'POST'
    Then  I expect status code is 200

    # Computes the rights, and waits for the end of the job, which holds its lock until then: 3 is
    # LockNamespaces.ACCOUNT_RECOMPUTE, and the key the hash code of the account UUID, the XOR of its four 32-bit words
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/recompute-rights' with method 'POST'
    Then  I expect status code is 202
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "sync_api"
    When  I execute sql request "SELECT (('x' || substr(id, 1, 8))::bit(32) # ('x' || substr(id, 9, 8))::bit(32) # ('x' || substr(id, 17, 8))::bit(32) # ('x' || substr(id, 25, 8))::bit(32))::int AS key FROM replace('{{ctx.accountId}}', '-', '') AS id"
    Then  I store 'lockKey' as '{{ctx.dbResults[0].key}}' in context
    When  I execute sql request "SELECT pg_advisory_lock(3, {{ctx.lockKey}})"
    And   I execute sql request "SELECT pg_advisory_unlock(3, {{ctx.lockKey}})"

    And   I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/applications?code=account-apps-301' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.content[0].allow}}' is 'true'
    And   I expect '{{response.body.content[0].outdated}}' is 'false'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/applications?outdated=true' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '0'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/accounts?outdated=false&search=ext-account-apps-301' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '1'
    And   I expect '{{response.body.content[0].accountId}}' is '{{ctx.accountId}}'

    # A new claims template outdates the rights
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'PUT' with body:
      """
      {
        "code": "account-apps-301",
        "name": "Account apps 301",
        "type": "OIDC",
        "claimsTemplate": "{ \"sub\": \"id\" }",
        "extraParameters": {}
      }
      """
    Then  I expect status code is 200
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/applications?code=account-apps-301' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.content[0].outdated}}' is 'true'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/applications?outdated=true' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '1'

    # The recomputation brings the rights up to date
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/recompute-rights' with method 'POST'
    Then  I expect status code is 202
    When  I execute sql request "SELECT pg_advisory_lock(3, {{ctx.lockKey}})"
    And   I execute sql request "SELECT pg_advisory_unlock(3, {{ctx.lockKey}})"
    And   I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/applications?code=account-apps-301' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.content[0].outdated}}' is 'false'

    # A new script, once deployed, outdates the rights too
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/rules/{{ctx.ruleId}}' with method 'PUT' with body:
      """
      {
        "code": "RULE_1",
        "priority": 1,
        "script": "signals contains \"allow\" if input.email == \"other@example.com\"",
        "disabled": false
      }
      """
    Then  I expect status code is 200
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/deploy' with method 'POST'
    Then  I expect status code is 200
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/applications?code=account-apps-301' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.content[0].allow}}' is 'true'
    And   I expect '{{response.body.content[0].outdated}}' is 'true'

    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/recompute-rights' with method 'POST'
    Then  I expect status code is 202
    When  I execute sql request "SELECT pg_advisory_lock(3, {{ctx.lockKey}})"
    And   I execute sql request "SELECT pg_advisory_unlock(3, {{ctx.lockKey}})"
    And   I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/applications?code=account-apps-301' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.content[0].allow}}' is 'false'
    And   I expect '{{response.body.content[0].outdated}}' is 'false'

    # Deletes the test data: the rights and the payload are deleted with the application and the account
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is 204
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'DELETE'
    Then  I expect status code is 204
