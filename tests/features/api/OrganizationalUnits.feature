Feature: Test API Organizational unit endpoints

  # Note: Background handles authentication before each Scenario
  #       and storing root organisation unit ID in context.
  # Scenario 101 overrides the Authorization header to test 401 behavior.

  ################## Authentication #######################
  ## 101 Should return 401 without valid authentication on organizational unit

  ################## Create (POST /organizational-units) ##############
  ## 201 Should create an organizational unit with valid data
  ## 202 Should return 400 with missing required field "<field>"
  ## 203 Should return 400 with root name/type
  ## 204 Should return 404 with unknown parent
  ## 205 Should return 400 with another organizational unit with same name and type
  ## 206 Should create an organizational unit with empty extra parameters when they are omitted

  ################## Find All (GET /organizational-units) #############
  ## 301 Should return paginated list of organizational-units
  ## 302 Should filter organizational units by functional role
  ## 303 Should return one hierarchy path per route to the root in the list
  ## 304 Should return the first parent of each organizational unit, and no parent for the root

  ################## Find By Id (GET /organizational-units/{id}) ######
  ## 401 Should return 200 for existing organizational unit
  ## 402 Should return 404 for unknown organizational unit id
  ## 403 Should return the hierarchy paths of the root and of a child of a multi-parent organizational unit
  ## 404 Should start the hierarchy paths at the child of a deleted organizational unit

  ################## Delete (DELETE /organizational-units/{id}) #######
  ## 501 Should return 204 when deleting existing organizational unit
  ## 502 Should return 400 when deleting root organizational unit

  ################## Update (PUT /organizational-units/{id}) #######
  ## 601 Should return 200 update only name and type
  ## 602 Should return 400 when trying to set root as <field>
  ## 603 Should return 400 when trying to update root organizational unit
  ## 604 Should return 400 when trying to update another organizational unit with same name and type
  ## 605 Should keep the extra parameters when the update payload omits them

  ################## Suspend (PUT /organizational-units/{id}/lifecycle/suspend) #######
  ## 701 Should auto-create a non-suspended lifecycle when the organizational unit is created
  ## 702 Should set a future suspension period and expose it in retrieval endpoints
  ## 703 Should accept an open-ended (permanent) future suspension
  ## 704 Should return 400 when suspensionPeriod is missing
  ## 705 Should return 400 when the suspension period start is after its end
  ## 706 Should return 400 when the suspension period start is in the past
  ## 707 Should return 400 when the suspension period end is in the past
  ## 708 Should return 404 when suspending an unknown organizational unit

  ################## Reactivate (PUT /organizational-units/{id}/lifecycle/reactivate) #######
  ## 709 Should reactivate a suspended organizational unit with a justification comment
  ## 710 Should return 400 when reactivating an organizational unit that is not suspended
  ## 711 Should return 404 when reactivating an unknown organizational unit

  ################## Find accounts of O.U. (GET /organizational-units/{id}/accounts) #######
  ## 801 Should return <user> for <ou> organizational-unit

  ################## Closure paths (organizational_unit_closures) #######
  ## 901 Should remove the closure paths of a detached organizational unit and of its descendants
  ## 902 Should keep the closure paths still reached through another parent when a parent is detached
  ## 903 Should hold the lock of the organizational unit hierarchy until the end of the transaction

  Background:
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=admin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'accessToken' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.accessToken}}'
    And   I set http header 'Content-Type' with 'application/json'

    When I request '{{env.E2E_API_URL}}/organizational-units?name=root&type=root' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{ response.body.content.length}}' is "1"
    And  I store 'rootID' as '{{response.body.content[0].id}}' in context

  ####################################################
  ################## Authentication ##################
  ####################################################

  Scenario: 101 - Should return 401 without valid authentication on organizational unit
    Given I set http header 'Authorization' with 'Bearer badtoken'
    When  I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "test",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then  I expect status code is 401

  ################################################################
  ################## Create (POST /organizational-units) #########
  ################################################################
  Scenario: 201 - Should create an organizational unit with valid data
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "test",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I expect '{{response.body | dump}}' as 'json' to have length 8
    And  I expect '{{response.body.id}}' is not empty
    And  I expect '{{response.body.name}}' is 'test'
    And  I expect '{{response.body.type}}' is 'test'
    And  I expect '{{response.body.extraParameters | dump}}' is '{}'
    And  I expect '{{response.body.createdBy}}' is not empty
    And  I expect '{{response.body.updatedBy}}' is not empty
    And  I expect '{{response.body.insertDate}}' is not empty
    And  I expect '{{response.body.updateDate}}' is not empty

    When I request '{{env.E2E_API_URL}}/organizational-units/{{response.body.id}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario Outline: 202 - Should return 400 with missing required field "<field>"
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": <parent>,
        "name": <name>,
        "type": <type>,
        "extraParameters": {}
      }
      """
    Then I expect status code is 400
    And  I expect '{{response.body.error}}' is 'Validation failed'
    And  I expect '{{response.body.errorKey}}' is 'error.validation'
    And  I expect '{{response.body.status}}' is '400'

    Examples:
      | field  | parent           | name   | type |
      | parent | null             | null   | null |
      | name   | "{{ctx.rootID}}" | null   | null |
      | type   | "{{ctx.rootID}}" | "test" | null |

  Scenario Outline: 203 - Should return 400 with root name/type
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "<name>",
        "type": "<type>",
        "extraParameters": {}
      }
      """
    Then I expect status code is 400
    And  I expect '{{response.body.error}}' is "The organizational unit name/type 'root' is reserved for system use."
    And  I expect '{{response.body.errorKey}}' is 'error.organizational.unit.root'
    And  I expect '{{response.body.status}}' is '400'

    Examples:
      | name | type |
      | root | root |
      | root | test |
      | test | root |

  Scenario: 204 - Should return 404 with unknown parent
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "test1",
        "type": "test1",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'parentID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.parentID}}' with method 'DELETE'
    Then I expect status code is 204

    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.parentID}}",
        "name": "test2",
        "type": "test2",
        "extraParameters": {}
      }
      """
    Then I expect status code is 404
    And  I expect '{{response.body.error}}' is 'Organizational unit not found: {{ctx.parentID}}'
    And  I expect '{{response.body.errorKey}}' is 'error.organizational.unit.not_found'

  Scenario: 205 - Should return 400 with another organizational unit with same name and type
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "test1",
        "type": "test1",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ou1ID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "test1",
        "type": "test1",
        "extraParameters": {}
      }
      """
    Then I expect status code is 400
    And  I expect '{{response.body.errorKey}}' is 'error.organizational.unit.already_exists'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ou1ID}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 206 - Should create an organizational unit with empty extra parameters when they are omitted
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "ou-206",
        "type": "test"
      }
      """
    Then I expect status code is 201
    And  I expect '{{response.body.extraParameters | dump}}' is '{}'
    And  I store 'ou206Id' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ou206Id}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.extraParameters | dump}}' is '{}'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ou206Id}}' with method 'DELETE'
    Then I expect status code is 204

  #################################################################
  ################## Find All (GET /organizational-units) #########
  #################################################################

  Scenario: 301 - Should return paginated list of organizational-units
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "test1",
        "type": "test1"
      }
      """
    Then I expect status code is 201
    And  I store 'ouId' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units?name=lk_test*' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.totalElements}}' is '1'
    And  I expect '{{response.body.content[0].id}}' is '{{ctx.ouId}}'
    And  I expect '{{response.body.content[0].name}}' is 'test1'
    And  I expect '{{response.body.content[0].type}}' is 'test1'
    And  I expect '{{response.body.content[0].extraParameters | dump}}' is '{}'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 302 - Should filter organizational units by functional role
    When I request '{{env.E2E_API_URL}}/organizational-units?roleNames=lk_*Viewer*' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.totalElements}}' is '1'
    And  I expect '{{response.body.content[0].id}}' is '00000000-0000-4000-8000-00000000000e'
    And  I expect '{{response.body.content[0].name}}' is 'Division B1'
    And  I expect '{{response.body.content[0].roleNames}}' is 'Viewer'

    When I request '{{env.E2E_API_URL}}/organizational-units/00000000-0000-4000-8000-00000000000e' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.roleNames}}' is 'Viewer'

  Scenario: 303 - Should return one hierarchy path per route to the root in the list
    # Team Delta has two parents: Dept A2-1 (Company A) and Dept B1-1 (Company B)
    When I request '{{env.E2E_API_URL}}/organizational-units?id=00000000-0000-4000-8000-00000000fff1' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.totalElements}}' is '1'
    And  I expect '{{response.body.content[0].name}}' is 'Team Delta'
    And  I expect '{{response.body.content[0].hierarchyPaths.length}}' is '2'
    And  I expect '{{response.body.content[0].hierarchyPaths[0] | dump}}' is '["{{ctx.rootID}}","00000000-0000-4000-8000-00000000000a","00000000-0000-4000-8000-00000000000d","00000000-0000-4000-8000-0000000000b1"]'
    And  I expect '{{response.body.content[0].hierarchyPaths[1] | dump}}' is '["{{ctx.rootID}}","00000000-0000-4000-8000-00000000000b","00000000-0000-4000-8000-00000000000e","00000000-0000-4000-8000-0000000000c1"]'

  Scenario Outline: 304 - Should return <parentId> as the parent of <name>
    When I request '{{env.E2E_API_URL}}/organizational-units?name=<name>' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.totalElements}}' is '1'
    And  I expect '{{(response.body.content[0].parents and response.body.content[0].parents.length) | dump}}' is '<parents>'
    And  I expect '{{response.body.content[0].parentId | dump}}' is '<parentId>'
    And  I store 'ouId' as '{{response.body.content[0].id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.parentId | dump}}' is '<parentId>'

    # Team Delta is under Dept A2-1 and Dept B1-1: the parents are sorted by name.
    Examples:
      | name        | parents | parentId                               |
      | root        | null    | null                                   |
      | Division A1 | 1       | "00000000-0000-4000-8000-00000000000a" |
      | Team Delta  | 2       | "00000000-0000-4000-8000-0000000000b1" |

  #################################################################
  ################## Find By Id (GET /organizational-units/{id}) ##
  #################################################################

  Scenario: 401 - Should return 200 for existing organizational unit
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "test1",
        "type": "test2",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.id}}' is '{{ctx.ouID}}'
    And  I expect '{{response.body.name}}' is 'test1'
    And  I expect '{{response.body.type}}' is 'test2'
    And  I expect '{{response.body.extraParameters | dump}}' is '{}'
    And  I expect '{{response.body.createdBy}}' is 'admin_fn admin_ln'
    And  I expect '{{response.body.updatedBy}}' is 'admin_fn admin_ln'
    And  I expect '{{response.body.insertDate}}' is not empty
    And  I expect '{{response.body.updateDate}}' is not empty
    And  I expect '{{response.body.parents.length}}' is "1"
    And  I expect '{{response.body.parents[0].id}}' is not empty
    And  I expect '{{response.body.parents[0].parent}}' is "{{ctx.rootID}}"
    And  I expect '{{response.body.parents[0].extraParameters | dump}}' is 'null'
    And  I expect '{{response.body.hierarchyPaths | dump}}' is '[["{{ctx.rootID}}"]]'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 402 - Should return 404 for unknown organizational unit id
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "test1",
        "type": "test1",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'DELETE'
    Then I expect status code is 204

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'GET'
    Then I expect status code is 404
    And  I expect '{{response.body.errorKey}}' is 'error.organizational.unit.not_found'

  Scenario: 403 - Should return the hierarchy paths of the root and of a child of a multi-parent organizational unit
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.rootID}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.hierarchyPaths | dump}}' is '[[]]'

    # Team Delta has two parents, so its child is reachable through two routes as well
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "00000000-0000-4000-8000-00000000fff1",
        "name": "Team Delta child",
        "type": "TEAM",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.hierarchyPaths.length}}' is '2'
    And  I expect '{{response.body.hierarchyPaths[0] | dump}}' is '["{{ctx.rootID}}","00000000-0000-4000-8000-00000000000a","00000000-0000-4000-8000-00000000000d","00000000-0000-4000-8000-0000000000b1","00000000-0000-4000-8000-00000000fff1"]'
    And  I expect '{{response.body.hierarchyPaths[1] | dump}}' is '["{{ctx.rootID}}","00000000-0000-4000-8000-00000000000b","00000000-0000-4000-8000-00000000000e","00000000-0000-4000-8000-0000000000c1","00000000-0000-4000-8000-00000000fff1"]'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 404 - Should start the hierarchy paths at the child of a deleted organizational unit
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "hierarchy-test1",
        "type": "hierarchy-test1",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'deletedID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.deletedID}}",
        "name": "hierarchy-test2",
        "type": "hierarchy-test2",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'childID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.childID}}",
        "name": "hierarchy-test3",
        "type": "hierarchy-test3",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'grandchildID' as '{{response.body.id}}' in context

    # Deleting the parent removes its relations, so its child is left without parent, like the root
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.deletedID}}' with method 'DELETE'
    Then I expect status code is 204

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.childID}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.hierarchyPaths | dump}}' is '[[]]'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.grandchildID}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.hierarchyPaths | dump}}' is '[["{{ctx.childID}}"]]'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.grandchildID}}' with method 'DELETE'
    Then I expect status code is 204

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.childID}}' with method 'DELETE'
    Then I expect status code is 204

  ####################################################
  ################## Delete (DELETE /organizational-units/{id}) ###
  ####################################################

  Scenario: 501 - Should return 204 when deleting existing organizational unit
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "test1",
        "type": "test1",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'DELETE'
    Then I expect status code is 204

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'GET'
    Then I expect status code is 404

  Scenario: 502 - Should return 400 when deleting root organizational unit
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.rootID}}' with method 'DELETE'
    Then I expect status code is 400
    And  I expect '{{response.body.errorKey}}' is 'error.organizational.unit.root.delete'

  #################################################################
  ################## Update (PUT /organizational-units/{id}) ######
  #################################################################

  Scenario: 601 - Should return 200 update only name and type
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "test1",
        "type": "test2",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.id}}' is '{{ctx.ouID}}'
    And  I expect '{{response.body.name}}' is 'test1'
    And  I expect '{{response.body.type}}' is 'test2'
    And  I expect '{{response.body.createdBy}}' is 'admin_fn admin_ln'
    And  I expect '{{response.body.updatedBy}}' is 'admin_fn admin_ln'
    And  I expect '{{response.body.insertDate}}' is not empty
    And  I expect '{{response.body.updateDate}}' is not empty
    And  I store 'lastInsertDate' as '{{response.body.insertDate}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'PUT' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "test3",
        "type": "test4",
        "extraParameters": { "test": "test"}
      }
      """
    Then I expect status code is 200

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.id}}' is '{{ctx.ouID}}'
    And  I expect '{{response.body.name}}' is 'test3'
    And  I expect '{{response.body.type}}' is 'test4'
    And  I expect '{{response.body.extraParameters | dump}}' is '{"test":"test"}'
    And  I expect '{{response.body.createdBy}}' is 'admin_fn admin_ln'
    And  I expect '{{response.body.updatedBy}}' is 'admin_fn admin_ln'
    And  I expect '{{response.body.insertDate}}' is "{{ctx.lastInsertDate}}"
    And  I expect '{{response.body.updateDate}}' is not empty

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario Outline: 602 - Should return 400 when trying to set root as <field>
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "test1",
        "type": "test2",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'PUT' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "<name>",
        "type": "<type>",
        "extraParameters": {}
      }
      """
    Then I expect status code is 400
    And  I expect '{{response.body.errorKey}}' is 'error.organizational.unit.root'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'DELETE'
    Then I expect status code is 204

    Examples:
      | field | name | type |
      | name  | root | test |
      | type  | test | root |

  Scenario: 603 - Should return 400 when trying to update root organizational unit
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.rootID}}' with method 'PUT' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "test1",
        "type": "test2",
        "extraParameters": {}
      }
      """
    Then I expect status code is 400
    And  I store 'ouID' as '{{response.body.id}}' in context
    And  I expect '{{response.body.errorKey}}' is 'error.organizational.unit.root.update'

  Scenario: 604 - Should return 400 when trying to update another organizational unit with same name and type
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "test1",
        "type": "test1",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ou1_ID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "test2",
        "type": "test2",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ou2_ID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ou2_ID}}' with method 'PUT' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "test1",
        "type": "test1",
        "extraParameters": {}
      }
      """
    Then I expect status code is 400
    And  I store 'ouID' as '{{response.body.id}}' in context
    And  I expect '{{response.body.errorKey}}' is 'error.organizational.unit.already_exists'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ou1_ID}}' with method 'DELETE'
    Then I expect status code is 204

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ou2_ID}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 605 - Should keep the extra parameters when the update payload omits them
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "ou-605",
        "type": "test",
        "extraParameters": { "test": "test" }
      }
      """
    Then I expect status code is 201
    And  I store 'ou605Id' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ou605Id}}' with method 'PUT' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "ou-605-updated",
        "type": "test"
      }
      """
    Then I expect status code is 200
    And  I expect '{{response.body.extraParameters | dump}}' is '{"test":"test"}'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ou605Id}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.extraParameters | dump}}' is '{"test":"test"}'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ou605Id}}' with method 'DELETE'
    Then I expect status code is 204

  #####################################################################################
  ################## Suspend (PUT /organizational-units/{id}/lifecycle/suspend) #######
  #####################################################################################

  Scenario: 701 - Should auto-create a non-suspended lifecycle when the organizational unit is created
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "status-test1",
        "type": "status-test1",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.suspensionPeriod}}' is empty
    And  I expect '{{response.body.statusReason}}' is empty
    And  I expect '{{response.body.isSuspended}}' is "false"
    And  I expect '{{response.body.status}}' is 'ACTIVE'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 702 - Should set a future suspension period and expose it in retrieval endpoints
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "status-test2",
        "type": "status-test2",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}/lifecycle/suspend' with method 'PUT' with body:
      """
      {
        "suspensionPeriod": {
          "start": "2998-01-01T00:00:00Z",
          "end": "2999-01-01T00:00:00Z"
        },
        "reason": "REORGANIZATION",
        "subreason": "MERGER",
        "comment": "Suspended pending department merger"
      }
      """
    Then I expect status code is 200
    And  I expect '{{response.body.suspensionPeriod.start}}' is not empty
    And  I expect '{{response.body.suspensionPeriod.end}}' is not empty
    And  I expect '{{response.body.suspensionReason}}' is 'REORGANIZATION'
    And  I expect '{{response.body.suspensionSubreason}}' is 'MERGER'
    And  I expect '{{response.body.suspensionComment}}' is 'Suspended pending department merger'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.suspensionPeriod.start}}' is not empty
    And  I expect '{{response.body.suspensionPeriod.end}}' is not empty
    And  I expect '{{response.body.suspensionReason}}' is 'REORGANIZATION'
    And  I expect '{{response.body.suspensionSubreason}}' is 'MERGER'
    And  I expect '{{response.body.suspensionComment}}' is 'Suspended pending department merger'
    And  I expect '{{response.body.isSuspended}}' is "false"
    And  I expect '{{response.body.hierarchyPaths | dump}}' is '[["{{ctx.rootID}}"]]'
    And  I expect '{{response.body.parentId}}' is '{{ctx.rootID}}'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 703 - Should accept an open-ended (permanent) future suspension
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "status-test3",
        "type": "status-test3",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}/lifecycle/suspend' with method 'PUT' with body:
      """
      {
        "suspensionPeriod": {
          "start": "2998-01-01T00:00:00Z",
          "end": null
        },
        "reason": "REORGANIZATION",
        "subreason": "MERGER"
      }
      """
    Then I expect status code is 200
    And  I expect '{{response.body.suspensionPeriod.start}}' is not empty
    And  I expect '{{response.body.suspensionPeriod.end}}' is empty

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.isSuspended}}' is "false"

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 704 - Should return 400 when suspensionPeriod is missing
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "status-test4",
        "type": "status-test4",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}/lifecycle/suspend' with method 'PUT' with body:
      """
      {
        "reason": "REORGANIZATION",
        "subreason": "MERGER"
      }
      """
    Then I expect status code is 400

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 705 - Should return 400 when the suspension period start is after its end
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "status-test5",
        "type": "status-test5",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}/lifecycle/suspend' with method 'PUT' with body:
      """
      {
        "suspensionPeriod": {
          "start": "2999-01-01T00:00:00Z",
          "end": "2998-01-01T00:00:00Z"
        },
        "reason": "REORGANIZATION",
        "subreason": "MERGER"
      }
      """
    Then I expect status code is 400
    And  I expect '{{response.body.errorKey}}' is 'error.organizational.unit.status.suspension_period_invalid'
    And  I expect '{{response.body.status}}' is '400'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 706 - Should return 400 when the suspension period start is in the past
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "status-test6",
        "type": "status-test6",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}/lifecycle/suspend' with method 'PUT' with body:
      """
      {
        "suspensionPeriod": {
          "start": "2020-01-01T00:00:00Z",
          "end": "2999-01-01T00:00:00Z"
        },
        "reason": "REORGANIZATION",
        "subreason": "MERGER"
      }
      """
    Then I expect status code is 400
    And  I expect '{{response.body.errorKey}}' is 'error.organizational.unit.status.suspension_start_in_past'
    And  I expect '{{response.body.status}}' is '400'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 707 - Should return 400 when the suspension period end is in the past
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "status-test7",
        "type": "status-test7",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}/lifecycle/suspend' with method 'PUT' with body:
      """
      {
        "suspensionPeriod": {
          "start": null,
          "end": "2020-01-01T00:00:00Z"
        },
        "reason": "REORGANIZATION",
        "subreason": "MERGER"
      }
      """
    Then I expect status code is 400
    And  I expect '{{response.body.errorKey}}' is 'error.organizational.unit.status.suspension_end_in_past'
    And  I expect '{{response.body.status}}' is '400'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 708 - Should return 404 when suspending an unknown organizational unit
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "status-test8",
        "type": "status-test8",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'DELETE'
    Then I expect status code is 204

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}/lifecycle/suspend' with method 'PUT' with body:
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
    Then I expect status code is 404
    And  I expect '{{response.body.errorKey}}' is 'error.organizational.unit.not_found'

  #################################################################
  ################## Reactivate (PUT /organizational-units/{id}/lifecycle/reactivate) ##
  #################################################################

  Scenario: 709 - Should reactivate a suspended organizational unit with a justification comment
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "status-test9",
        "type": "status-test9",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}/lifecycle/suspend' with method 'PUT' with body:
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

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}/lifecycle/reactivate' with method 'PUT' with body:
      """
      {
        "comment": "Reactivated after review"
      }
      """
    Then I expect status code is 200
    And  I expect '{{response.body.organizationalUnitId}}' is '{{ctx.ouID}}'
    And  I expect '{{response.body.reactivationComment}}' is 'Reactivated after review'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.isSuspended}}' is "false"
    And  I expect '{{response.body.status}}' is 'ACTIVE'
    And  I expect '{{response.body.hierarchyPaths | dump}}' is '[["{{ctx.rootID}}"]]'
    And  I expect '{{response.body.parentId}}' is '{{ctx.rootID}}'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 710 - Should return 400 when reactivating an organizational unit that is not suspended
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "status-test10",
        "type": "status-test10",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouID' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}/lifecycle/reactivate' with method 'PUT' with body:
      """
      {
        "comment": "Trying to reactivate a non-suspended organizational unit"
      }
      """
    Then I expect status code is 400
    And  I expect '{{response.body.errorKey}}' is 'error.organizational.unit.status.not_suspended'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 711 - Should return 404 when reactivating an unknown organizational unit
    When I request '{{env.E2E_API_URL}}/organizational-units/00000000-0000-4000-8000-000000000000/lifecycle/reactivate' with method 'PUT' with body:
      """
      {
        "comment": "Trying to reactivate an unknown organizational unit"
      }
      """
    Then I expect status code is 404
    And  I expect '{{response.body.errorKey}}' is 'error.organizational.unit.not_found'

  #################################################################
  ################## Find accounts of O.U. (GET /organizational-units/{id}/accounts) #######
  #################################################################
  Scenario Outline: 801 - Should return <user> for <ou> organizational-unit
    When I request '{{env.E2E_API_URL}}/organizational-units?name=<ou>' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.content.length}}' is '1'
    And  I store 'ouID' as '{{response.body.content[0].id}}' in context

    When I request '{{env.E2E_API_URL}}/accounts?externalId=<user>' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.content.length}}' is '1'
    And  I store 'userID' as '{{response.body.content[0].id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouID}}/accounts?id={{ctx.userID}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.content.length}}' is '1'
    And  I expect '{{response.body.content[0].id}}' is '{{ctx.userID}}'

    Examples:
      | user  | ou          |
      | admin | root        |
      | user1 | Company A   |
      | user2 | Company B   |
      | user3 | Division A1 |
      | user4 | Division A2 |
      | user5 | Division B1 |

  #######################################################################
  ################## Closure paths (organizational_unit_closures) #######
  #######################################################################
  Scenario: 901 - Should remove the closure paths of a detached organizational unit and of its descendants
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"

    # root -> A -> B -> C
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "closure-901-a",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouAId' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.ouAId}}",
        "name": "closure-901-b",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouBId' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.ouBId}}",
        "name": "closure-901-c",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouCId' as '{{response.body.id}}' in context

    When I execute sql request "SELECT string_agg(o.name || ':' || c.depth, ', ' ORDER BY c.depth DESC, o.name) AS ancestors FROM organizational_unit_closures c JOIN organizational_units o ON o.oun_id = c.ancestor_id WHERE c.descendant_id = $1" with values:
      """
      ["{{ctx.ouCId}}"]
      """
    Then I expect 1 database results
    And  I expect '{{ctx.dbResults[0].ancestors}}' is 'root:3, closure-901-a:2, closure-901-b:1, closure-901-c:0'

    # Detaching A -> B removes the paths from root and A to B and C, and keeps the paths to A.
    When I execute sql request "DELETE FROM organizational_unit_relations WHERE parent_id = $1 AND child_id = $2" with values:
      """
      ["{{ctx.ouAId}}", "{{ctx.ouBId}}"]
      """
    And  I execute sql request "SELECT string_agg(o.name || ':' || c.depth, ', ' ORDER BY c.depth DESC, o.name) AS ancestors FROM organizational_unit_closures c JOIN organizational_units o ON o.oun_id = c.ancestor_id WHERE c.descendant_id = $1" with values:
      """
      ["{{ctx.ouBId}}"]
      """
    Then I expect 1 database results
    And  I expect '{{ctx.dbResults[0].ancestors}}' is 'closure-901-b:0'

    When I execute sql request "SELECT string_agg(o.name || ':' || c.depth, ', ' ORDER BY c.depth DESC, o.name) AS ancestors FROM organizational_unit_closures c JOIN organizational_units o ON o.oun_id = c.ancestor_id WHERE c.descendant_id = $1" with values:
      """
      ["{{ctx.ouCId}}"]
      """
    Then I expect 1 database results
    And  I expect '{{ctx.dbResults[0].ancestors}}' is 'closure-901-b:1, closure-901-c:0'

    When I execute sql request "SELECT string_agg(o.name || ':' || c.depth, ', ' ORDER BY c.depth DESC, o.name) AS ancestors FROM organizational_unit_closures c JOIN organizational_units o ON o.oun_id = c.ancestor_id WHERE c.descendant_id = $1" with values:
      """
      ["{{ctx.ouAId}}"]
      """
    Then I expect 1 database results
    And  I expect '{{ctx.dbResults[0].ancestors}}' is 'root:1, closure-901-a:0'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouCId}}' with method 'DELETE'
    Then I expect status code is 204

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouBId}}' with method 'DELETE'
    Then I expect status code is 204

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouAId}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 902 - Should keep the closure paths still reached through another parent when a parent is detached
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"

    # root -> A -> C -> D and root -> B
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "closure-902-a",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouAId' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "closure-902-b",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouBId' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.ouAId}}",
        "name": "closure-902-c",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouCId' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.ouCId}}",
        "name": "closure-902-d",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouDId' as '{{response.body.id}}' in context

    # B becomes a second parent of C, with the actors of the relation A -> C.
    When I execute sql request "INSERT INTO organizational_unit_relations (parent_id, child_id, created_by, updated_by) SELECT $1::uuid, child_id, created_by, updated_by FROM organizational_unit_relations WHERE parent_id = $2 AND child_id = $3" with values:
      """
      ["{{ctx.ouBId}}", "{{ctx.ouAId}}", "{{ctx.ouCId}}"]
      """
    And  I execute sql request "SELECT string_agg(o.name || ':' || c.depth, ', ' ORDER BY c.depth DESC, o.name) AS ancestors FROM organizational_unit_closures c JOIN organizational_units o ON o.oun_id = c.ancestor_id WHERE c.descendant_id = $1" with values:
      """
      ["{{ctx.ouDId}}"]
      """
    Then I expect 1 database results
    And  I expect '{{ctx.dbResults[0].ancestors}}' is 'root:3, closure-902-a:2, closure-902-b:2, closure-902-c:1, closure-902-d:0'

    # Detaching A -> C removes the paths from A, and keeps the paths from root and B reached through B -> C.
    When I execute sql request "DELETE FROM organizational_unit_relations WHERE parent_id = $1 AND child_id = $2" with values:
      """
      ["{{ctx.ouAId}}", "{{ctx.ouCId}}"]
      """
    And  I execute sql request "SELECT string_agg(o.name || ':' || c.depth, ', ' ORDER BY c.depth DESC, o.name) AS ancestors FROM organizational_unit_closures c JOIN organizational_units o ON o.oun_id = c.ancestor_id WHERE c.descendant_id = $1" with values:
      """
      ["{{ctx.ouCId}}"]
      """
    Then I expect 1 database results
    And  I expect '{{ctx.dbResults[0].ancestors}}' is 'root:2, closure-902-b:1, closure-902-c:0'

    When I execute sql request "SELECT string_agg(o.name || ':' || c.depth, ', ' ORDER BY c.depth DESC, o.name) AS ancestors FROM organizational_unit_closures c JOIN organizational_units o ON o.oun_id = c.ancestor_id WHERE c.descendant_id = $1" with values:
      """
      ["{{ctx.ouDId}}"]
      """
    Then I expect 1 database results
    And  I expect '{{ctx.dbResults[0].ancestors}}' is 'root:3, closure-902-b:2, closure-902-c:1, closure-902-d:0'

    # Deleting C cascades to its relations B -> C and C -> D, and removes every path to D except its own.
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouCId}}' with method 'DELETE'
    Then I expect status code is 204

    When I execute sql request "SELECT string_agg(o.name || ':' || c.depth, ', ' ORDER BY c.depth DESC, o.name) AS ancestors FROM organizational_unit_closures c JOIN organizational_units o ON o.oun_id = c.ancestor_id WHERE c.descendant_id = $1" with values:
      """
      ["{{ctx.ouDId}}"]
      """
    Then I expect 1 database results
    And  I expect '{{ctx.dbResults[0].ancestors}}' is 'closure-902-d:0'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouDId}}' with method 'DELETE'
    Then I expect status code is 204

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouBId}}' with method 'DELETE'
    Then I expect status code is 204

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouAId}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 903 - Should hold the lock of the organizational unit hierarchy until the end of the transaction
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"

    # root -> A and root -> B
    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "closure-903-a",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouAId' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootID}}",
        "name": "closure-903-b",
        "type": "test",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouBId' as '{{response.body.id}}' in context

    # Unlike the lock of AccountRecompute.feature, which the API only reads, the triggers wait for this one: holding it
    # from this session would block the API request, and the scenario with it. Each block checks instead, within the
    # transaction of a change of the hierarchy, that the lock named by the OID of organizational_unit_closures is held,
    # and raises 'lock not held' otherwise. A becomes a second parent of B, with the actors of the relation root -> B,
    # then is detached from it.
    When I execute sql request "DO $$ BEGIN INSERT INTO organizational_unit_relations (parent_id, child_id, created_by, updated_by) SELECT '{{ctx.ouAId}}', child_id, created_by, updated_by FROM organizational_unit_relations WHERE parent_id = '{{ctx.rootID}}' AND child_id = '{{ctx.ouBId}}'; IF NOT EXISTS (SELECT 1 FROM pg_locks WHERE locktype = 'advisory' AND classid = 'organizational_unit_closures'::regclass::oid AND objid = 0 AND objsubid = 2 AND pid = pg_backend_pid() AND granted) THEN RAISE EXCEPTION 'lock not held after a relation insert'; END IF; END $$"
    And  I execute sql request "DO $$ BEGIN DELETE FROM organizational_unit_relations WHERE parent_id = '{{ctx.ouAId}}' AND child_id = '{{ctx.ouBId}}'; IF NOT EXISTS (SELECT 1 FROM pg_locks WHERE locktype = 'advisory' AND classid = 'organizational_unit_closures'::regclass::oid AND objid = 0 AND objsubid = 2 AND pid = pg_backend_pid() AND granted) THEN RAISE EXCEPTION 'lock not held after a relation delete'; END IF; END $$"

    # C is created without any relation, which takes no lock, so no relation is deleted with it: only the statement-level
    # trigger of the deletion, which takes the lock before the organizational unit is locked, can hold it.
    And  I execute sql request "DO $$ BEGIN INSERT INTO organizational_units (name, type) VALUES ('closure-903-c', 'test'); DELETE FROM organizational_units WHERE name = 'closure-903-c' AND type = 'test'; IF NOT EXISTS (SELECT 1 FROM pg_locks WHERE locktype = 'advisory' AND classid = 'organizational_unit_closures'::regclass::oid AND objid = 0 AND objsubid = 2 AND pid = pg_backend_pid() AND granted) THEN RAISE EXCEPTION 'lock not held after an organizational unit delete'; END IF; END $$"

    # Released at the end of the transaction: a lock kept by the session would block every later change of the hierarchy.
    And  I execute sql request "SELECT count(*) AS total FROM pg_locks WHERE locktype = 'advisory' AND classid = 'organizational_unit_closures'::regclass::oid AND objid = 0 AND pid = pg_backend_pid()"
    Then I expect 1 database results
    And  I expect '{{ctx.dbResults[0].total}}' is '0'

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouBId}}' with method 'DELETE'
    Then I expect status code is 204

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouAId}}' with method 'DELETE'
    Then I expect status code is 204
