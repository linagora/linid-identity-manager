Feature: Test Application details page display

  ################## Application Details ##################
  ## 101 Should display the application details page with its profile panel and audit section
  ## 102 Back button should come back at applications list page
  ## 103 Should display the roles card with an empty table
  ## 104 Add role dialog should close on cancel without creating a role
  ## 105 Add role dialog should display a required validation error on empty name
  ## 106 Should create a role and display it in the table
  ## 107 Created role should be persisted on the backend
  ## 108 Should reject a role with an already used name
  ## 109 Should edit a role and display the updated values
  ## 110 Should delete a role after confirmation
  ## 111 Should display the rules card with no rules
  ## 112 Add rule dialog should close on cancel without creating a rule
  ## 113 Add rule dialog should display required validation errors on empty required fields
  ## 114 Should create a rule, display it in the list with all its sections and enable the export button
  ## 115 Edit rule dialog should close on cancel without modifying the rule
  ## 116 Edit rule dialog should display required validation errors on empty required fields
  ## 117 Should edit a rule and display the updated values in the list
  ## 118 Toggle should show unsaved changes hint and enable the save button
  ## 119 Toggling back should hide the hint and disable the save button
  ## 120 Should save the toggle change and persist it to the backend
  ## 121 Should delete a rule

  ################## Profile panel edition ##################
  ## 201 Edit dialog should open with the current values and close on cancel
  ## 202 Edit dialog should display required validation errors on empty required fields
  ## 203 Should edit the application and display the updated values in the panel, keeping its scopes

  ################## Scopes edition ##################
  ## 204 Scopes dialog should open with the scopes, except openid, and the specific scopes, and close on cancel
  ## 205 Should edit the scopes and the specific scopes and display them in the scopes section

  ################## Export application script ##################
  ## 301 Export button should be enabled
  ## 302 Recompute rights button is disabled on a non-deployed application
  ## 303 Recompute rights button opens the confirmation dialog on a deployed application
  ## 304 Cancelling closes the dialog
  ## 305 Confirming computes the rights of the accounts on the application
  ## 306 Accounts card - should display the accounts with rights once the recomputation is complete

  ################## Test invalid id ####################
  ## 401 Should redirect to the landing page with a message when navigating to a non-existent application
  ## 402 Should display an error notification when navigating to an application with a malformed ID

  ################## Managers of the application ##################
  ## 501 Should add a manager from the managers card, then remove them after confirmation
  ## 502 Should let a manager remove themselves, even as the last manager
  ## 503 Should display the managers without the add button nor the actions column to the auditor
  ## 504 Should let the applications administrator name a manager among every account, even one they cannot read
  Scenario: Roundtrip about Application Details
    ####################################################
    ################## Authentication ##################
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

    ####################################################
    ################## Create application ##############
    ####################################################
    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}'
    When  I set the text "admin" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}/accounts"

    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-detail-101",
        "name": "Application Detail 101",
        "description": "An application for the details page tests",
        "domain": "Security",
        "type": "OIDC",
        "claimsTemplate": "{ \"sub\": \"id\" }"
      }
      """
    Then I expect status code is 201
    And  I store 'applicationId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.applicationId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "00000000-0000-4000-8000-00000000a001"
      }
      """
    Then I expect status code is 201

    When I click on '[data-cy="item_moduleApplicationsPage"]'
    Then I expect current url is "{{ env.E2E_FRONT_URL }}/applications"

    ####################################################
    ################## Application Details #############
    ####################################################

    ## 101 Should display the application details page with its profile panel and audit section
    When I click on '[data-cy="see-button_{{ctx.applicationId}}"]'
    Then I expect current url is "{{ env.E2E_FRONT_URL }}/applications/{{ctx.applicationId}}"
    And  I expect the HTML element '[data-cy="generic-details-page"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel_avatar-img"]' to be visible
    And  I expect the HTML element '[data-cy="entity-profile-panel_status-badge"]' not exists
    And  I expect the HTML element '[data-cy="entity-profile-panel_title"]' contains "Application Detail 101"
    And  I expect the HTML element '[data-cy="entity-profile-panel_subtitle"]' contains "app-detail-101"
    And  I expect the HTML element '[data-cy="entity-profile-panel"] [data-cy="information-card--type"] [data-cy="value"]' contains "OIDC"
    And  I expect the HTML element '[data-cy="entity-profile-panel"] [data-cy="information-card--domain"] [data-cy="value"]' contains "Security"
    And  I expect the HTML element '[data-cy="entity-profile-panel"] [data-cy="information-card--description"] [data-cy="value"]' contains "An application for the details page tests"
    And  I expect the HTML element '[data-cy="entity-profile-panel"] [data-cy="information-card--deployedAt"] [data-cy="title"]' contains "Déployée le"
    And  I expect the HTML element '[data-cy="entity-profile-panel"] [data-cy="information-card--deployedAt"] [data-cy="value"]' contains "-"
    And  I expect the HTML element '[data-cy="details-section_scopes"]' to be visible
    And  I expect the HTML element '[data-cy="details-section_scopes"]' contains "Scopes de l'application"
    And  I expect the HTML element '[data-cy="details-section_scopes"] [data-cy="information-card--scopes"]' contains "Scopes standards OIDC"
    And  I expect the HTML element '[data-cy="details-section_scopes"] [data-cy="information-card--claimsTemplate"]' contains "Scopes spécifiques"
    And  I expect the HTML element '[data-cy="details-section_scopes"] [data-cy="information-card--scopes"] [data-cy="value"]' contains "OpenID"
    And  I expect the HTML element '[data-cy="details-section_scopes"] [data-cy="information-card--claimsTemplate"] [data-cy="value"]' contains '"sub": "id"'
    And  I expect the HTML element '[data-cy="details-section_scopes"] [data-cy="form-dialog-button"]' contains "Modifier les scopes"
    And  I expect the HTML element '[data-cy="details-section_audit"]' to be visible
    And  I expect the HTML element '[data-cy="details-section_audit"] [data-cy="information-card--createdBy"]' contains "admin_fn admin_ln"
    And  I expect the HTML element '[data-cy="entity-profile-panel_back-button"]' contains "Liste des applications"
    And  I expect the HTML element '[data-cy="entity-profile-panel_edit-button"]' to be visible
    And  I expect the HTML element '[data-cy="button_export"]' to be disabled

    ## 102 Back button should come back at applications list page
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url is "{{ env.E2E_FRONT_URL }}/applications"

    ####################################################
    ################## Roles management ################
    ####################################################

    ## 103 Should display the roles card with an empty table
    When I click on '[data-cy="see-button_{{ctx.applicationId}}"]'
    Then I expect current url is "{{ env.E2E_FRONT_URL }}/applications/{{ctx.applicationId}}"
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(0)' to be visible
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(0) [data-cy="generic-editable-table-card_title"]' contains "Rôles"
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(0) [data-cy="generic-editable-table-card_add-button"]' contains "Ajouter un rôle"
    And  I expect the HTML element '[data-cy="generic-entity-table"]' to be visible
    And  I expect the HTML element '[data-cy="generic-entity-table"]' contains "Aucun rôle pour cette application."

    ## 104 Add role dialog should close on cancel without creating a role
    When I click on '[data-cy="generic-editable-table-card"]:eq(0) [data-cy="generic-editable-table-card_add-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog_title"]' contains "Ajouter un rôle"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_name"]' contains "Nom *"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_description"]' contains "Description"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_description"]' not contains "Description *"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_confirm"]' contains "Ajouter"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_cancel"]' contains "Annuler"
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element '[data-cy="generic-entity-table"]' contains "Aucun rôle pour cette application."

    ## 105 Add role dialog should display a required validation error on empty name
    When I click on '[data-cy="generic-editable-table-card"]:eq(0) [data-cy="generic-editable-table-card_add-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_name"]' contains "Ce champ est requis."
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists

    ## 106 Should create a role and display it in the table
    When I click on '[data-cy="generic-editable-table-card"]:eq(0) [data-cy="generic-editable-table-card_add-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "auditor" in the HTML element '[data-cy="field_name"]'
    And  I set the text "Accès en lecture seule" in the HTML element '[data-cy="field_description"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '.q-notification__message' contains "Rôle créé avec succès."
    And  I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element '[data-cy="generic-entity-table"]' contains "auditor"
    And  I expect the HTML element '[data-cy="generic-entity-table"]' contains "Accès en lecture seule"

    ## 107 Created role should be persisted on the backend
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.applicationId}}/roles' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.totalElements}}' is "1"
    And  I expect '{{response.body.content[0].name}}' is 'auditor'
    And  I expect '{{response.body.content[0].description}}' is 'Accès en lecture seule'
    And  I store 'roleId' as '{{response.body.content[0].id}}' in context

    ## 108 Should reject a role with an already used name
    When I click on '[data-cy="generic-editable-table-card"]:eq(0) [data-cy="generic-editable-table-card_add-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "auditor" in the HTML element '[data-cy="field_name"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '.q-notification__message' contains "Impossible de créer le rôle. Veuillez réessayer plus tard."
    And  I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists

    ## 109 Should edit a role and display the updated values
    When I click on '[data-cy="edit-button_{{ctx.roleId}}"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog_title"]' contains "Modifier le rôle auditor"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_name"]' contains "Nom *"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_description"]' not contains "Description *"
    And  I expect the HTML element '[data-cy="field_name"]' to have value "auditor"
    And  I expect the HTML element '[data-cy="field_description"]' to have value "Accès en lecture seule"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_confirm"]' contains "Enregistrer"
    When I clear the text in the HTML element '[data-cy="field_name"]'
    And  I set the text "supervisor" in the HTML element '[data-cy="field_name"]'
    And  I clear the text in the HTML element '[data-cy="field_description"]'
    And  I set the text "Supervision des comptes" in the HTML element '[data-cy="field_description"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element '.q-notification__message' contains "Rôle modifié avec succès."
    And  I expect the HTML element '[data-cy="generic-entity-table"]' contains "supervisor"
    And  I expect the HTML element '[data-cy="generic-entity-table"]' contains "Supervision des comptes"

    ## 110 Should delete a role after confirmation
    When I click on '[data-cy="delete-button_{{ctx.roleId}}"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' to be visible
    And  I expect the HTML element '[data-cy="confirmation_dialog_title"]' contains "Supprimer le rôle supervisor"
    And  I expect the HTML element '[data-cy="confirmation_dialog_content"]' contains "Voulez-vous vraiment supprimer le rôle supervisor ?"
    When I click on '[data-cy="confirmation_dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' not exists
    And  I expect the HTML element '[data-cy="generic-entity-table"]' contains "supervisor"
    When I click on '[data-cy="delete-button_{{ctx.roleId}}"]'
    And  I click on '[data-cy="confirmation_dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '.q-notification__message' contains "Rôle supprimé avec succès."
    And  I expect the HTML element '[data-cy="confirmation_dialog"]' not exists
    And  I expect the HTML element '[data-cy="generic-entity-table"]' contains "Aucun rôle pour cette application."

    ####################################################
    ################## Rules management ################
    ####################################################

    ## 111 Should display the rules card with no rules
    And I expect the HTML element '[data-cy="generic-sortable-list-card"]' to be visible
    And I expect the HTML element '[data-cy="generic-sortable-list-card_title"]' contains "Règles"
    And I expect the HTML element '[data-cy="generic-sortable-list-card_add-button"]' contains "Ajouter une règle"
    And I expect the HTML element '[data-cy="generic-sortable-list-card_save-button"]' contains "Sauvegarder"
    And I expect the HTML element '[data-cy="generic-sortable-list-card_save-button"]' to be disabled
    And I expect the HTML element '[data-cy="generic-sortable-list-card_list"]' contains "Aucune règle pour cette application."

    ## 112 Add rule dialog should close on cancel without creating a rule
    When I click on '[data-cy="generic-sortable-list-card_add-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog_title"]' contains "Ajouter une règle"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_code"]' contains "Code *"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_description"]' contains "Description"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_description"]' not contains "Description *"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_priority"]' contains "Priorité *"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_script"]' contains "Script *"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_confirm"]' contains "Ajouter"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_cancel"]' contains "Annuler"
    And  I expect the HTML element '[data-cy="field_priority"]' to have value "1"
    And  I expect the HTML element '[data-cy="field_priority"]' to be disabled
    And  I expect the HTML element '[data-cy="field_disabled"]' to have attribute 'aria-checked' with value 'false'
    And  I expect the HTML element '[data-cy="field_disabled"].disabled' to be visible
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_list"]' contains "Aucune règle pour cette application."

    ## 113 Add rule dialog should display required validation errors on empty required fields
    When I click on '[data-cy="generic-sortable-list-card_add-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_code"]' contains "Ce champ est requis."
    When I set the text "test-rule" in the HTML element '[data-cy="field_code"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_script"]' contains "Ce champ est requis."
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists

    ## 114 Should create a rule, display it in the list with all its sections and enable the export button
    When I click on '[data-cy="generic-sortable-list-card_add-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I set the text "test-rule" in the HTML element '[data-cy="field_code"]'
    And  I set the text "A test rule" in the HTML element '[data-cy="field_description"]'
    And  I set the text "default allow := false" in the HTML element '[data-cy="field_script"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '.q-notification__message' contains "Règle créée avec succès."
    And  I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_item-0"]' to be visible
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_item-0"] .drag-handle' to be visible
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_item-field_code_0"]' contains "test-rule"
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_item-field_description_0"]' contains "A test rule"
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_button_edit_0"]' to be visible
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_button_delete_0"]' to be visible
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_item-0"] [data-cy="field_disabled"]' to be visible
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_item-0"] [data-cy="field_disabled"]' to have attribute 'aria-checked' with value 'false'
    And  I expect the HTML element '[data-cy="button_export"]' to be enabled

    ## 115 Edit rule dialog should close on cancel without modifying the rule
    When I click on '[data-cy="generic-sortable-list-card_button_edit_0"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog_title"]' contains "Modifier la règle test-rule"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_code"]' contains "Code *"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_description"]' not contains "Description *"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_priority"]' contains "Priorité *"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_script"]' contains "Script *"
    And  I expect the HTML element '[data-cy="field_code"]' to have value "test-rule"
    And  I expect the HTML element '[data-cy="field_description"]' to have value "A test rule"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="field_priority"]' to be disabled
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="field_disabled"].disabled' to be visible
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_confirm"]' contains "Enregistrer"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_cancel"]' contains "Annuler"
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_item-field_code_0"]' contains "test-rule"

    ## 116 Edit rule dialog should display required validation errors on empty required fields
    When I click on '[data-cy="generic-sortable-list-card_button_edit_0"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="field_priority"]' to be disabled
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="field_disabled"].disabled' to be visible
    When I clear the text in the HTML element '[data-cy="field_code"]'
    And  I clear the text in the HTML element '[data-cy="field_script"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_code"]' contains "Ce champ est requis."
    When I set the text "test-rule" in the HTML element '[data-cy="field_code"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_script"]' contains "Ce champ est requis."
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists

    ## 117 Should edit a rule and display the updated values in the list
    When I click on '[data-cy="generic-sortable-list-card_button_edit_0"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="field_priority"]' to be disabled
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="field_disabled"].disabled' to be visible
    When I clear the text in the HTML element '[data-cy="field_code"]'
    And  I set the text "updated-rule" in the HTML element '[data-cy="field_code"]'
    And  I clear the text in the HTML element '[data-cy="field_description"]'
    And  I set the text "An updated rule" in the HTML element '[data-cy="field_description"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_item-field_code_0"]' contains "updated-rule"
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_item-field_description_0"]' contains "An updated rule"

    ## 118 Toggle should show unsaved changes hint and enable the save button
    When I click on '[data-cy="generic-sortable-list-card_save-button"]'
    Then I expect the HTML element '[data-cy="generic-sortable-list-card_item-0"] [data-cy="field_disabled"]' to have attribute 'aria-checked' with value 'false'
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_unsaved-changes-hint"]' not exists
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_save-button"]' to be disabled
    When I click on '[data-cy="generic-sortable-list-card_item-0"] [data-cy="field_disabled"]'
    Then I expect the HTML element '[data-cy="generic-sortable-list-card_item-0"] [data-cy="field_disabled"]' to have attribute 'aria-checked' with value 'true'
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_unsaved-changes-hint"]' to be visible
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_unsaved-changes-hint"]' contains "Des règles ont été modifiées. N'oubliez pas de sauvegarder."
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_save-button"]' to be enabled

    ## 119 Toggling back should hide the hint and disable the save button
    When I click on '[data-cy="generic-sortable-list-card_item-0"] [data-cy="field_disabled"]'
    Then I expect the HTML element '[data-cy="generic-sortable-list-card_item-0"] [data-cy="field_disabled"]' to have attribute 'aria-checked' with value 'false'
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_unsaved-changes-hint"]' not exists
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_save-button"]' to be disabled

    ## 120 Should save the toggle change and persist it to the backend
    When I click on '[data-cy="generic-sortable-list-card_item-0"] [data-cy="field_disabled"]'
    And  I click on '[data-cy="generic-sortable-list-card_save-button"]'
    Then I expect the HTML element '[data-cy="generic-sortable-list-card_unsaved-changes-hint"]' not exists
    And  I expect the HTML element '.q-notification__message' contains "Modifications sauvegardées avec succès."
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.applicationId}}/rules' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.content[0].disabled}}' is "false"

    ## 121 Should delete a rule
    When I click on '[data-cy="generic-sortable-list-card_button_delete_0"]'
    Then I expect the HTML element '[data-cy="generic-sortable-list-card_item-0"]' not exists
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_save-button"]' to be enabled
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_unsaved-changes-hint"]' contains "Des règles ont été modifiées. N'oubliez pas de sauvegarder."
    When I click on '[data-cy="generic-sortable-list-card_save-button"]'
    Then I expect the HTML element '[data-cy="generic-sortable-list-card_unsaved-changes-hint"]' not exists
    And  I expect the HTML element '[data-cy="generic-sortable-list-card_save-button"]' to be disabled
    And  I expect the HTML element '.q-notification__message' contains "Modifications sauvegardées avec succès."
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.applicationId}}/rules' with method 'GET'
    Then I expect status code is 200
    And  I expect "{{ response.body.content }}" to have length 0

    ###########################################################
    ################## Profile panel edition ##################
    ###########################################################

    ## 201 Edit dialog should open with the current values and close on cancel
    When I click on '[data-cy="entity-profile-panel_edit-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog"]' contains "Modifier Application Detail 101"
    And  I expect the HTML element '[data-cy="field_code"]' to have value "app-detail-101"
    And  I expect the HTML element '[data-cy="field_name"]' to have value "Application Detail 101"
    And  I expect the HTML element '[data-cy="field_type"]' to have value "OIDC"
    And  I expect the HTML element '[data-cy="field_domain"]' to have value "Security"
    And  I expect the HTML element '[data-cy="field_description"]' to have value "An application for the details page tests"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_code"]' contains "Code *"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_name"]' contains "Nom *"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_type"]' contains "Type *"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_domain"]' contains "Domaine applicatif"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_domain"]' not contains "Domaine applicatif *"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_description"]' not contains "Description *"
    # The scopes and the specific claims are edited in their own section
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="form-dialog_field-container_claimsTemplate"]' not exists
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="form-dialog_field-container_scopes"]' not exists
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_confirm"]' contains "Enregistrer"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_cancel"]' contains "Annuler"
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element '[data-cy="entity-profile-panel_title"]' contains "Application Detail 101"

    ## 202 Edit dialog should display required validation errors on empty required fields
    When I click on '[data-cy="entity-profile-panel_edit-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I clear the text in the HTML element '[data-cy="field_code"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_code"]' contains "Ce champ est requis."
    When I clear the text in the HTML element '[data-cy="field_name"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_name"]' contains "Ce champ est requis."
    When I clear the text in the HTML element '[data-cy="field_type"]'
    Then I expect the HTML element '[data-cy="form-dialog_field-container_type"]' contains "Ce champ est requis."
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element '[data-cy="entity-profile-panel_subtitle"]' contains "app-detail-101"

    ## 203 Should edit the application and display the updated values in the panel
    When I click on '[data-cy="entity-profile-panel_edit-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I clear the text in the HTML element '[data-cy="field_name"]'
    And  I set the text "Application Detail 101 edited" in the HTML element '[data-cy="field_name"]'
    And  I clear the text in the HTML element '[data-cy="field_domain"]'
    And  I set the text "Identity" in the HTML element '[data-cy="field_domain"]'
    And  I clear the text in the HTML element '[data-cy="field_description"]'
    And  I set the text "An edited application" in the HTML element '[data-cy="field_description"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element '.q-notification__message' contains "Application modifiée avec succès."
    And  I expect the HTML element '[data-cy="entity-profile-panel_title"]' contains "Application Detail 101 edited"
    And  I expect the HTML element '[data-cy="entity-profile-panel_subtitle"]' contains "app-detail-101"
    And  I expect the HTML element '[data-cy="entity-profile-panel"] [data-cy="information-card--domain"] [data-cy="value"]' contains "Identity"
    And  I expect the HTML element '[data-cy="entity-profile-panel"] [data-cy="information-card--description"] [data-cy="value"]' contains "An edited application"
    # The panel does not send the scopes and the specific claims: the API keeps them
    And  I expect the HTML element '[data-cy="details-section_scopes"] [data-cy="information-card--scopes"] [data-cy="value"]' contains "OpenID"
    And  I expect the HTML element '[data-cy="details-section_scopes"] [data-cy="information-card--claimsTemplate"] [data-cy="value"]' contains '"sub": "id"'
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.applicationId}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.scopes | dump}}' is '["openid"]'
    And  I expect '{{response.body.claimsTemplate}}' is '{ "sub": "id" }'

    ###########################################################
    ################## Scopes edition #########################
    ###########################################################

    ## 204 Scopes dialog should open with the scopes, except openid, and the specific scopes, and close on cancel
    When I click on '[data-cy="details-section_scopes"] [data-cy="form-dialog-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog"]' contains "Modifier les scopes de Application Detail 101 edited"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_scopes"]' contains "Scopes standards OIDC"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_scopes"]' contains "Chaque scope ajoute ses claims standards. openid, qui donne le sub, est toujours ajouté."
    And  I expect the HTML element '[data-cy="form-dialog"] [role="checkbox"]:has([data-cy="field_scopes_profile"])' to have attribute "aria-checked" with value "false"
    # openid cannot be chosen: every application keeps it
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="field_scopes_openid"]' not exists
    And  I expect the HTML element '[data-cy="field_claimsTemplate"]' to have value '{ "sub": "id" }'
    And  I expect the HTML element '[data-cy="form-dialog_field-container_claimsTemplate"]' contains "Scopes spécifiques"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_claimsTemplate"]' contains "Modèle JSON ajouté après les claims des scopes standards OIDC, peut les remplacer."
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists

    ## 205 Should edit the scopes and the specific scopes and display them in the scopes section
    When I click on '[data-cy="details-section_scopes"] [data-cy="form-dialog-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I click on '[data-cy="form-dialog"] [data-cy="field_scopes_profile"]'
    Then I expect the HTML element '[data-cy="form-dialog"] [role="checkbox"]:has([data-cy="field_scopes_profile"])' to have attribute "aria-checked" with value "true"
    When I clear the text in the HTML element '[data-cy="field_claimsTemplate"]'
    And  I set the text '{% raw %}{{} "sub": "login" }{% endraw %}' in the HTML element '[data-cy="field_claimsTemplate"]'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element '.q-notification__message' contains "Scopes modifiés avec succès."
    And  I expect the HTML element '[data-cy="details-section_scopes"] [data-cy="information-card--scopes"] [data-cy="value"]' contains "Profil"
    And  I expect the HTML element '[data-cy="details-section_scopes"] [data-cy="information-card--scopes"] [data-cy="value"]' contains "OpenID"
    And  I expect the HTML element '[data-cy="details-section_scopes"] [data-cy="information-card--claimsTemplate"] [data-cy="value"]' contains '"sub": "login"'
    And  I expect the HTML element '[data-cy="entity-profile-panel_title"]' contains "Application Detail 101 edited"
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.applicationId}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.scopes | dump}}' is '["openid","profile"]'
    And  I expect '{{response.body.claimsTemplate}}' is '{ "sub": "login" }'
    And  I expect '{{response.body.name}}' is 'Application Detail 101 edited'

    ###########################################################
    ################## Export application script ##############
    ###########################################################
    ## 301 Export button should be enabled
    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url is "{{ env.E2E_FRONT_URL }}/applications"

    When I click on '[data-cy="see-button_{{ctx.applicationId}}"]'
    Then I expect current url is "{{ env.E2E_FRONT_URL }}/applications/{{ctx.applicationId}}"
    And  I expect the HTML element '[data-cy="button_export"]' to be enabled

    ## 302 Recompute rights button is disabled on a non-deployed application
    And  I expect the HTML element '[data-cy="confirm-dialog-button"]' to be disabled

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.applicationId}}' with method 'DELETE'
    Then I expect status code is 204

    ## 303 Recompute rights button opens the confirmation dialog on a deployed application
    # Publishes the policy of the seeded application helpdesk on OPA, unless the scheduled deployment already did
    When I request '{{env.E2E_API_URL}}/applications/00000000-0000-4000-8000-00000000e003/deploy' with method 'POST'
    Then I expect status code is 200
    # Deletes the rights already computed on helpdesk, by another feature or an earlier run: its accounts card stays
    # empty until the recomputation of scenario 305
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    And   I execute sql request "DELETE FROM computed_rights WHERE app_id = '00000000-0000-4000-8000-00000000e003'"

    When I click on '[data-cy="entity-profile-panel_back-button"]'
    Then I expect current url is "{{ env.E2E_FRONT_URL }}/applications"
    When I click on '[data-cy="see-button_00000000-0000-4000-8000-00000000e003"]'
    Then I expect current url is "{{ env.E2E_FRONT_URL }}/applications/00000000-0000-4000-8000-00000000e003"
    And  I expect the HTML element '[data-cy="confirm-dialog-button"]' to be enabled
    When I click on '[data-cy="confirm-dialog-button"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' to be visible
    And  I expect the HTML element '[data-cy="confirmation_dialog_title"]' contains "Recalculer les droits sur Helpdesk ?"
    And  I expect the HTML element '[data-cy="confirmation_dialog_content"]' contains "Le recalcul démarrera immédiatement."
    And  I expect the HTML element '[data-cy="confirmation_dialog"] [data-cy="button_cancel"]' contains "Annuler"
    And  I expect the HTML element '[data-cy="confirmation_dialog"] [data-cy="button_confirm"]' contains "Recalculer"

    ## 304 Cancelling closes the dialog
    When I click on '[data-cy="confirmation_dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' not exists

    ## 305 Confirming computes the rights of the accounts on the application
    # user4 and user5 have no rights yet: the rows read below can only come from this recomputation
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SELECT cpr_id FROM computed_rights WHERE app_id = '00000000-0000-4000-8000-00000000e003' AND act_id IN ('00000000-0000-4000-8000-00000000a005', '00000000-0000-4000-8000-00000000a006')"
    Then  I expect 0 database results
    # The accounts card is empty until the end of the job, which reloads it
    And   I expect the HTML element '[data-cy="generic-editable-table-card_title"]:contains("Comptes")' to be visible
    And   I expect the HTML element '.generic-editable-table-card:contains("Comptes") .q-table__bottom--nodata' contains "Aucun compte n'a accès à cette application."

    When I click on '[data-cy="confirm-dialog-button"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' to be visible
    When I click on '[data-cy="confirmation_dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' not exists
    And  I expect the HTML element ".q-notification__message" to be visible
    And  I expect the HTML element ".q-notification__message" contains "Recalcul des droits demandé."

    # Waits for the end of the job, whose lock is held since the answer displayed by the notification: 4 is
    # LockNamespaces.APPLICATION_RECOMPUTE, and the key the hash code of the application UUID
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "sync_api"
    When  I execute sql request "SELECT pg_advisory_lock(4, -2147442685)"
    And   I execute sql request "SELECT pg_advisory_unlock(4, -2147442685)"

    # The claims are compared as the text of the jsonb column, which sorts the keys by length. to_compute is false when
    # the row holds the current checksums of the payload, of the script and of the claims template
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "SELECT external_id, allow, roles::text AS roles, claims::text AS claims, to_compute FROM computed_rights JOIN account_computed_rights_view USING (act_id, app_id) WHERE app_code = $1 AND external_id IN ('user4', 'user5') ORDER BY external_id" with values:
      """
      [
        "helpdesk"
      ]
      """
    Then  I expect 2 database results

    # user4 is allowed with the group support
    And   I expect '{{ctx.dbResults[0].external_id}}' is 'user4'
    And   I expect '{{ctx.dbResults[0].allow}}' is 'true'
    And   I expect '{{ctx.dbResults[0].roles}}' is '["agent"]'
    And   I expect '{{ctx.dbResults[0].claims}}' is '{"sub": "user4", "login": "user4@example.com", "allowed": true, "profiles": ["agent"]}'
    And   I expect '{{ctx.dbResults[0].to_compute}}' is 'false'

    # user5 has no group: only force_allow allows it
    And   I expect '{{ctx.dbResults[1].external_id}}' is 'user5'
    And   I expect '{{ctx.dbResults[1].allow}}' is 'true'
    And   I expect '{{ctx.dbResults[1].roles}}' is '["requester"]'
    And   I expect '{{ctx.dbResults[1].claims}}' is '{"sub": "user5", "login": "user5@example.com", "allowed": true, "profiles": ["requester"]}'
    And   I expect '{{ctx.dbResults[1].to_compute}}' is 'false'

    ## 306 Accounts card - should display the accounts with rights once the recomputation is complete
    # The recompute button waits for the end of the job, then reloads the card without reloading the page: its total
    # becomes the number of accounts allowed on the application, the refused ones not being shown
    When  I execute sql request "SELECT count(*) AS total FROM computed_rights WHERE app_id = '00000000-0000-4000-8000-00000000e003' AND allow"
    Then  I store 'rightsAfter' as '{{ctx.dbResults[0].total}}' in context
    And   I expect the HTML element '.generic-editable-table-card:contains("Comptes") .q-table__bottom' contains "sur {{ctx.rightsAfter}}"
    And   I expect the HTML element '.generic-editable-table-card:contains("Comptes") thead th' appear 9 times on screen
    And   I expect the HTML element '.generic-editable-table-card:contains("Comptes") thead th:nth-child(1)' contains "Nom"
    And   I expect the HTML element '.generic-editable-table-card:contains("Comptes") thead th:nth-child(6)' contains "Accès"
    And   I expect the HTML element '.generic-editable-table-card:contains("Comptes") tbody tr:nth-child(1) td:nth-child(9)' contains "À jour"
    # The first row is the first account by last name, which depends on the accounts of the other features: the API,
    # sorted the same way, gives it
    When  I request '{{env.E2E_API_URL}}/applications/00000000-0000-4000-8000-00000000e003/accounts?allow=true&size=1' with method 'GET'
    Then  I expect status code is 206
    And   I expect the HTML element '.generic-editable-table-card:contains("Comptes") tbody tr:nth-child(1) td:nth-child(1)' contains "{{response.body.content[0].lastname}}"
    And   I expect the HTML element '.generic-editable-table-card:contains("Comptes") tbody tr:nth-child(1) td:nth-child(2)' contains "{{response.body.content[0].firstname}}"
    And   I expect the HTML element '.generic-editable-table-card:contains("Comptes") tbody tr:nth-child(1) td:nth-child(5)' contains "{{ {'ACTIVE': 'Actif', 'INACTIVE': 'Inactif', 'SUSPENDED': 'Suspendu'}[response.body.content[0].status] }}"
    And   I expect the HTML element '.generic-editable-table-card:contains("Comptes") tbody tr:nth-child(1) td:nth-child(6)' contains "Autorisé"

    # Keeps the rights of user4 and user5 only, then opens the page again to reload the card: user4, of the group
    # support, gets the role agent, and user5 the role requester
    When  I execute sql request "DELETE FROM computed_rights WHERE app_id = '00000000-0000-4000-8000-00000000e003' AND act_id NOT IN ('00000000-0000-4000-8000-00000000a005', '00000000-0000-4000-8000-00000000a006')"
    And   I click on '[data-cy="entity-profile-panel_back-button"]'
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}/applications"
    When  I click on '[data-cy="see-button_00000000-0000-4000-8000-00000000e003"]'
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}/applications/00000000-0000-4000-8000-00000000e003"
    And   I expect the HTML element '.generic-editable-table-card:contains("Comptes") tbody tr' appear 2 times on screen
    And   I expect the HTML element '.generic-editable-table-card:contains("Comptes") tbody tr:nth-child(1) td:nth-child(1)' contains "user4_ln"
    And   I expect the HTML element '.generic-editable-table-card:contains("Comptes") tbody tr:nth-child(1) td:nth-child(7)' contains "agent"
    And   I expect the HTML element '.generic-editable-table-card:contains("Comptes") tbody tr:nth-child(2) td:nth-child(1)' contains "user5_ln"
    And   I expect the HTML element '.generic-editable-table-card:contains("Comptes") tbody tr:nth-child(2) td:nth-child(7)' contains "requester"

  ####################################################
  ################## Test invalid id #################
  ####################################################
  Scenario: 401 - Should redirect to the landing page with a message when navigating to a non-existent application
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

    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}'
    When  I set the text "admin" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}/accounts"

    When I visit the "{{ env.E2E_FRONT_URL }}/applications/00000000-0000-4000-8000-000000000000"
    Then I expect the HTML element '.q-notification__message' contains "Application introuvable ou accès refusé."
    And  I expect current url is "{{ env.E2E_FRONT_URL }}/accounts"

  Scenario: 402 - Should display an error notification when navigating to an application with a malformed ID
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

    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}'
    When  I set the text "admin" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}/accounts"

    When I visit the "{{ env.E2E_FRONT_URL }}/applications/not-a-valid-uuid"
    Then I expect the HTML element '.q-notification__message' contains "Impossible de charger l'application. Veuillez réessayer plus tard."
    And  I expect current url is "{{ env.E2E_FRONT_URL }}/applications"

  ####################################################
  ################## Managers of the application #####
  ####################################################
  Scenario: 501 - Should add a manager from the managers card, then remove them after confirmation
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
    And  I store 'rootId' as '{{response.body.content[0].id}}' in context

    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    And  I execute sql request "DELETE FROM accounts WHERE external_id = 'ext-applications-managers-ui'"
    And  I execute sql request "DELETE FROM applications WHERE code = 'e2e-application-managers-1'"

    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "e2e-application-managers-1",
        "name": "E2E Application Managers 1",
        "domain": "Security",
        "type": "OIDC",
        "claimsTemplate": "{ \"sub\": \"id\" }"
      }
      """
    Then I expect status code is 201
    And  I store 'objectId' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/accounts' with method 'POST' with body:
      """
      {
        "externalId": "ext-applications-managers-ui",
        "lastname": "Aaron",
        "firstname": "Application",
        "email": "aaron-applications-managers@example.com",
        "validityPeriod": {
          "start": "2080-01-01T00:00:00Z",
          "end": "2100-01-01T00:00:00Z"
        },
        "organizationalUnit": "{{ctx.rootId}}",
        "roleId": "00000000-0000-4000-8000-00000000f001",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'managerAccountId' as '{{response.body.id}}' in context

    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}'
    When  I set the text "admin" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}/accounts"

    When I click on '[data-cy="item_moduleApplicationsPage"]'
    And  I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I set the text "e2e-application-managers-1" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_{{ctx.objectId}}"]'
    Then I expect current url is "{{ env.E2E_FRONT_URL }}/applications/{{ctx.objectId}}"
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1)' to be visible
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-editable-table-card_title"]' contains "Gestionnaires"
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-editable-table-card_add-button"]' contains "Ajouter un gestionnaire"
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-entity-table"]' contains "Aucun gestionnaire pour cette application."

    When I click on '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-editable-table-card_add-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    And  I expect the HTML element '[data-cy="form-dialog_title"]' contains "Ajouter un gestionnaire"
    And  I expect the HTML element '[data-cy="form-dialog_field-container_accountId"]' contains "Compte *"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_confirm"]' contains "Ajouter"
    And  I expect the HTML element '[data-cy="form-dialog"] [data-cy="button_cancel"]' contains "Annuler"
    When I click on '[data-cy="form-dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-entity-table"]' contains "Aucun gestionnaire pour cette application."

    When I click on '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-editable-table-card_add-button"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' to be visible
    When I click on '[data-cy="field_accountId"]'
    And  I click on '.q-menu .q-item:contains("Aaron Application (aaron-applications-managers@example.com)")'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element '.q-notification__message' contains "Gestionnaire ajouté avec succès."
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-entity-table"]' contains "Aaron"
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-entity-table"]' contains "Application"
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-entity-table"]' contains "aaron-applications-managers@example.com"
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="entity-cell-table_actions_{{ctx.managerAccountId}}"]' to be visible
    And  I expect the HTML element '[data-cy="delete-button_{{ctx.managerAccountId}}"]' contains "Retirer"

    When I click on '[data-cy="delete-button_{{ctx.managerAccountId}}"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' to be visible
    And  I expect the HTML element '[data-cy="confirmation_dialog_title"]' contains "Retirer le gestionnaire Aaron Application"
    And  I expect the HTML element '[data-cy="confirmation_dialog_content"]' contains "Voulez-vous vraiment retirer Aaron Application des gestionnaires de cette application ?"
    When I click on '[data-cy="confirmation_dialog"] [data-cy="button_cancel"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' not exists
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-entity-table"]' contains "Aaron"
    When I click on '[data-cy="delete-button_{{ctx.managerAccountId}}"]'
    And  I click on '[data-cy="confirmation_dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' not exists
    And  I expect the HTML element '.q-notification__message' contains "Gestionnaire retiré avec succès."
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-entity-table"]' contains "Aucun gestionnaire pour cette application."

    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.managerAccountId}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.objectId}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 502 - Should let a manager remove themselves, even as the last manager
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
    And  I store 'rootId' as '{{response.body.content[0].id}}' in context

    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    And  I execute sql request "DELETE FROM applications WHERE code = 'e2e-application-managers-2'"

    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "e2e-application-managers-2",
        "name": "E2E Application Managers 2",
        "domain": "Security",
        "type": "OIDC",
        "claimsTemplate": "{ \"sub\": \"id\" }"
      }
      """
    Then I expect status code is 201
    And  I store 'objectId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.objectId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "00000000-0000-4000-8000-00000000c00e"
      }
      """
    Then I expect status code is 201

    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}'
    When  I set the text "rls-application-manager" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}/applications"

    When I click on '[data-cy="item_moduleApplicationsPage"]'
    And  I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I set the text "e2e-application-managers-2" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_{{ctx.objectId}}"]'
    Then I expect current url is "{{ env.E2E_FRONT_URL }}/applications/{{ctx.objectId}}"
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1)' to be visible
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-entity-table"]' contains "rls-application-manager@example.com"
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-editable-table-card_add-button"]' contains "Ajouter un gestionnaire"
    When I click on '[data-cy="delete-button_00000000-0000-4000-8000-00000000c00e"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog_title"]' contains "Retirer le gestionnaire rls-application-manager RLS"
    When I click on '[data-cy="confirmation_dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' not exists
    And  I expect the HTML element '.q-notification__message' contains "Gestionnaire retiré avec succès."
    And  I expect current url is "{{ env.E2E_FRONT_URL }}/applications/{{ctx.objectId}}"
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-entity-table"]' contains "Aucun gestionnaire pour cette application."
    And  I expect the HTML element '.q-notification__message' contains "Impossible de charger les gestionnaires de l'application. Veuillez réessayer plus tard."

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.objectId}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 503 - Should display the managers without the add button nor the actions column to the auditor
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
    And  I store 'rootId' as '{{response.body.content[0].id}}' in context

    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    And  I execute sql request "DELETE FROM applications WHERE code = 'e2e-application-managers-3'"

    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "e2e-application-managers-3",
        "name": "E2E Application Managers 3",
        "domain": "Security",
        "type": "OIDC",
        "claimsTemplate": "{ \"sub\": \"id\" }"
      }
      """
    Then I expect status code is 201
    And  I store 'objectId' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.objectId}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "00000000-0000-4000-8000-00000000c00e"
      }
      """
    Then I expect status code is 201

    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}'
    When  I set the text "rls-applications-auditor" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}/applications"

    When I click on '[data-cy="item_moduleApplicationsPage"]'
    And  I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I set the text "e2e-application-managers-3" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_{{ctx.objectId}}"]'
    Then I expect current url is "{{ env.E2E_FRONT_URL }}/applications/{{ctx.objectId}}"
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1)' to be visible
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-editable-table-card_title"]' contains "Gestionnaires"
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-entity-table"]' contains "rls-application-manager@example.com"
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-editable-table-card_add-button"]' not exists
    And  I expect the HTML element '[data-cy="delete-button_00000000-0000-4000-8000-00000000c00e"]' not exists
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="entity-cell-table_actions_00000000-0000-4000-8000-00000000c00e"]' not exists
    # The auditor reads the scopes and the specific claims, without the button editing them
    And  I expect the HTML element '[data-cy="details-section_scopes"] [data-cy="information-card--scopes"] [data-cy="value"]' contains "OpenID"
    And  I expect the HTML element '[data-cy="details-section_scopes"] [data-cy="information-card--claimsTemplate"] [data-cy="value"]' contains '"sub": "id"'
    And  I expect the HTML element '[data-cy="details-section_scopes"] [data-cy="form-dialog-button"]' not exists

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.objectId}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 504 - Should let the applications administrator name a manager among every account, even one they cannot read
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
    And  I store 'rootId' as '{{response.body.content[0].id}}' in context

    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    And  I execute sql request "DELETE FROM accounts WHERE external_id = 'ext-applications-managers-admin-ui'"
    And  I execute sql request "DELETE FROM applications WHERE code = 'e2e-application-managers-4'"

    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "e2e-application-managers-4",
        "name": "E2E Application Managers 4",
        "domain": "Security",
        "type": "OIDC",
        "claimsTemplate": "{ \"sub\": \"id\" }"
      }
      """
    Then I expect status code is 201
    And  I store 'objectId' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/accounts' with method 'POST' with body:
      """
      {
        "externalId": "ext-applications-managers-admin-ui",
        "lastname": "Aaron",
        "firstname": "Apps Admin",
        "email": "aaron-applications-admin-managers@example.com",
        "validityPeriod": {
          "start": "2080-01-01T00:00:00Z",
          "end": "2100-01-01T00:00:00Z"
        },
        "organizationalUnit": "{{ctx.rootId}}",
        "roleId": "00000000-0000-4000-8000-00000000f001",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'managerAccountId' as '{{response.body.id}}' in context

    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-applications-admin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I set http header 'Authorization' with 'Bearer {{response.body.access_token}}'
    When  I request '{{env.E2E_API_URL}}/accounts/{{ctx.managerAccountId}}' with method 'GET'
    Then  I expect status code is 404

    Given I set the viewport size to 1920 px by 1080 px
    And   I visit the '{{ env.E2E_FRONT_URL }}'
    When  I set the text "rls-applications-admin" in the HTML element "input#userfield"
    And   I set the text "password" in the HTML element "input#passwordfield"
    And   I click on "button.btn-success"
    Then  I expect current url is "{{ env.E2E_FRONT_URL }}/applications"

    When I click on '[data-cy="item_moduleApplicationsPage"]'
    And  I click on '[data-cy="lin-pulsar-smart-filter-field"]'
    And  I set the text "e2e-application-managers-4" in the HTML element '[data-cy="text-search-filter-panel_input"]'
    And  I click on '[data-cy="text-search-filter-panel_search"]'
    Then I expect the HTML element '[data-cy="item-row"]' appear 1 times on screen
    When I click on '[data-cy="see-button_{{ctx.objectId}}"]'
    Then I expect current url is "{{ env.E2E_FRONT_URL }}/applications/{{ctx.objectId}}"
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1)' to be visible
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-editable-table-card_add-button"]' contains "Ajouter un gestionnaire"
    When I click on '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-editable-table-card_add-button"]'
    And  I click on '[data-cy="field_accountId"]'
    And  I click on '.q-menu .q-item:contains("Aaron Apps Admin (aaron-applications-admin-managers@example.com)")'
    And  I click on '[data-cy="form-dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="form-dialog"]' not exists
    And  I expect the HTML element '.q-notification__message' contains "Gestionnaire ajouté avec succès."
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-entity-table"]' contains "aaron-applications-admin-managers@example.com"

    When I click on '[data-cy="delete-button_{{ctx.managerAccountId}}"]'
    And  I click on '[data-cy="confirmation_dialog"] [data-cy="button_confirm"]'
    Then I expect the HTML element '[data-cy="confirmation_dialog"]' not exists
    And  I expect the HTML element '.q-notification__message' contains "Gestionnaire retiré avec succès."
    And  I expect the HTML element '[data-cy="generic-editable-table-card"]:eq(1) [data-cy="generic-entity-table"]' contains "Aucun gestionnaire pour cette application."

    Given I set http header 'Authorization' with 'Bearer {{ctx.accessToken}}'
    And   I set http header 'Content-Type' with 'application/json'
    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.managerAccountId}}' with method 'DELETE'
    Then I expect status code is 204
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.objectId}}' with method 'DELETE'
    Then I expect status code is 204
