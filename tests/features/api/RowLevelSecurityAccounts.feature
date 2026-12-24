Feature: Test the row-level security of the accounts through the API

  # Note: each endpoint is called by the accounts holding each row of the rights table, on an account they may change
  # and on one they may not.
  # - superadmin is the SUPER_ADMIN, declared by LINID_SUPER_ADMIN_SUB; the rls-* accounts hold only one global role;
  #   rls-ou-manager manages Company B, rls-group-manager manages IT Department; norole holds no role.
  # - An account the caller cannot read answers 404; an update or a deletion that the caller cannot make matches no
  #   row and answers 403.
  # - Protected accounts are the superadmin account and the accounts holding ADMINISTRATORS_MANAGER or a *_ADMIN
  #   global role: only the SUPER_ADMIN changes them.
  # admin creates the accounts that the scenarios change, in Company B unless the examples name another organizational
  # unit, attaches those of scenarios 203 to 208 to IT Department, and superadmin deletes them. Division B1 is a child
  # of Company B. user2 is attached to Company B; user5 to Division B1 and to Team Beta; user3 to Division A1,
  # Developers and All Staff; user4 to Support, under IT Department; user2 and user8 to no group. user9 and user10 are
  # activated. admin attaches superadmin to Company B in scenarios 305 to 307, then detaches it.

  ################## Read ##################
  ## 101 Should return <total> account when <caller> searches an account by email
  ## 102 Should return <status> when <caller> reads <account>
  ## 103 Should return <status> when <caller> lists the organizational units of an account
  ## 104 Should return <status> when <caller> lists the groups of an account
  ## 105 Should return <status> when <caller> recomputes the rights of <account>
  ## 106 Should tell <caller> whether <account> holds an administrator role only when they may update it
  ## 107 Should return <status> when <caller> reads the computed rights of <account>

  ################## Write ##################
  ## 201 Should let <caller> create an account <placement>
  ## 202 Should return 403 when <caller> creates an account <placement>
  ## 203 Should return <status> when <caller> updates an account of <unit>
  ## 204 Should return <status> when <caller> deletes an account
  ## 205 Should return <status> when <caller> suspends an account of <unit>
  ## 206 Should return <status> when <caller> deactivates an account of <unit>
  ## 207 Should return <status> when <caller> reactivates an account of <unit>
  ## 208 Should return <status> when <caller> schedules the activation of an account of <unit>
  ## 209 Should return <status> when <caller> activates <account>

  ################## Protected accounts ##################
  ## 301 Should return <status> when <caller> updates a protected account holding <role>
  ## 302 Should return <status> when <caller> suspends a protected account holding <role>
  ## 303 Should return <status> when <caller> deactivates a protected account holding <role>
  ## 304 Should return <status> when <caller> deletes a protected account holding <role>
  ## 305 Should return <status> when <caller> updates the superadmin account
  ## 306 Should return <status> when <caller> suspends the superadmin account
  ## 307 Should return <status> when <caller> deactivates the superadmin account
  ## 308 Should return 403 when rls-accounts-admin deletes the superadmin account

  ################## Organizational unit manager ##################
  ## 401 Should take the right of rls-ou-manager away once the account is detached from Company B
  ## 402 Should tell rls-ou-manager whether an account holds an administrator role only on the accounts of Company B

  Background:
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=admin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'admin' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=superadmin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'superadmin' as '{{response.body.access_token}}' in context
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
      grant_type=password&username=rls-groups-admin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'rls-groups-admin' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-groups-auditor&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'rls-groups-auditor' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-group-manager&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'rls-group-manager' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=norole&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'norole' as '{{response.body.access_token}}' in context
    And   I store 'companyBId' as '00000000-0000-4000-8000-00000000000b' in context
    And   I store 'user8Id' as '00000000-0000-4000-8000-00000000a009' in context
    And   I store 'superadminId' as '00000000-0000-4000-8000-00000000a014' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.admin}}'
    And   I set http header 'Content-Type' with 'application/json'

  ######################################################################
  ################## Read ##############################################
  ######################################################################

  Scenario Outline: 101 - Should return <total> account when <caller> searches an account by email
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts?email=user8@example.com' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '<total>'

    Examples:
      | caller               | total |
      | superadmin           | 1     |
      | rls-accounts-auditor | 1     |
      | norole               | 0     |

  Scenario Outline: 102 - Should return <status> when <caller> reads <account>
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/<id>' with method 'GET'
    Then  I expect status code is <status>

    Examples:
      | caller               | account | id                                   | status |
      | superadmin           | user8   | 00000000-0000-4000-8000-00000000a009 | 200    |
      | rls-accounts-admin   | user8   | 00000000-0000-4000-8000-00000000a009 | 200    |
      | rls-accounts-auditor | user8   | 00000000-0000-4000-8000-00000000a009 | 200    |
      | rls-ou-admin         | user8   | 00000000-0000-4000-8000-00000000a009 | 200    |
      | rls-ou-auditor       | user8   | 00000000-0000-4000-8000-00000000a009 | 200    |
      | rls-ou-manager       | user5   | 00000000-0000-4000-8000-00000000a006 | 200    |
      | rls-ou-manager       | user3   | 00000000-0000-4000-8000-00000000a004 | 404    |
      | rls-groups-admin     | user3   | 00000000-0000-4000-8000-00000000a004 | 200    |
      | rls-groups-admin     | user8   | 00000000-0000-4000-8000-00000000a009 | 404    |
      | rls-groups-auditor   | user3   | 00000000-0000-4000-8000-00000000a004 | 200    |
      | rls-groups-auditor   | user8   | 00000000-0000-4000-8000-00000000a009 | 404    |
      | rls-group-manager    | user4   | 00000000-0000-4000-8000-00000000a005 | 200    |
      | rls-group-manager    | user2   | 00000000-0000-4000-8000-00000000a003 | 404    |
      | norole               | norole  | 00000000-0000-4000-8000-00000000a013 | 200    |
      | norole               | user8   | 00000000-0000-4000-8000-00000000a009 | 404    |

  Scenario Outline: 103 - Should return <status> when <caller> lists the organizational units of an account
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.user8Id}}/organizational-units' with method 'GET'
    Then  I expect status code is <status>

    Examples:
      | caller               | status |
      | superadmin           | 200    |
      | rls-accounts-auditor | 200    |
      | norole               | 404    |

  Scenario Outline: 104 - Should return <status> when <caller> lists the groups of an account
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.user8Id}}/groups' with method 'GET'
    Then  I expect status code is <status>

    Examples:
      | caller               | status |
      | superadmin           | 200    |
      | rls-accounts-auditor | 200    |
      | norole               | 404    |

  Scenario Outline: 105 - Should return <status> when <caller> recomputes the rights of <account>
    # Only the rights of user2 and user8 are recomputed: user3, user4 and user5 must keep no rights until
    # AccountDetailsPage.feature and ApplicationDetailsPage.feature recompute them
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/<id>/recompute-rights' with method 'POST'
    Then  I expect status code is <status>

    Examples:
      | caller               | account          | id                                   | status |
      | superadmin           | user8            | 00000000-0000-4000-8000-00000000a009 | 202    |
      | rls-accounts-admin   | user8            | 00000000-0000-4000-8000-00000000a009 | 202    |
      | rls-accounts-admin   | rls-groups-admin | 00000000-0000-4000-8000-00000000c005 | 403    |
      | rls-accounts-auditor | user8            | 00000000-0000-4000-8000-00000000a009 | 403    |
      | rls-ou-admin         | user8            | 00000000-0000-4000-8000-00000000a009 | 403    |
      | rls-ou-auditor       | user8            | 00000000-0000-4000-8000-00000000a009 | 403    |
      | rls-ou-manager       | user2            | 00000000-0000-4000-8000-00000000a003 | 202    |
      | rls-ou-manager       | user3            | 00000000-0000-4000-8000-00000000a004 | 404    |
      | rls-groups-admin     | user3            | 00000000-0000-4000-8000-00000000a004 | 403    |
      | rls-groups-auditor   | user3            | 00000000-0000-4000-8000-00000000a004 | 403    |
      | rls-group-manager    | user3            | 00000000-0000-4000-8000-00000000a004 | 403    |
      | norole               | norole           | 00000000-0000-4000-8000-00000000a013 | 403    |
      | norole               | user8            | 00000000-0000-4000-8000-00000000a009 | 404    |

  Scenario Outline: 106 - Should tell <caller> whether <account> holds an administrator role only when they may update it
    # The flag is empty, null, for the callers out of the update scope of the account, such as the auditors
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/<id>' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.hasAdministratorRole}}' is '<flag>'
    When  I request '{{env.E2E_API_URL}}/accounts?id=<id>' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.content[0].id}}' is '<id>'
    And   I expect '{{response.body.content[0].hasAdministratorRole}}' is '<flag>'

    Examples:
      | caller               | account            | id                                   | flag  |
      | superadmin           | rls-accounts-admin | 00000000-0000-4000-8000-00000000c001 | true  |
      | rls-accounts-admin   | rls-ou-admin       | 00000000-0000-4000-8000-00000000c003 | true  |
      | rls-accounts-admin   | user8              | 00000000-0000-4000-8000-00000000a009 | false |
      | rls-accounts-auditor | rls-ou-admin       | 00000000-0000-4000-8000-00000000c003 |       |
      | rls-accounts-auditor | user8              | 00000000-0000-4000-8000-00000000a009 |       |
      | rls-ou-admin         | rls-accounts-admin | 00000000-0000-4000-8000-00000000c001 |       |
      | rls-ou-auditor       | rls-accounts-admin | 00000000-0000-4000-8000-00000000c001 |       |
      | rls-groups-admin     | user3              | 00000000-0000-4000-8000-00000000a004 |       |
      | rls-ou-manager       | user5              | 00000000-0000-4000-8000-00000000a006 | false |
      | norole               | norole             | 00000000-0000-4000-8000-00000000a013 |       |

  Scenario Outline: 107 - Should return <status> when <caller> reads the computed rights of <account>
    # superadmin creates an application and gives the account computed rights on it in SQL; the application, deleted
    # at the end, takes the rights with it. user2 is attached to Company B, managed by rls-ou-manager, and user5 to its
    # child Division B1; the callers reading an account without reading its computed rights get 404 too
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    And   I execute sql request "DELETE FROM applications WHERE code = 'rls-107-<caller>-<account>'"
    And   I set http header 'Authorization' with 'Bearer {{ctx.superadmin}}'
    When  I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "rls-107-<caller>-<account>",
        "name": "Rls application",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then  I expect status code is 201
    And   I store 'appId' as '{{response.body.id}}' in context
    When  I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES ('<id>', '{{ctx.appId}}', true, '{}', 'rls', 'rls', 'rls', 'rls', 0, '<id>', '<id>') RETURNING cpr_id"
    Then  I expect 1 database results

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/<id>/applications?code=rls-107-<caller>-<account>' with method 'GET'
    Then  I expect status code is <status>
    And   I expect '{{response.body.totalElements}}' is '<total>'

    Given I set http header 'Authorization' with 'Bearer {{ctx.superadmin}}'
    When  I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller               | account | id                                   | status | total |
      | superadmin           | user8   | 00000000-0000-4000-8000-00000000a009 | 200    | 1     |
      | rls-accounts-admin   | user8   | 00000000-0000-4000-8000-00000000a009 | 200    | 1     |
      | rls-accounts-auditor | user8   | 00000000-0000-4000-8000-00000000a009 | 200    | 1     |
      | rls-ou-manager       | user2   | 00000000-0000-4000-8000-00000000a003 | 200    | 1     |
      | rls-ou-manager       | user5   | 00000000-0000-4000-8000-00000000a006 | 200    | 1     |
      | rls-ou-manager       | user3   | 00000000-0000-4000-8000-00000000a004 | 404    |       |
      | rls-ou-admin         | user8   | 00000000-0000-4000-8000-00000000a009 | 404    |       |
      | rls-ou-auditor       | user8   | 00000000-0000-4000-8000-00000000a009 | 404    |       |
      | rls-groups-admin     | user3   | 00000000-0000-4000-8000-00000000a004 | 404    |       |
      | rls-groups-auditor   | user3   | 00000000-0000-4000-8000-00000000a004 | 404    |       |
      | rls-group-manager    | user4   | 00000000-0000-4000-8000-00000000a005 | 404    |       |
      | norole               | norole  | 00000000-0000-4000-8000-00000000a013 | 200    | 1     |
      | norole               | user8   | 00000000-0000-4000-8000-00000000a009 | 404    |       |

  ######################################################################
  ################## Write #############################################
  ######################################################################

  Scenario Outline: 201 - Should let <caller> create an account <placement>
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts' with method 'POST' with body:
      """
      {
        "externalId": "rls-201-<caller>",
        "lastname": "Rls",
        "firstname": "Create",
        "email": "rls-201-<caller>@example.com",
        "validityPeriod": {
          "start": "2080-01-01T00:00:00Z",
          "end": null
        },
        "organizationalUnit": <unitId>,
        "roleId": <roleId>,
        "extraParameters": {}
      }
      """
    Then  I expect status code is 201
    And   I store 'accountId' as '{{response.body.id}}' in context

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller             | placement                   | unitId                                 | roleId                                 |
      | superadmin         | in Company B                | "00000000-0000-4000-8000-00000000000b" | "00000000-0000-4000-8000-00000000f001" |
      | rls-accounts-admin | in Company B                | "00000000-0000-4000-8000-00000000000b" | "00000000-0000-4000-8000-00000000f001" |
      | rls-accounts-admin | without organizational unit | null                                   | null                                   |

  Scenario Outline: 202 - Should return 403 when <caller> creates an account <placement>
    # The policy accounts_insert rejects the new account in the database, which creates nothing
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts' with method 'POST' with body:
      """
      {
        "externalId": "rls-202-<caller>",
        "lastname": "Rls",
        "firstname": "Create",
        "email": "rls-202-<caller>@example.com",
        "validityPeriod": {
          "start": "2080-01-01T00:00:00Z",
          "end": null
        },
        "organizationalUnit": <unitId>,
        "roleId": <roleId>,
        "extraParameters": {}
      }
      """
    Then  I expect status code is 403
    And   I expect '{{response.body.errorKey}}' is 'error.access.denied'

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts?email=rls-202-<caller>@example.com' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '0'

    Examples:
      | caller               | placement                   | unitId                                 | roleId                                 |
      | rls-ou-manager       | in Company B                | "00000000-0000-4000-8000-00000000000b" | "00000000-0000-4000-8000-00000000f001" |
      | rls-ou-manager       | without organizational unit | null                                   | null                                   |
      | rls-accounts-auditor | in Company B                | "00000000-0000-4000-8000-00000000000b" | "00000000-0000-4000-8000-00000000f001" |
      | rls-accounts-auditor | without organizational unit | null                                   | null                                   |

  Scenario Outline: 203 - Should return <status> when <caller> updates an account of <unit>
    When I request '{{env.E2E_API_URL}}/accounts' with method 'POST' with body:
      """
      {
        "externalId": "rls-203-<caller>",
        "lastname": "Rls",
        "firstname": "Update",
        "email": "rls-203-<caller>@example.com",
        "validityPeriod": {
          "start": "2080-01-01T00:00:00Z",
          "end": null
        },
        "organizationalUnit": "<unitId>",
        "roleId": "00000000-0000-4000-8000-00000000f001",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'accountId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups/00000000-0000-4000-8000-000000009002/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.accountId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'PUT' with body:
      """
      {
        "lastname": "Rls",
        "firstname": "Updated",
        "email": "rls-203-<caller>-updated@example.com"
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller               | unit        | unitId                               | status |
      | superadmin           | Company B   | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-accounts-admin   | Company B   | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-ou-manager       | Company B   | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-ou-manager       | Division B1 | 00000000-0000-4000-8000-00000000000e | 200    |
      | rls-ou-manager       | Company A   | 00000000-0000-4000-8000-00000000000a | 404    |
      | rls-accounts-auditor | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-ou-admin         | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-ou-auditor       | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-groups-admin     | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-groups-auditor   | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-group-manager    | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | norole               | Company B   | 00000000-0000-4000-8000-00000000000b | 404    |

  Scenario Outline: 204 - Should return <status> when <caller> deletes an account
    When I request '{{env.E2E_API_URL}}/accounts' with method 'POST' with body:
      """
      {
        "externalId": "rls-204-<caller>",
        "lastname": "Rls",
        "firstname": "Delete",
        "email": "rls-204-<caller>@example.com",
        "validityPeriod": {
          "start": "2080-01-01T00:00:00Z",
          "end": null
        },
        "organizationalUnit": "{{ctx.companyBId}}",
        "roleId": "00000000-0000-4000-8000-00000000f001",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'accountId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups/00000000-0000-4000-8000-000000009002/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.accountId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'DELETE'
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'DELETE'
    Then  I expect status code is <cleanup>

    Examples:
      | caller               | status | cleanup |
      | superadmin           | 204    | 404     |
      | rls-accounts-admin   | 204    | 404     |
      | rls-ou-manager       | 403    | 204     |
      | rls-accounts-auditor | 403    | 204     |
      | rls-ou-admin         | 403    | 204     |
      | rls-ou-auditor       | 403    | 204     |
      | rls-groups-admin     | 403    | 204     |
      | rls-groups-auditor   | 403    | 204     |
      | rls-group-manager    | 403    | 204     |
      | norole               | 404    | 204     |

  Scenario Outline: 205 - Should return <status> when <caller> suspends an account of <unit>
    When I request '{{env.E2E_API_URL}}/accounts' with method 'POST' with body:
      """
      {
        "externalId": "rls-205-<caller>",
        "lastname": "Rls",
        "firstname": "Suspend",
        "email": "rls-205-<caller>@example.com",
        "validityPeriod": {
          "start": "2080-01-01T00:00:00Z",
          "end": null
        },
        "organizationalUnit": "<unitId>",
        "roleId": "00000000-0000-4000-8000-00000000f001",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'accountId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups/00000000-0000-4000-8000-000000009002/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.accountId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/lifecycle/suspend' with method 'PUT' with body:
      """
      {
        "suspensionPeriod": {
          "start": "2090-01-01T00:00:00Z",
          "end": null
        },
        "reason": "Suspension Reason A",
        "subreason": "Suspension Sub-reason A.1"
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller               | unit        | unitId                               | status |
      | superadmin           | Company B   | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-accounts-admin   | Company B   | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-ou-manager       | Company B   | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-ou-manager       | Division B1 | 00000000-0000-4000-8000-00000000000e | 200    |
      | rls-ou-manager       | Company A   | 00000000-0000-4000-8000-00000000000a | 404    |
      | rls-accounts-auditor | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-ou-admin         | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-ou-auditor       | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-groups-admin     | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-groups-auditor   | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-group-manager    | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | norole               | Company B   | 00000000-0000-4000-8000-00000000000b | 404    |

  Scenario Outline: 206 - Should return <status> when <caller> deactivates an account of <unit>
    When I request '{{env.E2E_API_URL}}/accounts' with method 'POST' with body:
      """
      {
        "externalId": "rls-206-<caller>",
        "lastname": "Rls",
        "firstname": "Deactivate",
        "email": "rls-206-<caller>@example.com",
        "validityPeriod": {
          "start": "2080-01-01T00:00:00Z",
          "end": null
        },
        "organizationalUnit": "<unitId>",
        "roleId": "00000000-0000-4000-8000-00000000f001",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'accountId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups/00000000-0000-4000-8000-000000009002/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.accountId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/lifecycle/deactivate' with method 'PUT' with body:
      """
      {
        "deactivationAt": "2099-01-01T00:00:00Z",
        "reason": "Deactivation Reason A",
        "subreason": "Deactivation Sub-reason A.1"
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller               | unit        | unitId                               | status |
      | superadmin           | Company B   | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-accounts-admin   | Company B   | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-ou-manager       | Company B   | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-ou-manager       | Division B1 | 00000000-0000-4000-8000-00000000000e | 200    |
      | rls-ou-manager       | Company A   | 00000000-0000-4000-8000-00000000000a | 404    |
      | rls-accounts-auditor | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-ou-admin         | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-ou-auditor       | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-groups-admin     | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-groups-auditor   | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-group-manager    | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | norole               | Company B   | 00000000-0000-4000-8000-00000000000b | 404    |

  Scenario Outline: 207 - Should return <status> when <caller> reactivates an account of <unit>
    When I request '{{env.E2E_API_URL}}/accounts' with method 'POST' with body:
      """
      {
        "externalId": "rls-207-<caller>",
        "lastname": "Rls",
        "firstname": "Reactivate",
        "email": "rls-207-<caller>@example.com",
        "validityPeriod": {
          "start": "2080-01-01T00:00:00Z",
          "end": null
        },
        "organizationalUnit": "<unitId>",
        "roleId": "00000000-0000-4000-8000-00000000f001",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'accountId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups/00000000-0000-4000-8000-000000009002/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.accountId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/lifecycle/suspend' with method 'PUT' with body:
      """
      {
        "suspensionPeriod": {
          "start": "2090-01-01T00:00:00Z",
          "end": null
        },
        "reason": "Suspension Reason A",
        "subreason": "Suspension Sub-reason A.1"
      }
      """
    Then I expect status code is 200

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/lifecycle/reactivate' with method 'PUT' with body:
      """
      {
        "comment": "Investigation closed"
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller               | unit        | unitId                               | status |
      | superadmin           | Company B   | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-accounts-admin   | Company B   | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-ou-manager       | Company B   | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-ou-manager       | Division B1 | 00000000-0000-4000-8000-00000000000e | 200    |
      | rls-ou-manager       | Company A   | 00000000-0000-4000-8000-00000000000a | 404    |
      | rls-accounts-auditor | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-ou-admin         | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-ou-auditor       | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-groups-admin     | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-groups-auditor   | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-group-manager    | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | norole               | Company B   | 00000000-0000-4000-8000-00000000000b | 404    |

  Scenario Outline: 208 - Should return <status> when <caller> schedules the activation of an account of <unit>
    When I request '{{env.E2E_API_URL}}/accounts' with method 'POST' with body:
      """
      {
        "externalId": "rls-208-<caller>",
        "lastname": "Rls",
        "firstname": "Schedule",
        "email": "rls-208-<caller>@example.com",
        "validityPeriod": {
          "start": "2080-01-01T00:00:00Z",
          "end": null
        },
        "organizationalUnit": "<unitId>",
        "roleId": "00000000-0000-4000-8000-00000000f001",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'accountId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups/00000000-0000-4000-8000-000000009002/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.accountId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/lifecycle/schedule-activation' with method 'PUT' with body:
      """
      {
        "validityStart": "2090-01-01T00:00:00Z"
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller               | unit        | unitId                               | status |
      | superadmin           | Company B   | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-accounts-admin   | Company B   | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-ou-manager       | Company B   | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-ou-manager       | Division B1 | 00000000-0000-4000-8000-00000000000e | 200    |
      | rls-ou-manager       | Company A   | 00000000-0000-4000-8000-00000000000a | 404    |
      | rls-accounts-auditor | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-ou-admin         | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-ou-auditor       | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-groups-admin     | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-groups-auditor   | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-group-manager    | Company B   | 00000000-0000-4000-8000-00000000000b | 403    |
      | norole               | Company B   | 00000000-0000-4000-8000-00000000000b | 404    |

  Scenario Outline: 209 - Should return <status> when <caller> activates <account>
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/<id>/lifecycle/activate' with method 'PUT' with body:
      """
      {
        "activationAt": "2025-06-01T00:00:00Z"
      }
      """
    Then  I expect status code is <status>

    Examples:
      | caller               | account | id                                   | status |
      | superadmin           | user9   | 00000000-0000-4000-8000-00000000a010 | 200    |
      | rls-accounts-admin   | user10  | 00000000-0000-4000-8000-00000000a011 | 200    |
      | rls-accounts-auditor | user6   | 00000000-0000-4000-8000-00000000a007 | 403    |
      | norole               | user6   | 00000000-0000-4000-8000-00000000a007 | 404    |
  ######################################################################
  ################## Protected accounts ################################
  ######################################################################

  Scenario Outline: 301 - Should return <status> when <caller> updates a protected account holding <role>
    When I request '{{env.E2E_API_URL}}/accounts' with method 'POST' with body:
      """
      {
        "externalId": "rls-301-<caller>-<role>",
        "lastname": "Rls",
        "firstname": "Protected",
        "email": "rls-301-<caller>-<role>@example.com",
        "validityPeriod": {
          "start": "2080-01-01T00:00:00Z",
          "end": null
        },
        "organizationalUnit": "{{ctx.companyBId}}",
        "roleId": "00000000-0000-4000-8000-00000000f001",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'accountId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/global-roles/<role>' with method 'POST'
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'PUT' with body:
      """
      {
        "lastname": "Rls",
        "firstname": "Updated",
        "email": "rls-301-<caller>-<role>-updated@example.com"
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller             | role                   | status |
      | superadmin         | GROUPS_ADMIN           | 200    |
      | superadmin         | ADMINISTRATORS_MANAGER | 200    |
      | rls-accounts-admin | GROUPS_ADMIN           | 403    |
      | rls-accounts-admin | ADMINISTRATORS_MANAGER | 403    |
      | rls-ou-manager     | GROUPS_ADMIN           | 403    |
      | rls-ou-manager     | ADMINISTRATORS_MANAGER | 403    |

  Scenario Outline: 302 - Should return <status> when <caller> suspends a protected account holding <role>
    When I request '{{env.E2E_API_URL}}/accounts' with method 'POST' with body:
      """
      {
        "externalId": "rls-302-<caller>-<role>",
        "lastname": "Rls",
        "firstname": "Protected",
        "email": "rls-302-<caller>-<role>@example.com",
        "validityPeriod": {
          "start": "2080-01-01T00:00:00Z",
          "end": null
        },
        "organizationalUnit": "{{ctx.companyBId}}",
        "roleId": "00000000-0000-4000-8000-00000000f001",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'accountId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/global-roles/<role>' with method 'POST'
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/lifecycle/suspend' with method 'PUT' with body:
      """
      {
        "suspensionPeriod": {
          "start": "2090-01-01T00:00:00Z",
          "end": null
        },
        "reason": "Suspension Reason A",
        "subreason": "Suspension Sub-reason A.1"
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller             | role                   | status |
      | superadmin         | GROUPS_ADMIN           | 200    |
      | superadmin         | ADMINISTRATORS_MANAGER | 200    |
      | rls-accounts-admin | GROUPS_ADMIN           | 403    |
      | rls-accounts-admin | ADMINISTRATORS_MANAGER | 403    |
      | rls-ou-manager     | GROUPS_ADMIN           | 403    |
      | rls-ou-manager     | ADMINISTRATORS_MANAGER | 403    |

  Scenario Outline: 303 - Should return <status> when <caller> deactivates a protected account holding <role>
    When I request '{{env.E2E_API_URL}}/accounts' with method 'POST' with body:
      """
      {
        "externalId": "rls-303-<caller>-<role>",
        "lastname": "Rls",
        "firstname": "Protected",
        "email": "rls-303-<caller>-<role>@example.com",
        "validityPeriod": {
          "start": "2080-01-01T00:00:00Z",
          "end": null
        },
        "organizationalUnit": "{{ctx.companyBId}}",
        "roleId": "00000000-0000-4000-8000-00000000f001",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'accountId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/global-roles/<role>' with method 'POST'
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/lifecycle/deactivate' with method 'PUT' with body:
      """
      {
        "deactivationAt": "2099-01-01T00:00:00Z",
        "reason": "Deactivation Reason A",
        "subreason": "Deactivation Sub-reason A.1"
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller             | role                   | status |
      | superadmin         | GROUPS_ADMIN           | 200    |
      | superadmin         | ADMINISTRATORS_MANAGER | 200    |
      | rls-accounts-admin | GROUPS_ADMIN           | 403    |
      | rls-accounts-admin | ADMINISTRATORS_MANAGER | 403    |
      | rls-ou-manager     | GROUPS_ADMIN           | 403    |
      | rls-ou-manager     | ADMINISTRATORS_MANAGER | 403    |

  Scenario Outline: 304 - Should return <status> when <caller> deletes a protected account holding <role>
    When I request '{{env.E2E_API_URL}}/accounts' with method 'POST' with body:
      """
      {
        "externalId": "rls-304-<caller>-<role>",
        "lastname": "Rls",
        "firstname": "Protected",
        "email": "rls-304-<caller>-<role>@example.com",
        "validityPeriod": {
          "start": "2080-01-01T00:00:00Z",
          "end": null
        },
        "organizationalUnit": "{{ctx.companyBId}}",
        "roleId": "00000000-0000-4000-8000-00000000f001",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'accountId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}/global-roles/<role>' with method 'POST'
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'DELETE'
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'DELETE'
    Then  I expect status code is <cleanup>

    Examples:
      | caller             | role                   | status | cleanup |
      | superadmin         | GROUPS_ADMIN           | 204    | 404     |
      | superadmin         | ADMINISTRATORS_MANAGER | 204    | 404     |
      | rls-accounts-admin | GROUPS_ADMIN           | 403    | 204     |
      | rls-accounts-admin | ADMINISTRATORS_MANAGER | 403    | 204     |

  Scenario Outline: 305 - Should return <status> when <caller> updates the superadmin account
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.companyBId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.superadminId}}",
        "roleId": "00000000-0000-4000-8000-00000000f001",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.superadminId}}' with method 'PUT' with body:
      """
      {
        "lastname": "Rls",
        "firstname": "Updated",
        "email": "rls-305-<caller>-updated@example.com"
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ctx.admin}}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.companyBId}}/accounts/{{ctx.superadminId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller             | status |
      | rls-accounts-admin | 403    |
      | rls-ou-manager     | 403    |

  Scenario Outline: 306 - Should return <status> when <caller> suspends the superadmin account
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.companyBId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.superadminId}}",
        "roleId": "00000000-0000-4000-8000-00000000f001",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.superadminId}}/lifecycle/suspend' with method 'PUT' with body:
      """
      {
        "suspensionPeriod": {
          "start": "2090-01-01T00:00:00Z",
          "end": null
        },
        "reason": "Suspension Reason A",
        "subreason": "Suspension Sub-reason A.1"
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ctx.admin}}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.companyBId}}/accounts/{{ctx.superadminId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller             | status |
      | rls-accounts-admin | 403    |
      | rls-ou-manager     | 403    |

  Scenario Outline: 307 - Should return <status> when <caller> deactivates the superadmin account
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.companyBId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.superadminId}}",
        "roleId": "00000000-0000-4000-8000-00000000f001",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.superadminId}}/lifecycle/deactivate' with method 'PUT' with body:
      """
      {
        "deactivationAt": "2099-01-01T00:00:00Z",
        "reason": "Deactivation Reason A",
        "subreason": "Deactivation Sub-reason A.1"
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ctx.admin}}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.companyBId}}/accounts/{{ctx.superadminId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller             | status |
      | rls-accounts-admin | 403    |
      | rls-ou-manager     | 403    |

  Scenario: 308 - Should return 403 when rls-accounts-admin deletes the superadmin account
    Given I set http header 'Authorization' with 'Bearer {{ ctx["rls-accounts-admin"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.superadminId}}' with method 'DELETE'
    Then  I expect status code is 403
  ######################################################################
  ################## Organizational unit manager #######################
  ######################################################################

  Scenario: 401 - Should take the right of rls-ou-manager away once the account is detached from Company B
    When I request '{{env.E2E_API_URL}}/accounts' with method 'POST' with body:
      """
      {
        "externalId": "rls-401",
        "lastname": "Rls",
        "firstname": "Detach",
        "email": "rls-401@example.com",
        "validityPeriod": {
          "start": "2080-01-01T00:00:00Z",
          "end": null
        },
        "organizationalUnit": "{{ctx.companyBId}}",
        "roleId": "00000000-0000-4000-8000-00000000f001",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'accountId' as '{{response.body.id}}' in context

    Given I set http header 'Authorization' with 'Bearer {{ ctx["rls-ou-manager"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'GET'
    Then  I expect status code is 200

    Given I set http header 'Authorization' with 'Bearer {{ ctx["admin"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.companyBId}}/accounts/{{ctx.accountId}}' with method 'DELETE'
    Then  I expect status code is 204

    Given I set http header 'Authorization' with 'Bearer {{ ctx["rls-ou-manager"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'GET'
    Then  I expect status code is 404

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'DELETE'
    Then  I expect status code is 204

  Scenario: 402 - Should tell rls-ou-manager whether an account holds an administrator role only on the accounts of Company B
    # superadmin, protected, attached to Company B: in the update scope of rls-ou-manager. user3, out of Company B but
    # member of a group of Company B: read by rls-ou-manager, out of their update scope.
    # Removes the attachment of superadmin to Company B and the group left by an interrupted run, if any: the attachment
    # is unique, and so is the code of the group
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    And   I execute sql request "DELETE FROM organizational_unit_accounts WHERE act_id = '{{ctx.superadminId}}' AND oun_id = '{{ctx.companyBId}}'"
    And   I execute sql request "DELETE FROM groups WHERE code = 'rls-402'"

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.companyBId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.superadminId}}",
        "roleId": "00000000-0000-4000-8000-00000000f001",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-402",
        "name": "RLS 402",
        "organizationalUnitId": "{{ctx.companyBId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'groupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "00000000-0000-4000-8000-00000000a004",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["rls-ou-manager"] }}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.superadminId}}' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.hasAdministratorRole}}' is 'true'
    When  I request '{{env.E2E_API_URL}}/accounts/00000000-0000-4000-8000-00000000a004' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.hasAdministratorRole}}' is ''
    When  I request '{{env.E2E_API_URL}}/accounts?id=00000000-0000-4000-8000-00000000a004' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.content[0].id}}' is '00000000-0000-4000-8000-00000000a004'
    And   I expect '{{response.body.content[0].hasAdministratorRole}}' is ''

    Given I set http header 'Authorization' with 'Bearer {{ctx.admin}}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then  I expect status code is 204
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.companyBId}}/accounts/{{ctx.superadminId}}' with method 'DELETE'
    Then  I expect status code is 204
