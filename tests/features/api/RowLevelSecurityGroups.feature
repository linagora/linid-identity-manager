Feature: Test the row-level security of the groups through the API

  # Note: each endpoint is called by the accounts holding each row of the rights tables, on a group they may change and
  # on one they may not.
  # - superadmin is the SUPER_ADMIN, declared by LINID_SUPER_ADMIN_SUB, and manages no organizational unit; the rls-*
  #   accounts hold only one global role; rls-ou-manager manages Company B, rls-group-manager manages IT Department,
  #   rls-application-manager manages Intranet; user1 is an account without any global role.
  # - A group or a parent group the caller cannot read answers 404; an update or a deletion that the caller cannot make
  #   matches no row and answers 403, as a creation or a move that the database rejects. An organizational unit or an
  #   application that the caller cannot read answers 404 too: a group only references what its author can read.
  # superadmin creates the groups that the scenarios change, where the examples place them, with user1 as a member, and
  # deletes them. Division B1 is a child of Company B, Developers a child of IT Department. All Staff holds admin and
  # user3, Developers user3, Guests no account.

  ################## Read ##################
  ## 101 Should return <total> group when <caller> searches a group by code
  ## 102 Should return <status> when <caller> reads <group>
  ## 103 Should return <status> when <caller> reads a group <placement>
  ## 104 Should return <total> members when <caller> lists the members of <group>
  ## 105 Should return <total> members when <caller> lists the members of a group <placement>

  ################## Groups ##################
  ## 201 Should let <caller> create a group <placement>
  ## 202 Should return 403 when <caller> creates a group <placement>
  ## 203 Should return <status> when <caller> updates a group <placement>
  ## 204 Should return <status> when <caller> deletes a group <placement>
  ## 205 Should let rls-group-manager update a group they manage directly, but not delete it
  ## 206 Should return <status> when <caller> moves a group <move>
  ## 207 Should keep the children of a group deleted by <caller>, without parent
  ## 208 Should keep the groups of an organizational unit deleted by rls-ou-admin, without organizational unit
  ## 209 Should return 404 when <caller> creates a group <placement>, which they cannot read
  ## 210 Should return 403 when rls-ou-manager moves a group <move>, which they can read but not manage
  ## 211 Should let the manager of a group read its parent, to update the group, but not change the parent
  ## 212 Should return <status> when <caller> moves a subgroup without organizational unit <move>
  ## 213 Should return 403 when rls-ou-manager creates a group of Company B under IT Department, which they can read but not manage

  ################## Members ##################
  ## 301 Should return <status> when <caller> adds <account> to a group <placement>
  ## 302 Should return <status> when <caller> removes a member from a group <placement>

  ################## Managers ##################
  ## 401 Should return <total> managers when <caller> lists the managers of a group <placement>
  ## 402 Should return <status> when <caller> names <account> manager of a group <placement>
  ## 403 Should return <status> when <caller> removes a manager of a group <placement>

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
      grant_type=password&username=rls-ou-admin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'rls-ou-admin' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-ou-manager&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'rls-ou-manager' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-group-manager&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'rls-group-manager' as '{{response.body.access_token}}' in context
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
      grant_type=password&username=rls-application-manager&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'rls-application-manager' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=user1&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'user1' as '{{response.body.access_token}}' in context
    And   I store 'user1Id' as '00000000-0000-4000-8000-00000000a002' in context
    And   I store 'user3Id' as '00000000-0000-4000-8000-00000000a004' in context
    And   I store 'user5Id' as '00000000-0000-4000-8000-00000000a006' in context
    And   I store 'applicationManagerId' as '00000000-0000-4000-8000-00000000c00e' in context
    And   I store 'groupManagerId' as '00000000-0000-4000-8000-00000000c00d' in context
    And   I store 'ouManagerId' as '00000000-0000-4000-8000-00000000c00c' in context
    And   I store 'companyBId' as '00000000-0000-4000-8000-00000000000b' in context
    And   I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    And   I set http header 'Content-Type' with 'application/json'

  ######################################################################
  ################## Read ##############################################
  ######################################################################

  Scenario Outline: 101 - Should return <total> group when <caller> searches a group by code
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/groups?code=developers' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '<total>'

    Examples:
      | caller                  | total |
      | superadmin              | 1     |
      | rls-groups-auditor      | 1     |
      | rls-group-manager       | 1     |
      | rls-accounts-admin      | 1     |
      | rls-ou-manager          | 0     |
      | rls-application-manager | 0     |
      | user1                   | 0     |

  Scenario Outline: 102 - Should return <status> when <caller> reads <group>
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/<id>' with method 'GET'
    Then  I expect status code is <status>

    Examples:
      | caller                  | group              | id                                   | status |
      | superadmin              | Guests             | 00000000-0000-4000-8000-000000009003 | 200    |
      | rls-groups-admin        | Guests             | 00000000-0000-4000-8000-000000009003 | 200    |
      | rls-groups-auditor      | Guests             | 00000000-0000-4000-8000-000000009003 | 200    |
      | rls-group-manager       | Backend Developers | 00000000-0000-4000-8000-000000009006 | 200    |
      | rls-group-manager       | All Staff          | 00000000-0000-4000-8000-000000009001 | 404    |
      | rls-accounts-admin      | All Staff          | 00000000-0000-4000-8000-000000009001 | 200    |
      | rls-accounts-admin      | Guests             | 00000000-0000-4000-8000-000000009003 | 404    |
      | rls-accounts-auditor    | All Staff          | 00000000-0000-4000-8000-000000009001 | 200    |
      | rls-accounts-auditor    | Guests             | 00000000-0000-4000-8000-000000009003 | 404    |
      | rls-ou-manager          | All Staff          | 00000000-0000-4000-8000-000000009001 | 404    |
      | rls-application-manager | Developers         | 00000000-0000-4000-8000-000000009004 | 404    |
      | user1                   | Guests             | 00000000-0000-4000-8000-000000009003 | 404    |

  Scenario Outline: 103 - Should return <status> when <caller> reads a group <placement>
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-103-<caller>",
        "name": "Rls group",
        "parentId": <parentId>,
        "organizationalUnitId": <unitId>,
        "applicationId": <appId>,
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'groupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'GET'
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                  | placement                              | parentId | unitId                                 | appId                                  | status |
      | rls-ou-manager          | of Company B                           | null     | "00000000-0000-4000-8000-00000000000b" | null                                   | 200    |
      | rls-ou-manager          | of Division B1                         | null     | "00000000-0000-4000-8000-00000000000e" | null                                   | 200    |
      | rls-ou-manager          | of Company A                           | null     | "00000000-0000-4000-8000-00000000000a" | null                                   | 404    |
      | rls-application-manager | linked to Intranet                     | null     | null                                   | "00000000-0000-4000-8000-00000000e001" | 200    |
      | user1                   | without parent nor organizational unit | null     | null                                   | null                                   | 200    |

  Scenario Outline: 104 - Should return <total> members when <caller> lists the members of <group>
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/<id>/accounts' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '<total>'

    Examples:
      | caller               | group      | id                                   | total |
      | superadmin           | All Staff  | 00000000-0000-4000-8000-000000009001 | 2     |
      | rls-groups-admin     | All Staff  | 00000000-0000-4000-8000-000000009001 | 2     |
      | rls-groups-auditor   | All Staff  | 00000000-0000-4000-8000-000000009001 | 2     |
      | rls-accounts-admin   | All Staff  | 00000000-0000-4000-8000-000000009001 | 2     |
      | rls-accounts-auditor | All Staff  | 00000000-0000-4000-8000-000000009001 | 2     |
      | rls-group-manager    | Developers | 00000000-0000-4000-8000-000000009004 | 1     |

  Scenario Outline: 105 - Should return <total> members when <caller> lists the members of a group <placement>
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-105-<caller>",
        "name": "Rls group",
        "parentId": <parentId>,
        "organizationalUnitId": <unitId>,
        "applicationId": null,
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'groupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/accounts' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '<total>'

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller            | placement                              | parentId                               | unitId                                 | total |
      | rls-ou-manager    | of Company B                           | null                                   | "00000000-0000-4000-8000-00000000000b" | 1     |
      | rls-ou-manager    | of Division B1                         | null                                   | "00000000-0000-4000-8000-00000000000e" | 1     |
      | rls-group-manager | under IT Department                    | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" | 1     |
      | rls-group-manager | under Developers                       | "00000000-0000-4000-8000-000000009004" | "00000000-0000-4000-8000-00000000000c" | 1     |
      | user1             | without parent nor organizational unit | null                                   | null                                   | 1     |

  ######################################################################
  ################## Groups ############################################
  ######################################################################

  Scenario Outline: 201 - Should let <caller> create a group <placement>
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-201-<caller>",
        "name": "Rls group",
        "parentId": <parentId>,
        "organizationalUnitId": <unitId>,
        "applicationId": <appId>,
        "extraParameters": {}
      }
      """
    Then  I expect status code is 201
    And   I store 'groupId' as '{{response.body.id}}' in context
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'GET'
    Then  I expect status code is 200

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/managers' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '<managers>'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller            | placement                              | parentId                               | unitId                                 | appId | managers |
      | superadmin        | without parent nor organizational unit | null                                   | null                                   | null  | 0        |
      | rls-groups-admin  | without parent nor organizational unit | null                                   | null                                   | null  | 0        |
      | rls-groups-admin  | of Company A                           | null                                   | "00000000-0000-4000-8000-00000000000a" | null  | 0        |
      | rls-ou-manager    | of Company B                           | null                                   | "00000000-0000-4000-8000-00000000000b" | null  | 1        |
      | rls-ou-manager    | of Division B1                         | null                                   | "00000000-0000-4000-8000-00000000000e" | null  | 1        |
      | rls-group-manager | under IT Department                    | "00000000-0000-4000-8000-000000009002" | null                                   | null  | 0        |
      | rls-group-manager | under Developers                       | "00000000-0000-4000-8000-000000009004" | null                                   | null  | 0        |

  Scenario Outline: 202 - Should return 403 when <caller> creates a group <placement>
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-202-<caller>",
        "name": "Rls group",
        "parentId": <parentId>,
        "organizationalUnitId": <unitId>,
        "applicationId": <appId>,
        "extraParameters": {}
      }
      """
    Then  I expect status code is 403
    And   I expect '{{response.body.errorKey}}' is 'error.access.denied'

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/groups?code=rls-202-<caller>' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '0'

    Examples:
      | caller                  | placement                                                   | parentId                               | unitId                                 | appId                                  |
      | rls-groups-auditor      | without parent nor organizational unit                      | null                                   | null                                   | null                                   |
      | rls-group-manager       | without parent nor organizational unit                      | null                                   | null                                   | null                                   |
      | rls-group-manager       | under IT Department, in Company A, which they do not manage | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" | null                                   |
      | rls-accounts-admin      | without parent nor organizational unit                      | null                                   | null                                   | null                                   |
      | rls-accounts-auditor    | without parent nor organizational unit                      | null                                   | null                                   | null                                   |
      | rls-application-manager | linked to Intranet                                          | null                                   | null                                   | "00000000-0000-4000-8000-00000000e001" |
      | user1                   | without parent nor organizational unit                      | null                                   | null                                   | null                                   |

  Scenario Outline: 203 - Should return <status> when <caller> updates a group <placement>
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-203-<caller>",
        "name": "Rls group",
        "parentId": <parentId>,
        "organizationalUnitId": <unitId>,
        "applicationId": <appId>,
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'groupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'PUT' with body:
      """
      {
        "code": "rls-203-<caller>",
        "name": "Rls group updated",
        "parentId": <parentId>,
        "organizationalUnitId": <unitId>,
        "applicationId": <appId>,
        "extraParameters": {}
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                  | placement                               | parentId                               | unitId                                 | appId                                  | status |
      | superadmin              | without parent nor organizational unit  | null                                   | null                                   | null                                   | 200    |
      | rls-groups-admin        | without parent nor organizational unit  | null                                   | null                                   | null                                   | 200    |
      | rls-groups-auditor      | without parent nor organizational unit  | null                                   | null                                   | null                                   | 403    |
      | rls-ou-manager          | of Company B                            | null                                   | "00000000-0000-4000-8000-00000000000b" | null                                   | 200    |
      | rls-ou-manager          | of Division B1                          | null                                   | "00000000-0000-4000-8000-00000000000e" | null                                   | 200    |
      | rls-ou-manager          | of Company A                            | null                                   | "00000000-0000-4000-8000-00000000000a" | null                                   | 404    |
      | rls-group-manager       | under IT Department                     | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" | null                                   | 200    |
      | rls-group-manager       | under Developers                        | "00000000-0000-4000-8000-000000009004" | "00000000-0000-4000-8000-00000000000c" | null                                   | 200    |
      | rls-group-manager       | under IT Department, linked to Intranet | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" | "00000000-0000-4000-8000-00000000e001" | 404    |
      | rls-group-manager       | without parent nor organizational unit  | null                                   | null                                   | null                                   | 404    |
      | rls-accounts-admin      | without parent nor organizational unit  | null                                   | null                                   | null                                   | 403    |
      | rls-accounts-auditor    | without parent nor organizational unit  | null                                   | null                                   | null                                   | 403    |
      | rls-application-manager | linked to Intranet                      | null                                   | null                                   | "00000000-0000-4000-8000-00000000e001" | 403    |
      | user1                   | without parent nor organizational unit  | null                                   | null                                   | null                                   | 403    |

  Scenario Outline: 204 - Should return <status> when <caller> deletes a group <placement>
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-204-<caller>",
        "name": "Rls group",
        "parentId": <parentId>,
        "organizationalUnitId": <unitId>,
        "applicationId": <appId>,
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'groupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then  I expect status code is <cleanup>

    Examples:
      | caller                  | placement                              | parentId                               | unitId                                 | appId                                  | status | cleanup |
      | superadmin              | without parent nor organizational unit | null                                   | null                                   | null                                   | 204    | 404     |
      | rls-groups-admin        | without parent nor organizational unit | null                                   | null                                   | null                                   | 204    | 404     |
      | rls-groups-auditor      | without parent nor organizational unit | null                                   | null                                   | null                                   | 403    | 204     |
      | rls-ou-manager          | of Company B                           | null                                   | "00000000-0000-4000-8000-00000000000b" | null                                   | 204    | 404     |
      | rls-ou-manager          | of Division B1                         | null                                   | "00000000-0000-4000-8000-00000000000e" | null                                   | 204    | 404     |
      | rls-ou-manager          | of Company A                           | null                                   | "00000000-0000-4000-8000-00000000000a" | null                                   | 404    | 204     |
      | rls-group-manager       | under IT Department                    | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" | null                                   | 204    | 404     |
      | rls-group-manager       | under Developers                       | "00000000-0000-4000-8000-000000009004" | "00000000-0000-4000-8000-00000000000c" | null                                   | 204    | 404     |
      | rls-group-manager       | without parent nor organizational unit | null                                   | null                                   | null                                   | 404    | 204     |
      | rls-accounts-admin      | without parent nor organizational unit | null                                   | null                                   | null                                   | 403    | 204     |
      | rls-accounts-auditor    | without parent nor organizational unit | null                                   | null                                   | null                                   | 403    | 204     |
      | rls-application-manager | linked to Intranet                     | null                                   | null                                   | "00000000-0000-4000-8000-00000000e001" | 403    | 204     |
      | user1                   | without parent nor organizational unit | null                                   | null                                   | null                                   | 403    | 204     |

  Scenario: 205 - Should let rls-group-manager update a group they manage directly, but not delete it
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-205",
        "name": "Rls group",
        "parentId": null,
        "organizationalUnitId": null,
        "applicationId": null,
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'groupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.groupManagerId}}"
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["rls-group-manager"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'PUT' with body:
      """
      {
        "code": "rls-205",
        "name": "Rls group updated",
        "parentId": null,
        "organizationalUnitId": null,
        "applicationId": null,
        "extraParameters": {}
      }
      """
    Then  I expect status code is 200
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then  I expect status code is 403

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then  I expect status code is 204

  Scenario Outline: 206 - Should return <status> when <caller> moves a group <move>
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-206-<caller>",
        "name": "Rls group",
        "parentId": <parentId>,
        "organizationalUnitId": <unitId>,
        "applicationId": null,
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'groupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'PUT' with body:
      """
      {
        "code": "rls-206-<caller>",
        "name": "Rls group",
        "parentId": <newParentId>,
        "organizationalUnitId": <newUnitId>,
        "applicationId": null,
        "extraParameters": {}
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller            | move                                         | parentId                               | unitId                                 | newParentId                            | newUnitId                              | status |
      | superadmin        | from Company B to Company A                  | null                                   | "00000000-0000-4000-8000-00000000000b" | null                                   | "00000000-0000-4000-8000-00000000000a" | 200    |
      | rls-groups-admin  | from Company B to Company A                  | null                                   | "00000000-0000-4000-8000-00000000000b" | null                                   | "00000000-0000-4000-8000-00000000000a" | 200    |
      | rls-ou-manager    | from Company B to Division B1                | null                                   | "00000000-0000-4000-8000-00000000000b" | null                                   | "00000000-0000-4000-8000-00000000000e" | 200    |
      | rls-ou-manager    | from Company B to Company A                  | null                                   | "00000000-0000-4000-8000-00000000000b" | null                                   | "00000000-0000-4000-8000-00000000000a" | 404    |
      | rls-ou-manager    | from Company B to under IT Department        | null                                   | "00000000-0000-4000-8000-00000000000b" | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" | 404    |
      | rls-group-manager | from under IT Department to under Developers | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" | "00000000-0000-4000-8000-000000009004" | "00000000-0000-4000-8000-00000000000c" | 403    |
      | rls-group-manager | from under IT Department to Company A        | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" | null                                   | "00000000-0000-4000-8000-00000000000a" | 403    |

  Scenario Outline: 207 - Should keep the children of a group deleted by <caller>, without parent
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-207-<caller>-parent",
        "name": "Rls group",
        "parentId": <parentId>,
        "organizationalUnitId": <unitId>,
        "applicationId": null,
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'parentGroupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-207-<caller>-child",
        "name": "Rls group",
        "parentId": "{{ctx.parentGroupId}}",
        "organizationalUnitId": <unitId>,
        "applicationId": null,
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'childGroupId' as '{{response.body.id}}' in context

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.parentGroupId}}' with method 'DELETE'
    Then  I expect status code is 204

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.childGroupId}}' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.parentId}}' is ''
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.childGroupId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller            | parentId                               | unitId                                 |
      | rls-groups-admin  | null                                   | null                                   |
      | rls-ou-manager    | null                                   | "00000000-0000-4000-8000-00000000000b" |
      | rls-group-manager | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" |

  Scenario: 208 - Should keep the groups of an organizational unit deleted by rls-ou-admin, without organizational unit
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.companyBId}}",
        "name": "rls-208",
        "type": "rls",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-208",
        "name": "Rls group",
        "parentId": null,
        "organizationalUnitId": "{{ctx.ouId}}",
        "applicationId": null,
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'groupId' as '{{response.body.id}}' in context

    Given I set http header 'Authorization' with 'Bearer {{ ctx["rls-ou-admin"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}' with method 'DELETE'
    Then  I expect status code is 204

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.organizationalUnitId}}' is ''
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then  I expect status code is 204

  Scenario Outline: 209 - Should return 404 when <caller> creates a group <placement>, which they cannot read
    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-209-<caller>",
        "name": "Rls group",
        "parentId": <parentId>,
        "organizationalUnitId": <unitId>,
        "applicationId": <appId>,
        "extraParameters": {}
      }
      """
    Then  I expect status code is 404

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/groups?code=rls-209-<caller>' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '0'

    Examples:
      | caller            | placement                               | parentId                               | unitId                                 | appId                                  |
      | rls-groups-admin  | of Company B                            | null                                   | "00000000-0000-4000-8000-00000000000b" | null                                   |
      | rls-groups-admin  | linked to Intranet                      | null                                   | null                                   | "00000000-0000-4000-8000-00000000e001" |
      | rls-ou-manager    | of Company A                            | null                                   | "00000000-0000-4000-8000-00000000000a" | null                                   |
      | rls-group-manager | under IT Department, linked to Intranet | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" | "00000000-0000-4000-8000-00000000e001" |

  Scenario Outline: 210 - Should return 403 when rls-ou-manager moves a group <move>, which they can read but not manage
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-210",
        "name": "Rls group",
        "parentId": null,
        "organizationalUnitId": "{{ctx.companyBId}}",
        "applicationId": null,
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'groupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units/00000000-0000-4000-8000-00000000000a/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.ouManagerId}}",
        "roleId": "00000000-0000-4000-8000-00000000f001",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    When I request '{{env.E2E_API_URL}}/groups/00000000-0000-4000-8000-000000009002/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.ouManagerId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["rls-ou-manager"] }}'
    When  I request '{{env.E2E_API_URL}}/organizational-units/00000000-0000-4000-8000-00000000000a' with method 'GET'
    Then  I expect status code is 200
    When  I request '{{env.E2E_API_URL}}/groups/00000000-0000-4000-8000-000000009002' with method 'GET'
    Then  I expect status code is 200
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'PUT' with body:
      """
      {
        "code": "rls-210",
        "name": "Rls group",
        "parentId": <newParentId>,
        "organizationalUnitId": <newUnitId>,
        "applicationId": null,
        "extraParameters": {}
      }
      """
    Then  I expect status code is 403
    And   I expect '{{response.body.errorKey}}' is 'error.access.denied'

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.organizationalUnitId}}' is '{{ctx.companyBId}}'
    And   I expect '{{response.body.parentId}}' is ''
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then  I expect status code is 204
    When  I request '{{env.E2E_API_URL}}/groups/00000000-0000-4000-8000-000000009002/accounts/{{ctx.ouManagerId}}' with method 'DELETE'
    Then  I expect status code is 204
    When  I request '{{env.E2E_API_URL}}/organizational-units/00000000-0000-4000-8000-00000000000a/accounts/{{ctx.ouManagerId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | move                   | newParentId                            | newUnitId                              |
      | to Company A           | null                                   | "00000000-0000-4000-8000-00000000000a" |
      | under IT Department    | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000b" |

  Scenario: 211 - Should let the manager of a group read its parent, to update the group, but not change the parent
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-211-parent",
        "name": "Rls parent group",
        "parentId": null,
        "organizationalUnitId": null,
        "applicationId": null,
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'parentId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-211-child",
        "name": "Rls child group",
        "parentId": "{{ctx.parentId}}",
        "organizationalUnitId": null,
        "applicationId": null,
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'childId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.childId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}"
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["user1"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.parentId}}' with method 'GET'
    Then  I expect status code is 200
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.childId}}' with method 'PUT' with body:
      """
      {
        "code": "rls-211-child",
        "name": "Rls child group renamed",
        "parentId": "{{ctx.parentId}}",
        "organizationalUnitId": null,
        "applicationId": null,
        "extraParameters": {}
      }
      """
    Then  I expect status code is 200
    And   I expect '{{response.body.name}}' is 'Rls child group renamed'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.parentId}}' with method 'PUT' with body:
      """
      {
        "code": "rls-211-parent",
        "name": "Rls parent group renamed",
        "parentId": null,
        "organizationalUnitId": null,
        "applicationId": null,
        "extraParameters": {}
      }
      """
    Then  I expect status code is 403
    And   I expect '{{response.body.errorKey}}' is 'error.access.denied'

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.parentId}}' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.name}}' is 'Rls parent group'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.childId}}' with method 'DELETE'
    Then  I expect status code is 204
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.parentId}}' with method 'DELETE'
    Then  I expect status code is 204

  Scenario Outline: 212 - Should return <status> when <caller> moves a subgroup without organizational unit <move>
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-212-<caller>-<status>-a",
        "name": "Rls group",
        "parentId": <parentId>,
        "organizationalUnitId": <unitId>,
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'groupAId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-212-<caller>-<status>-b",
        "name": "Rls group",
        "parentId": <parentId>,
        "organizationalUnitId": <unitId>,
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'groupBId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-212-<caller>-<status>-child",
        "name": "Rls group",
        "parentId": "{{ctx.groupAId}}",
        "organizationalUnitId": null,
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'childGroupId' as '{{response.body.id}}' in context

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.childGroupId}}' with method 'PUT' with body:
      """
      {
        "code": "rls-212-<caller>-<status>-child",
        "name": "Rls group",
        "parentId": "{{ctx.groupBId}}",
        "organizationalUnitId": <newUnitId>,
        "extraParameters": {}
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.childGroupId}}' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.parentId}}' is '{{ctx.<newParent>}}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.childGroupId}}' with method 'DELETE'
    Then  I expect status code is 204
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupBId}}' with method 'DELETE'
    Then  I expect status code is 204
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupAId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller            | move                                                        | parentId                               | unitId                                 | newUnitId                              | status | newParent |
      | rls-ou-manager    | between two groups of Company B                             | null                                   | "00000000-0000-4000-8000-00000000000b" | null                                   | 200    | groupBId  |
      | rls-group-manager | between two groups under IT Department                      | "00000000-0000-4000-8000-000000009002" | null                                   | null                                   | 403    | groupAId  |
      | rls-group-manager | under IT Department, in Company A, which they do not manage | "00000000-0000-4000-8000-000000009002" | null                                   | "00000000-0000-4000-8000-00000000000a" | 403    | groupAId  |

  Scenario: 213 - Should return 403 when rls-ou-manager creates a group of Company B under IT Department, which they can read but not manage
    When I request '{{env.E2E_API_URL}}/groups/00000000-0000-4000-8000-000000009002/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.ouManagerId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["rls-ou-manager"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/00000000-0000-4000-8000-000000009002' with method 'GET'
    Then  I expect status code is 200
    When  I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-213",
        "name": "Rls group",
        "parentId": "00000000-0000-4000-8000-000000009002",
        "organizationalUnitId": "{{ctx.companyBId}}",
        "extraParameters": {}
      }
      """
    Then  I expect status code is 403
    And   I expect '{{response.body.errorKey}}' is 'error.access.denied'

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/groups?code=rls-213' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '0'
    When  I request '{{env.E2E_API_URL}}/groups/00000000-0000-4000-8000-000000009002/accounts/{{ctx.ouManagerId}}' with method 'DELETE'
    Then  I expect status code is 204

  ######################################################################
  ################## Members ###########################################
  ######################################################################

  Scenario Outline: 301 - Should return <status> when <caller> adds <account> to a group <placement>
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-301-<caller>",
        "name": "Rls group",
        "parentId": <parentId>,
        "organizationalUnitId": <unitId>,
        "applicationId": <appId>,
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'groupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ ctx["<accountId>"] }}",
        "extraParameters": {}
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                  | placement                              | parentId                               | unitId                                 | appId                                  | account                 | accountId            | status |
      | superadmin              | without parent nor organizational unit | null                                   | null                                   | null                                   | user3                   | user3Id              | 201    |
      | rls-groups-admin        | without parent nor organizational unit | null                                   | null                                   | null                                   | user3                   | user3Id              | 201    |
      | rls-groups-auditor      | without parent nor organizational unit | null                                   | null                                   | null                                   | user3                   | user3Id              | 403    |
      | rls-ou-manager          | of Company B                           | null                                   | "00000000-0000-4000-8000-00000000000b" | null                                   | user5                   | user5Id              | 201    |
      | rls-ou-manager          | of Division B1                         | null                                   | "00000000-0000-4000-8000-00000000000e" | null                                   | user5                   | user5Id              | 201    |
      | rls-ou-manager          | of Company A                           | null                                   | "00000000-0000-4000-8000-00000000000a" | null                                   | user5                   | user5Id              | 404    |
      | rls-group-manager       | under IT Department                    | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" | null                                   | user3                   | user3Id              | 201    |
      | rls-group-manager       | under Developers                       | "00000000-0000-4000-8000-000000009004" | "00000000-0000-4000-8000-00000000000c" | null                                   | user3                   | user3Id              | 201    |
      | rls-group-manager       | without parent nor organizational unit | null                                   | null                                   | null                                   | user3                   | user3Id              | 404    |
      | rls-accounts-admin      | without parent nor organizational unit | null                                   | null                                   | null                                   | user3                   | user3Id              | 403    |
      | rls-accounts-auditor    | without parent nor organizational unit | null                                   | null                                   | null                                   | user3                   | user3Id              | 403    |
      | rls-application-manager | linked to Intranet                     | null                                   | null                                   | "00000000-0000-4000-8000-00000000e001" | rls-application-manager | applicationManagerId | 403    |

  Scenario Outline: 302 - Should return <status> when <caller> removes a member from a group <placement>
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-302-<caller>",
        "name": "Rls group",
        "parentId": <parentId>,
        "organizationalUnitId": <unitId>,
        "applicationId": <appId>,
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'groupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/accounts/{{ctx.user1Id}}' with method 'DELETE'
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                  | placement                              | parentId                               | unitId                                 | appId                                  | status |
      | superadmin              | without parent nor organizational unit | null                                   | null                                   | null                                   | 204    |
      | rls-groups-admin        | without parent nor organizational unit | null                                   | null                                   | null                                   | 204    |
      | rls-groups-auditor      | without parent nor organizational unit | null                                   | null                                   | null                                   | 403    |
      | rls-ou-manager          | of Company B                           | null                                   | "00000000-0000-4000-8000-00000000000b" | null                                   | 204    |
      | rls-ou-manager          | of Division B1                         | null                                   | "00000000-0000-4000-8000-00000000000e" | null                                   | 204    |
      | rls-ou-manager          | of Company A                           | null                                   | "00000000-0000-4000-8000-00000000000a" | null                                   | 404    |
      | rls-group-manager       | under IT Department                    | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" | null                                   | 204    |
      | rls-group-manager       | under Developers                       | "00000000-0000-4000-8000-000000009004" | "00000000-0000-4000-8000-00000000000c" | null                                   | 204    |
      | rls-group-manager       | without parent nor organizational unit | null                                   | null                                   | null                                   | 404    |
      | rls-accounts-admin      | without parent nor organizational unit | null                                   | null                                   | null                                   | 403    |
      | rls-accounts-auditor    | without parent nor organizational unit | null                                   | null                                   | null                                   | 403    |
      | rls-application-manager | linked to Intranet                     | null                                   | null                                   | "00000000-0000-4000-8000-00000000e001" | 404    |
      | user1                   | without parent nor organizational unit | null                                   | null                                   | null                                   | 403    |

  ######################################################################
  ################## Managers ##########################################
  ######################################################################

  Scenario Outline: 401 - Should return <total> managers when <caller> lists the managers of a group <placement>
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-401-<caller>",
        "name": "Rls group",
        "parentId": <parentId>,
        "organizationalUnitId": <unitId>,
        "applicationId": null,
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'groupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user3Id}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user3Id}}"
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/managers' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '<total>'

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller               | placement           | parentId                               | unitId                                 | total |
      | superadmin           | under IT Department | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" | 1     |
      | rls-groups-admin     | under IT Department | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" | 1     |
      | rls-groups-auditor   | under IT Department | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" | 1     |
      | rls-ou-manager       | of Company B        | null                                   | "00000000-0000-4000-8000-00000000000b" | 1     |
      | rls-ou-manager       | of Division B1      | null                                   | "00000000-0000-4000-8000-00000000000e" | 1     |
      | rls-group-manager    | under IT Department | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" | 1     |
      | rls-group-manager    | under Developers    | "00000000-0000-4000-8000-000000009004" | "00000000-0000-4000-8000-00000000000c" | 1     |
      | rls-accounts-admin   | under IT Department | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" | 0     |
      | rls-accounts-auditor | under IT Department | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" | 0     |
      | user1                | under IT Department | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" | 0     |

  Scenario Outline: 402 - Should return <status> when <caller> names <account> manager of a group <placement>
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-402-<caller>",
        "name": "Rls group",
        "parentId": <parentId>,
        "organizationalUnitId": <unitId>,
        "applicationId": <appId>,
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'groupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ ctx["<accountId>"] }}"
      }
      """
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                  | placement                              | parentId                               | unitId                                 | appId                                  | account                 | accountId            | status |
      | superadmin              | without parent nor organizational unit | null                                   | null                                   | null                                   | user3                   | user3Id              | 201    |
      | rls-groups-admin        | without parent nor organizational unit | null                                   | null                                   | null                                   | user3                   | user3Id              | 201    |
      | rls-groups-auditor      | without parent nor organizational unit | null                                   | null                                   | null                                   | user3                   | user3Id              | 403    |
      | rls-ou-manager          | of Company B                           | null                                   | "00000000-0000-4000-8000-00000000000b" | null                                   | user5                   | user5Id              | 201    |
      | rls-ou-manager          | of Division B1                         | null                                   | "00000000-0000-4000-8000-00000000000e" | null                                   | user5                   | user5Id              | 201    |
      | rls-ou-manager          | of Company A                           | null                                   | "00000000-0000-4000-8000-00000000000a" | null                                   | user5                   | user5Id              | 404    |
      | rls-group-manager       | under IT Department                    | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" | null                                   | user3                   | user3Id              | 201    |
      | rls-group-manager       | under Developers                       | "00000000-0000-4000-8000-000000009004" | "00000000-0000-4000-8000-00000000000c" | null                                   | user3                   | user3Id              | 201    |
      | rls-group-manager       | without parent nor organizational unit | null                                   | null                                   | null                                   | user3                   | user3Id              | 404    |
      | rls-accounts-admin      | without parent nor organizational unit | null                                   | null                                   | null                                   | user3                   | user3Id              | 403    |
      | rls-application-manager | linked to Intranet                     | null                                   | null                                   | "00000000-0000-4000-8000-00000000e001" | rls-application-manager | applicationManagerId | 403    |
      | user1                   | without parent nor organizational unit | null                                   | null                                   | null                                   | user1                   | user1Id              | 403    |

  Scenario Outline: 403 - Should return <status> when <caller> removes a manager of a group <placement>
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "rls-403-<caller>",
        "name": "Rls group",
        "parentId": <parentId>,
        "organizationalUnitId": <unitId>,
        "applicationId": <appId>,
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'groupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/accounts' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}"
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ ctx["<caller>"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/managers/{{ctx.user1Id}}' with method 'DELETE'
    Then  I expect status code is <status>

    Given I set http header 'Authorization' with 'Bearer {{ ctx["superadmin"] }}'
    When  I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller             | placement                              | parentId                               | unitId                                 | appId | status |
      | superadmin         | without parent nor organizational unit | null                                   | null                                   | null  | 204    |
      | rls-groups-admin   | without parent nor organizational unit | null                                   | null                                   | null  | 204    |
      | rls-groups-auditor | without parent nor organizational unit | null                                   | null                                   | null  | 403    |
      | rls-ou-manager     | of Company B                           | null                                   | "00000000-0000-4000-8000-00000000000b" | null  | 204    |
      | rls-ou-manager     | of Division B1                         | null                                   | "00000000-0000-4000-8000-00000000000e" | null  | 204    |
      | rls-ou-manager     | of Company A                           | null                                   | "00000000-0000-4000-8000-00000000000a" | null  | 404    |
      | rls-group-manager  | under IT Department                    | "00000000-0000-4000-8000-000000009002" | "00000000-0000-4000-8000-00000000000a" | null  | 204    |
      | rls-group-manager  | under Developers                       | "00000000-0000-4000-8000-000000009004" | "00000000-0000-4000-8000-00000000000c" | null  | 204    |
      | rls-group-manager  | without parent nor organizational unit | null                                   | null                                   | null  | 404    |
      | rls-accounts-admin | without parent nor organizational unit | null                                   | null                                   | null  | 404    |
      | user1              | without parent nor organizational unit | null                                   | null                                   | null  | 204    |
