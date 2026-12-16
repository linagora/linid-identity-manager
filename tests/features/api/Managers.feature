Feature: Test the managers table shared by the organizational units, groups and applications

  # Note: the managers of the organizational units, groups and applications share the managers table. Each row sets
  # exactly one of oun_id, grp_id and app_id, each with its own foreign key; the database generates resource_type and
  # resource_id from it. The endpoints of each resource are tested in OrganizationalUnitManagers, GroupManagers and
  # ApplicationManagers; this feature checks what they share at the database level.
  # Background logs in admin, which creates and deletes the fixtures, and stores the root organizational unit and the
  # LINID application IDs in context. Seeded accounts: user1 (00000000-0000-4000-8000-00000000a002) and user2
  # (00000000-0000-4000-8000-00000000a003).

  ################## Managers table ##################
  ## 101 Should reject a row of the managers table without any managed resource
  ## 102 Should reject a row of the managers table with two managed resources
  ## 103 Should generate the type and the identifier of the resource of each row of the managers table
  ## 104 Should audit the managed resource of a row of the managers table and leave the other resources null
  ## 105 Should keep apart in the managers table the managers of an organizational unit and a group sharing an ID

  Background:
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=admin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'adminToken' as '{{response.body.access_token}}' in context
    And   I store 'user1Id' as '00000000-0000-4000-8000-00000000a002' in context
    And   I store 'user2Id' as '00000000-0000-4000-8000-00000000a003' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.adminToken}}'
    And   I set http header 'Content-Type' with 'application/json'
    And   I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"

    When I request '{{env.E2E_API_URL}}/organizational-units?name=root&type=root' with method 'GET'
    Then I expect status code is 200
    And  I store 'rootId' as '{{response.body.content[0].id}}' in context

    When I request '{{env.E2E_API_URL}}/applications?code=LINID' with method 'GET'
    Then I expect status code is 200
    And  I store 'linidId' as '{{response.body.content[0].id}}' in context

  ######################################################################
  ################## Managers table ####################################
  ######################################################################

  Scenario: 101 - Should reject a row of the managers table without any managed resource
    # The block raises 'row accepted' when the insert passes, and swallows only the check violation.
    When I execute sql request "DO $$ BEGIN INSERT INTO managers (act_id, created_by, updated_by) VALUES ('{{ctx.user2Id}}', '{{ctx.user1Id}}', '{{ctx.user1Id}}'); RAISE EXCEPTION 'row accepted'; EXCEPTION WHEN check_violation THEN NULL; END $$"
    And  I execute sql request "SELECT mgr_id FROM managers WHERE act_id = $1 AND resource_id IS NULL" with values:
      """
      [
        "{{ctx.user2Id}}"
      ]
      """
    Then I expect 0 database results

  Scenario: 102 - Should reject a row of the managers table with two managed resources
    # Both resources exist: only the check constraint can reject the row.
    When I execute sql request "DO $$ BEGIN INSERT INTO managers (oun_id, app_id, act_id, created_by, updated_by) VALUES ('{{ctx.rootId}}', '{{ctx.linidId}}', '{{ctx.user2Id}}', '{{ctx.user1Id}}', '{{ctx.user1Id}}'); RAISE EXCEPTION 'row accepted'; EXCEPTION WHEN check_violation THEN NULL; END $$"
    And  I execute sql request "SELECT mgr_id FROM managers WHERE act_id = $1 AND oun_id = $2" with values:
      """
      [
        "{{ctx.user2Id}}",
        "{{ctx.rootId}}"
      ]
      """
    Then I expect 0 database results

  Scenario: 103 - Should generate the type and the identifier of the resource of each row of the managers table
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootId}}",
        "name": "ou-managers-103",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouId' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "grp-managers-103",
        "name": "Group managers 103",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'groupId' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}/managers' with method 'POST' with body:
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

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.linidId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user2Id}}"
      }
      """
    Then I expect status code is 201

    When I execute sql request "SELECT resource_type, resource_id, oun_id, grp_id, app_id FROM managers WHERE act_id = $1 AND resource_id IN ($2, $3, $4) ORDER BY resource_type" with values:
      """
      [
        "{{ctx.user2Id}}",
        "{{ctx.ouId}}",
        "{{ctx.groupId}}",
        "{{ctx.linidId}}"
      ]
      """
    Then I expect 3 database results
    And  I expect '{{ctx.dbResults[0].resource_type}}' is 'APPLICATION'
    And  I expect '{{ctx.dbResults[0].resource_id}}' is '{{ctx.linidId}}'
    And  I expect '{{ctx.dbResults[0].app_id}}' is '{{ctx.linidId}}'
    And  I expect '{{ctx.dbResults[1].resource_type}}' is 'GROUP'
    And  I expect '{{ctx.dbResults[1].resource_id}}' is '{{ctx.groupId}}'
    And  I expect '{{ctx.dbResults[1].grp_id}}' is '{{ctx.groupId}}'
    And  I expect '{{ctx.dbResults[2].resource_type}}' is 'ORGANIZATIONAL_UNIT'
    And  I expect '{{ctx.dbResults[2].resource_id}}' is '{{ctx.ouId}}'
    And  I expect '{{ctx.dbResults[2].oun_id}}' is '{{ctx.ouId}}'

    When I execute sql request "SELECT resource_type, resource_id FROM managers_view WHERE act_id = $1 AND resource_id IN ($2, $3, $4) ORDER BY resource_type" with values:
      """
      [
        "{{ctx.user2Id}}",
        "{{ctx.ouId}}",
        "{{ctx.groupId}}",
        "{{ctx.linidId}}"
      ]
      """
    Then I expect 3 database results
    And  I expect '{{ctx.dbResults[0].resource_type}}' is 'APPLICATION'
    And  I expect '{{ctx.dbResults[1].resource_type}}' is 'GROUP'
    And  I expect '{{ctx.dbResults[2].resource_type}}' is 'ORGANIZATIONAL_UNIT'

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.linidId}}/managers/{{ctx.user2Id}}' with method 'DELETE'
    Then I expect status code is 204

    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then I expect status code is 204

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 104 - Should audit the managed resource of a row of the managers table and leave the other resources null
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "grp-managers-104",
        "name": "Group managers 104",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'groupId' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user2Id}}"
      }
      """
    Then I expect status code is 201
    And  I store 'managerId' as '{{response.body.id}}' in context

    When I execute sql request "SELECT payload->'group'->>'code' AS group_code, jsonb_typeof(payload->'organizational_unit') AS organizational_unit, jsonb_typeof(payload->'application') AS application, payload->'row'->>'resource_type' AS resource_type FROM audit WHERE table_name = 'managers' AND record_id = $1 AND operation = 'INSERT'" with values:
      """
      [
        "{{ctx.managerId}}"
      ]
      """
    Then I expect 1 database results
    And  I expect '{{ctx.dbResults[0].group_code}}' is 'grp-managers-104'
    And  I expect '{{ctx.dbResults[0].organizational_unit}}' is 'null'
    And  I expect '{{ctx.dbResults[0].application}}' is 'null'
    And  I expect '{{ctx.dbResults[0].resource_type}}' is 'GROUP'

    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 105 - Should keep apart in the managers table the managers of an organizational unit and a group sharing an ID
    # The group takes the ID of the organizational unit, as a script or a seed choosing its IDs by hand may do.
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootId}}",
        "name": "ou-managers-105",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'sharedId' as '{{response.body.id}}' in context

    When I execute sql request "INSERT INTO groups (grp_id, code, name, created_by, updated_by) VALUES ($1, 'grp-managers-105', 'Group managers 105', $2, $2)" with values:
      """
      [
        "{{ctx.sharedId}}",
        "{{ctx.user1Id}}"
      ]
      """
    And  I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.sharedId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user2Id}}"
      }
      """
    Then I expect status code is 201

    When I request '{{env.E2E_API_URL}}/groups/{{ctx.sharedId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "{{ctx.user2Id}}"
      }
      """
    Then I expect status code is 201

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.sharedId}}/managers' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.totalElements}}' is '1'

    When I request '{{env.E2E_API_URL}}/groups/{{ctx.sharedId}}/managers' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.totalElements}}' is '1'

    # Removing the manager of the group leaves the manager of the organizational unit.
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.sharedId}}/managers/{{ctx.user2Id}}' with method 'DELETE'
    Then I expect status code is 204

    When I execute sql request "SELECT resource_type FROM managers WHERE resource_id = $1 AND act_id = $2" with values:
      """
      [
        "{{ctx.sharedId}}",
        "{{ctx.user2Id}}"
      ]
      """
    Then I expect 1 database results
    And  I expect '{{ctx.dbResults[0].resource_type}}' is 'ORGANIZATIONAL_UNIT'

    When I request '{{env.E2E_API_URL}}/groups/{{ctx.sharedId}}' with method 'DELETE'
    Then I expect status code is 204

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.sharedId}}' with method 'DELETE'
    Then I expect status code is 204
