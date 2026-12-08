Feature: Test the row-level security of the organizational units through the API

  # Note: each endpoint is called by the accounts holding each row of the rights tables, on an organizational unit they
  # may change and on one they may not.
  # - superadmin is the SUPER_ADMIN, declared by LINID_SUPER_ADMIN_SUB; the rls-* accounts hold only one global role;
  #   rls-ou-manager manages Company B, rls-group-manager manages IT Department; user1, an account without any global
  #   role, belongs to Company A and Team Beta.
  # - An organizational unit the caller cannot read answers 404; an update or a deletion that the caller cannot make
  #   matches no row and answers 403; a creation that the caller cannot make fails in the database and answers 500.
  # - The roles administrators and auditors read every attachment, but none of the attached accounts: the accounts of
  #   an organizational unit are missing from their lists, while the deletable flag of the roles counts them.
  # admin creates the organizational units that the scenarios change, under Company B or Company A, and attaches user1
  # to them, so that the accounts and roles administrators and auditors and user1 can read them; superadmin deletes
  # them.

  ################## Read ##################
  ## 101 Should return <total> organizational unit when <caller> searches an organizational unit by name
  ## 102 Should return <status> when <caller> reads <unit>
  ## 103 Should return the suspension of an organizational unit to <caller>
  ## 104 Should return <parent> as the parent of <unit> to <caller>
  ## 105 Should return <total> accounts when <caller> lists the accounts of <unit>
  ## 106 Should return <total> managers when <caller> lists the managers of Company B
  ## 107 Should tell <caller> whether the functional role <role> can be deleted

  ################## Organizational units ##################
  ## 201 Should let <caller> create an organizational unit with its status
  ## 202 Should return <status> when <caller> creates an organizational unit under <parent>
  ## 203 Should return <status> when <caller> updates an organizational unit under <parent>
  ## 204 Should return <status> when <caller> deletes an organizational unit under <parent>
  ## 205 Should return <status> when <caller> suspends an organizational unit under <parent>
  ## 206 Should return <status> when <caller> reactivates an organizational unit under <parent>

  ################## Accounts ##################
  ## 301 Should return <status> when <caller> attaches an account to an organizational unit under <parent>
  ## 302 Should return <status> when <caller> changes the functional role of an account in an organizational unit under <parent>
  ## 303 Should return <status> when <caller> detaches an account from an organizational unit under <parent>

  ################## Managers ##################
  ## 401 Should return <status> when <caller> names a manager of an organizational unit under <parent>
  ## 402 Should return <status> when <caller> removes a manager of an organizational unit under <parent>
  ## 403 Should let rls-ou-manager remove itself as the last manager of an organizational unit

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
      grant_type=password&username=user1&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'user1' as '{{response.body.access_token}}' in context
    And   I store 'companyBId' as '00000000-0000-4000-8000-00000000000b' in context
    And   I store 'user1Id' as '00000000-0000-4000-8000-00000000a002' in context
    And   I store 'user5Id' as '00000000-0000-4000-8000-00000000a006' in context
    And   I store 'ouManagerId' as '00000000-0000-4000-8000-00000000c00c' in context
    And   I store 'memberRoleId' as '00000000-0000-4000-8000-00000000f001' in context
    And   I store 'operatorRoleId' as '00000000-0000-4000-8000-00000000b003' in context
    And   I store 'administratorRoleId' as '00000000-0000-4000-8000-00000000b001' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.admin}}'
    And   I set http header 'Content-Type' with 'application/json'

  ######################################################################
  ################## Read ##############################################
  ######################################################################

  Scenario Outline: 101 - Should return <total> organizational unit when <caller> searches an organizational unit by name
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units?name=Dept%20B1-1' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '<total>'

    Examples:
      | caller               | total |
      | superadmin           | 1     |
      | rls-ou-auditor       | 1     |
      | rls-ou-manager       | 1     |
      | rls-accounts-auditor | 0     |
      | user1                | 0     |

  Scenario Outline: 102 - Should return <status> when <caller> reads <unit>
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/<id>' with method 'GET'
    Then  I expect status code is <status>

    Examples:
      | caller               | unit        | id                                   | status |
      | superadmin           | Dept B1-1   | 00000000-0000-4000-8000-0000000000c1 | 200    |
      | rls-ou-admin         | Dept B1-1   | 00000000-0000-4000-8000-0000000000c1 | 200    |
      | rls-ou-auditor       | Dept B1-1   | 00000000-0000-4000-8000-0000000000c1 | 200    |
      | rls-ou-manager       | Dept B1-1   | 00000000-0000-4000-8000-0000000000c1 | 200    |
      | rls-ou-manager       | Company A   | 00000000-0000-4000-8000-00000000000a | 404    |
      | rls-accounts-admin   | Division B1 | 00000000-0000-4000-8000-00000000000e | 200    |
      | rls-accounts-admin   | Dept B1-1   | 00000000-0000-4000-8000-0000000000c1 | 404    |
      | rls-accounts-auditor | Division B1 | 00000000-0000-4000-8000-00000000000e | 200    |
      | rls-accounts-auditor | Dept B1-1   | 00000000-0000-4000-8000-0000000000c1 | 404    |
      | rls-roles-admin      | Division B1 | 00000000-0000-4000-8000-00000000000e | 200    |
      | rls-roles-admin      | Dept B1-1   | 00000000-0000-4000-8000-0000000000c1 | 404    |
      | rls-roles-auditor    | Division B1 | 00000000-0000-4000-8000-00000000000e | 200    |
      | rls-roles-auditor    | Dept B1-1   | 00000000-0000-4000-8000-0000000000c1 | 404    |
      | rls-groups-admin     | Dept A1-1   | 00000000-0000-4000-8000-00000000000f | 200    |
      | rls-groups-admin     | Company B   | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-groups-auditor   | Dept A1-1   | 00000000-0000-4000-8000-00000000000f | 200    |
      | rls-groups-auditor   | Company B   | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-group-manager    | Dept A1-1   | 00000000-0000-4000-8000-00000000000f | 200    |
      | rls-group-manager    | Company B   | 00000000-0000-4000-8000-00000000000b | 404    |
      | user1                | Company A   | 00000000-0000-4000-8000-00000000000a | 200    |
      | user1                | Company B   | 00000000-0000-4000-8000-00000000000b | 404    |

  Scenario Outline: 103 - Should return the suspension of an organizational unit to <caller>
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/00000000-0000-4000-8000-0000000000e1' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.status}}' is 'SUSPENDED'

    Examples:
      | caller         |
      | superadmin     |
      | rls-ou-admin   |
      | rls-ou-auditor |

  Scenario Outline: 104 - Should return <parent> as the parent of <unit> to <caller>
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/<id>' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.parents.length}}' is '1'
    And   I expect '{{response.body.parents[0].parent}}' is '<parentId>'

    Examples:
      | caller               | unit        | id                                   | parent      | parentId                             |
      | superadmin           | Dept B1-1   | 00000000-0000-4000-8000-0000000000c1 | Division B1 | 00000000-0000-4000-8000-00000000000e |
      | rls-ou-admin         | Dept B1-1   | 00000000-0000-4000-8000-0000000000c1 | Division B1 | 00000000-0000-4000-8000-00000000000e |
      | rls-ou-auditor       | Dept B1-1   | 00000000-0000-4000-8000-0000000000c1 | Division B1 | 00000000-0000-4000-8000-00000000000e |
      | rls-ou-manager       | Dept B1-1   | 00000000-0000-4000-8000-0000000000c1 | Division B1 | 00000000-0000-4000-8000-00000000000e |
      | rls-accounts-admin   | Division B1 | 00000000-0000-4000-8000-00000000000e | Company B   | 00000000-0000-4000-8000-00000000000b |
      | rls-accounts-auditor | Division B1 | 00000000-0000-4000-8000-00000000000e | Company B   | 00000000-0000-4000-8000-00000000000b |
      | rls-roles-admin      | Division B1 | 00000000-0000-4000-8000-00000000000e | Company B   | 00000000-0000-4000-8000-00000000000b |
      | rls-roles-auditor    | Division B1 | 00000000-0000-4000-8000-00000000000e | Company B   | 00000000-0000-4000-8000-00000000000b |
      | rls-groups-admin     | Dept A1-1   | 00000000-0000-4000-8000-00000000000f | Division A1 | 00000000-0000-4000-8000-00000000000c |
      | rls-groups-auditor   | Dept A1-1   | 00000000-0000-4000-8000-00000000000f | Division A1 | 00000000-0000-4000-8000-00000000000c |
      | rls-group-manager    | Dept A1-1   | 00000000-0000-4000-8000-00000000000f | Division A1 | 00000000-0000-4000-8000-00000000000c |

  Scenario Outline: 105 - Should return <total> accounts when <caller> lists the accounts of <unit>
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/<id>/accounts' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '<total>'

    Examples:
      | caller               | unit        | id                                   | total |
      | superadmin           | Team Beta   | 00000000-0000-4000-8000-000000000ee1 | 10    |
      | rls-ou-admin         | Team Beta   | 00000000-0000-4000-8000-000000000ee1 | 10    |
      | rls-ou-auditor       | Team Beta   | 00000000-0000-4000-8000-000000000ee1 | 10    |
      | rls-ou-manager       | Division B1 | 00000000-0000-4000-8000-00000000000e | 1     |
      | rls-accounts-admin   | Team Beta   | 00000000-0000-4000-8000-000000000ee1 | 10    |
      | rls-accounts-auditor | Team Beta   | 00000000-0000-4000-8000-000000000ee1 | 10    |
      | rls-roles-admin      | Team Beta   | 00000000-0000-4000-8000-000000000ee1 | 0     |
      | rls-roles-auditor    | Team Beta   | 00000000-0000-4000-8000-000000000ee1 | 0     |
      | rls-groups-admin     | Division A1 | 00000000-0000-4000-8000-00000000000c | 0     |
      | rls-groups-auditor   | Division A1 | 00000000-0000-4000-8000-00000000000c | 0     |
      | rls-group-manager    | Division A1 | 00000000-0000-4000-8000-00000000000c | 0     |
      | user1                | Team Beta   | 00000000-0000-4000-8000-000000000ee1 | 1     |

  Scenario Outline: 106 - Should return <total> managers when <caller> lists the managers of Company B
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.companyBId}}/managers' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '<total>'

    Examples:
      | caller               | total |
      | superadmin           | 1     |
      | rls-ou-admin         | 1     |
      | rls-ou-auditor       | 1     |
      | rls-ou-manager       | 1     |
      | rls-accounts-admin   | 0     |
      | rls-accounts-auditor | 0     |
      | rls-roles-admin      | 0     |
      | rls-roles-auditor    | 0     |

  Scenario Outline: 107 - Should tell <caller> whether the functional role <role> can be deleted
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/roles?code=<role>' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.content[0].deletable}}' is '<deletable>'

    Examples:
      | caller            | role    | deletable |
      | rls-roles-admin   | MEMBER  | false     |
      | rls-roles-admin   | AUDITOR | true      |
      | rls-roles-auditor | MEMBER  | false     |
      | rls-roles-auditor | AUDITOR | true      |

  ######################################################################
  ################## Organizational units ##############################
  ######################################################################

  Scenario Outline: 201 - Should let <caller> create an organizational unit with its status
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.companyBId}}",
        "name": "rls-201-<caller>",
        "type": "rls",
        "extraParameters": {}
      }
      """
    Then  I expect status code is 201
    And   I store 'ouId' as '{{response.body.id}}' in context
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.status}}' is 'ACTIVE'
    And   I expect '{{response.body.parents[0].parent}}' is '{{ctx.companyBId}}'

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller       |
      | superadmin   |
      | rls-ou-admin |

  Scenario Outline: 202 - Should return <status> when <caller> creates an organizational unit under <parent>
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "<parentId>",
        "name": "<caller>-<parent>",
        "type": "rls-202",
        "extraParameters": {}
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units?type=rls-202' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '0'

    Examples:
      | caller               | parent      | parentId                             | status |
      | rls-ou-manager       | Company B   | 00000000-0000-4000-8000-00000000000b | 500    |
      | rls-ou-manager       | Company A   | 00000000-0000-4000-8000-00000000000a | 404    |
      | rls-ou-auditor       | Company B   | 00000000-0000-4000-8000-00000000000b | 500    |
      | rls-accounts-admin   | Company B   | 00000000-0000-4000-8000-00000000000b | 500    |
      | rls-accounts-auditor | Company B   | 00000000-0000-4000-8000-00000000000b | 500    |
      | rls-roles-admin      | Company B   | 00000000-0000-4000-8000-00000000000b | 500    |
      | rls-roles-auditor    | Company B   | 00000000-0000-4000-8000-00000000000b | 500    |
      | rls-groups-admin     | Division A1 | 00000000-0000-4000-8000-00000000000c | 500    |
      | rls-groups-auditor   | Division A1 | 00000000-0000-4000-8000-00000000000c | 500    |
      | rls-group-manager    | Division A1 | 00000000-0000-4000-8000-00000000000c | 500    |
      | user1                | Company A   | 00000000-0000-4000-8000-00000000000a | 500    |

  Scenario Outline: 203 - Should return <status> when <caller> updates an organizational unit under <parent>
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "<parentId>",
        "name": "rls-203-<caller>-<parent>",
        "type": "rls",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "roleId": "{{ctx.memberRoleId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}' with method 'PUT' with body:
      """
      {
        "parent": "<parentId>",
        "name": "rls-203-<caller>-<parent>-updated",
        "type": "rls",
        "extraParameters": {}
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller               | parent    | parentId                             | status |
      | superadmin           | Company B | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-ou-manager       | Company B | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-ou-manager       | Company A | 00000000-0000-4000-8000-00000000000a | 404    |
      | rls-ou-admin         | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-ou-auditor       | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-accounts-admin   | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-accounts-auditor | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-roles-admin      | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-roles-auditor    | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-groups-admin     | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-groups-auditor   | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-group-manager    | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | user1                | Company B | 00000000-0000-4000-8000-00000000000b | 403    |

  Scenario Outline: 204 - Should return <status> when <caller> deletes an organizational unit under <parent>
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "<parentId>",
        "name": "rls-204-<caller>-<parent>",
        "type": "rls",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "roleId": "{{ctx.memberRoleId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}' with method 'DELETE'
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}' with method 'DELETE'
    Then  I expect status code is <cleanup>

    Examples:
      | caller               | parent    | parentId                             | status | cleanup |
      | superadmin           | Company B | 00000000-0000-4000-8000-00000000000b | 204    | 404     |
      | rls-ou-admin         | Company B | 00000000-0000-4000-8000-00000000000b | 204    | 404     |
      | rls-ou-manager       | Company B | 00000000-0000-4000-8000-00000000000b | 403    | 204     |
      | rls-ou-manager       | Company A | 00000000-0000-4000-8000-00000000000a | 404    | 204     |
      | rls-ou-auditor       | Company B | 00000000-0000-4000-8000-00000000000b | 403    | 204     |
      | rls-accounts-admin   | Company B | 00000000-0000-4000-8000-00000000000b | 403    | 204     |
      | rls-accounts-auditor | Company B | 00000000-0000-4000-8000-00000000000b | 403    | 204     |
      | rls-roles-admin      | Company B | 00000000-0000-4000-8000-00000000000b | 403    | 204     |
      | rls-roles-auditor    | Company B | 00000000-0000-4000-8000-00000000000b | 403    | 204     |
      | rls-groups-admin     | Company B | 00000000-0000-4000-8000-00000000000b | 404    | 204     |
      | rls-groups-auditor   | Company B | 00000000-0000-4000-8000-00000000000b | 404    | 204     |
      | rls-group-manager    | Company B | 00000000-0000-4000-8000-00000000000b | 404    | 204     |
      | user1                | Company B | 00000000-0000-4000-8000-00000000000b | 403    | 204     |

  Scenario Outline: 205 - Should return <status> when <caller> suspends an organizational unit under <parent>
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "<parentId>",
        "name": "rls-205-<caller>-<parent>",
        "type": "rls",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "roleId": "{{ctx.memberRoleId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/status/suspend' with method 'PUT' with body:
      """
      {
        "suspensionPeriod": {
          "start": "2998-01-01T00:00:00Z",
          "end": "2999-01-01T00:00:00Z"
        },
        "reason": "REORGANIZATION",
        "subreason": "MERGER"
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller               | parent    | parentId                             | status |
      | superadmin           | Company B | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-ou-manager       | Company B | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-ou-manager       | Company A | 00000000-0000-4000-8000-00000000000a | 404    |
      | rls-ou-admin         | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-ou-auditor       | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-accounts-admin   | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-accounts-auditor | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-roles-admin      | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-roles-auditor    | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-groups-admin     | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-groups-auditor   | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-group-manager    | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | user1                | Company B | 00000000-0000-4000-8000-00000000000b | 403    |

  Scenario Outline: 206 - Should return <status> when <caller> reactivates an organizational unit under <parent>
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "<parentId>",
        "name": "rls-206-<caller>-<parent>",
        "type": "rls",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "roleId": "{{ctx.memberRoleId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/status/suspend' with method 'PUT' with body:
      """
      {
        "suspensionPeriod": {
          "start": "2998-01-01T00:00:00Z",
          "end": "2999-01-01T00:00:00Z"
        },
        "reason": "REORGANIZATION",
        "subreason": "MERGER"
      }
      """
    Then I expect status code is 200

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/status/reactivate' with method 'PUT' with body:
      """
      {
        "comment": "Reorganization cancelled"
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller               | parent    | parentId                             | status |
      | superadmin           | Company B | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-ou-manager       | Company B | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-ou-manager       | Company A | 00000000-0000-4000-8000-00000000000a | 404    |
      | rls-ou-admin         | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-ou-auditor       | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-accounts-admin   | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-accounts-auditor | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-roles-admin      | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-roles-auditor    | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-groups-admin     | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-groups-auditor   | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-group-manager    | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | user1                | Company B | 00000000-0000-4000-8000-00000000000b | 403    |

  ######################################################################
  ################## Accounts ##########################################
  ######################################################################

  Scenario Outline: 301 - Should return <status> when <caller> attaches an account to an organizational unit under <parent>
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "<parentId>",
        "name": "rls-301-<caller>-<parent>",
        "type": "rls",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "roleId": "{{ctx.memberRoleId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user5Id}}",
        "roleId": "{{ctx.administratorRoleId}}",
        "extraParameters": {}
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller               | parent    | parentId                             | status |
      | superadmin           | Company B | 00000000-0000-4000-8000-00000000000b | 201    |
      | rls-ou-manager       | Company B | 00000000-0000-4000-8000-00000000000b | 201    |
      | rls-ou-manager       | Company A | 00000000-0000-4000-8000-00000000000a | 404    |
      | rls-ou-admin         | Company B | 00000000-0000-4000-8000-00000000000b | 500    |
      | rls-ou-auditor       | Company B | 00000000-0000-4000-8000-00000000000b | 500    |
      | rls-accounts-admin   | Company B | 00000000-0000-4000-8000-00000000000b | 500    |
      | rls-accounts-auditor | Company B | 00000000-0000-4000-8000-00000000000b | 500    |
      | rls-roles-admin      | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-roles-auditor    | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-groups-admin     | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-groups-auditor   | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-group-manager    | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | user1                | Company B | 00000000-0000-4000-8000-00000000000b | 404    |

  Scenario Outline: 302 - Should return <status> when <caller> changes the functional role of an account in an organizational unit under <parent>
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "<parentId>",
        "name": "rls-302-<caller>-<parent>",
        "type": "rls",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "roleId": "{{ctx.memberRoleId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/accounts/{{ctx.user1Id}}' with method 'PUT' with body:
      """
      {
        "roleId": "{{ctx.operatorRoleId}}",
        "extraParameters": {}
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller               | parent    | parentId                             | status |
      | superadmin           | Company B | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-ou-manager       | Company B | 00000000-0000-4000-8000-00000000000b | 200    |
      | rls-ou-manager       | Company A | 00000000-0000-4000-8000-00000000000a | 404    |
      | rls-ou-admin         | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-ou-auditor       | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-accounts-admin   | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-accounts-auditor | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-roles-admin      | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-roles-auditor    | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-groups-admin     | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-groups-auditor   | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-group-manager    | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | user1                | Company B | 00000000-0000-4000-8000-00000000000b | 403    |

  Scenario Outline: 303 - Should return <status> when <caller> detaches an account from an organizational unit under <parent>
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "<parentId>",
        "name": "rls-303-<caller>-<parent>",
        "type": "rls",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "roleId": "{{ctx.memberRoleId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/accounts/{{ctx.user1Id}}' with method 'DELETE'
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller               | parent    | parentId                             | status |
      | superadmin           | Company B | 00000000-0000-4000-8000-00000000000b | 204    |
      | rls-ou-manager       | Company B | 00000000-0000-4000-8000-00000000000b | 204    |
      | rls-ou-manager       | Company A | 00000000-0000-4000-8000-00000000000a | 404    |
      | rls-ou-admin         | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-ou-auditor       | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-accounts-admin   | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-accounts-auditor | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-roles-admin      | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-roles-auditor    | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-groups-admin     | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-groups-auditor   | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-group-manager    | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | user1                | Company B | 00000000-0000-4000-8000-00000000000b | 403    |

  ######################################################################
  ################## Managers ##########################################
  ######################################################################

  Scenario Outline: 401 - Should return <status> when <caller> names a manager of an organizational unit under <parent>
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "<parentId>",
        "name": "rls-401-<caller>-<parent>",
        "type": "rls",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "roleId": "{{ctx.memberRoleId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}"
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller               | parent    | parentId                             | status |
      | superadmin           | Company B | 00000000-0000-4000-8000-00000000000b | 201    |
      | rls-ou-admin         | Company B | 00000000-0000-4000-8000-00000000000b | 201    |
      | rls-ou-manager       | Company B | 00000000-0000-4000-8000-00000000000b | 201    |
      | rls-ou-manager       | Company A | 00000000-0000-4000-8000-00000000000a | 404    |
      | rls-ou-auditor       | Company B | 00000000-0000-4000-8000-00000000000b | 500    |
      | rls-accounts-admin   | Company B | 00000000-0000-4000-8000-00000000000b | 500    |
      | rls-accounts-auditor | Company B | 00000000-0000-4000-8000-00000000000b | 500    |
      | rls-roles-admin      | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-roles-auditor    | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-groups-admin     | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-groups-auditor   | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-group-manager    | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | user1                | Company B | 00000000-0000-4000-8000-00000000000b | 500    |

  Scenario Outline: 402 - Should return <status> when <caller> removes a manager of an organizational unit under <parent>
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "<parentId>",
        "name": "rls-402-<caller>-<parent>",
        "type": "rls",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "roleId": "{{ctx.memberRoleId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}"
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/managers/{{ctx.user1Id}}' with method 'DELETE'
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller               | parent    | parentId                             | status |
      | superadmin           | Company B | 00000000-0000-4000-8000-00000000000b | 204    |
      | rls-ou-admin         | Company B | 00000000-0000-4000-8000-00000000000b | 204    |
      | rls-ou-manager       | Company B | 00000000-0000-4000-8000-00000000000b | 204    |
      | rls-ou-manager       | Company A | 00000000-0000-4000-8000-00000000000a | 404    |
      | rls-ou-auditor       | Company B | 00000000-0000-4000-8000-00000000000b | 403    |
      | rls-accounts-admin   | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-accounts-auditor | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-roles-admin      | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-roles-auditor    | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-groups-admin     | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-groups-auditor   | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | rls-group-manager    | Company B | 00000000-0000-4000-8000-00000000000b | 404    |
      | user1                | Company B | 00000000-0000-4000-8000-00000000000b | 204    |

  Scenario: 403 - Should let rls-ou-manager remove itself as the last manager of an organizational unit
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "00000000-0000-4000-8000-00000000000a",
        "name": "rls-403",
        "type": "rls",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.ouManagerId}}"
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["rls-ou-manager"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/managers/{{ctx.ouManagerId}}' with method 'DELETE'
    Then  I expect status code is 204

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/managers' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '0'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}' with method 'DELETE'
    Then  I expect status code is 204
