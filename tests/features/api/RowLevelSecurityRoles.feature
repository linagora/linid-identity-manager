Feature: Test the row-level security of the functional roles through the API

  # Note: each endpoint is called by the accounts holding each row of the rights table, on a role they may change and on
  # one they may not.
  # - superadmin is the SUPER_ADMIN, declared by LINID_SUPER_ADMIN_SUB; the rls-* accounts hold only one global role and
  #   no functional role; rls-ou-manager manages Company B; user1, an account without any global role, holds MANAGER in
  #   Company A and MEMBER in Team Beta; norole holds no role.
  # - A role the caller cannot read answers 404; an update or a deletion that the caller cannot make matches no row and
  #   answers 403, as a creation that the database rejects.
  # superadmin creates the roles that the scenarios change and deletes them. In scenarios 203 to 205, user1 holds the
  # created role in Company B. AUDITOR is held by no account, OPERATOR by user3, MEMBER by user1 and the other users.

  ################## Read ##################
  ## 101 Should return <total> role when <caller> searches a role by code
  ## 102 Should return <status> when <caller> reads <role>

  ################## Write ##################
  ## 201 Should let <caller> create a role
  ## 202 Should return 403 when <caller> creates a role
  ## 203 Should return <status> when <caller> updates a role
  ## 204 Should return <status> when <caller> deletes a role held by no account
  ## 205 Should return <status> when <caller> deletes a role held by an account

  Background:
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=superadmin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'superadmin' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-roles-admin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'rls-roles-admin' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-roles-auditor&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'rls-roles-auditor' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-ou-admin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'rls-ou-admin' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-ou-auditor&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'rls-ou-auditor' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-ou-manager&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'rls-ou-manager' as '{{response.body.access_token}}' in context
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
      grant_type=password&username=rls-groups-admin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'rls-groups-admin' as '{{response.body.access_token}}' in context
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
    And   I store 'companyBId' as '00000000-0000-4000-8000-00000000000b' in context
    And   I store 'user1Id' as '00000000-0000-4000-8000-00000000a002' in context
    And   I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    And   I set http header 'Content-Type' with 'application/json'

  ######################################################################
  ################## Read ##############################################
  ######################################################################

  Scenario Outline: 101 - Should return <total> role when <caller> searches a role by code
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/roles?code=<code>' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '<total>'

    Examples:
      | caller             | code     | total |
      | superadmin         | AUDITOR  | 1     |
      | rls-roles-admin    | AUDITOR  | 1     |
      | rls-roles-auditor  | AUDITOR  | 1     |
      | rls-ou-admin       | AUDITOR  | 1     |
      | rls-ou-auditor     | AUDITOR  | 1     |
      | rls-ou-manager     | AUDITOR  | 1     |
      | rls-accounts-admin | OPERATOR | 1     |
      | rls-accounts-admin | AUDITOR  | 0     |
      | user1              | MANAGER  | 1     |
      | user1              | AUDITOR  | 0     |
      | rls-groups-admin   | MEMBER   | 0     |

  Scenario Outline: 102 - Should return <status> when <caller> reads <role>
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/roles/<id>' with method 'GET'
    Then  I expect status code is <status>

    Examples:
      | caller               | role     | id                                   | status |
      | superadmin           | AUDITOR  | 00000000-0000-4000-8000-00000000b006 | 200    |
      | rls-roles-admin      | AUDITOR  | 00000000-0000-4000-8000-00000000b006 | 200    |
      | rls-roles-auditor    | AUDITOR  | 00000000-0000-4000-8000-00000000b006 | 200    |
      | rls-ou-admin         | AUDITOR  | 00000000-0000-4000-8000-00000000b006 | 200    |
      | rls-ou-auditor       | AUDITOR  | 00000000-0000-4000-8000-00000000b006 | 200    |
      | rls-ou-manager       | AUDITOR  | 00000000-0000-4000-8000-00000000b006 | 200    |
      | rls-accounts-admin   | OPERATOR | 00000000-0000-4000-8000-00000000b003 | 200    |
      | rls-accounts-admin   | AUDITOR  | 00000000-0000-4000-8000-00000000b006 | 404    |
      | rls-accounts-auditor | OPERATOR | 00000000-0000-4000-8000-00000000b003 | 200    |
      | rls-accounts-auditor | AUDITOR  | 00000000-0000-4000-8000-00000000b006 | 404    |
      | user1                | MANAGER  | 00000000-0000-4000-8000-00000000b002 | 200    |
      | user1                | OPERATOR | 00000000-0000-4000-8000-00000000b003 | 404    |
      | rls-groups-admin     | MEMBER   | 00000000-0000-4000-8000-00000000f001 | 404    |
      | norole               | MEMBER   | 00000000-0000-4000-8000-00000000f001 | 404    |

  ######################################################################
  ################## Write #############################################
  ######################################################################

  Scenario Outline: 201 - Should let <caller> create a role
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/roles' with method 'POST' with body:
      """
      {
        "code": "RLS-201-<caller>",
        "name": "Rls role",
        "description": "Role of the row-level security scenarios",
        "extraParameters": {}
      }
      """
    Then  I expect status code is 201
    And   I store 'roleId' as '{{response.body.id}}' in context

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/roles/{{ctx.roleId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller          |
      | superadmin      |
      | rls-roles-admin |

  Scenario Outline: 202 - Should return 403 when <caller> creates a role
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/roles' with method 'POST' with body:
      """
      {
        "code": "RLS-202-<caller>",
        "name": "Rls role",
        "description": "Role of the row-level security scenarios",
        "extraParameters": {}
      }
      """
    Then  I expect status code is 403
    And   I expect '{{response.body.errorKey}}' is 'error.access.denied'

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/roles?code=RLS-202-<caller>' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '0'

    Examples:
      | caller               |
      | rls-roles-auditor    |
      | rls-ou-admin         |
      | rls-ou-auditor       |
      | rls-ou-manager       |
      | rls-accounts-admin   |
      | rls-accounts-auditor |
      | user1                |

  Scenario Outline: 203 - Should return <status> when <caller> updates a role
    When I request '{{env.E2E_API_URL}}/roles' with method 'POST' with body:
      """
      {
        "code": "RLS-203-<caller>",
        "name": "Rls role",
        "description": "Role of the row-level security scenarios",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'roleId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.companyBId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "roleId": "{{ctx.roleId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/roles/{{ctx.roleId}}' with method 'PUT' with body:
      """
      {
        "code": "RLS-203-<caller>",
        "name": "Rls role updated",
        "description": "Role of the row-level security scenarios",
        "extraParameters": {}
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.companyBId}}/accounts/{{ctx.user1Id}}' with method 'DELETE'
    Then  I expect status code is 204
    When  I request '{{env.E2E_API_URL}}/roles/{{ctx.roleId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller               | status |
      | superadmin           | 200    |
      | rls-roles-admin      | 200    |
      | rls-roles-auditor    | 403    |
      | rls-ou-admin         | 403    |
      | rls-ou-auditor       | 403    |
      | rls-ou-manager       | 403    |
      | rls-accounts-admin   | 403    |
      | rls-accounts-auditor | 403    |
      | user1                | 403    |
      | norole               | 404    |

  Scenario Outline: 204 - Should return <status> when <caller> deletes a role held by no account
    When I request '{{env.E2E_API_URL}}/roles' with method 'POST' with body:
      """
      {
        "code": "RLS-204-<caller>",
        "name": "Rls role",
        "description": "Role of the row-level security scenarios",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'roleId' as '{{response.body.id}}' in context

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/roles/{{ctx.roleId}}' with method 'DELETE'
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/roles/{{ctx.roleId}}' with method 'DELETE'
    Then  I expect status code is <cleanup>

    Examples:
      | caller               | status | cleanup |
      | superadmin           | 204    | 404     |
      | rls-roles-admin      | 204    | 404     |
      | rls-roles-auditor    | 403    | 204     |
      | rls-ou-admin         | 403    | 204     |
      | rls-ou-auditor       | 403    | 204     |
      | rls-ou-manager       | 403    | 204     |
      | rls-accounts-admin   | 404    | 204     |
      | rls-accounts-auditor | 404    | 204     |
      | user1                | 404    | 204     |

  Scenario Outline: 205 - Should return <status> when <caller> deletes a role held by an account
    When I request '{{env.E2E_API_URL}}/roles' with method 'POST' with body:
      """
      {
        "code": "RLS-205-<caller>",
        "name": "Rls role",
        "description": "Role of the row-level security scenarios",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'roleId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.companyBId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "roleId": "{{ctx.roleId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/roles/{{ctx.roleId}}' with method 'DELETE'
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.companyBId}}/accounts/{{ctx.user1Id}}' with method 'DELETE'
    Then  I expect status code is 204
    When  I request '{{env.E2E_API_URL}}/roles/{{ctx.roleId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller               | status |
      | superadmin           | 400    |
      | rls-roles-admin      | 400    |
      | rls-accounts-admin   | 403    |
      | rls-accounts-auditor | 403    |
      | user1                | 403    |
