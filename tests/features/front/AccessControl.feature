Feature: Test the access control of the interface

  ################## Tabs and landing page ##################
  ## 101 Should show its tabs to each role and land on the first one
  ## 102 Should list only their own account to a user without role

  ################## Actions ##################
  ## 201 Should show the create button of a tab only to the users who can create
  ## 202 Should show the actions of a details page only to the users who can use them
  ## 203 Should show the rule toggle of an application read-only to the users who do not manage it
  ## 204 Should show the actions column of the roles only to the roles administrator
  ## 205 Should show the see button of an account to an OU manager only when they can open it
  ## 206 Should offer every account to the users who attach one to an organizational unit or a group
  ## 207 Should show the managers card of a details page only to the users who can read its managers
  ## 208 Should show to an OU manager the tree of the organizational units they can read

  ################## Redirections ##################
  ## 301 Should redirect a refused page to the landing page
  ## 302 Should redirect an object out of scope or refused to the landing page with a message

  ################## Permissions reload ##################
  ## 401 Should show the actions on a group to its new manager at the next page, without reloading

  # The rls-* accounts hold one global role each, or manage one object (see docker/init-db/README.md):
  # rls-ou-manager manages Company B, rls-group-manager IT Department, rls-application-manager Intranet.
  # A details page renders its zones before loading its entity, and an ACL reading the entity refuses until then: a
  # hidden element is only checked once the title shows the entity and the component holding the element is visible.

  ####################################################
  ################## Tabs and landing page ###########
  ####################################################

  Scenario Outline: 101 - Should show its tabs to <user> and land on <landing>
    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}'
    When  I set the text "<user>" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}<landing>"
    And   I expect the HTML element '[data-cy="generics-table-page"]' to be visible
    And   I expect the HTML element '[data-cy="item_moduleAccountsPage"]' <accounts>
    And   I expect the HTML element '[data-cy="item_moduleOrganizationalUnitsPage"]' <organizationalUnits>
    And   I expect the HTML element '[data-cy="item_moduleGroupsPage"]' <groups>
    And   I expect the HTML element '[data-cy="item_moduleRolesPage"]' <roles>
    And   I expect the HTML element '[data-cy="item_moduleApplicationsPage"]' <applications>
    And   I expect the HTML element '[data-cy="item_moduleAdministrationsPage"]' <administrations>

    Examples:
      | user                       | landing               | accounts   | organizationalUnits | groups     | roles      | applications | administrations |
      | superadmin                 | /accounts             | exists     | exists              | exists     | exists     | exists       | exists          |
      | rls-accounts-admin         | /accounts             | exists     | not exists          | not exists | not exists | not exists   | not exists      |
      | rls-accounts-auditor       | /accounts             | exists     | not exists          | not exists | not exists | not exists   | not exists      |
      | rls-ou-admin               | /organizational-units | not exists | exists              | not exists | exists     | not exists   | not exists      |
      | rls-ou-auditor             | /organizational-units | not exists | exists              | not exists | not exists | not exists   | not exists      |
      | rls-ou-manager             | /accounts             | exists     | exists              | exists     | exists     | not exists   | not exists      |
      | rls-groups-admin           | /groups               | not exists | not exists          | exists     | not exists | not exists   | not exists      |
      | rls-groups-auditor         | /groups               | not exists | not exists          | exists     | not exists | not exists   | not exists      |
      | rls-group-manager          | /groups               | not exists | not exists          | exists     | not exists | not exists   | not exists      |
      | rls-roles-admin            | /roles                | not exists | not exists          | not exists | exists     | not exists   | not exists      |
      | rls-roles-auditor          | /roles                | not exists | not exists          | not exists | exists     | not exists   | not exists      |
      | rls-applications-admin     | /applications         | not exists | not exists          | not exists | not exists | exists       | not exists      |
      | rls-applications-auditor   | /applications         | not exists | not exists          | not exists | not exists | exists       | not exists      |
      | rls-application-manager    | /applications         | not exists | not exists          | not exists | not exists | exists       | not exists      |
      | rls-administrators-manager | /administrations      | not exists | not exists          | not exists | not exists | not exists   | exists          |
      | user1                      | /accounts             | exists     | not exists          | not exists | not exists | not exists   | not exists      |
      | user2                      | /accounts             | exists     | not exists          | not exists | not exists | not exists   | not exists      |
      | norole                     | /accounts             | exists     | not exists          | not exists | not exists | not exists   | not exists      |

  Scenario Outline: 102 - Should list only their own account to <user>, without role
    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}'
    When  I set the text "<user>" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}/accounts"
    And   I expect the HTML element '[data-cy="cell-email_<accountId>"]' contains "<user>@example.com"
    And   I expect the HTML element '.generic-entity-table tbody tr' appear 1 times on screen
    And   I expect the HTML element '[data-cy="cell-table_actions_<accountId>"] [data-cy="see-button_<accountId>"]' to be visible

    Examples:
      | user   | accountId                            |
      | user1  | 00000000-0000-4000-8000-00000000a002 |
      | user2  | 00000000-0000-4000-8000-00000000a003 |
      | norole | 00000000-0000-4000-8000-00000000a013 |

  ####################################################
  ################## Actions #########################
  ####################################################

  Scenario Outline: 201 - Should <create> the create button of <page> to <user>
    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}<page>'
    When  I set the text "<user>" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}<page>"
    And   I expect the HTML element '[data-cy="generics-table-page"]' to be visible
    And   I expect the HTML element '.generic-entity-table' to be visible
    And   I expect the HTML element '[data-cy="button_create"]' <state>

    Examples:
      | user                     | page          | create | state      |
      | rls-accounts-admin       | /accounts     | show   | exists     |
      | rls-accounts-auditor     | /accounts     | hide   | not exists |
      | rls-ou-manager           | /accounts     | hide   | not exists |
      | rls-groups-admin         | /groups       | show   | exists     |
      | rls-group-manager        | /groups       | show   | exists     |
      | rls-ou-manager           | /groups       | show   | exists     |
      | rls-groups-auditor       | /groups       | hide   | not exists |
      | rls-roles-admin          | /roles        | show   | exists     |
      | rls-roles-auditor        | /roles        | hide   | not exists |
      | rls-ou-admin             | /roles        | hide   | not exists |
      | rls-applications-admin   | /applications | show   | exists     |
      | rls-application-manager  | /applications | hide   | not exists |
      | rls-applications-auditor | /applications | hide   | not exists |

  Scenario Outline: 202 - Should <action> <element> of <page> to <user>
    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}<page>'
    When  I set the text "<user>" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}<page>"
    And   I expect the HTML element '[data-cy="entity-profile-panel_title"]' contains "<name>"
    And   I expect the HTML element '<container>' to be visible
    And   I expect the HTML element '<container> [data-cy="<element>"]' <state>

    Examples:
      | user                     | page                                                       | name              | action | element                                 | container                                     | state      |
      | rls-accounts-admin       | /accounts/00000000-0000-4000-8000-00000000a003             | user2_fn user2_ln | show   | entity-profile-panel_edit-button        | [data-cy="entity-profile-panel"]              | exists     |
      | rls-ou-manager           | /accounts/00000000-0000-4000-8000-00000000a003             | user2_fn user2_ln | show   | entity-profile-panel_edit-button        | [data-cy="entity-profile-panel"]              | exists     |
      | rls-accounts-auditor     | /accounts/00000000-0000-4000-8000-00000000a003             | user2_fn user2_ln | hide   | entity-profile-panel_edit-button        | [data-cy="entity-profile-panel"]              | not exists |
      | rls-accounts-admin       | /accounts/00000000-0000-4000-8000-00000000a003             | user2_fn user2_ln | show   | confirm-dialog-button                   | [data-cy="lifecycle-buttons-card"]            | exists     |
      | rls-ou-manager           | /accounts/00000000-0000-4000-8000-00000000a003             | user2_fn user2_ln | show   | lifecycle-buttons-card                  | [data-cy="generic-details-page"]              | exists     |
      | rls-accounts-auditor     | /accounts/00000000-0000-4000-8000-00000000a003             | user2_fn user2_ln | hide   | lifecycle-buttons-card                  | [data-cy="generic-details-page"]              | not exists |
      | rls-accounts-admin       | /accounts/00000000-0000-4000-8000-00000000a001             | admin_fn admin_ln | hide   | entity-profile-panel_edit-button        | [data-cy="entity-profile-panel"]              | not exists |
      | rls-accounts-admin       | /accounts/00000000-0000-4000-8000-00000000a001             | admin_fn admin_ln | hide   | lifecycle-buttons-card                  | [data-cy="generic-details-page"]              | not exists |
      | superadmin               | /accounts/00000000-0000-4000-8000-00000000a001             | admin_fn admin_ln | show   | entity-profile-panel_edit-button        | [data-cy="entity-profile-panel"]              | exists     |
      | rls-ou-admin             | /organizational-units/00000000-0000-4000-8000-00000000000b | Company B         | show   | organizational-unit-create-child-button | [data-cy="entity-profile-panel"]              | exists     |
      | rls-ou-admin             | /organizational-units/00000000-0000-4000-8000-00000000000b | Company B         | hide   | entity-profile-panel_edit-button        | [data-cy="entity-profile-panel"]              | not exists |
      | rls-ou-admin             | /organizational-units/00000000-0000-4000-8000-00000000000b | Company B         | hide   | generic-editable-table-card_add-button  | [data-cy="generic-editable-table-card"]:eq(0) | not exists |
      | rls-ou-admin             | /organizational-units/00000000-0000-4000-8000-00000000000b | Company B         | hide   | lifecycle-buttons-card                  | [data-cy="generic-details-page"]              | not exists |
      | rls-ou-manager           | /organizational-units/00000000-0000-4000-8000-00000000000b | Company B         | hide   | organizational-unit-create-child-button | [data-cy="entity-profile-panel"]              | not exists |
      | rls-ou-manager           | /organizational-units/00000000-0000-4000-8000-00000000000b | Company B         | show   | entity-profile-panel_edit-button        | [data-cy="entity-profile-panel"]              | exists     |
      | rls-ou-manager           | /organizational-units/00000000-0000-4000-8000-00000000000b | Company B         | show   | generic-editable-table-card_add-button  | [data-cy="generic-editable-table-card"]:eq(0) | exists     |
      | rls-ou-manager           | /organizational-units/00000000-0000-4000-8000-00000000000b | Company B         | show   | lifecycle-buttons-card                  | [data-cy="generic-details-page"]              | exists     |
      | rls-ou-auditor           | /organizational-units/00000000-0000-4000-8000-00000000000b | Company B         | hide   | entity-profile-panel_edit-button        | [data-cy="entity-profile-panel"]              | not exists |
      | rls-ou-auditor           | /organizational-units/00000000-0000-4000-8000-00000000000b | Company B         | hide   | generic-editable-table-card_add-button  | [data-cy="generic-editable-table-card"]:eq(0) | not exists |
      | rls-ou-auditor           | /organizational-units/00000000-0000-4000-8000-00000000000b | Company B         | hide   | lifecycle-buttons-card                  | [data-cy="generic-details-page"]              | not exists |
      | rls-groups-admin         | /groups/00000000-0000-4000-8000-000000009002               | IT Department     | show   | entity-profile-panel_edit-button        | [data-cy="entity-profile-panel"]              | exists     |
      | rls-group-manager        | /groups/00000000-0000-4000-8000-000000009002               | IT Department     | show   | entity-profile-panel_edit-button        | [data-cy="entity-profile-panel"]              | exists     |
      | rls-group-manager        | /groups/00000000-0000-4000-8000-000000009002               | IT Department     | show   | generic-editable-table-card_add-button  | [data-cy="generic-editable-table-card"]:eq(0) | exists     |
      | rls-groups-auditor       | /groups/00000000-0000-4000-8000-000000009002               | IT Department     | hide   | entity-profile-panel_edit-button        | [data-cy="entity-profile-panel"]              | not exists |
      | rls-groups-auditor       | /groups/00000000-0000-4000-8000-000000009002               | IT Department     | hide   | generic-editable-table-card_add-button  | [data-cy="generic-editable-table-card"]:eq(0) | not exists |
      | rls-applications-admin   | /applications/00000000-0000-4000-8000-00000000e001         | Intranet          | show   | entity-profile-panel_edit-button        | [data-cy="entity-profile-panel"]              | exists     |
      | rls-applications-admin   | /applications/00000000-0000-4000-8000-00000000e001         | Intranet          | hide   | generic-editable-table-card_add-button  | [data-cy="generic-editable-table-card"]:eq(0) | not exists |
      | rls-applications-admin   | /applications/00000000-0000-4000-8000-00000000e001         | Intranet          | hide   | generic-sortable-list-card_add-button   | [data-cy="generic-sortable-list-card"]        | not exists |
      | rls-applications-admin   | /applications/00000000-0000-4000-8000-00000000e001         | Intranet          | show   | confirm-dialog-button                   | [data-cy="generic-sortable-list-card"]        | exists     |
      | rls-application-manager  | /applications/00000000-0000-4000-8000-00000000e001         | Intranet          | show   | generic-editable-table-card_add-button  | [data-cy="generic-editable-table-card"]:eq(0) | exists     |
      | rls-application-manager  | /applications/00000000-0000-4000-8000-00000000e001         | Intranet          | show   | generic-sortable-list-card_add-button   | [data-cy="generic-sortable-list-card"]        | exists     |
      | rls-application-manager  | /applications/00000000-0000-4000-8000-00000000e001         | Intranet          | show   | confirm-dialog-button                   | [data-cy="generic-sortable-list-card"]        | exists     |
      | rls-applications-auditor | /applications/00000000-0000-4000-8000-00000000e001         | Intranet          | hide   | entity-profile-panel_edit-button        | [data-cy="entity-profile-panel"]              | not exists |
      | rls-applications-auditor | /applications/00000000-0000-4000-8000-00000000e001         | Intranet          | hide   | confirm-dialog-button                   | [data-cy="generic-sortable-list-card"]        | not exists |

  Scenario Outline: 203 - Should show the rule toggle of an application <mode> to <user>
    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}/applications/00000000-0000-4000-8000-00000000e001'
    When  I set the text "<user>" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect the HTML element '[data-cy="generic-sortable-list-card_item-0"] [data-cy="field_disabled"]' to be visible
    And   I expect the HTML element '[data-cy="generic-sortable-list-card_item-0"] [data-cy="field_disabled"].disabled' <disabled>

    Examples:
      | user                     | mode      | disabled   |
      | rls-application-manager  | editable  | not exists |
      | rls-applications-admin   | read-only | exists     |
      | rls-applications-auditor | read-only | exists     |

  Scenario Outline: 204 - Should <action> the actions column of the roles to <user>
    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}/roles'
    When  I set the text "<user>" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}/roles"
    And   I expect the HTML element '[data-cy="cell-code_00000000-0000-4000-8000-00000000b001"]' to be visible
    And   I expect the HTML element '[data-cy="cell-table_actions_00000000-0000-4000-8000-00000000b001"]' <state>
    And   I expect the HTML element '[data-cy="cell-table_actions_00000000-0000-4000-8000-00000000b001"] [data-cy="form-dialog-button"]' <state>
    And   I expect the HTML element '[data-cy="cell-table_actions_00000000-0000-4000-8000-00000000b001"] [data-cy="confirm-dialog-button"]' <state>

    Examples:
      | user              | action | state      |
      | rls-roles-admin   | show   | exists     |
      | rls-roles-auditor | hide   | not exists |
      | rls-ou-admin      | hide   | not exists |

  Scenario: 205 - Should show the see button and the actions column to an OU manager only for the accounts they can open
    # Removes the group left by an interrupted run, if any: its code is unique
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    And   I execute sql request "DELETE FROM groups WHERE code = 'e2e-acl-see'"
    And   I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=admin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'accessToken' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.accessToken}}'
    And   I set http header 'Content-Type' with 'application/json'

    # A group of Company B holding user3, who is not in Company B: rls-ou-manager lists user3 but cannot open them
    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "e2e-acl-see",
        "name": "E2E ACL See",
        "organizationalUnitId": "00000000-0000-4000-8000-00000000000b",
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

    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}/accounts'
    When  I set the text "rls-ou-manager" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}/accounts"
    And   I expect the HTML element '[data-cy="cell-table_actions_00000000-0000-4000-8000-00000000a003"] [data-cy="see-button_00000000-0000-4000-8000-00000000a003"]' to be visible
    And   I expect the HTML element '[data-cy="cell-table_actions_00000000-0000-4000-8000-00000000a004"]' to be visible
    And   I expect the HTML element '[data-cy="cell-table_actions_00000000-0000-4000-8000-00000000a004"] [data-cy="see-button_00000000-0000-4000-8000-00000000a004"]' not exists

    # Listing only user3, whom they cannot open, leaves no row with an action: the table has no actions column
    When  I reload to '{{ env.E2E_FRONT_URL }}/accounts?email=lk_*user3@*'
    Then  I expect the HTML element '[data-cy="cell-email_00000000-0000-4000-8000-00000000a004"]' contains "user3@example.com"
    And   I expect the HTML element '.generic-entity-table tbody tr' appear 1 times on screen
    And   I expect the HTML element '[data-cy="cell-table_actions_00000000-0000-4000-8000-00000000a004"]' not exists

    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario Outline: 206 - Should offer every account to <user> when attaching an account to <name>
    # The account sync-api is in no organizational unit and no group: none of these users can read it, but each one
    # must be able to attach it. Its last name sorts first, so it is on the first page of the list.
    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}<page>'
    When  I set the text "<user>" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}<page>"
    And   I expect the HTML element '[data-cy="entity-profile-panel_title"]' contains "<name>"
    When  I click on '[data-cy="generic-editable-table-card"]:eq(0) [data-cy="generic-editable-table-card_add-button"]'
    Then  I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When  I click on '[data-cy="field_accountId"]'
    Then  I expect the HTML element '.q-menu' contains "sync-api@example.com"

    Examples:
      | user              | page                                                       | name          |
      | rls-ou-manager    | /organizational-units/00000000-0000-4000-8000-00000000000b | Company B     |
      | rls-group-manager | /groups/00000000-0000-4000-8000-000000009002               | IT Department |
      | rls-groups-admin  | /groups/00000000-0000-4000-8000-000000009002               | IT Department |

  Scenario Outline: 207 - Should <action> the managers card of <name> to <user>
    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}<page>'
    When  I set the text "<user>" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}<page>"
    And   I expect the HTML element '[data-cy="entity-profile-panel_title"]' contains "<name>"
    And   I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(0)' to be visible
    And   I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1)' <state>

    Examples:
      | user                     | page                                                       | name      | action | state      |
      | rls-ou-auditor           | /organizational-units/00000000-0000-4000-8000-00000000000b | Company B | show   | exists     |
      | rls-accounts-auditor     | /organizational-units/00000000-0000-4000-8000-00000000000b | Company B | hide   | not exists |
      | rls-groups-admin         | /organizational-units/00000000-0000-4000-8000-00000000000a | Company A | hide   | not exists |
      | rls-groups-auditor       | /groups/00000000-0000-4000-8000-000000009001               | All Staff | show   | exists     |
      | rls-accounts-admin       | /groups/00000000-0000-4000-8000-000000009001               | All Staff | hide   | not exists |
      | rls-applications-auditor | /applications/00000000-0000-4000-8000-00000000e001         | Intranet  | show   | exists     |

  Scenario: 208 - Should show to an OU manager the tree of the organizational units they can read
    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}'
    When  I set the text "rls-ou-manager" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}/accounts"

    When I click on '[data-cy="item_moduleOrganizationalUnitsPage"]'
    Then I expect the HTML element '[data-cy="generic-tree-card"]' to be visible
    And  I expect the HTML element '[data-cy="generic-tree"] > .q-tree__node > .q-tree__node-header [data-cy="generic-tree-node-00000000-0000-4000-8000-00000000000b"]' contains "Company B"
    And  I expect the HTML element '[data-cy="generic-tree-card"] .tree-header-type-root' not exists
    And  I expect the HTML element '[data-cy="generic-tree-node-00000000-0000-4000-8000-00000000000a"]' not exists
    # Team Delta is also under Dept A2-1, which the manager cannot read.
    And  I expect the HTML element '[data-cy="generic-tree-card"] .q-tree__node:has(> .q-tree__node-header .tree-header-key-00000000-0000-4000-8000-0000000000c1) [data-cy="generic-tree-node-00000000-0000-4000-8000-00000000fff1"]' contains "Team Delta"

  ####################################################
  ################## Redirections ####################
  ####################################################

  Scenario Outline: 301 - Should redirect <user> from the refused page <page> to <landing>
    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}<page>'
    When  I set the text "<user>" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}<landing>"
    And   I expect the HTML element '[data-cy="generics-table-page"]' to be visible

    Examples:
      | user                   | page             | landing       |
      | rls-groups-admin       | /accounts        | /groups       |
      | rls-accounts-auditor   | /accounts/new    | /accounts     |
      | rls-applications-admin | /groups/new      | /applications |
      | rls-accounts-admin     | /administrations | /accounts     |

  Scenario Outline: 302 - Should redirect <user> from <object> to <landing> with a message
    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}<page>'
    When  I set the text "<user>" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect the HTML element '.q-notification__message' contains "<message>"
    And   I expect current url is "{{ env.E2E_FRONT_URL }}<landing>"

    Examples:
      | user                    | object                                                | page                                                       | landing               | message                                              |
      | rls-ou-manager          | the account of user3, out of its organizational units | /accounts/00000000-0000-4000-8000-00000000a004             | /accounts             | Compte introuvable ou accès refusé.                  |
      | rls-group-manager       | the account of user3, a member of its groups          | /accounts/00000000-0000-4000-8000-00000000a004             | /groups               | Compte introuvable ou accès refusé.                  |
      | rls-ou-admin            | the account of user2, without the accounts tab        | /accounts/00000000-0000-4000-8000-00000000a003             | /organizational-units | Compte introuvable ou accès refusé.                  |
      | user1                   | the account of user2                                  | /accounts/00000000-0000-4000-8000-00000000a003             | /accounts             | Compte introuvable ou accès refusé.                  |
      | rls-ou-manager          | Company A, not managed                                | /organizational-units/00000000-0000-4000-8000-00000000000a | /accounts             | Unité organisationnelle introuvable ou accès refusé. |
      | rls-group-manager       | Guests, not managed                                   | /groups/00000000-0000-4000-8000-000000009003               | /groups               | Groupe introuvable ou accès refusé.                  |
      | rls-application-manager | another application                                   | /applications/00000000-0000-4000-8000-00000000e002         | /applications         | Application introuvable ou accès refusé.             |

  ####################################################
  ################## Permissions reload ##############
  ####################################################

  Scenario: 401 - Should show the actions on a group to its new manager at the next page, without reloading
    # Removes the group left by an interrupted run, if any: its code is unique
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    And   I execute sql request "DELETE FROM groups WHERE code = 'e2e-acl-reload'"
    And   I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=admin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'accessToken' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.accessToken}}'
    And   I set http header 'Content-Type' with 'application/json'

    When I request '{{env.E2E_API_URL}}/groups' with method 'POST' with body:
      """
      {
        "code": "e2e-acl-reload",
        "name": "E2E ACL Reload",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'groupId' as '{{response.body.id}}' in context

    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}'
    When  I set the text "rls-group-manager" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}/groups"
    When  I click on '[data-cy="see-button_00000000-0000-4000-8000-000000009002"]'
    Then  I expect the HTML element '[data-cy="entity-profile-panel_title"]' contains "IT Department"

    # The administrator makes rls-group-manager a manager of the group, without any reload of the interface
    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "00000000-0000-4000-8000-00000000c00d"
      }
      """
    Then I expect status code is 201

    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url is "{{ env.E2E_FRONT_URL }}/groups"
    When I click on '[data-cy="see-button_{{ctx.groupId}}"]'
    Then I expect current url is "{{ env.E2E_FRONT_URL }}/groups/{{ctx.groupId}}"
    And  I expect the HTML element '[data-cy="entity-profile-panel_title"]' contains "E2E ACL Reload"
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(0) [data-cy="generic-editable-table-card_add-button"]' to be visible

    When I request '{{env.E2E_API_URL}}/groups/{{ctx.groupId}}' with method 'DELETE'
    Then I expect status code is 204
