Feature: Test API current user permissions endpoint

  # Note: Background logs in three users and stores the root organizational unit ID in context.
  # - admin, which holds every global role in the e2e environment, creates and deletes the fixtures
  #   (organizational units, groups, applications) and names the managers;
  # - user2 (00000000-0000-4000-8000-00000000a003) calls GET /me/permissions: Background removes its global roles and
  #   its manager records, so that each scenario starts from a user without any permission;
  # - norole (00000000-0000-4000-8000-00000000a013), an account without any role, calls it in 101.
  # Two seeded accounts log in within their own scenario:
  # - rls-accounts-auditor (00000000-0000-4000-8000-00000000c002), which holds ACCOUNTS_AUDITOR only, calls it in 108;
  # - superadmin (00000000-0000-4000-8000-00000000a014), the SUPER_ADMIN of the e2e environment (LINID_SUPER_ADMIN_SUB),
  #   calls it in 110.
  # admin grants and revokes the global roles through the API. Background also removes in SQL, as the database
  # administrator, the global roles of user1 (00000000-0000-4000-8000-00000000a002) and superadmin, granted in 108 and
  # 110: a failed scenario neither leaves them to the other features nor makes the next grant fail, since the API
  # refuses a role already held.
  # The identifiers are random: the scenarios check the content of the lists and their length, not their order.
  # Deleting an organizational unit, a group or an application cascades to its managers.

  ################## Find (GET /me/permissions) ##################
  ## 101 Should return no permission to the current user without any role
  ## 102 Should return the global roles of the current user
  ## 103 Should return the organizational units managed by the current user with their child units
  ## 104 Should return to the current user the groups of the organizational units they manage with their child groups
  ## 105 Should return the groups managed by the current user with their child groups
  ## 106 Should return the applications managed by the current user without the groups of these applications
  ## 107 Should return once to the current user an organizational unit or a group reached through several paths
  ## 108 Should return only their own permissions to a current user who can read those of other accounts
  ## 109 Should return 401 to a current user without any Authorization header
  ## 110 Should flag the current user who is the SUPER_ADMIN and add their stored permissions

  Background:
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=admin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'adminToken' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=user2&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'userToken' as '{{response.body.access_token}}' in context
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=norole&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'noRoleToken' as '{{response.body.access_token}}' in context
    And   I store 'adminId' as '00000000-0000-4000-8000-00000000a001' in context
    And   I store 'user1Id' as '00000000-0000-4000-8000-00000000a002' in context
    And   I store 'user2Id' as '00000000-0000-4000-8000-00000000a003' in context
    And   I store 'noRoleId' as '00000000-0000-4000-8000-00000000a013' in context
    And   I store 'superAdminId' as '00000000-0000-4000-8000-00000000a014' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.adminToken}}'
    And   I set http header 'Content-Type' with 'application/json'

    When I request '{{env.E2E_API_URL}}/organizational-units?name=root&type=root' with method 'GET'
    Then I expect status code is 200
    And  I store 'rootId' as '{{response.body.content[0].id}}' in context

    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "DELETE FROM global_roles WHERE act_id IN ('{{ctx.user1Id}}', '{{ctx.user2Id}}', '{{ctx.superAdminId}}')"
    And   I execute sql request "DELETE FROM organizational_unit_managers WHERE act_id = '{{ctx.user2Id}}'"
    And   I execute sql request "DELETE FROM group_managers WHERE act_id = '{{ctx.user2Id}}'"
    And   I execute sql request "DELETE FROM application_managers WHERE act_id = '{{ctx.user2Id}}'"

  ######################################################################
  ################## Find (GET /me/permissions) ########################
  ######################################################################

  Scenario: 101 - Should return no permission to the current user without any role
    Given I set http header 'Authorization' with 'Bearer {{ctx.noRoleToken}}'
    When I request '{{env.E2E_API_URL}}/me/permissions' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.accountId}}' is '{{ctx.noRoleId}}'
    And  I expect '{{response.body.superAdmin}}' is 'false'
    And  I expect '{{response.body.globalRoles.length}}' is '0'
    And  I expect '{{response.body.organizationalUnitIds.length}}' is '0'
    And  I expect '{{response.body.groupIds.length}}' is '0'
    And  I expect '{{response.body.applicationIds.length}}' is '0'

  Scenario: 102 - Should return the global roles of the current user
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.user2Id}}/global-roles/ROLES_AUDITOR' with method 'POST'
    Then I expect status code is 201
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.user2Id}}/global-roles/GROUPS_ADMIN' with method 'POST'
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ctx.userToken}}'
    When I request '{{env.E2E_API_URL}}/me/permissions' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.accountId}}' is '{{ctx.user2Id}}'
    And  I expect '{{response.body.superAdmin}}' is 'false'
    And  I expect '{{response.body.globalRoles.length}}' is '2'
    And  I expect '{{response.body.globalRoles}}' contains 'ROLES_AUDITOR'
    And  I expect '{{response.body.globalRoles}}' contains 'GROUPS_ADMIN'
    And  I expect '{{response.body.organizationalUnitIds.length}}' is '0'
    And  I expect '{{response.body.groupIds.length}}' is '0'
    And  I expect '{{response.body.applicationIds.length}}' is '0'

    Given I set http header 'Authorization' with 'Bearer {{ctx.adminToken}}'
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.user2Id}}/global-roles/ROLES_AUDITOR' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.user2Id}}/global-roles/GROUPS_ADMIN' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 103 - Should return the organizational units managed by the current user with their child units
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootId}}",
        "name": "permissions-103-parent",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'parentOuId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.parentOuId}}",
        "name": "permissions-103-child",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'childOuId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootId}}",
        "name": "permissions-103-other",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'otherOuId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.parentOuId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user2Id}}"
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ctx.userToken}}'
    When I request '{{env.E2E_API_URL}}/me/permissions' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.organizationalUnitIds.length}}' is '2'
    And  I expect '{{response.body.organizationalUnitIds}}' contains '{{ctx.parentOuId}}'
    And  I expect '{{response.body.organizationalUnitIds}}' contains '{{ctx.childOuId}}'
    And  I expect '{{response.body.organizationalUnitIds}}' not contains '{{ctx.otherOuId}}'
    And  I expect '{{response.body.globalRoles.length}}' is '0'
    And  I expect '{{response.body.groupIds.length}}' is '0'
    And  I expect '{{response.body.applicationIds.length}}' is '0'

    Given I set http header 'Authorization' with 'Bearer {{ctx.adminToken}}'
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.childOuId}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.parentOuId}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.otherOuId}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 104 - Should return to the current user the groups of the organizational units they manage with their child groups
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootId}}",
        "name": "permissions-104-parent",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'parentOuId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.parentOuId}}",
        "name": "permissions-104-child",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'childOuId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "permissions-104-ou-group",
        "name": "Permissions 104 group of the child unit",
        "organizationalUnitId": "{{ctx.childOuId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouGroupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "permissions-104-child-group",
        "name": "Permissions 104 child group without unit",
        "parentId": "{{ctx.ouGroupId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'childGroupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "permissions-104-other-group",
        "name": "Permissions 104 other group",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'otherGroupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.parentOuId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user2Id}}"
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ctx.userToken}}'
    When I request '{{env.E2E_API_URL}}/me/permissions' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.groupIds.length}}' is '2'
    And  I expect '{{response.body.groupIds}}' contains '{{ctx.ouGroupId}}'
    And  I expect '{{response.body.groupIds}}' contains '{{ctx.childGroupId}}'
    And  I expect '{{response.body.groupIds}}' not contains '{{ctx.otherGroupId}}'
    And  I expect '{{response.body.organizationalUnitIds.length}}' is '2'

    Given I set http header 'Authorization' with 'Bearer {{ctx.adminToken}}'
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.childGroupId}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.ouGroupId}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.otherGroupId}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.childOuId}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.parentOuId}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 105 - Should return the groups managed by the current user with their child groups
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "permissions-105-parent",
        "name": "Permissions 105 parent group",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'parentGroupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "permissions-105-child",
        "name": "Permissions 105 child group",
        "parentId": "{{ctx.parentGroupId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'childGroupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "permissions-105-grandchild",
        "name": "Permissions 105 grandchild group",
        "parentId": "{{ctx.childGroupId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'grandchildGroupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "permissions-105-other",
        "name": "Permissions 105 other group",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'otherGroupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.parentGroupId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user2Id}}"
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ctx.userToken}}'
    When I request '{{env.E2E_API_URL}}/me/permissions' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.groupIds.length}}' is '3'
    And  I expect '{{response.body.groupIds}}' contains '{{ctx.parentGroupId}}'
    And  I expect '{{response.body.groupIds}}' contains '{{ctx.childGroupId}}'
    And  I expect '{{response.body.groupIds}}' contains '{{ctx.grandchildGroupId}}'
    And  I expect '{{response.body.groupIds}}' not contains '{{ctx.otherGroupId}}'
    And  I expect '{{response.body.organizationalUnitIds.length}}' is '0'

    Given I set http header 'Authorization' with 'Bearer {{ctx.adminToken}}'
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.grandchildGroupId}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.childGroupId}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.parentGroupId}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.otherGroupId}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 106 - Should return the applications managed by the current user without the groups of these applications
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "permissions-106-managed",
        "name": "Permissions 106 managed application",
        "type": "OIDC",
        "claimsTemplate": "{}"
      }
      """
    Then I expect status code is 201
    And  I store 'appId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "permissions-106-other",
        "name": "Permissions 106 other application",
        "type": "OIDC",
        "claimsTemplate": "{}"
      }
      """
    Then I expect status code is 201
    And  I store 'otherAppId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "permissions-106-app-group",
        "name": "Permissions 106 group of the managed application",
        "applicationId": "{{ctx.appId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'appGroupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user2Id}}"
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ctx.userToken}}'
    When I request '{{env.E2E_API_URL}}/me/permissions' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.applicationIds.length}}' is '1'
    And  I expect '{{response.body.applicationIds[0]}}' is '{{ctx.appId}}'
    And  I expect '{{response.body.groupIds.length}}' is '0'

    Given I set http header 'Authorization' with 'Bearer {{ctx.adminToken}}'
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.appGroupId}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.appId}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.otherAppId}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 107 - Should return once to the current user an organizational unit or a group reached through several paths
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootId}}",
        "name": "permissions-107-parent",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'parentOuId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.parentOuId}}",
        "name": "permissions-107-child",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'childOuId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "permissions-107-group",
        "name": "Permissions 107 group of the child unit",
        "organizationalUnitId": "{{ctx.childOuId}}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'groupId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.parentOuId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user2Id}}"
      }
      """
    Then I expect status code is 201
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.childOuId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user2Id}}"
      }
      """
    Then I expect status code is 201
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user2Id}}"
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with 'Bearer {{ctx.userToken}}'
    When I request '{{env.E2E_API_URL}}/me/permissions' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.organizationalUnitIds.length}}' is '2'
    And  I expect '{{response.body.organizationalUnitIds}}' contains '{{ctx.parentOuId}}'
    And  I expect '{{response.body.organizationalUnitIds}}' contains '{{ctx.childOuId}}'
    And  I expect '{{response.body.groupIds.length}}' is '1'
    And  I expect '{{response.body.groupIds[0]}}' is '{{ctx.groupId}}'

    Given I set http header 'Authorization' with 'Bearer {{ctx.adminToken}}'
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.childOuId}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.parentOuId}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 108 - Should return only their own permissions to a current user who can read those of other accounts
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.user1Id}}/global-roles/GROUPS_AUDITOR' with method 'POST'
    Then I expect status code is 201
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootId}}",
        "name": "permissions-108",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user1Id}}"
      }
      """
    Then I expect status code is 201

    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-accounts-auditor&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'auditorToken' as '{{response.body.access_token}}' in context
    And   I store 'auditorId' as '00000000-0000-4000-8000-00000000c002' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.auditorToken}}'
    And   I set http header 'Content-Type' with 'application/json'
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.user1Id}}/global-roles' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.content[0].role}}' is 'GROUPS_AUDITOR'
    When I request '{{env.E2E_API_URL}}/me/permissions' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.accountId}}' is '{{ctx.auditorId}}'
    And  I expect '{{response.body.globalRoles.length}}' is '1'
    And  I expect '{{response.body.globalRoles[0]}}' is 'ACCOUNTS_AUDITOR'
    And  I expect '{{response.body.organizationalUnitIds.length}}' is '0'

    Given I set http header 'Authorization' with 'Bearer {{ctx.adminToken}}'
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.user1Id}}/global-roles/GROUPS_AUDITOR' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 109 - Should return 401 to a current user without any Authorization header
    Given I set http header 'Authorization' with ''
    When  I request '{{env.E2E_API_URL}}/me/permissions' with method 'GET'
    Then  I expect status code is 401
    And   I expect http header 'WWW-Authenticate' contains 'Bearer'

  Scenario: 110 - Should flag the current user who is the SUPER_ADMIN and add their stored permissions
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=superadmin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'superAdminToken' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.superAdminToken}}'
    And   I set http header 'Content-Type' with 'application/json'

    When I request '{{env.E2E_API_URL}}/me/permissions' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.accountId}}' is '{{ctx.superAdminId}}'
    And  I expect '{{response.body.superAdmin}}' is 'true'

    Given I set http header 'Authorization' with 'Bearer {{ctx.adminToken}}'
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.superAdminId}}/global-roles/ACCOUNTS_AUDITOR' with method 'POST'
    Then I expect status code is 201
    Given I set http header 'Authorization' with 'Bearer {{ctx.superAdminToken}}'
    When I request '{{env.E2E_API_URL}}/me/permissions' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.superAdmin}}' is 'true'
    And  I expect '{{response.body.globalRoles}}' contains 'ACCOUNTS_AUDITOR'

    Given I set http header 'Authorization' with 'Bearer {{ctx.adminToken}}'
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.superAdminId}}/global-roles/ACCOUNTS_AUDITOR' with method 'DELETE'
    Then I expect status code is 204
