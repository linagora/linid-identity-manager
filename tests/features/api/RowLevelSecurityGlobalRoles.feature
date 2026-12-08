Feature: Test the row-level security of the global roles through the API

  # Note: each endpoint is called by the accounts holding each row of the rights table, on a global role they may change
  # and on one they may not.
  # - superadmin is the SUPER_ADMIN, declared by LINID_SUPER_ADMIN_SUB; the rls-* accounts hold only one global role;
  #   user1 is an account without any global role.
  # - An account the caller cannot read answers 404, as a global role the caller cannot read; a revocation that the
  #   caller cannot make matches no row and answers 403, as a grant that the database rejects.
  # - The administrators managers read every global role, and grant and revoke the roles of any account: they may
  #   search accounts, though the other policies let them read only their own.
  # superadmin grants the roles that the scenarios revoke, and revokes the roles that the scenarios grant.

  ################## Read ##################
  ## 101 Should return <total> global roles when <caller> lists the ACCOUNTS_AUDITOR global roles
  ## 102 Should return <total> global roles when <caller> lists the global roles of <account>

  ################## Write ##################
  ## 201 Should let <caller> grant <role> to <account>
  ## 202 Should return <status> when <caller> grants <role> to <account>
  ## 203 Should return <status> when <caller> revokes ROLES_AUDITOR from <account>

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
      grant_type=password&username=rls-administrators-manager&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'rls-administrators-manager' as '{{response.body.access_token}}' in context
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
    And   I store 'superadminId' as '00000000-0000-4000-8000-00000000a014' in context
    And   I store 'administratorsManagerId' as '00000000-0000-4000-8000-00000000c00b' in context
    And   I store 'accountsAdminId' as '00000000-0000-4000-8000-00000000c001' in context
    And   I store 'accountsAuditorId' as '00000000-0000-4000-8000-00000000c002' in context
    And   I store 'user1Id' as '00000000-0000-4000-8000-00000000a002' in context
    And   I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    And   I set http header 'Content-Type' with 'application/json'

  ######################################################################
  ################## Read ##############################################
  ######################################################################

  Scenario Outline: 101 - Should return <total> global roles when <caller> lists the ACCOUNTS_AUDITOR global roles
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/global-roles?role=ACCOUNTS_AUDITOR' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '<total>'

    Examples:
      | caller               | total |
      | superadmin           | 2     |
      | rls-accounts-auditor | 1     |
      | rls-accounts-admin   | 0     |
      | user1                | 0     |

  Scenario Outline: 102 - Should return <total> global roles when <caller> lists the global roles of <account>
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ ctx["<accountId>"] }}/global-roles' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '<total>'

    Examples:
      | caller                     | account              | accountId               | total |
      | superadmin                 | rls-accounts-auditor | accountsAuditorId       | 1     |
      | rls-administrators-manager | itself               | administratorsManagerId | 1     |
      | rls-accounts-admin         | rls-accounts-auditor | accountsAuditorId       | 0     |
      | rls-accounts-auditor       | itself               | accountsAuditorId       | 1     |
      | user1                      | itself               | user1Id                 | 0     |

  ######################################################################
  ################## Write #############################################
  ######################################################################

  Scenario Outline: 201 - Should let <caller> grant <role> to <account>
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ ctx["<accountId>"] }}/global-roles/<role>' with method 'POST'
    Then  I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ ctx["<accountId>"] }}/global-roles/<role>' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                     | account | accountId               | role           |
      | superadmin                 | user1   | user1Id                 | ROLES_AUDITOR  |
      | rls-administrators-manager | itself  | administratorsManagerId | ROLES_AUDITOR  |
      | rls-administrators-manager | itself  | administratorsManagerId | ACCOUNTS_ADMIN |
      | rls-administrators-manager | user1   | user1Id                 | ROLES_AUDITOR  |

  Scenario Outline: 202 - Should return <status> when <caller> grants <role> to <account>
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ ctx["<accountId>"] }}/global-roles/<role>' with method 'POST'
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ ctx["<accountId>"] }}/global-roles?role=<role>' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '0'

    Examples:
      | caller                     | account | accountId         | role                   | status |
      | rls-accounts-admin         | user1   | user1Id           | ROLES_AUDITOR          | 403    |
      | rls-accounts-admin         | itself  | accountsAdminId   | ADMINISTRATORS_MANAGER | 403    |
      | rls-accounts-auditor       | itself  | accountsAuditorId | ACCOUNTS_ADMIN         | 403    |
      | user1                      | itself  | user1Id           | ADMINISTRATORS_MANAGER | 403    |

  Scenario Outline: 203 - Should return <status> when <caller> revokes ROLES_AUDITOR from <account>
    When I request '{{env.E2E_API_URL}}/accounts/{{ ctx["<accountId>"] }}/global-roles/ROLES_AUDITOR' with method 'POST'
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ ctx["<accountId>"] }}/global-roles/ROLES_AUDITOR' with method 'DELETE'
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ ctx["<accountId>"] }}/global-roles/ROLES_AUDITOR' with method 'DELETE'
    Then  I expect status code is <cleanup>

    Examples:
      | caller                     | account | accountId               | status | cleanup |
      | superadmin                 | user1   | user1Id                 | 204    | 404     |
      | rls-administrators-manager | itself  | administratorsManagerId | 204    | 404     |
      | rls-administrators-manager | user1   | user1Id                 | 204    | 404     |
      | rls-accounts-admin         | user1   | user1Id                 | 404    | 204     |
      | rls-accounts-auditor       | itself  | accountsAuditorId       | 403    | 204     |
      | user1                      | itself  | user1Id                 | 403    | 204     |
