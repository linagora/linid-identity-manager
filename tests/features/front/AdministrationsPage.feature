Feature: Test Administrations page

  # Note: user8 (00000000-0000-4000-8000-00000000a009) holds no global role and is attached to no organizational unit:
  # rls-administrators-manager cannot read it through /accounts, but finds it with the account picker.
  # Every role granted to user8 is revoked before the scenario ends, and first revoked through the API in case a failed
  # run left it, without checking the answer.
  # The account picker loads 50 accounts at a time, sorted by last name: user8_ln comes 50th of the 51 seeded accounts,
  # so two scrolls to the bottom of the list show it. An account added to the seed that sorts before it changes the
  # number of scrolls needed.

  ################## SUPER_ADMIN ##################
  ## 101 Should display the administrations page with the translated role of each holder, coloured by category, and the legend of every category
  ## 102 Should filter the global roles by role and by last name
  ## 103 Should grant an administrator role, then an auditor role, and list them
  ## 104 Should show an error and leave the list unchanged when the account already holds the role
  ## 105 Should revoke the roles after confirmation

  ################## Administrators manager ##################
  ## 201 Should not read through the accounts list the account to find
  ## 202 Should find with the account picker the account it cannot read
  ## 203 Should grant an administrator role, then an auditor role, list them, then revoke them

  Scenario: Roundtrip about Administrations page

    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=superadmin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'accessToken' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.accessToken}}'
    When  I request '{{env.E2E_API_URL}}/accounts/00000000-0000-4000-8000-00000000a009/global-roles/ACCOUNTS_ADMIN' with method 'DELETE'
    And   I request '{{env.E2E_API_URL}}/accounts/00000000-0000-4000-8000-00000000a009/global-roles/ACCOUNTS_AUDITOR' with method 'DELETE'
    And   I request '{{env.E2E_API_URL}}/accounts/00000000-0000-4000-8000-00000000a009/global-roles/GROUPS_ADMIN' with method 'DELETE'
    And   I request '{{env.E2E_API_URL}}/accounts/00000000-0000-4000-8000-00000000a009/global-roles/GROUPS_AUDITOR' with method 'DELETE'

    ####################################################
    ################## Authentication ##################
    ####################################################

    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}'
    When  I set the text "superadmin" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}/accounts"

    ####################################################
    ################## SUPER_ADMIN #####################
    ####################################################

    ## 101 Should display the administrations page with the translated role of each holder, coloured by category, and the legend of every category
    When I click on '[data-cy="item_moduleAdministrationsPage"]'
    Then I expect current url is "{{ env.E2E_FRONT_URL }}/administrations"
    And  I expect the HTML element '.generics-table-page--actions [data-cy="form-dialog-button"]' contains "Attribuer un rôle"
    And  I expect the HTML element '.generics-table-page--actions [data-cy="button_create"]' not exists
    And  I expect the HTML element '.lin-pulsar-smart-filter' to be visible
    And  I expect the HTML element '.generic-entity-table' to be visible
    And  I expect the HTML element '[data-cy="item-row"]' appear 10 times on screen
    # Checked once the table is loaded: before the page renders, the title would not exist either.
    And  I expect the HTML element '[data-cy="generics-table-page-title"]' not exists
    And  I expect the HTML element '.generic-entity-table thead' contains "Rôle"
    And  I expect the HTML element '.generic-entity-table thead' contains "Nom"
    And  I expect the HTML element '.generic-entity-table thead' contains "Prénom"
    And  I expect the HTML element '.generic-entity-table thead' contains "E-mail"
    # Sorted by role, then by last name: ACCOUNTS_ADMIN comes first, held by admin_ln then rls-accounts-admin
    And  I expect the HTML element '[data-cy="item-row"]:first-child' contains "Administrateur des comptes"
    And  I expect the HTML element '[data-cy="item-row"]:first-child' not contains "ACCOUNTS_ADMIN"
    And  I expect the HTML element '[data-cy="item-row"]:first-child' contains "admin_ln"
    And  I expect the HTML element '[data-cy="item-row"]:nth-child(2)' contains "Administrateur des comptes"
    And  I expect the HTML element '[data-cy="item-row"]:nth-child(2)' contains "rls-accounts-admin"
    # The roles of a category share one colour: ACCOUNTS_AUDITOR comes 3rd, ADMINISTRATORS_MANAGER 5th,
    # APPLICATIONS_ADMIN 7th
    And  I expect the HTML element '[data-cy="item-row"]:first-child .q-badge.bg-light-blue-8' to be visible
    And  I expect the HTML element '[data-cy="item-row"]:nth-child(3)' contains "Auditeur des comptes"
    And  I expect the HTML element '[data-cy="item-row"]:nth-child(3) .q-badge.bg-light-blue-8' to be visible
    And  I expect the HTML element '[data-cy="item-row"]:nth-child(5)' contains "Gestionnaire des administrateurs"
    And  I expect the HTML element '[data-cy="item-row"]:nth-child(5) .q-badge.bg-deep-purple-6' to be visible
    And  I expect the HTML element '[data-cy="item-row"]:nth-child(7)' contains "Administrateur des applications"
    And  I expect the HTML element '[data-cy="item-row"]:nth-child(7) .q-badge.bg-green-7' to be visible
    # The legend lists every category, whatever the rows shown
    And  I expect the HTML element '[data-cy="color-legend"]' to be visible
    And  I expect the HTML element '[data-cy="color-legend"]' contains "Catégories des rôles"
    And  I expect the HTML element '[data-cy="color-legend"] .color-legend--item' appear 6 times on screen
    And  I expect the HTML element '[data-cy="color-legend_ACCOUNTS"]' contains "Comptes"
    And  I expect the HTML element '[data-cy="color-legend_ACCOUNTS"] .q-icon.text-light-blue-8' to be visible
    And  I expect the HTML element '[data-cy="color-legend_ACCOUNTS"] .q-icon' contains "circle"
    And  I expect the HTML element '[data-cy="color-legend_APPLICATIONS"]' contains "Applications"
    And  I expect the HTML element '[data-cy="color-legend_ADMINISTRATORS"] .q-icon.text-deep-purple-6' to be visible
    And  I expect the HTML element '[data-cy="color-legend_ORGANIZATIONAL_UNITS"] .q-icon.text-teal-7' to be visible
    And  I expect the HTML element '[data-cy="color-legend_GROUPS"] .q-icon.text-orange-8' to be visible
    And  I expect the HTML element '[data-cy="color-legend_ROLES"] .q-icon.text-pink-6' to be visible
    And  I expect the HTML element '[data-cy="color-legend_APPLICATIONS"] .q-icon.text-green-7' to be visible

    ## 102 Should filter the global roles by role and by last name
    When I click on ".lin-pulsar-smart-filter"
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-role"]'
    And  I click on '.list-search-filter-panel--list .q-item:contains("Gestionnaire des administrateurs") .q-checkbox'
    And  I click on '[data-cy="list-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 2 times on screen
    And  I expect the HTML element '.generic-entity-table' contains "rls-administrators-manager@example.com"
    And  I expect the HTML element '.generic-entity-table' contains "admin@example.com"
    And  I expect the HTML element '[data-cy="lin-pulsar-filter-chip_role"]' to be visible
    And  I expect the HTML element '[data-cy="lin-pulsar-filter-chip_role"]' contains "Gestionnaire des administrateurs"

    When I click on '[data-cy="lin-pulsar-smart-filter-field"] [aria-label="Remove"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 10 times on screen

    When I click on ".lin-pulsar-smart-filter"
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-lastname"]'
    And  I set the text "rls-administrators" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    And  I expect the HTML element '[data-cy="item-row"]' contains "Gestionnaire des administrateurs"

    When I click on '[data-cy="lin-pulsar-smart-filter-field"] [aria-label="Remove"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 10 times on screen

    ## 103 Should grant an administrator role, then an auditor role, and list them
    When I click on '.generics-table-page--actions [data-cy="form-dialog-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog_title"]' contains "Attribuer un rôle"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_accountId"]' contains "Compte *"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_role"]' contains "Rôle *"
    When I click on '[data-cy="field_accountId"]'
    And  I scroll to "bottom" into ".q-menu"
    And  I scroll to "bottom" into ".q-menu"
    And  I click on '.q-menu .q-item:contains("user8_ln user8_fn (user8@example.com)")'
    And  I click on '[data-cy="field_role"]'
    And  I click on '.q-menu .q-item:contains("Administrateur des comptes")'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element '.q-notification__message' contains "Le rôle a été attribué."

    When I click on '.generics-table-page--actions [data-cy="form-dialog-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I click on '[data-cy="field_accountId"]'
    And  I scroll to "bottom" into ".q-menu"
    And  I scroll to "bottom" into ".q-menu"
    And  I click on '.q-menu .q-item:contains("user8_ln user8_fn (user8@example.com)")'
    And  I click on '[data-cy="field_role"]'
    And  I click on '.q-menu .q-item:contains("Auditeur des comptes")'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element '.q-notification__message' contains "Le rôle a été attribué."

    When I click on ".lin-pulsar-smart-filter"
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "user8@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 2 times on screen
    And  I expect the HTML element '[data-cy="item-row"]:first-child' contains "Administrateur des comptes"
    And  I expect the HTML element '[data-cy="item-row"]:first-child' contains "user8_ln"
    And  I expect the HTML element '[data-cy="item-row"]:first-child' contains "user8_fn"
    And  I expect the HTML element '[data-cy="item-row"]:last-child' contains "Auditeur des comptes"

    ## 104 Should show an error and leave the list unchanged when the account already holds the role
    When I click on '.generics-table-page--actions [data-cy="form-dialog-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I click on '[data-cy="field_accountId"]'
    And  I scroll to "bottom" into ".q-menu"
    And  I scroll to "bottom" into ".q-menu"
    And  I click on '.q-menu .q-item:contains("user8_ln user8_fn (user8@example.com)")'
    And  I click on '[data-cy="field_role"]'
    And  I click on '.q-menu .q-item:contains("Administrateur des comptes")'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '.q-notification__message' contains "Impossible d'attribuer le rôle : ce compte le détient peut-être déjà."
    And  I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element '[data-cy="item-row"]' appear 2 times on screen

    ## 105 Should revoke the roles after confirmation
    When I click on '[data-cy="item-row"]:first-child [data-cy="confirm-dialog-button"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' to be visible
    And  I expect the HTML element '[data-cy="confirmation_dialog_title"]' contains "Retirer le rôle"
    And  I expect the HTML element '[data-cy="confirmation_dialog_content"]' contains "Voulez-vous vraiment retirer ce rôle à user8_fn user8_ln ?"
    When I click on '[data-cy="confirmation_dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' not exists
    And  I expect the HTML element '.q-notification__message' contains "Le rôle a été retiré."
    And  I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    And  I expect the HTML element '[data-cy="item-row"]' contains "Auditeur des comptes"

    When I click on '[data-cy="item-row"] [data-cy="confirm-dialog-button"]'
    And  I click on '[data-cy="confirmation_dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' not exists
    And  I expect the HTML element '[data-cy="item-row"]' appear 0 times on screen

    ####################################################
    ############# Administrators manager ###############
    ####################################################

    ## 201 Should not read through the accounts list the account to find
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-administrators-manager&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'accessToken' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.accessToken}}'
    When  I request '{{env.E2E_API_URL}}/accounts?email=user8@example.com' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '0'

    When I click on '[data-cy="header_profile_button"]'
    And  I click on '[data-cy="header_profile_logout"]'
    And  I click on '[data-cy="button_confirm"]'
    And  I click on 'form.confirm button.positive'
    Then I expect the HTML element 'input#userfield' to be visible
    When I set the text "rls-administrators-manager" in the HTML element "input#userfield"
    And  I set the text "password" in the HTML element "input#passwordfield"
    And  I click on "button.btn-success"
    Then I expect current url is "{{ env.E2E_FRONT_URL }}/administrations"

    ## 202 Should find with the account picker the account it cannot read
    When I click on '[data-cy="item_moduleAdministrationsPage"]'
    Then I expect current url is "{{ env.E2E_FRONT_URL }}/administrations"
    When I click on '.generics-table-page--actions [data-cy="form-dialog-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I click on '[data-cy="field_accountId"]'
    And  I scroll to "bottom" into ".q-menu"
    And  I scroll to "bottom" into ".q-menu"
    Then I expect the HTML element '.q-menu .q-item:contains("user8_ln user8_fn (user8@example.com)")' to be visible

    ## 203 Should grant an administrator role, then an auditor role, list them, then revoke them
    When I click on '.q-menu .q-item:contains("user8_ln user8_fn (user8@example.com)")'
    And  I click on '[data-cy="field_role"]'
    And  I click on '.q-menu .q-item:contains("Administrateur des groupes")'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element '.q-notification__message' contains "Le rôle a été attribué."

    When I click on '.generics-table-page--actions [data-cy="form-dialog-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I click on '[data-cy="field_accountId"]'
    And  I scroll to "bottom" into ".q-menu"
    And  I scroll to "bottom" into ".q-menu"
    And  I click on '.q-menu .q-item:contains("user8_ln user8_fn (user8@example.com)")'
    And  I click on '[data-cy="field_role"]'
    And  I click on '.q-menu .q-item:contains("Auditeur des groupes")'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element '.q-notification__message' contains "Le rôle a été attribué."

    When I click on ".lin-pulsar-smart-filter"
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "user8@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 2 times on screen
    And  I expect the HTML element '[data-cy="item-row"]:first-child' contains "Administrateur des groupes"
    And  I expect the HTML element '[data-cy="item-row"]:last-child' contains "Auditeur des groupes"

    When I click on '[data-cy="item-row"]:first-child [data-cy="confirm-dialog-button"]'
    And  I click on '[data-cy="confirmation_dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' not exists
    And  I expect the HTML element '.q-notification__message' contains "Le rôle a été retiré."
    And  I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="item-row"] [data-cy="confirm-dialog-button"]'
    And  I click on '[data-cy="confirmation_dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' not exists
    And  I expect the HTML element '[data-cy="item-row"]' appear 0 times on screen
