Feature: Test the row-level security of the computed rights on the applications through the API

  # Note: the accounts and applications of the callers are those of RowLevelSecurityApplications.feature.
  # - superadmin is the SUPER_ADMIN, declared by LINID_SUPER_ADMIN_SUB; the rls-* accounts hold only one global role;
  #   rls-application-manager manages the applications the examples say; user1 and norole are accounts without any
  #   global role.
  # - The callers reading the computed rights on an application from the application side are the SUPER_ADMIN, the
  #   applications administrators and auditors and its managers; any other caller gets 404, as for an application they
  #   cannot read.
  # superadmin creates the application of each scenario, names its manager, gives computed rights on it to user1 in SQL,
  # and deletes it with the rights. The scenarios live apart from RowLevelSecurityApplications.feature: the runner keeps
  # the database connection of each scenario open until the end of the feature, and one more feature of that size would
  # exhaust the connections of the database.

  ################## Read ##################
  ## 101 Should return <status> when <caller> reads the accounts with computed rights on an application managed by <manager>
  ## 102 Should show rls-application-manager the identity of an account it cannot read, and nothing more

  Background:
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    And   I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=superadmin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'superadmin' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-applications-admin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'rls-applications-admin' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-applications-auditor&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'rls-applications-auditor' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-application-manager&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'rls-application-manager' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-accounts-admin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'rls-accounts-admin' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-accounts-auditor&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'rls-accounts-auditor' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=user1&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'user1' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=norole&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'norole' as '{{response.body.access_token}}' in context
    And   I store 'user1Id' as '00000000-0000-4000-8000-00000000a002' in context
    And   I store 'noroleId' as '00000000-0000-4000-8000-00000000a013' in context
    And   I store 'applicationManagerId' as '00000000-0000-4000-8000-00000000c00e' in context
    And   I store 'applicationsAdminId' as '00000000-0000-4000-8000-00000000c009' in context
    And   I store 'applicationsAuditorId' as '00000000-0000-4000-8000-00000000c00a' in context
    And   I store 'accountsAdminId' as '00000000-0000-4000-8000-00000000c001' in context
    And   I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    And   I set http header 'Content-Type' with 'application/json'

  ######################################################################
  ################## Read ##############################################
  ######################################################################

  Scenario Outline: 101 - Should return <status> when <caller> reads the accounts with computed rights on an application managed by <manager>
    # The callers reading the application without reading the computed rights on it, the accounts administrators and
    # the accounts with rights on it, get 404 too
    When I execute sql request "DELETE FROM applications WHERE code = 'rls-app-accounts-101-<caller>-<manager>'"
    And  I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-app-accounts-101-<caller>-<manager>",
        "name": "Rls application",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'appId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ ctx["<managerId>"] }}"
      }
      """
    Then I expect status code is 201
    When I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a002', '{{ctx.appId}}', true, '{}', 'rls', 'rls', 'rls', 'rls', 0, '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a002') RETURNING cpr_id"
    Then I expect 1 database results

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/accounts' with method 'GET'
    Then  I expect status code is <status>
    And   I expect '{{response.body.totalElements}}' is '<total>'

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                   | manager                 | managerId            | status | total |
      | superadmin               | rls-application-manager | applicationManagerId | 200    | 1     |
      | rls-applications-admin   | rls-application-manager | applicationManagerId | 200    | 1     |
      | rls-applications-auditor | rls-application-manager | applicationManagerId | 200    | 1     |
      | rls-application-manager  | rls-application-manager | applicationManagerId | 200    | 1     |
      | rls-application-manager  | norole                  | noroleId             | 404    |       |
      | rls-accounts-admin       | rls-application-manager | applicationManagerId | 404    |       |
      | rls-accounts-auditor     | rls-application-manager | applicationManagerId | 404    |       |
      | user1                    | rls-application-manager | applicationManagerId | 404    |       |
      | norole                   | rls-application-manager | applicationManagerId | 404    |       |

  Scenario: 102 - Should show rls-application-manager the identity of an account it cannot read, and nothing more
    When I execute sql request "DELETE FROM applications WHERE code = 'rls-app-accounts-102'"
    And  I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-app-accounts-102",
        "name": "Rls application",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'appId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.applicationManagerId}}"
      }
      """
    Then I expect status code is 201
    When I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a002', '{{ctx.appId}}', true, '{}', 'rls', 'rls', 'rls', 'rls', 0, '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a002') RETURNING cpr_id"
    Then I expect 1 database results

    Given I set http header 'Authorization' with 'Bearer {{ ctx["rls-application-manager"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/accounts' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.content[0].accountId}}' is '{{ctx.user1Id}}'
    And   I expect '{{response.body.content[0].externalId}}' is 'user1'
    And   I expect '{{response.body.content[0].lastname}}' is 'user1_ln'
    And   I expect '{{response.body.content[0].firstname}}' is 'user1_fn'
    And   I expect '{{response.body.content[0].email}}' is 'user1@example.com'
    And   I expect '{{response.body.content[0].status}}' is not empty
    # The account itself, its other computed rights and its own list stay hidden
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.user1Id}}' with method 'GET'
    Then  I expect status code is 404
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.user1Id}}/applications' with method 'GET'
    Then  I expect status code is 404

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is 204
