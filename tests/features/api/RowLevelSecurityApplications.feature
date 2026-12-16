Feature: Test the row-level security of the applications through the API

  # Note: each endpoint is called by the accounts holding each row of the rights tables, on an application they may
  # change and on one they may not.
  # - superadmin is the SUPER_ADMIN, declared by LINID_SUPER_ADMIN_SUB; the rls-* accounts hold only one global role;
  #   rls-application-manager manages Intranet; user1 and norole are accounts without any global role.
  # - An application, a rule, an application role or a manager the caller cannot read answers 404; an update or a
  #   deletion that the caller cannot make matches no row and answers 403, as a creation that the database rejects.
  # - The applications administrators and auditors read no account but their own. The applications administrators and
  #   the managers still reach any account, as they may search accounts: in scenario 501, rls-applications-admin names
  #   user1 manager, and rls-application-manager gets 403, not 404, as it does not manage the application.
  # superadmin creates the applications that the scenarios change, names their manager, gives computed rights on them
  # to user1 in SQL, and deletes them. In scenarios 104 to 106, 501 and 503, rls-application-manager also has computed
  # rights on the application, which it reads when it does not manage it.

  ################## Read ##################
  ## 101 Should return <total> application when <caller> searches an application by code
  ## 102 Should return <status> when <caller> reads <application>
  ## 103 Should return <status> when <caller> reads an application <rights>
  ## 104 Should return <total> rules when <caller> lists the rules of an application managed by <manager>
  ## 105 Should return <total> application roles when <caller> lists the roles of an application managed by <manager>
  ## 106 Should return <total> managers when <caller> lists the managers of an application managed by <manager>

  ################## Applications ##################
  ## 201 Should let <caller> create an application
  ## 202 Should return 403 when <caller> creates an application
  ## 203 Should return <status> when <caller> updates an application managed by <manager>
  ## 204 Should return <status> when <caller> deletes an application managed by <manager>
  ## 205 Should delete the rules, application roles and computed rights of an application deleted by rls-applications-admin
  ## 206 Should return <status> when <caller> deploys <application>
  ## 207 Should return <status> when <caller> recomputes the rights of an application not deployed yet, managed by <manager>

  ################## Rules ##################
  ## 301 Should return <status> when <caller> creates a rule of an application managed by <manager>
  ## 302 Should return <status> when <caller> updates a rule of an application managed by <manager>
  ## 303 Should return <status> when <caller> deletes a rule of an application managed by <manager>

  ################## Application roles ##################
  ## 401 Should return <status> when <caller> creates a role of an application managed by <manager>
  ## 402 Should return <status> when <caller> updates a role of an application managed by <manager>
  ## 403 Should return <status> when <caller> deletes a role of an application managed by <manager>

  ################## Managers ##################
  ## 501 Should return <status> when <caller> names <account> manager of an application
  ## 502 Should return <status> when <caller> removes the manager of an application
  ## 503 Should return <status> when <caller> removes user1 from the managers of an application managed by <manager>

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

  Scenario Outline: 101 - Should return <total> application when <caller> searches an application by code
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/applications?code=intranet' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '<total>'

    Examples:
      | caller                   | total |
      | superadmin               | 1     |
      | rls-applications-admin   | 1     |
      | rls-applications-auditor | 1     |
      | rls-application-manager  | 1     |
      | norole                   | 0     |

  Scenario Outline: 102 - Should return <status> when <caller> reads <application>
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/<id>' with method 'GET'
    Then  I expect status code is <status>

    Examples:
      | caller                   | application          | id                                   | status |
      | superadmin               | Development platform | 00000000-0000-4000-8000-00000000e002 | 200    |
      | rls-applications-admin   | Development platform | 00000000-0000-4000-8000-00000000e002 | 200    |
      | rls-applications-auditor | Development platform | 00000000-0000-4000-8000-00000000e002 | 200    |
      | rls-application-manager  | Intranet             | 00000000-0000-4000-8000-00000000e001 | 200    |
      | rls-application-manager  | Development platform | 00000000-0000-4000-8000-00000000e002 | 404    |
      | norole                   | Development platform | 00000000-0000-4000-8000-00000000e002 | 404    |

  Scenario Outline: 103 - Should return <status> when <caller> reads an application <rights>
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-103-<caller>-with",
        "name": "Rls application",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'withRightsId' as '{{response.body.id}}' in context
    When I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a002', '{{ctx.withRightsId}}', true, '{}', 'rls', 'rls', 'rls', 'rls', 0, '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a002') RETURNING cpr_id"
    Then I expect 1 database results
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-103-<caller>-without",
        "name": "Rls application",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'withoutRightsId' as '{{response.body.id}}' in context

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ ctx["<appId>"] }}' with method 'GET'
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.withRightsId}}' with method 'DELETE'
    Then  I expect status code is 204
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.withoutRightsId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                  | rights                                  | appId           | status |
      | rls-accounts-admin      | on which user1 has computed rights      | withRightsId    | 200    |
      | rls-accounts-admin      | on which no account has computed rights | withoutRightsId | 404    |
      | rls-accounts-auditor    | on which user1 has computed rights      | withRightsId    | 200    |
      | rls-accounts-auditor    | on which no account has computed rights | withoutRightsId | 404    |
      | user1                   | on which they have computed rights      | withRightsId    | 200    |
      | user1                   | on which they have no computed rights   | withoutRightsId | 404    |
      | norole                  | on which user1 has computed rights      | withRightsId    | 404    |
      | rls-application-manager | on which user1 has computed rights      | withRightsId    | 404    |

  Scenario Outline: 104 - Should return <total> rules when <caller> lists the rules of an application managed by <manager>
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-104-<caller>",
        "name": "Rls application",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'appId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/rules' with method 'POST' with body:
      """
      {
        "code": "RLS_104",
        "description": "Rule of the row-level security scenarios",
        "priority": 1,
        "script": "signals contains \"allow\" if input.email == \"user1@example.com\"",
        "disabled": false
      }
      """
    Then I expect status code is 201
    And  I store 'ruleId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ ctx["<managerId>"] }}"
      }
      """
    Then I expect status code is 201
    When I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a002', '{{ctx.appId}}', true, '{}', 'rls', 'rls', 'rls', 'rls', 0, '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a002') RETURNING cpr_id"
    Then I expect 1 database results
    When I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000c00e', '{{ctx.appId}}', true, '{}', 'rls', 'rls', 'rls', 'rls', 0, '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a002') RETURNING cpr_id"
    Then I expect 1 database results

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/rules' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '<total>'

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                   | manager                 | managerId            | total |
      | superadmin               | rls-application-manager | applicationManagerId | 1     |
      | rls-applications-admin   | rls-application-manager | applicationManagerId | 1     |
      | rls-applications-auditor | rls-application-manager | applicationManagerId | 1     |
      | rls-application-manager  | rls-application-manager | applicationManagerId | 1     |
      | rls-application-manager  | norole                  | noroleId             | 0     |
      | rls-accounts-admin       | rls-application-manager | applicationManagerId | 0     |
      | rls-accounts-auditor     | rls-application-manager | applicationManagerId | 0     |
      | user1                    | rls-application-manager | applicationManagerId | 0     |

  Scenario Outline: 105 - Should return <total> application roles when <caller> lists the roles of an application managed by <manager>
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-105-<caller>",
        "name": "Rls application",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'appId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/roles' with method 'POST' with body:
      """
      {
        "name": "rls-105",
        "description": "Role of the row-level security scenarios"
      }
      """
    Then I expect status code is 201
    And  I store 'applicationRoleId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ ctx["<managerId>"] }}"
      }
      """
    Then I expect status code is 201
    When I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a002', '{{ctx.appId}}', true, '{}', 'rls', 'rls', 'rls', 'rls', 0, '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a002') RETURNING cpr_id"
    Then I expect 1 database results
    When I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000c00e', '{{ctx.appId}}', true, '{}', 'rls', 'rls', 'rls', 'rls', 0, '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a002') RETURNING cpr_id"
    Then I expect 1 database results

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/roles' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '<total>'

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                   | manager                 | managerId            | total |
      | superadmin               | rls-application-manager | applicationManagerId | 1     |
      | rls-applications-admin   | rls-application-manager | applicationManagerId | 1     |
      | rls-applications-auditor | rls-application-manager | applicationManagerId | 1     |
      | rls-application-manager  | rls-application-manager | applicationManagerId | 1     |
      | rls-application-manager  | norole                  | noroleId             | 0     |
      | rls-accounts-admin       | rls-application-manager | applicationManagerId | 0     |
      | rls-accounts-auditor     | rls-application-manager | applicationManagerId | 0     |
      | user1                    | rls-application-manager | applicationManagerId | 0     |

  Scenario Outline: 106 - Should return <total> managers when <caller> lists the managers of an application managed by <manager>
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-106-<caller>",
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
    When I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000c00e', '{{ctx.appId}}', true, '{}', 'rls', 'rls', 'rls', 'rls', 0, '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a002') RETURNING cpr_id"
    Then I expect 1 database results

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/managers' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '<total>'

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                   | manager                 | managerId            | total |
      | superadmin               | rls-application-manager | applicationManagerId | 1     |
      | rls-applications-admin   | rls-application-manager | applicationManagerId | 1     |
      | rls-applications-auditor | rls-application-manager | applicationManagerId | 1     |
      | rls-application-manager  | rls-application-manager | applicationManagerId | 1     |
      | rls-application-manager  | norole                  | noroleId             | 0     |
      | rls-accounts-admin       | rls-application-manager | applicationManagerId | 0     |
      | rls-accounts-auditor     | rls-application-manager | applicationManagerId | 0     |
      | user1                    | rls-application-manager | applicationManagerId | 0     |

  ######################################################################
  ################## Applications ######################################
  ######################################################################

  Scenario Outline: 201 - Should let <caller> create an application
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-201-<caller>",
        "name": "Rls application",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then  I expect status code is 201
    And   I store 'appId' as '{{response.body.id}}' in context

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                 |
      | superadmin             |
      | rls-applications-admin |

  Scenario Outline: 202 - Should return 403 when <caller> creates an application
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-202-<caller>",
        "name": "Rls application",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then  I expect status code is 403
    And   I expect '{{response.body.errorKey}}' is 'error.access.denied'

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications?code=rls-202-<caller>' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '0'

    Examples:
      | caller                   |
      | rls-applications-auditor |
      | rls-application-manager  |
      | rls-accounts-admin       |
      | rls-accounts-auditor     |
      | user1                    |

  Scenario Outline: 203 - Should return <status> when <caller> updates an application managed by <manager>
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-203-<caller>",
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
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'PUT' with body:
      """
      {
        "code": "rls-203-<caller>",
        "name": "Rls application updated",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                   | manager                 | managerId            | status |
      | superadmin               | rls-application-manager | applicationManagerId | 200    |
      | rls-applications-admin   | rls-application-manager | applicationManagerId | 200    |
      | rls-applications-auditor | rls-application-manager | applicationManagerId | 403    |
      | rls-application-manager  | rls-application-manager | applicationManagerId | 200    |
      | rls-application-manager  | norole                  | noroleId             | 404    |
      | rls-accounts-admin       | rls-application-manager | applicationManagerId | 403    |
      | rls-accounts-auditor     | rls-application-manager | applicationManagerId | 403    |
      | user1                    | rls-application-manager | applicationManagerId | 403    |

  Scenario Outline: 204 - Should return <status> when <caller> deletes an application managed by <manager>
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-204-<caller>",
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
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is <cleanup>

    Examples:
      | caller                   | manager                 | managerId            | status | cleanup |
      | superadmin               | rls-application-manager | applicationManagerId | 204    | 404     |
      | rls-applications-admin   | rls-application-manager | applicationManagerId | 204    | 404     |
      | rls-applications-auditor | rls-application-manager | applicationManagerId | 403    | 204     |
      | rls-application-manager  | rls-application-manager | applicationManagerId | 403    | 204     |
      | rls-application-manager  | norole                  | noroleId             | 404    | 204     |
      | rls-accounts-admin       | rls-application-manager | applicationManagerId | 403    | 204     |
      | rls-accounts-auditor     | rls-application-manager | applicationManagerId | 403    | 204     |
      | user1                    | rls-application-manager | applicationManagerId | 403    | 204     |

  Scenario: 205 - Should delete the rules, application roles and computed rights of an application deleted by rls-applications-admin
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-205",
        "name": "Rls application",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'appId' as '{{response.body.id}}' in context
    When I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a002', '{{ctx.appId}}', true, '{}', 'rls', 'rls', 'rls', 'rls', 0, '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a002') RETURNING cpr_id"
    Then I expect 1 database results
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/rules' with method 'POST' with body:
      """
      {
        "code": "RLS_205",
        "description": "Rule of the row-level security scenarios",
        "priority": 1,
        "script": "signals contains \"allow\" if input.email == \"user1@example.com\"",
        "disabled": false
      }
      """
    Then I expect status code is 201
    And  I store 'ruleId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/roles' with method 'POST' with body:
      """
      {
        "name": "rls-205",
        "description": "Role of the row-level security scenarios"
      }
      """
    Then I expect status code is 201
    And  I store 'applicationRoleId' as '{{response.body.id}}' in context

    Given I set http header 'Authorization' with 'Bearer {{ ctx["rls-applications-admin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is 204

    When I execute sql request "SELECT aru_id FROM application_rules WHERE app_id = $1 UNION ALL SELECT aro_id FROM application_roles WHERE app_id = $1 UNION ALL SELECT cpr_id FROM computed_rights WHERE app_id = $1" with values:
      """
      [
        "{{ctx.appId}}"
      ]
      """
    Then I expect 0 database results

  Scenario Outline: 206 - Should return <status> when <caller> deploys <application>
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/<id>/deploy?force=true' with method 'POST'
    Then  I expect status code is <status>

    Examples:
      | caller                   | application          | id                                   | status |
      | superadmin               | Intranet             | 00000000-0000-4000-8000-00000000e001 | 200    |
      | rls-applications-admin   | Intranet             | 00000000-0000-4000-8000-00000000e001 | 200    |
      | rls-application-manager  | Intranet             | 00000000-0000-4000-8000-00000000e001 | 200    |
      | rls-application-manager  | Development platform | 00000000-0000-4000-8000-00000000e002 | 404    |
      | rls-applications-auditor | Intranet             | 00000000-0000-4000-8000-00000000e001 | 403    |
      | norole                   | Intranet             | 00000000-0000-4000-8000-00000000e001 | 404    |

  Scenario Outline: 207 - Should return <status> when <caller> recomputes the rights of an application not deployed yet, managed by <manager>
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-207-<caller>",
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
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/recompute-rights' with method 'POST'
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                   | manager                 | managerId            | status |
      | superadmin               | rls-application-manager | applicationManagerId | 400    |
      | rls-applications-admin   | rls-application-manager | applicationManagerId | 400    |
      | rls-application-manager  | rls-application-manager | applicationManagerId | 400    |
      | rls-application-manager  | norole                  | noroleId             | 404    |
      | rls-applications-auditor | rls-application-manager | applicationManagerId | 403    |
      | rls-accounts-admin       | rls-application-manager | applicationManagerId | 403    |
      | rls-accounts-auditor     | rls-application-manager | applicationManagerId | 403    |
      | user1                    | rls-application-manager | applicationManagerId | 403    |
      | norole                   | rls-application-manager | applicationManagerId | 404    |

  ######################################################################
  ################## Rules #############################################
  ######################################################################

  Scenario Outline: 301 - Should return <status> when <caller> creates a rule of an application managed by <manager>
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-301-<caller>",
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
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/rules' with method 'POST' with body:
      """
      {
        "code": "RLS_301",
        "description": "Rule of the row-level security scenarios",
        "priority": 1,
        "script": "signals contains \"allow\" if input.email == \"user1@example.com\"",
        "disabled": false
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                   | manager                 | managerId            | status |
      | superadmin               | rls-application-manager | applicationManagerId | 201    |
      | rls-applications-admin   | rls-application-manager | applicationManagerId | 403    |
      | rls-applications-auditor | rls-application-manager | applicationManagerId | 403    |
      | rls-application-manager  | rls-application-manager | applicationManagerId | 201    |
      | rls-application-manager  | norole                  | noroleId             | 404    |
      | rls-accounts-admin       | rls-application-manager | applicationManagerId | 403    |
      | rls-accounts-auditor     | rls-application-manager | applicationManagerId | 403    |
      | user1                    | rls-application-manager | applicationManagerId | 403    |

  Scenario Outline: 302 - Should return <status> when <caller> updates a rule of an application managed by <manager>
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-302-<caller>",
        "name": "Rls application",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'appId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/rules' with method 'POST' with body:
      """
      {
        "code": "RLS_302",
        "description": "Rule of the row-level security scenarios",
        "priority": 1,
        "script": "signals contains \"allow\" if input.email == \"user1@example.com\"",
        "disabled": false
      }
      """
    Then I expect status code is 201
    And  I store 'ruleId' as '{{response.body.id}}' in context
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
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/rules/{{ctx.ruleId}}' with method 'PUT' with body:
      """
      {
        "code": "RLS_UPDATED",
        "description": "Rule of the row-level security scenarios",
        "priority": 2,
        "script": "signals contains \"allow\" if input.email == \"user1@example.com\"",
        "disabled": false
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                   | manager                 | managerId            | status |
      | superadmin               | rls-application-manager | applicationManagerId | 200    |
      | rls-applications-admin   | rls-application-manager | applicationManagerId | 403    |
      | rls-applications-auditor | rls-application-manager | applicationManagerId | 403    |
      | rls-application-manager  | rls-application-manager | applicationManagerId | 200    |
      | rls-application-manager  | norole                  | noroleId             | 404    |
      | rls-accounts-admin       | rls-application-manager | applicationManagerId | 404    |
      | rls-accounts-auditor     | rls-application-manager | applicationManagerId | 404    |
      | user1                    | rls-application-manager | applicationManagerId | 404    |

  Scenario Outline: 303 - Should return <status> when <caller> deletes a rule of an application managed by <manager>
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-303-<caller>",
        "name": "Rls application",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'appId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/rules' with method 'POST' with body:
      """
      {
        "code": "RLS_303",
        "description": "Rule of the row-level security scenarios",
        "priority": 1,
        "script": "signals contains \"allow\" if input.email == \"user1@example.com\"",
        "disabled": false
      }
      """
    Then I expect status code is 201
    And  I store 'ruleId' as '{{response.body.id}}' in context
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
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/rules/{{ctx.ruleId}}' with method 'DELETE'
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                   | manager                 | managerId            | status |
      | superadmin               | rls-application-manager | applicationManagerId | 204    |
      | rls-applications-admin   | rls-application-manager | applicationManagerId | 403    |
      | rls-applications-auditor | rls-application-manager | applicationManagerId | 403    |
      | rls-application-manager  | rls-application-manager | applicationManagerId | 204    |
      | rls-application-manager  | norole                  | noroleId             | 404    |
      | rls-accounts-admin       | rls-application-manager | applicationManagerId | 404    |
      | rls-accounts-auditor     | rls-application-manager | applicationManagerId | 404    |
      | user1                    | rls-application-manager | applicationManagerId | 404    |

  ######################################################################
  ################## Application roles #################################
  ######################################################################

  Scenario Outline: 401 - Should return <status> when <caller> creates a role of an application managed by <manager>
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-401-<caller>",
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
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/roles' with method 'POST' with body:
      """
      {
        "name": "rls-401",
        "description": "Role of the row-level security scenarios"
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                   | manager                 | managerId            | status |
      | superadmin               | rls-application-manager | applicationManagerId | 201    |
      | rls-applications-admin   | rls-application-manager | applicationManagerId | 403    |
      | rls-applications-auditor | rls-application-manager | applicationManagerId | 403    |
      | rls-application-manager  | rls-application-manager | applicationManagerId | 201    |
      | rls-application-manager  | norole                  | noroleId             | 404    |
      | rls-accounts-admin       | rls-application-manager | applicationManagerId | 403    |
      | rls-accounts-auditor     | rls-application-manager | applicationManagerId | 403    |
      | user1                    | rls-application-manager | applicationManagerId | 403    |

  Scenario Outline: 402 - Should return <status> when <caller> updates a role of an application managed by <manager>
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-402-<caller>",
        "name": "Rls application",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'appId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/roles' with method 'POST' with body:
      """
      {
        "name": "rls-402",
        "description": "Role of the row-level security scenarios"
      }
      """
    Then I expect status code is 201
    And  I store 'applicationRoleId' as '{{response.body.id}}' in context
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
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/roles/{{ctx.applicationRoleId}}' with method 'PUT' with body:
      """
      {
        "name": "rls-updated",
        "description": "Role of the row-level security scenarios"
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                   | manager                 | managerId            | status |
      | superadmin               | rls-application-manager | applicationManagerId | 200    |
      | rls-applications-admin   | rls-application-manager | applicationManagerId | 403    |
      | rls-applications-auditor | rls-application-manager | applicationManagerId | 403    |
      | rls-application-manager  | rls-application-manager | applicationManagerId | 200    |
      | rls-application-manager  | norole                  | noroleId             | 404    |
      | rls-accounts-admin       | rls-application-manager | applicationManagerId | 404    |
      | rls-accounts-auditor     | rls-application-manager | applicationManagerId | 404    |
      | user1                    | rls-application-manager | applicationManagerId | 404    |

  Scenario Outline: 403 - Should return <status> when <caller> deletes a role of an application managed by <manager>
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-403-<caller>",
        "name": "Rls application",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'appId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/roles' with method 'POST' with body:
      """
      {
        "name": "rls-403",
        "description": "Role of the row-level security scenarios"
      }
      """
    Then I expect status code is 201
    And  I store 'applicationRoleId' as '{{response.body.id}}' in context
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
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/roles/{{ctx.applicationRoleId}}' with method 'DELETE'
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                   | manager                 | managerId            | status |
      | superadmin               | rls-application-manager | applicationManagerId | 204    |
      | rls-applications-admin   | rls-application-manager | applicationManagerId | 403    |
      | rls-applications-auditor | rls-application-manager | applicationManagerId | 403    |
      | rls-application-manager  | rls-application-manager | applicationManagerId | 204    |
      | rls-application-manager  | norole                  | noroleId             | 404    |
      | rls-accounts-admin       | rls-application-manager | applicationManagerId | 404    |
      | rls-accounts-auditor     | rls-application-manager | applicationManagerId | 404    |
      | user1                    | rls-application-manager | applicationManagerId | 404    |

  ######################################################################
  ################## Managers ##########################################
  ######################################################################

  Scenario Outline: 501 - Should return <status> when <caller> names <account> manager of an application
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-501-<caller>",
        "name": "Rls application",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'appId' as '{{response.body.id}}' in context
    When I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a002', '{{ctx.appId}}', true, '{}', 'rls', 'rls', 'rls', 'rls', 0, '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a002') RETURNING cpr_id"
    Then I expect 1 database results
    When I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000c00e', '{{ctx.appId}}', true, '{}', 'rls', 'rls', 'rls', 'rls', 0, '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a002') RETURNING cpr_id"
    Then I expect 1 database results

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ ctx["<accountId>"] }}"
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                   | account | accountId             | status |
      | superadmin               | user1   | user1Id               | 201    |
      | rls-applications-admin   | itself  | applicationsAdminId   | 201    |
      | rls-applications-admin   | user1   | user1Id               | 201    |
      | rls-applications-auditor | itself  | applicationsAuditorId | 403    |
      | rls-application-manager  | itself  | applicationManagerId  | 403    |
      | rls-application-manager  | user1   | user1Id               | 403    |
      | rls-accounts-admin       | user1   | user1Id               | 403    |
      | user1                    | user1   | user1Id               | 403    |

  Scenario Outline: 502 - Should return <status> when <caller> removes the manager of an application
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-502-<caller>",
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

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/managers/{{ctx.applicationManagerId}}' with method 'DELETE'
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                   | status |
      | superadmin               | 204    |
      | rls-applications-admin   | 204    |
      | rls-applications-auditor | 403    |
      | rls-application-manager  | 204    |
      | rls-accounts-admin       | 404    |
      | user1                    | 404    |

  Scenario Outline: 503 - Should return <status> when <caller> removes user1 from the managers of an application managed by <manager>
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-503-<caller>",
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
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}"
      }
      """
    Then I expect status code is 201
    When I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a002', '{{ctx.appId}}', true, '{}', 'rls', 'rls', 'rls', 'rls', 0, '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a002') RETURNING cpr_id"
    Then I expect 1 database results
    When I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000c00e', '{{ctx.appId}}', true, '{}', 'rls', 'rls', 'rls', 'rls', 0, '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a002') RETURNING cpr_id"
    Then I expect 1 database results

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/managers/{{ctx.user1Id}}' with method 'DELETE'
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                  | manager                 | managerId            | status |
      | rls-application-manager | rls-application-manager | applicationManagerId | 204    |
      | rls-application-manager | norole                  | noroleId             | 404    |
