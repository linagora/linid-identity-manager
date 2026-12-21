Feature: Test API application accounts endpoints

  # Note: Background handles authentication before each Scenario.
  # The scenarios 101 to 103 create the application application-accounts and two accounts in SQL: app-accounts-1, Anna
  # Zeta, active, and app-accounts-2, Bob Alpha, never activated. They give them computed rights on the application in
  # SQL: allowed with the roles developer and maintainer for the first, refused with the role reporter for the second,
  # computed after. Their checksums match no application, so the rights are outdated. The application and the accounts,
  # deleted at the end, take the rights with them.

  ################## List (GET /applications/{id}/accounts) ##############
  ## 101 Should return <total> accounts of an application <case>
  ## 102 Should return the identity, status, access, roles, date and outdated flag of each account, without the claims
  ## 103 Should return 404 when the application does not exist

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
    And   I store 'adminId' as '00000000-0000-4000-8000-00000000a001' in context
    # Deletes the application, the accounts and their rights that a failed earlier run may have left
    When  I execute sql request "DELETE FROM applications WHERE code = 'application-accounts'"
    And   I execute sql request "DELETE FROM accounts WHERE external_id LIKE 'app-accounts-%'"
    And   I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "application-accounts",
        "name": "Application accounts",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then  I expect status code is 201
    And   I store 'appId' as '{{response.body.id}}' in context
    When  I execute sql request "INSERT INTO accounts (external_id, email, lastname, firstname, created_by, updated_by) VALUES ('app-accounts-1', 'anna.zeta@example.com', 'Zeta', 'Anna', $1, $1), ('app-accounts-2', 'bob_alpha@example.com', 'Alpha', 'Bob', $1, $1) RETURNING act_id" with values:
      """
      [
        "{{ctx.adminId}}"
      ]
      """
    Then  I expect 2 database results
    And   I store 'account1Id' as '{{ctx.dbResults[0].act_id}}' in context
    And   I store 'account2Id' as '{{ctx.dbResults[1].act_id}}' in context
    When  I execute sql request "INSERT INTO account_status (act_id, validity_period, activation_at, created_by, updated_by) VALUES ($1, tstzrange(now() - interval '1 day', NULL), now(), $3, $3), ($2, tstzrange(now() + interval '1 year', NULL), NULL, $3, $3) RETURNING ast_id" with values:
      """
      [
        "{{ctx.account1Id}}",
        "{{ctx.account2Id}}",
        "{{ctx.adminId}}"
      ]
      """
    Then  I expect 2 database results
    When  I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, roles, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by, update_date) VALUES ($1, $3, true, '[\"developer\", \"maintainer\"]', '{\"sub\": \"app-accounts-1\"}', 'e2e', 'e2e', 'e2e', 'e2e', 0, $4, $4, '2026-12-16T02:00:41Z'), ($2, $3, false, '[\"reporter\"]', '{}', 'e2e', 'e2e', 'e2e', 'e2e', 0, $4, $4, '2026-12-16T03:00:41Z') RETURNING cpr_id" with values:
      """
      [
        "{{ctx.account1Id}}",
        "{{ctx.account2Id}}",
        "{{ctx.appId}}",
        "{{ctx.adminId}}"
      ]
      """
    Then  I expect 2 database results

  ####################################################
  ################## List ############################
  ####################################################

  Scenario Outline: 101 - Should return <total> accounts of an application <case>
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/accounts?page=0<query>' with method 'GET'
    Then I expect status code is <status>
    And  I expect '{{response.body.totalElements}}' is '<total>'
    And  I expect '{{response.body.content[0].externalId}}' is '<first>'

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.account1Id}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.account2Id}}' with method 'DELETE'
    Then I expect status code is 204

    Examples:
      | case                                       | query                          | status | total | first          |
      | sorted by last name by default             |                                | 200    | 2     | app-accounts-2 |
      | allowed                                    | &allow=true                    | 200    | 1     | app-accounts-1 |
      | refused                                    | &allow=false                   | 200    | 1     | app-accounts-2 |
      | holding a role                             | &role=reporter                 | 200    | 1     | app-accounts-2 |
      | holding any of two roles                   | &role=reporter&role=maintainer | 200    | 2     | app-accounts-2 |
      | holding none of the roles                  | &role=owner                    | 200    | 0     |                |
      | with a blank role, ignored                 | &role=%20                      | 200    | 2     | app-accounts-2 |
      | with a status                              | &status=ACTIVE                 | 200    | 1     | app-accounts-1 |
      | with outdated rights                       | &outdated=true                 | 200    | 2     | app-accounts-2 |
      | with up-to-date rights                     | &outdated=false                | 200    | 0     |                |
      | found by external identifier, case ignored | &search=APP-ACCOUNTS-1         | 200    | 1     | app-accounts-1 |
      | found by first name                        | &search=bob                    | 200    | 1     | app-accounts-2 |
      | found by last name                         | &search=zet                    | 200    | 1     | app-accounts-1 |
      | found by email                             | &search=b_alpha                | 200    | 1     | app-accounts-2 |
      | found by a text holding _, not a wildcard  | &search=a_z                    | 200    | 0     |                |
      | found by a text holding %, not a wildcard  | &search=a%25z                  | 200    | 0     |                |
      | found by a text holding a backslash        | &search=b%5C_alpha             | 200    | 0     |                |
      | found by a blank text, ignored             | &search=%20                    | 200    | 2     | app-accounts-2 |
      | sorted by first name                       | &sort=firstname,asc            | 200    | 2     | app-accounts-1 |
      | sorted by external identifier              | &sort=externalId,asc           | 200    | 2     | app-accounts-1 |
      | sorted by email                            | &sort=email,asc                | 200    | 2     | app-accounts-1 |
      | sorted by access, allowed first            | &sort=allow,desc               | 200    | 2     | app-accounts-1 |
      | sorted by computation date                 | &sort=computedAt,asc           | 200    | 2     | app-accounts-1 |
      | in a partial page of 1                     | &size=1                        | 206    | 2     | app-accounts-2 |

  Scenario: 102 - Should return the identity, status, access, roles, date and outdated flag of each account, without the claims
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/accounts?search=app-accounts-1' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.totalElements}}' is '1'
    And  I expect '{{response.body.content[0].accountId}}' is '{{ctx.account1Id}}'
    And  I expect '{{response.body.content[0].externalId}}' is 'app-accounts-1'
    And  I expect '{{response.body.content[0].firstname}}' is 'Anna'
    And  I expect '{{response.body.content[0].lastname}}' is 'Zeta'
    And  I expect '{{response.body.content[0].email}}' is 'anna.zeta@example.com'
    And  I expect '{{response.body.content[0].status}}' is 'ACTIVE'
    And  I expect '{{response.body.content[0].allow}}' is 'true'
    And  I expect '{{response.body.content[0].roles | dump}}' is '["developer","maintainer"]'
    And  I expect '{{response.body.content[0].computedAt}}' is '2026-12-16T02:00:41Z'
    And  I expect '{{response.body.content[0].outdated}}' is 'true'
    And  I expect '{{response.body.content[0].claims}}' is empty

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.account1Id}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.account2Id}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 103 - Should return 404 when the application does not exist
    When I request '{{env.E2E_API_URL}}/applications/00000000-0000-4000-8000-000000000000/accounts' with method 'GET'
    Then I expect status code is 404
    And  I expect '{{response.body.errorKey}}' is 'error.application.not_found'

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.account1Id}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.account2Id}}' with method 'DELETE'
    Then I expect status code is 204
