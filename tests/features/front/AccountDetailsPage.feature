Feature: Test Account details page display

  ################## Account Details ##################
  ## 101 Should display all account information on detail page
  ## 102 Should display all action buttons on detail page
  ## 103 Back button should come back at accounts list page
  ## 104 Remove the account
  ## 105 Should redirect to the landing page with a message when navigating to a non-existent account
  ## 106 Should display a generic error notification when navigating to an account with a malformed ID
  ## 107 Lifecycle case 1 - INACTIVE, future validity start
  ## 108 Lifecycle case 2 - INACTIVE, not activated yet
  ## 109 Lifecycle case 3 - ACTIVE, no end date, no suspension
  ## 110 Lifecycle case 4 - ACTIVE, end > 15 days, no suspension
  ## 111 Lifecycle case 5 - ACTIVE, end <= 15 days, no suspension
  ## 112 Lifecycle case 6 - ACTIVE, no end date, suspension planned
  ## 113 Lifecycle case 7 - ACTIVE, end > 15 days, suspension planned
  ## 114 Lifecycle case 8 - ACTIVE, end <= 15 days, suspension planned
  ## 115 Lifecycle case 9 - SUSPENDED, no validity end, no suspension end
  ## 116 Lifecycle case 10 - SUSPENDED, no validity end, suspension with end
  ## 117 Lifecycle case 11 - SUSPENDED, end > 15 days
  ## 118 Lifecycle case 12 - SUSPENDED, end <= 15 days
  ## 119 Immediate activation - dialog opens correctly
  ## 120 Immediate activation - cancel button closes dialog
  ## 121 Immediate activation - success, account status updated after form submission
  ## 122 Scheduled activation - dialog opens correctly
  ## 123 Scheduled activation - cancel button closes dialog
  ## 124 Scheduled activation - validityPeriod.start invalidDate validation error
  ## 125 Scheduled activation - validityPeriod.start afterDate validation error
  ## 126 Scheduled activation - success, account status updated after form submission
  ## 127 Immediate suspension - dialog opens correctly
  ## 128 Immediate suspension - cancel button closes dialog
  ## 129 Immediate suspension - success, account status updated after form submission
  ## 130 Scheduled suspension - dialog opens correctly
  ## 131 Scheduled suspension - cancel button closes dialog
  ## 132 Scheduled suspension - validation errors on required fields
  ## 133 Scheduled suspension - suspensionPeriod.start invalidDate validation error
  ## 134 Scheduled suspension - suspensionPeriod.end invalidDate validation error
  ## 135 Scheduled suspension - suspensionPeriod.start afterDate validation error
  ## 136 Scheduled suspension - suspensionPeriod.end afterDate validation error
  ## 137 Scheduled suspension - suspensionPeriod.end fromDate validation error
  ## 138 Scheduled suspension - success, account status updated after form submission
  ## 139 Modify suspension - dialog opens correctly
  ## 140 Modify suspension - cancel button closes dialog
  ## 141 Modify suspension - suspensionPeriod.start invalidDate validation error
  ## 142 Modify suspension - suspensionPeriod.start afterDate validation error
  ## 143 Modify suspension - suspensionPeriod.end invalidDate validation error
  ## 144 Modify suspension - suspensionPeriod.end afterDate validation error
  ## 145 Modify suspension - suspensionPeriod.end fromDate validation error
  ## 146 Modify suspension - success, account status updated after form submission
  ## 147 Immediate reactivation - dialog opens correctly
  ## 148 Immediate reactivation - cancel button closes dialog
  ## 149 Immediate reactivation - success, account status updated after form submission
  ## 150 Immediate deactivation - dialog opens correctly
  ## 151 Immediate deactivation - cancel button closes dialog
  ## 152 Immediate deactivation - success, account status updated after form submission
  ## 153 Scheduled deactivation - dialog opens correctly
  ## 154 Scheduled deactivation - cancel button closes dialog
  ## 155 Scheduled deactivation - validityPeriod.end invalidDate validation error
  ## 156 Scheduled deactivation - validityPeriod.end afterDate validation error
  ## 157 Scheduled deactivation - success, account status updated after form submission
  ## 158 Modify deactivation - dialog opens correctly
  ## 159 Modify deactivation - cancel button closes dialog
  ## 160 Modify deactivation - validityPeriod.end invalidDate validation error
  ## 161 Modify deactivation - validityPeriod.end afterDate validation error
  ## 162 Modify deactivation - success, account status updated after form submission
  ## 163 Lifecycle case 13 - INACTIVE, deactivated (validity end in the past): deactivated banner and inactive badge
  ## 164 Immediate revalidation - dialog opens with a mandatory justification field
  ## 165 Immediate revalidation - cancel button closes the dialog
  ## 166 Scheduled revalidation - dialog opens with an end date and a mandatory justification field
  ## 167 Scheduled revalidation - success, account re-validated after form submission
  ## 168 Edit account - dialog pre-filled, save updates names and email, identifier not editable
  ## 169 Should display the organizational units card of the account
  ## 170 Should list every organizational unit of the account exactly once
  ## 171 Should display the groups card of the account
  ## 172 Both tables should be read-only
  ## 173 Should display an empty organizational units table for an unattached account
  ## 174 Should display an empty groups table for an account without group
  ## 175 Avatar import - only the edit action is listed while no image is stored
  ## 176 Avatar import - upload dialog requires an image and cancel closes it
  ## 177 Avatar import - upload success displays the stored image
  ## 178 Avatar import - delete success removes the stored image
  ## 179 Recompute rights - button opens the confirmation dialog
  ## 180 Recompute rights - cancelling closes the dialog
  ## 181 Recompute rights - confirming computes the rights of the account on the deployed applications
  ## 182 Applications card - should display the rights computed for the account once the recomputation is complete
  ## 183 Immediate revalidation - success, deactivated account re-validated after form submission

  ################## Profile of the connected user ##################
  ## 201 Applications card - should display the rights of a user without any role on its own profile

  Scenario: Roundtrip about Account Details

    ####################################################
    ################## Authentication ##################
    ####################################################

    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}'
    When  I set the text "admin" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}/accounts"

    ####################################################
    ################## Create account  #################
    ####################################################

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
    When  I request '{{env.E2E_API_URL}}/accounts' with method 'POST' with body:
      """
      {
        "externalId": "external-id1",
        "lastname": "Doe",
        "firstname": "John",
        "email": "john@example.com",
        "validityPeriod": {
          "start": "2080-01-01T00:00:00Z",
          "end": "2100-01-01T00:00:00Z"
        },
        "organizationalUnit": "00000000-0000-4000-8000-00000000000a",
        "roleId": "00000000-0000-4000-8000-00000000f001"
      }
      """
    Then  I expect status code is 201
    And   I store 'accountId' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'GET'
    Then I expect status code is 200
    And  I store 'createdBy' as '{{response.body.createdBy}}' in context
    And  I store 'updatedBy' as '{{response.body.updatedBy}}' in context

    ####################################################
    ################## Account Details #################
    ####################################################

    Given I visit the "{{ env.E2E_FRONT_URL }}/accounts/{{ctx.accountId}}"

    ## 101 Should display all account information on detail page
    And I expect the HTML element '[data-cy="entity-profile-panel"]' to be visible
    And I expect the HTML element '[data-cy="entity-profile-panel_title"]' contains "John Doe"
    And I expect the HTML element '[data-cy="entity-profile-panel_subtitle"]' contains "john@example.com"
    And I expect the HTML element '[data-cy="entity-profile-panel_status-badge"]' to be visible
    And I expect the HTML element '[data-cy="information-card--externalId"] [data-cy="value"]' contains "external-id1"
    And I expect the HTML element '[data-cy="information-card--email"] [data-cy="value"]' contains "john@example.com"
    And I expect the HTML element '[data-cy="details-section_lifecycle"]' to be visible
    And I expect the HTML element '[data-cy="information-card--insertDate"] [data-cy="value"]' to be visible
    And I expect the HTML element '[data-cy="information-card--validityPeriod.start"] [data-cy="value"]' to be visible
    And I expect the HTML element '[data-cy="entity-profile-panel_back-button"]' to be visible

    ## 102 Should display all action buttons on detail page
    And I expect the HTML element '[data-cy="entity-profile-panel_back-button"]' contains "Liste des comptes"

    ## 103 Back button should come back at accounts list page
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"

    ## 104: Remove the account
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'DELETE'
    Then I expect status code is 204

    ## 105 Should redirect to the landing page with a message when navigating to a non-existent account
    Given I visit the "{{ env.E2E_FRONT_URL }}/accounts/00000000-0000-4000-8000-000000000000"
    Then  I expect the HTML element '.q-notification__message' contains "Compte introuvable ou accès refusé."
    And   I expect current url is "{{ env.E2E_FRONT_URL }}/accounts"

    ## 106 Should display a generic error notification when navigating to an account with a malformed ID
    Given I visit the "{{ env.E2E_FRONT_URL }}/accounts/not-a-valid-uuid"
    Then  I expect the HTML element '.q-notification__message' contains "Impossible de charger le compte. Veuillez réessayer plus tard."
    And   I expect current url is "{{ env.E2E_FRONT_URL }}/accounts"
    And   I expect the HTML element ".generic-entity-table" exists

    ## 107 Lifecycle case 1 - INACTIVE, future validity start
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "lifecycle-c1@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-0000000000c1"]'
    Then I expect the HTML element '[data-cy="lifecycle-panel"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel_status-badge"]' contains "Inactif"
    And  I expect the HTML element '[data-cy="lifecycle-panel_notActivated"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_suspended"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card"]' to be visible

    ## 108 Lifecycle case 2 - INACTIVE, not activated yet
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "lifecycle-c2@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-0000000000c2"]'
    Then I expect the HTML element '[data-cy="lifecycle-panel"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel_status-badge"]' contains "Inactif"
    And  I expect the HTML element '[data-cy="lifecycle-panel_notActivated"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-panel_notActivated"]' contains "Ce compte n'a pas encore été activé."
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_suspended"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card"]' to be visible

    ## 109 Lifecycle case 3 - ACTIVE, no end date, no suspension
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "lifecycle-c3@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-0000000000c3"]'
    Then I expect the HTML element '[data-cy="lifecycle-panel"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel_status-badge"]' contains "Actif"
    And  I expect the HTML element '[data-cy="lifecycle-panel_willDeactivate"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-panel_willSuspend"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_deactivationWarning"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_suspended"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card"]' to be visible

    ## 110 Lifecycle case 4 - ACTIVE, end > 15 days, no suspension
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "lifecycle-c4@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-0000000000c4"]'
    Then I expect the HTML element '[data-cy="lifecycle-panel"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel_status-badge"]' contains "Actif"
    And  I expect the HTML element '[data-cy="lifecycle-panel_willDeactivate"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_deactivationWarning"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-panel_willSuspend"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card"]' to be visible

    ## 111 Lifecycle case 5 - ACTIVE, end <= 15 days, no suspension
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "lifecycle-c5@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-0000000000c5"]'
    Then I expect the HTML element '[data-cy="lifecycle-panel"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel_status-badge"]' contains "Actif"
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_deactivationWarning"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-panel_willDeactivate"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-panel_willSuspend"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card"]' to be visible

    ## 112 Lifecycle case 6 - ACTIVE, no end date, suspension planned
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "lifecycle-c6@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-0000000000c6"]'
    Then I expect the HTML element '[data-cy="lifecycle-panel"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel_status-badge"]' contains "Actif"
    And  I expect the HTML element '[data-cy="lifecycle-panel_willSuspend"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-panel_willSuspend"]' contains "Ce compte sera suspendu le"
    And  I expect the HTML element '[data-cy="lifecycle-panel_willDeactivate"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_deactivationWarning"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_suspended"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card"]' to be visible

    ## 113 Lifecycle case 7 - ACTIVE, end > 15 days, suspension planned
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "lifecycle-c7@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-0000000000c7"]'
    Then I expect the HTML element '[data-cy="lifecycle-panel"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel_status-badge"]' contains "Actif"
    And  I expect the HTML element '[data-cy="lifecycle-panel_willDeactivate"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-panel_willDeactivate"]' contains "Ce compte sera désactivé le"
    And  I expect the HTML element '[data-cy="lifecycle-panel_willSuspend"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_deactivationWarning"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_suspended"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card"]' to be visible

    ## 114 Lifecycle case 8 - ACTIVE, end <= 15 days, suspension planned
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "lifecycle-c8@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-0000000000c8"]'
    Then I expect the HTML element '[data-cy="lifecycle-panel"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel_status-badge"]' contains "Actif"
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_deactivationWarning"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-panel_willSuspend"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-panel_willDeactivate"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_suspended"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card"]' to be visible

    ## 115 Lifecycle case 9 - SUSPENDED, no validity end, no suspension end
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "lifecycle-c9@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-0000000000c9"]'
    Then I expect the HTML element '[data-cy="lifecycle-panel"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel_status-badge"]' contains "Suspendu"
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_suspended"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_suspended"]' contains "Ce compte est suspendu depuis le"
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_deactivationWarning"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-panel_willDeactivate"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card"]' to be visible

    ## 116 Lifecycle case 10 - SUSPENDED, no validity end, suspension with end
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "lifecycle-c10@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-00000000000a"]'
    Then I expect the HTML element '[data-cy="lifecycle-panel"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel_status-badge"]' contains "Suspendu"
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_suspended"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_suspended"]' contains "Ce compte est suspendu du"
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_deactivationWarning"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-panel_willDeactivate"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card"]' to be visible

    ## 117 Lifecycle case 11 - SUSPENDED, end > 15 days
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "lifecycle-c11@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-00000000000b"]'
    Then I expect the HTML element '[data-cy="lifecycle-panel"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel_status-badge"]' contains "Suspendu"
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_suspended"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-panel_willDeactivate"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_deactivationWarning"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card"]' to be visible

    ## 118 Lifecycle case 12 - SUSPENDED, end <= 15 days
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "lifecycle-c12@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-00000000000c"]'
    Then I expect the HTML element '[data-cy="lifecycle-panel"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel_status-badge"]' contains "Suspendu"
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_suspended"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_deactivationWarning"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-panel_willDeactivate"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card"]' to be visible

    ## 119 Immediate activation - dialog opens correctly
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "dialog-d1@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-0000000000d1"]'
    Then I expect the HTML element '[data-cy="generic-details-page"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card_activation"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card_activation"]' contains "Activation"
    When I click on '[data-cy="lifecycle-buttons-card_activation"]'
    Then I expect the HTML element '[data-cy="dropdown-button_item_activation.immediate"]' to be visible
    When I click on '[data-cy="dropdown-button_item_activation.immediate"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' to be visible
    And  I expect the HTML element '[data-cy="confirmation_dialog_title"]' contains "Activation immédiate du compte"
    And  I expect the HTML element '[data-cy="confirmation_dialog_content"]' contains "Êtes-vous sûr de vouloir activer ce compte immédiatement ?"
    And  I expect the HTML element '[data-cy="confirmation_dialog"] [data-cy="button_cancel"]' contains "Annuler"
    And  I expect the HTML element '[data-cy="confirmation_dialog"] [data-cy="button_confirm"]' contains "Activer"

    ## 120 Immediate activation - cancel button closes dialog
    When I click on '[data-cy="confirmation_dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' not exists

    ## 121 Immediate activation - success, account status updated after form submission
    When I click on '[data-cy="lifecycle-buttons-card_activation"]'
    And  I click on '[data-cy="dropdown-button_item_activation.immediate"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' to be visible
    When I click on '[data-cy="confirmation_dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' not exists
    And  I expect the HTML element ".q-notification__message" to be visible
    And  I expect the HTML element ".q-notification__message" contains "Le compte pourra être activé dans 60 minutes"

    ## 122 Scheduled activation - dialog opens correctly
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "dialog-d5@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-0000000000d5"]'
    Then I expect the HTML element '[data-cy="generic-details-page"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card_activation"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card_activation"]' contains "Activation"
    When I click on '[data-cy="lifecycle-buttons-card_activation"]'
    Then I expect the HTML element '[data-cy="dropdown-button_item_activation.scheduled"]' to be visible
    When I click on '[data-cy="dropdown-button_item_activation.scheduled"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog_title"]' contains "Planifier l'activation du compte"
    And  I expect the HTML element '[data-cy="form-dialog_content"]' contains "Veuillez sélectionner une date d'activation."
    And  I expect the HTML element '[data-cy="form-dialog_field-container_validityPeriod.start"]' contains "Date d'activation"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_cancel"]' contains "Annuler"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_confirm"]' contains "Planifier"

    ## 123 Scheduled activation - cancel button closes dialog
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists

    ## 124 Scheduled activation - validityPeriod.start invalidDate validation error
    When I click on '[data-cy="lifecycle-buttons-card_activation"]'
    And  I click on '[data-cy="dropdown-button_item_activation.scheduled"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "99/99/9999" in the HTML element '[data-cy="field_validityPeriod.start"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_validityPeriod.start"]' contains "Format de date invalide. Le format attendu est DD/MM/YYYY."

    ## 125 Scheduled activation - validityPeriod.start afterDate validation error
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    And  I click on '[data-cy="lifecycle-buttons-card_activation"]'
    And  I click on '[data-cy="dropdown-button_item_activation.scheduled"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "01/01/2020" in the HTML element '[data-cy="field_validityPeriod.start"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_validityPeriod.start"]' contains "La date doit être postérieure à la date du jour."

    ## 126 Scheduled activation - success, account status updated after form submission
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    And  I click on '[data-cy="lifecycle-buttons-card_activation"]'
    And  I click on '[data-cy="dropdown-button_item_activation.scheduled"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "01/01/2100" in the HTML element '[data-cy="field_validityPeriod.start"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element ".q-notification__message" to be visible
    And  I expect the HTML element ".q-notification__message" contains "Activation du compte planifiée avec succès."

    ## 127 Immediate suspension - dialog opens correctly
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "dialog-d2@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-0000000000d2"]'
    Then I expect the HTML element '[data-cy="generic-details-page"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card_suspension"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card_suspension"]' contains "Suspension"
    When I click on '[data-cy="lifecycle-buttons-card_suspension"]'
    Then I expect the HTML element '[data-cy="dropdown-button_item_suspension.immediate"]' to be visible
    When I click on '[data-cy="dropdown-button_item_suspension.immediate"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog_title"]' contains "Suspension immédiate du compte"
    And  I expect the HTML element '[data-cy="form-dialog_content"]' contains "Êtes-vous sûr de vouloir suspendre ce compte immédiatement ?"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusReason"]' contains "Motif"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusSubreason"]' contains "Sous-motif"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusComment"]' contains "Justification"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_cancel"]' contains "Annuler"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_confirm"]' contains "Suspendre"

    ## 128 Immediate suspension - cancel button closes dialog
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists

    ## 129 Immediate suspension - success, account status updated after form submission
    When I click on '[data-cy="lifecycle-buttons-card_suspension"]'
    And  I click on '[data-cy="dropdown-button_item_suspension.immediate"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I select '.q-menu .q-item:contains("Suspension Reason A")' in '[data-cy="field_statusReason"]'
    And  I select '.q-menu .q-item:contains("Suspension Sub-reason A.1")' in '[data-cy="field_statusSubreason"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element ".q-notification__message" to be visible
    And  I expect the HTML element ".q-notification__message" contains "Le compte sera suspendu dans 60 minutes"

    ## 130 Scheduled suspension - dialog opens correctly
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "dialog-d8@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-0000000000d8"]'
    Then I expect the HTML element '[data-cy="generic-details-page"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card_suspension"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card_suspension"]' contains "Suspension"
    When I click on '[data-cy="lifecycle-buttons-card_suspension"]'
    Then I expect the HTML element '[data-cy="dropdown-button_item_suspension.scheduled"]' to be visible
    When I click on '[data-cy="dropdown-button_item_suspension.scheduled"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog_title"]' contains "Planifier la suspension du compte"
    And  I expect the HTML element '[data-cy="form-dialog_content"]' contains "Configurez la période de suspension du compte."
    And  I expect the HTML element '[data-cy="form-dialog_field-container_suspensionPeriod.start"]' contains "Date de début de suspension"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_suspensionPeriod.end"]' contains "Date de fin de suspension"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusReason"]' contains "Motif"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusSubreason"]' contains "Sous-motif"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusComment"]' contains "Justification"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_cancel"]' contains "Annuler"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_confirm"]' contains "Planifier"

    ## 131 Scheduled suspension - cancel button closes dialog
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists

    ## 132 Scheduled suspension - validation errors on required fields
    When I click on '[data-cy="lifecycle-buttons-card_suspension"]'
    And  I click on '[data-cy="dropdown-button_item_suspension.scheduled"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_suspensionPeriod.start"]' contains "Ce champ est requis."

    ## 133 Scheduled suspension - suspensionPeriod.start invalidDate validation error
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    And  I click on '[data-cy="lifecycle-buttons-card_suspension"]'
    And  I click on '[data-cy="dropdown-button_item_suspension.scheduled"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "99/99/9999" in the HTML element '[data-cy="field_suspensionPeriod.start"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_suspensionPeriod.start"]' contains "Format de date invalide. Le format attendu est DD/MM/YYYY."

    ## 134 Scheduled suspension - suspensionPeriod.end invalidDate validation error
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    And  I click on '[data-cy="lifecycle-buttons-card_suspension"]'
    And  I click on '[data-cy="dropdown-button_item_suspension.scheduled"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "01/01/2100" in the HTML element '[data-cy="field_suspensionPeriod.start"]'
    And  I click on '[data-cy="form-dialog_title"]'
    And  I set the text "2100/09/23" in the HTML element '[data-cy="field_suspensionPeriod.end"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_suspensionPeriod.end"]' contains "Format de date invalide. Le format attendu est DD/MM/YYYY."

    ## 135 Scheduled suspension - suspensionPeriod.start afterDate validation error
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    And  I click on '[data-cy="lifecycle-buttons-card_suspension"]'
    And  I click on '[data-cy="dropdown-button_item_suspension.scheduled"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "01/01/2020" in the HTML element '[data-cy="field_suspensionPeriod.start"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_suspensionPeriod.start"]' contains "La date doit être postérieure à la date du jour."

    ## 136 Scheduled suspension - suspensionPeriod.end afterDate validation error
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    And  I click on '[data-cy="lifecycle-buttons-card_suspension"]'
    And  I click on '[data-cy="dropdown-button_item_suspension.scheduled"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "01/01/2100" in the HTML element '[data-cy="field_suspensionPeriod.start"]'
    And  I click on '[data-cy="form-dialog_title"]'
    And  I set the text "01/01/2020" in the HTML element '[data-cy="field_suspensionPeriod.end"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_suspensionPeriod.end"]' contains "La date doit être postérieure à la date du jour."

    ## 137 Scheduled suspension - suspensionPeriod.end fromDate validation error
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    And  I click on '[data-cy="lifecycle-buttons-card_suspension"]'
    And  I click on '[data-cy="dropdown-button_item_suspension.scheduled"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "01/01/2100" in the HTML element '[data-cy="field_suspensionPeriod.start"]'
    And  I click on '[data-cy="form-dialog_title"]'
    And  I set the text "01/06/2099" in the HTML element '[data-cy="field_suspensionPeriod.end"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_suspensionPeriod.end"]' contains "La date de fin doit être égale ou postérieure au 01/01/2100."

    ## 138 Scheduled suspension - success, account status updated after form submission
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    And  I click on '[data-cy="lifecycle-buttons-card_suspension"]'
    And  I click on '[data-cy="dropdown-button_item_suspension.scheduled"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "01/01/2100" in the HTML element '[data-cy="field_suspensionPeriod.start"]'
    And  I click on '[data-cy="form-dialog_title"]'
    And  I select '.q-menu .q-item:contains("Suspension Reason A")' in '[data-cy="field_statusReason"]'
    And  I select '.q-menu .q-item:contains("Suspension Sub-reason A.1")' in '[data-cy="field_statusSubreason"]'
    And  I set the text "Dialog test D8: suspension scheduled" in the HTML element '[data-cy="field_statusComment"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element ".q-notification__message" to be visible
    And  I expect the HTML element ".q-notification__message" contains "Suspension du compte planifiée avec succès."

    ## 139 Modify suspension - dialog opens correctly
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "dialog-d9@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-0000000000d9"]'
    Then I expect the HTML element '[data-cy="generic-details-page"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-panel"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_suspended"]' to be visible
    When I click on '[data-cy="lifecycle-banners-card_suspended_suspension.modify"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog_title"]' contains "Modifier les paramètres de suspension"
    And  I expect the HTML element '[data-cy="form-dialog_content"]' contains "Mettez à jour les paramètres de suspension de ce compte."
    And  I expect the HTML element '[data-cy="form-dialog_field-container_suspensionPeriod.start"]' contains "Nouvelle date de début de suspension"
    And  I expect the HTML element '[data-cy="field_suspensionPeriod.start"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog_field-container_suspensionPeriod.end"]' contains "Nouvelle date de fin de suspension (optionnelle)"
    And  I expect the HTML element '[data-cy="field_suspensionPeriod.end"]' to be visible
    And  I expect the HTML element '[data-cy="field_suspensionPeriod.end"]' to have value "31/12/2099"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusReason"]' contains "Motif"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusSubreason"]' contains "Sous-motif"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusComment"]' contains "Justification"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_cancel"]' contains "Annuler"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_confirm"]' contains "Modifier"

    ## 140 Modify suspension - cancel button closes dialog
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists

    ## 141 Modify suspension - suspensionPeriod.start invalidDate validation error
    When I click on '[data-cy="lifecycle-banners-card_suspended_suspension.modify"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "99/99/9999" in the HTML element '[data-cy="field_suspensionPeriod.start"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_suspensionPeriod.start"]' contains "Format de date invalide. Le format attendu est DD/MM/YYYY."

    ## 142 Modify suspension - suspensionPeriod.start afterDate validation error
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    And  I click on '[data-cy="lifecycle-banners-card_suspended_suspension.modify"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "01/01/2020" in the HTML element '[data-cy="field_suspensionPeriod.start"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_suspensionPeriod.start"]' contains "La date doit être postérieure à la date du jour."

    ## 143 Modify suspension - suspensionPeriod.end invalidDate validation error
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    And  I click on '[data-cy="lifecycle-banners-card_suspended_suspension.modify"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "01/01/2100" in the HTML element '[data-cy="field_suspensionPeriod.start"]'
    And  I click on '[data-cy="form-dialog_title"]'
    And  I set the text "99/99/9999" in the HTML element '[data-cy="field_suspensionPeriod.end"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_suspensionPeriod.end"]' contains "Format de date invalide. Le format attendu est DD/MM/YYYY."

    ## 144 Modify suspension - suspensionPeriod.end afterDate validation error
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    And  I click on '[data-cy="lifecycle-banners-card_suspended_suspension.modify"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "01/01/2100" in the HTML element '[data-cy="field_suspensionPeriod.start"]'
    And  I click on '[data-cy="form-dialog_title"]'
    And  I set the text "01/01/2020" in the HTML element '[data-cy="field_suspensionPeriod.end"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_suspensionPeriod.end"]' contains "La date doit être postérieure à la date du jour."

    ## 145 Modify suspension - suspensionPeriod.end fromDate validation error
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    And  I click on '[data-cy="lifecycle-banners-card_suspended_suspension.modify"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "01/06/2100" in the HTML element '[data-cy="field_suspensionPeriod.start"]'
    And  I click on '[data-cy="form-dialog_title"]'
    And  I set the text "01/01/2100" in the HTML element '[data-cy="field_suspensionPeriod.end"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_suspensionPeriod.end"]' contains "La date de fin doit être égale ou postérieure au 01/06/2100."

    ## 146 Modify suspension - success, account status updated after form submission
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    And  I click on '[data-cy="lifecycle-banners-card_suspended_suspension.modify"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "01/01/2100" in the HTML element '[data-cy="field_suspensionPeriod.start"]'
    And  I click on '[data-cy="form-dialog_title"]'
    And  I set the text "01/06/2100" in the HTML element '[data-cy="field_suspensionPeriod.end"]'
    And  I click on '[data-cy="form-dialog_title"]'
    And  I select '.q-menu .q-item:contains("Suspension Reason A")' in '[data-cy="field_statusReason"]'
    And  I select '.q-menu .q-item:contains("Suspension Sub-reason A.1")' in '[data-cy="field_statusSubreason"]'
    And  I set the text "Dialog test D9: modify suspension" in the HTML element '[data-cy="field_statusComment"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element ".q-notification__message" to be visible
    And  I expect the HTML element ".q-notification__message" contains "Paramètres de suspension du compte mis à jour avec succès."

    ## 147 Immediate reactivation - dialog opens correctly
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "dialog-d4@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-0000000000d4"]'
    Then I expect the HTML element '[data-cy="generic-details-page"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-panel"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_suspended"]' to be visible
    When I click on '[data-cy="lifecycle-banners-card_suspended_reactivation.immediate"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog_title"]' contains "Réactivation immédiate du compte"
    And  I expect the HTML element '[data-cy="form-dialog_content"]' contains "Êtes-vous sûr de vouloir réactiver ce compte immédiatement ?"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusComment"]' contains "Justification"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_cancel"]' contains "Annuler"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_confirm"]' contains "Réactiver"

    ## 148 Immediate reactivation - cancel button closes dialog
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists

    ## 149 Immediate reactivation - success, account status updated after form submission
    When I click on '[data-cy="lifecycle-banners-card_suspended_reactivation.immediate"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "Réactivation immédiate pour test e2e" in the HTML element '[data-cy="field_statusComment"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element ".q-notification__message" to be visible
    And  I expect the HTML element ".q-notification__message" contains "Le compte sera réactivé dans 60 minutes"

    ## 150 Immediate deactivation - dialog opens correctly
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "dialog-d3@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-0000000000d3"]'
    Then I expect the HTML element '[data-cy="generic-details-page"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card_deactivation"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card_deactivation"]' contains "Désactivation"
    When I click on '[data-cy="lifecycle-buttons-card_deactivation"]'
    Then I expect the HTML element '[data-cy="dropdown-button_item_deactivation.immediate"]' to be visible
    When I click on '[data-cy="dropdown-button_item_deactivation.immediate"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog_title"]' contains "Désactivation immédiate du compte"
    And  I expect the HTML element '[data-cy="form-dialog_content"]' contains "Êtes-vous sûr de vouloir désactiver ce compte immédiatement ?"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusReason"]' contains "Motif"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusSubreason"]' contains "Sous-motif"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusComment"]' contains "Justification"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_cancel"]' contains "Annuler"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_confirm"]' contains "Désactiver"

    ## 151 Immediate deactivation - cancel button closes dialog
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists

    ## 152 Immediate deactivation - success, account status updated after form submission
    When I click on '[data-cy="lifecycle-buttons-card_deactivation"]'
    And  I click on '[data-cy="dropdown-button_item_deactivation.immediate"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I select '.q-menu .q-item:contains("Deactivation Reason A")' in '[data-cy="field_statusReason"]'
    And  I select '.q-menu .q-item:contains("Deactivation Sub-reason A.1")' in '[data-cy="field_statusSubreason"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element ".q-notification__message" to be visible
    And  I expect the HTML element ".q-notification__message" contains "Le compte sera désactivé dans 60 minutes"

    ## 153 Scheduled deactivation - dialog opens correctly
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "dialog-d6@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-0000000000d6"]'
    Then I expect the HTML element '[data-cy="generic-details-page"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card_deactivation"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-buttons-card_deactivation"]' contains "Désactivation"
    When I click on '[data-cy="lifecycle-buttons-card_deactivation"]'
    Then I expect the HTML element '[data-cy="dropdown-button_item_deactivation.scheduled"]' to be visible
    When I click on '[data-cy="dropdown-button_item_deactivation.scheduled"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog_title"]' contains "Planifier la désactivation du compte"
    And  I expect the HTML element '[data-cy="form-dialog_content"]' contains "Sélectionnez une date de désactivation et indiquez un motif."
    And  I expect the HTML element '[data-cy="form-dialog_field-container_validityPeriod.end"]' contains "Date de désactivation"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusReason"]' contains "Motif"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusSubreason"]' contains "Sous-motif"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusComment"]' contains "Justification"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_cancel"]' contains "Annuler"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_confirm"]' contains "Planifier"

    ## 154 Scheduled deactivation - cancel button closes dialog
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists

    ## 155 Scheduled deactivation - validityPeriod.end invalidDate validation error
    When I click on '[data-cy="lifecycle-buttons-card_deactivation"]'
    And  I click on '[data-cy="dropdown-button_item_deactivation.scheduled"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "99/99/9999" in the HTML element '[data-cy="field_validityPeriod.end"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_validityPeriod.end"]' contains "Format de date invalide. Le format attendu est DD/MM/YYYY."

    ## 156 Scheduled deactivation - validityPeriod.end afterDate validation error
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    And  I click on '[data-cy="lifecycle-buttons-card_deactivation"]'
    And  I click on '[data-cy="dropdown-button_item_deactivation.scheduled"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "01/01/2020" in the HTML element '[data-cy="field_validityPeriod.end"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_validityPeriod.end"]' contains "La date doit être postérieure à la date du jour."

    ## 157 Scheduled deactivation - success, account status updated after form submission
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    And  I click on '[data-cy="lifecycle-buttons-card_deactivation"]'
    And  I click on '[data-cy="dropdown-button_item_deactivation.scheduled"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "01/01/2100" in the HTML element '[data-cy="field_validityPeriod.end"]'
    And  I click on '[data-cy="form-dialog_title"]'
    And  I select '.q-menu .q-item:contains("Deactivation Reason A")' in '[data-cy="field_statusReason"]'
    And  I select '.q-menu .q-item:contains("Deactivation Sub-reason A.1")' in '[data-cy="field_statusSubreason"]'
    And  I set the text "Dialog test D6: deactivation scheduled" in the HTML element '[data-cy="field_statusComment"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element ".q-notification__message" to be visible
    And  I expect the HTML element ".q-notification__message" contains "Désactivation du compte planifiée avec succès."

    ## 158 Modify deactivation - dialog opens correctly
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "dialog-d7@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-0000000000d7"]'
    Then I expect the HTML element '[data-cy="generic-details-page"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-panel"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_deactivationWarning"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_deactivationWarning"]' contains "Ce compte sera désactivé dans"
    When I click on '[data-cy="lifecycle-banners-card_deactivationWarning_deactivation.modify"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog_title"]' contains "Modifier la date de désactivation"
    And  I expect the HTML element '[data-cy="form-dialog_content"]' contains "Mettez à jour la date de désactivation planifiée pour ce compte."
    And  I expect the HTML element '[data-cy="form-dialog_field-container_validityPeriod.end"]' contains "Nouvelle date de désactivation"
    And  I expect the HTML element '[data-cy="field_validityPeriod.end"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusReason"]' contains "Motif"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusSubreason"]' contains "Sous-motif"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusComment"]' contains "Justification"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_cancel"]' contains "Annuler"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_confirm"]' contains "Modifier"

    ## 159 Modify deactivation - cancel button closes dialog
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists

    ## 160 Modify deactivation - validityPeriod.end invalidDate validation error
    When I click on '[data-cy="lifecycle-banners-card_deactivationWarning_deactivation.modify"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "99/99/9999" in the HTML element '[data-cy="field_validityPeriod.end"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_validityPeriod.end"]' contains "Format de date invalide. Le format attendu est DD/MM/YYYY."

    ## 161 Modify deactivation - validityPeriod.end afterDate validation error
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    And  I click on '[data-cy="lifecycle-banners-card_deactivationWarning_deactivation.modify"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "01/01/2020" in the HTML element '[data-cy="field_validityPeriod.end"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_validityPeriod.end"]' contains "La date doit être postérieure à la date du jour."

    ## 162 Modify deactivation - success, account status updated after form submission
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    And  I click on '[data-cy="lifecycle-banners-card_deactivationWarning_deactivation.modify"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "01/01/2100" in the HTML element '[data-cy="field_validityPeriod.end"]'
    And  I click on '[data-cy="form-dialog_title"]'
    And  I select '.q-menu .q-item:contains("Deactivation Reason A")' in '[data-cy="field_statusReason"]'
    And  I select '.q-menu .q-item:contains("Deactivation Sub-reason A.1")' in '[data-cy="field_statusSubreason"]'
    And  I set the text "Dialog test D7: modify deactivation" in the HTML element '[data-cy="field_statusComment"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element ".q-notification__message" to be visible
    And  I expect the HTML element ".q-notification__message" contains "Paramètres de désactivation du compte mis à jour avec succès."

    ## 163 Lifecycle case 13 - INACTIVE, deactivated (validity end in the past): deactivated banner and inactive badge
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "lifecycle-c13@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-0000000000cd"]'
    Then I expect the HTML element '[data-cy="lifecycle-panel"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_deactivated"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_deactivated"]' contains "Ce compte est désactivé depuis le"
    And  I expect the HTML element '[data-cy="entity-profile-panel_status-badge"]' contains "Inactif"
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_suspended"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_deactivationWarning"]' not exists

    ## 164 Immediate revalidation - dialog opens with a mandatory justification field
    When I click on '[data-cy="lifecycle-banners-card_deactivated_revalidation.immediate"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog_title"]' contains "Réactivation immédiate du compte"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusComment"]' contains "Justification"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusReason"]' not exists
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusSubreason"]' not exists
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_confirm"]' contains "Réactiver"

    ## 165 Immediate revalidation - cancel button closes the dialog
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists

    ## 166 Scheduled revalidation - dialog opens with an end date and a mandatory justification field
    When I click on '[data-cy="lifecycle-banners-card_deactivated_revalidation.scheduled"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog_title"]' contains "Planifier la réactivation du compte"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_validityPeriod.end"]' contains "Date de fin de validité"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusComment"]' contains "Justification"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusReason"]' not exists
    And  I expect the HTML element '[data-cy="form-dialog_field-container_statusSubreason"]' not exists
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_confirm"]' contains "Planifier"

    ## 167 Scheduled revalidation - success, account re-validated after form submission
    When I set the text "01/01/2100" in the HTML element '[data-cy="field_validityPeriod.end"]'
    And  I set the text "Re-validated by e2e scheduled flow" in the HTML element '[data-cy="field_statusComment"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element ".q-notification__message" to be visible
    And  I expect the HTML element ".q-notification__message" contains "Réactivation du compte planifiée avec succès."

    ## 168 Edit account - dialog pre-filled, save updates names and email, identifier not editable
    Given I set http header 'Content-Type' with 'application/json'
    When  I request '{{env.E2E_API_URL}}/accounts' with method 'POST' with body:
      """
      {
        "externalId": "edit-me",
        "lastname": "Editable",
        "firstname": "Eddy",
        "email": "edit-me@example.com",
        "validityPeriod": {
          "start": "2080-01-01T00:00:00Z",
          "end": "2100-01-01T00:00:00Z"
        },
        "organizationalUnit": "00000000-0000-4000-8000-00000000000a",
        "roleId": "00000000-0000-4000-8000-00000000f001"
      }
      """
    Then  I expect status code is 201
    And   I store 'editAccountId' as '{{response.body.id}}' in context

    # Navigate through the list like every other section: SPA navigation avoids a full reload
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "edit-me@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_{{ctx.editAccountId}}"]'
    Then I expect the HTML element '[data-cy="entity-profile-panel"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel_edit-button"]' to be visible
    And  I expect the HTML element '[data-cy="information-card--externalId"] [data-cy="value"]' contains "edit-me"

    When I click on '[data-cy="entity-profile-panel_edit-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog"]' contains "Modifier Eddy Editable"

    # Cancelling the dialog must not change anything
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element '[data-cy="information-card--externalId"] [data-cy="value"]' contains "edit-me"

    When I click on '[data-cy="entity-profile-panel_edit-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    # The identifier is fixed at creation: the authentication resolves the account from it
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="field_externalId"]' not exists

    # Clearing a required field displays the validation message
    When I clear the text in the HTML element '[data-cy="field_email"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' contains "Ce champ est requis."

    When I set the text "Edwina" in the HTML element '[data-cy="field_firstname"]'
    And  I set the text "Edited" in the HTML element '[data-cy="field_lastname"]'
    And  I set the text "edited@example.com" in the HTML element '[data-cy="field_email"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element ".q-notification__message" contains "Le compte a été mis à jour avec succès."
    And  I expect the HTML element '[data-cy="information-card--externalId"] [data-cy="value"]' contains "edit-me"
    And  I expect the HTML element '[data-cy="entity-profile-panel_title"]' contains "Edwina Edited"
    And  I expect the HTML element '[data-cy="entity-profile-panel_subtitle"]' contains "edited@example.com"

    ####################################################
    ########### Organizational units and groups ########
    ####################################################
    # The details page hosts two read-only cards in the same zone, in configuration order:
    # :eq(0) is the organizational units card, :eq(1) is the groups card. Both render the same
    # markup, so the positional filter is the only way to tell them apart.

    ## 169 Should display the organizational units card of the account
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "user3@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-00000000a004"]'
    Then I expect current url is "{{ env.E2E_FRONT_URL }}/accounts/00000000-0000-4000-8000-00000000a004"
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(0)' to be visible
    And  I expect the HTML element '[data-cy="generic-editable-table-card_title"]:eq(0)' contains "Unités organisationnelles"
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(0)' to be visible
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(0) thead th' appear 4 times on screen
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(0) thead th:nth-child(1)' contains "Nom"
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(0) thead th:nth-child(2)' contains "Type"
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(0) thead th:nth-child(3)' contains "Rôle fonctionnel"
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(0) thead th:nth-child(4)' contains "Statut"

    ## 170 Should list every organizational unit of the account exactly once
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(0) tbody tr' appear 2 times on screen
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(0) tbody tr:nth-child(1) td:nth-child(1)' contains "Division A1"
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(0) tbody tr:nth-child(1) td:nth-child(2)' contains "DIVISION"
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(0) tbody tr:nth-child(1) td:nth-child(3)' contains "Operator"
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(0) tbody tr:nth-child(1) td:nth-child(4)' contains "ACTIVE"
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(0) tbody tr:nth-child(2) td:nth-child(1)' contains "Team Beta"
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(0) tbody tr:nth-child(2) td:nth-child(2)' contains "TEAM"
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(0) tbody tr:nth-child(2) td:nth-child(3)' contains "Member"
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(0) tbody tr:nth-child(2) td:nth-child(4)' contains "ACTIVE"

    ## 171 Should display the groups card of the account
    # user3 belongs to All Staff and Developers; the card sorts them by name
    And I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1)' to be visible
    And I expect the HTML element '[data-cy="generic-editable-table-card_title"]:eq(1)' contains "Groupes"
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(1) thead th' appear 4 times on screen
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(1) thead th:nth-child(1)' contains "Code"
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(1) thead th:nth-child(2)' contains "Libellé"
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(1) thead th:nth-child(3)' contains "Email"
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(1) thead th:nth-child(4)' contains "Description"
    # Support belongs to user4 only, and admin is in All Staff: exactly two rows here means the
    # endpoint kept the account filter instead of returning every group
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(1) tbody tr' appear 2 times on screen
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(1) tbody tr:nth-child(1) td:nth-child(1)' contains "all-staff"
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(1) tbody tr:nth-child(1) td:nth-child(2)' contains "All Staff"
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(1) tbody tr:nth-child(1) td:nth-child(3)' contains "all-staff@example.com"
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(1) tbody tr:nth-child(1) td:nth-child(4)' contains "Every account of the organization."
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(1) tbody tr:nth-child(2) td:nth-child(1)' contains "developers"
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(1) tbody tr:nth-child(2) td:nth-child(2)' contains "Developers"
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(1) tbody tr:nth-child(2) td:nth-child(3)' contains "developers@example.com"
    And I expect the HTML element '[data-cy="generic-entity-table"]:eq(1) tbody tr:nth-child(2) td:nth-child(4)' contains "Software development team."

    ## 172 Both tables should be read-only
    # These selectors are not scoped to either card, so they cover both at once
    And I expect the HTML element '[data-cy="generic-editable-table-card_add-button"]' not exists
    And I expect the HTML element '.generic-editable-table-card--edit-button' not exists
    And I expect the HTML element '.generic-editable-table-card--delete-button' not exists
    And I expect the HTML element '.generic-entity-table--actions' not exists

    ## 173 Should display an empty organizational units table for an unattached account
    # lifecycle-c14 is the only account of the dataset with no membership at all
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "lifecycle-c14@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-0000000000ce"]'
    Then I expect current url is "{{ env.E2E_FRONT_URL }}/accounts/00000000-0000-4000-8000-0000000000ce"
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(0)' to be visible
    And  I expect the HTML element '[data-cy="generic-editable-table-card_title"]:eq(0)' contains "Unités organisationnelles"
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(0) tbody tr' not exists
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(0) .q-table__bottom--nodata' contains "Aucune unité organisationnelle pour ce compte."

    ## 174 Should display an empty groups table for an account without group
    And  I expect the HTML element '[data-cy="generic-editable-table-card_title"]:eq(1)' contains "Groupes"
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(1) tbody tr' not exists
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(1) .q-table__bottom--nodata' contains "Aucun groupe pour ce compte."

    ## 175 Avatar import - only the edit action is listed while no image is stored
    And  I expect the HTML element '[data-cy="entity-profile-panel_avatar-menu-button"]' to be visible
    When I click on '[data-cy="entity-profile-panel_avatar-menu-button"]'
    Then I expect the HTML element '[data-cy="entity-profile-panel_edit-image-button"]' contains "Mettre à jour"
    And  I expect the HTML element '[data-cy="entity-profile-panel_delete-image-button"]' not exists

    ## 176 Avatar import - upload dialog requires an image and cancel closes it
    When I click on '[data-cy="entity-profile-panel_edit-image-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog_title"]' contains "Modifier l'image de Inactive DeactivatedReactivatable"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_file"]' to be visible
    When I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog"] .q-field__messages' contains "Ce champ est requis."
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists

    ## 177 Avatar import - upload success displays the stored image
    When I click on '[data-cy="entity-profile-panel_avatar-menu-button"]'
    And  I click on '[data-cy="entity-profile-panel_edit-image-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set file input '[data-cy="field_file"]' with file '../features/resources/avatar.png'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element ".q-notification__message" contains "Image mise à jour avec succès."
    When I request '{{ env.E2E_FRONT_URL }}/avatars/accounts/00000000-0000-4000-8000-0000000000ce.png' with method 'GET'
    Then I expect status code is 200

    ## 178 Avatar import - delete success removes the stored image
    When I click on '[data-cy="entity-profile-panel_avatar-menu-button"]'
    Then I expect the HTML element '[data-cy="entity-profile-panel_delete-image-button"]' contains "Supprimer"
    When I click on '[data-cy="entity-profile-panel_delete-image-button"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' to be visible
    And  I expect the HTML element '[data-cy="confirmation_dialog_title"]' contains "Supprimer l'image de Inactive DeactivatedReactivatable ?"
    When I click on '[data-cy="confirmation_dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' not exists
    And  I expect the HTML element ".q-notification__message" contains "Image supprimée avec succès."
    When I request '{{ env.E2E_FRONT_URL }}/avatars/accounts/00000000-0000-4000-8000-0000000000ce.png' with method 'GET'
    Then I expect status code is 404

    ## 179 Recompute rights - button opens the confirmation dialog
    # user3 belongs to the groups all-staff and developers: its rights differ on each seeded application. Its rights
    # already computed, by another feature or an earlier run, are deleted before its page is opened: its applications
    # card stays empty until the recomputation of scenario 181
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    And   I execute sql request "DELETE FROM computed_rights WHERE act_id = '00000000-0000-4000-8000-00000000a004'"
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "user3@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-00000000a004"]'
    Then I expect current url is "{{ env.E2E_FRONT_URL }}/accounts/00000000-0000-4000-8000-00000000a004"
    And  I expect the HTML element '[data-cy="confirm-dialog-button"]' to be visible
    When I click on '[data-cy="confirm-dialog-button"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' to be visible
    And  I expect the HTML element '[data-cy="confirmation_dialog_title"]' contains "Recalculer les droits de user3_fn user3_ln ?"
    And  I expect the HTML element '[data-cy="confirmation_dialog_content"]' contains "Le recalcul démarrera immédiatement."
    And  I expect the HTML element '[data-cy="confirmation_dialog"] [data-cy="button_cancel"]' contains "Annuler"
    And  I expect the HTML element '[data-cy="confirmation_dialog"] [data-cy="button_confirm"]' contains "Recalculer"

    ## 180 Recompute rights - cancelling closes the dialog
    When I click on '[data-cy="confirmation_dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' not exists

    ## 181 Recompute rights - confirming computes the rights of the account on the deployed applications
    # Publishes the policies of the seeded applications on OPA: the recomputation of an account only computes its rights
    # on the deployed applications. An application already deployed by the scheduled deployment is left as it is
    When I request '{{env.E2E_API_URL}}/applications/00000000-0000-4000-8000-00000000e001/deploy' with method 'POST'
    Then I expect status code is 200
    When I request '{{env.E2E_API_URL}}/applications/00000000-0000-4000-8000-00000000e002/deploy' with method 'POST'
    Then I expect status code is 200
    When I request '{{env.E2E_API_URL}}/applications/00000000-0000-4000-8000-00000000e003/deploy' with method 'POST'
    Then I expect status code is 200

    # The account has no rights since scenario 179: the rows read below can only come from this recomputation
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SELECT cpr_id FROM computed_rights WHERE act_id = '00000000-0000-4000-8000-00000000a004'"
    Then  I expect 0 database results
    # The applications card is empty until the end of the job, which reloads it
    And   I expect the HTML element '[data-cy="generic-editable-table-card_title"]:eq(2)' contains "Applications"
    And   I expect the HTML element '.generic-editable-table-card:contains("Applications") .q-table__bottom--nodata' contains "Aucun accès à une application."

    When I click on '[data-cy="confirm-dialog-button"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' to be visible
    When I click on '[data-cy="confirmation_dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' not exists
    And  I expect the HTML element ".q-notification__message" to be visible
    And  I expect the HTML element ".q-notification__message" contains "Recalcul des droits demandé."

    # Waits for the end of the job, whose lock is held since the answer displayed by the notification: 3 is
    # LockNamespaces.ACCOUNT_RECOMPUTE, and the key the hash code of the account UUID
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "sync_api"
    When  I execute sql request "SELECT pg_advisory_lock(3, -2147426300)"
    And   I execute sql request "SELECT pg_advisory_unlock(3, -2147426300)"

    # The claims are compared as the text of the jsonb column, which sorts the keys by length. to_compute is false when
    # the row holds the current checksums of the payload, of the script and of the claims template
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SELECT app_code, allow, roles::text AS roles, claims::text AS claims, to_compute FROM computed_rights JOIN account_computed_rights_view USING (act_id, app_id) WHERE act_id = $1 AND app_code IN ('dev-platform', 'helpdesk', 'intranet') ORDER BY app_code" with values:
      """
      [
        "00000000-0000-4000-8000-00000000a004"
      ]
      """
    Then  I expect 3 database results

    # dev-platform allows the group developers, and gives the role maintainer to Division A1
    And   I expect '{{ctx.dbResults[0].app_code}}' is 'dev-platform'
    And   I expect '{{ctx.dbResults[0].allow}}' is 'true'
    And   I expect '{{ctx.dbResults[0].roles}}' is '["developer", "maintainer"]'
    And   I expect '{{ctx.dbResults[0].claims}}' is '{"sub": "user3", "uid": "user3", "teams": ["Division A1", "Team Beta"], "groups": ["all-staff", "developers"], "allowed": true}'
    And   I expect '{{ctx.dbResults[0].to_compute}}' is 'false'

    # helpdesk gives the signal allow to the group all-staff, but force_disallow prevails for the group developers
    And   I expect '{{ctx.dbResults[1].app_code}}' is 'helpdesk'
    And   I expect '{{ctx.dbResults[1].allow}}' is 'false'
    And   I expect '{{ctx.dbResults[1].roles}}' is '[]'
    And   I expect '{{ctx.dbResults[1].claims}}' is '{"sub": "user3", "login": "user3@example.com", "allowed": false, "profiles": []}'
    And   I expect '{{ctx.dbResults[1].to_compute}}' is 'false'

    # intranet allows Team Beta, and gives the role editor to the group developers
    And   I expect '{{ctx.dbResults[2].app_code}}' is 'intranet'
    And   I expect '{{ctx.dbResults[2].allow}}' is 'true'
    And   I expect '{{ctx.dbResults[2].roles}}' is '["editor", "reader"]'
    And   I expect '{{ctx.dbResults[2].claims}}' is '{"sub": "user3", "email": "user3@example.com", "roles": ["editor", "reader"]}'
    And   I expect '{{ctx.dbResults[2].to_compute}}' is 'false'

    ## 182 Applications card - should display the rights computed for the account once the recomputation is complete
    # The recompute button waits for the end of the job, then reloads the card without reloading the page: the
    # applications the account has access to come sorted by name, with their roles and up-to-date rights: Helpdesk,
    # refused, is not shown
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(2) thead th' appear 5 times on screen
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(2) thead th:nth-child(1)' contains "Application"
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(2) thead th:nth-child(2)' contains "Accès"
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(2) thead th:nth-child(3)' contains "Rôles"
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(2) thead th:nth-child(4)' contains "Calculés le"
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(2) thead th:nth-child(5)' contains "Droits"
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(2) tbody tr' appear 2 times on screen
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(2) tbody tr:nth-child(1) td:nth-child(1)' contains "Development platform"
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(2) tbody tr:nth-child(1) td:nth-child(2)' contains "Autorisé"
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(2) tbody tr:nth-child(1) td:nth-child(3)' contains "developer"
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(2) tbody tr:nth-child(1) td:nth-child(3)' contains "maintainer"
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(2) tbody tr:nth-child(1) td:nth-child(5)' contains "À jour"
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(2) tbody tr:nth-child(2) td:nth-child(1)' contains "Intranet"
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(2) tbody tr:nth-child(2) td:nth-child(2)' contains "Autorisé"
    And  I expect the HTML element '[data-cy="generic-entity-table"]:eq(2) tbody tr:nth-child(2) td:nth-child(3)' contains "editor"

    ## 183 Immediate revalidation - success, deactivated account re-validated after form submission
    # a dedicated account, deactivated through the database: the seeded deactivated accounts are used by other scenarios
    Given I set http header 'Content-Type' with 'application/json'
    When  I request '{{env.E2E_API_URL}}/accounts' with method 'POST' with body:
      """
      {
        "externalId": "revalidate-me",
        "lastname": "Revalidated",
        "firstname": "Rita",
        "email": "revalidate-me@example.com",
        "validityPeriod": {
          "start": "2080-01-01T00:00:00Z",
          "end": "2100-01-01T00:00:00Z"
        }
      }
      """
    Then  I expect status code is 201
    And   I store 'revalidateAccountId' as '{{response.body.id}}' in context
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "UPDATE lifecycles SET validity_period = tstzrange(now() - interval '30 days', now() - interval '5 days', '[)'), activation_at = now() - interval '30 days' WHERE act_id = $1" with values:
      """
      [
        "{{ctx.revalidateAccountId}}"
      ]
      """

    And  I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url contains "{{ env.E2E_FRONT_URL }}/accounts"
    When I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I click on '[data-cy="lin-pulsar-filter-panel_item-email"]'
    And  I set the text "revalidate-me@example.com" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_{{ctx.revalidateAccountId}}"]'
    Then I expect the HTML element '[data-cy="lifecycle-panel"]' to be visible
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_deactivated"]' to be visible
    When I click on '[data-cy="lifecycle-banners-card_deactivated_revalidation.immediate"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "Re-validated by e2e immediate flow" in the HTML element '[data-cy="field_statusComment"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element ".q-notification__message" to be visible
    And  I expect the HTML element ".q-notification__message" contains "Le compte pourra être réactivé dans 60 minutes"
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_deactivated"]' not exists
    And  I expect the HTML element '[data-cy="lifecycle-banners-card_deactivationWarning"]' to be visible

  ####################################################
  ########## Profile of the connected user ###########
  ####################################################
  Scenario: 201 - Applications card - should display the rights of a user without any role on its own profile
    # norole holds no role: it reads its own account, reached by its URL, and its own rights. Its rights computed by
    # another feature or an earlier run are replaced in SQL by a single right on intranet
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    And   I execute sql request "DELETE FROM computed_rights WHERE act_id = '00000000-0000-4000-8000-00000000a013'"
    And   I execute sql request "INSERT INTO computed_rights (act_id, app_id, allow, roles, claims, payload_checksum, script_checksum, claims_template_checksum, sync_instance_id, sync_job_execution_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a013', '00000000-0000-4000-8000-00000000e001', true, '[\"reader\"]', '{}', 'e2e', 'e2e', 'e2e', 'e2e', 0, '00000000-0000-4000-8000-00000000a013', '00000000-0000-4000-8000-00000000a013') RETURNING cpr_id"
    Then  I expect 1 database results

    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}'
    When  I set the text "norole" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url contains "{{ env.E2E_FRONT_URL }}"

    Given I visit the "{{ env.E2E_FRONT_URL }}/accounts/00000000-0000-4000-8000-00000000a013"
    Then  I expect the HTML element '[data-cy="entity-profile-panel"]' to be visible
    And   I expect the HTML element '[data-cy="entity-profile-panel_title"]' contains "norole_fn norole_ln"
    And   I expect the HTML element '.generic-editable-table-card:contains("Applications")' to be visible
    And   I expect the HTML element '.generic-editable-table-card:contains("Applications") tbody tr' appear 1 times on screen
    And   I expect the HTML element '.generic-editable-table-card:contains("Applications") tbody tr:nth-child(1) td:nth-child(1)' contains "Intranet"
    And   I expect the HTML element '.generic-editable-table-card:contains("Applications") tbody tr:nth-child(1) td:nth-child(2)' contains "Autorisé"
    And   I expect the HTML element '.generic-editable-table-card:contains("Applications") tbody tr:nth-child(1) td:nth-child(3)' contains "reader"

    # Deletes the right written above
    When  I execute sql request "DELETE FROM computed_rights WHERE act_id = '00000000-0000-4000-8000-00000000a013'"
