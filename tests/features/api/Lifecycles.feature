Feature: Test API Lifecycle endpoints

  # Note: Background handles authentication before each Scenario, connects to the database
  #       and stores the root organizational unit ID in context.
  # The actions of each resource are tested in Accounts.feature and OrganizationalUnits.feature.

  ################## Lifecycles table ##################################
  ## 101 Should reject a lifecycle without any account or organizational unit
  ## 102 Should reject a lifecycle with both an account and an organizational unit
  ## 103 Should create the lifecycle of an organizational unit with it and delete it with it
  ## 104 Should create the lifecycle of an account with it and delete it with it
  ## 105 Should reject the account field <column> in the lifecycle of an organizational unit

  ################## Requests (PUT /{resource}/{id}/lifecycle) #########
  ## 201 Should return 404 for <action> of an organizational unit
  ## 202 Should return 400 when the reactivation of an organizational unit has a validity end
  ## 203 Should return 400 when <action> of an <resource> has no <field>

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
    And   I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"

    When I request '{{env.E2E_API_URL}}/organizational-units?name=root&type=root' with method 'GET'
    Then I expect status code is 200
    And  I store 'rootId' as '{{response.body.content[0].id}}' in context

  ######################################################################
  ################## Lifecycles table ##################################
  ######################################################################

  Scenario: 101 - Should reject a lifecycle without any account or organizational unit
    # The block raises 'row accepted' when the insert passes, and swallows only the check violation.
    When I execute sql request "DO $$ BEGIN INSERT INTO lifecycles (created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a002'); RAISE EXCEPTION 'row accepted'; EXCEPTION WHEN check_violation THEN NULL; END $$"
    And  I execute sql request "SELECT lfc_id FROM lifecycles WHERE act_id IS NULL AND oun_id IS NULL"
    Then I expect 0 database results

  Scenario: 102 - Should reject a lifecycle with both an account and an organizational unit
    # PostgreSQL checks the constraint before the uniqueness of act_id and oun_id, which both already have a lifecycle.
    When I execute sql request "DO $$ BEGIN INSERT INTO lifecycles (act_id, oun_id, created_by, updated_by) VALUES ('00000000-0000-4000-8000-00000000a013', '{{ctx.rootId}}', '00000000-0000-4000-8000-00000000a002', '00000000-0000-4000-8000-00000000a002'); RAISE EXCEPTION 'row accepted'; EXCEPTION WHEN check_violation THEN NULL; END $$"
    And  I execute sql request "SELECT lfc_id FROM lifecycles WHERE act_id IS NOT NULL AND oun_id IS NOT NULL"
    Then I expect 0 database results

  Scenario: 103 - Should create the lifecycle of an organizational unit with it and delete it with it
    When I execute sql request "DELETE FROM organizational_units WHERE name = 'lifecycle-103' AND type = 'lifecycle-103'"
    And  I request '{{env.E2E_API_URL}}/organizational-units' with method 'POST' with body:
      """
      {
        "parent": "{{ctx.rootId}}",
        "name": "lifecycle-103",
        "type": "lifecycle-103",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'ouId' as '{{response.body.id}}' in context

    When I execute sql request "SELECT lfc_id FROM lifecycles WHERE oun_id = $1 AND act_id IS NULL" with values:
      """
      ["{{ctx.ouId}}"]
      """
    Then I expect 1 database results

    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.ouId}}' with method 'DELETE'
    Then I expect status code is 204

    When I execute sql request "SELECT lfc_id FROM lifecycles WHERE oun_id = $1" with values:
      """
      ["{{ctx.ouId}}"]
      """
    Then I expect 0 database results

  Scenario: 104 - Should create the lifecycle of an account with it and delete it with it
    When I execute sql request "DELETE FROM accounts WHERE external_id = 'ext-lifecycle-104'"
    And  I request '{{env.E2E_API_URL}}/accounts' with method 'POST' with body:
      """
      {
        "externalId": "ext-lifecycle-104",
        "lastname": "Lifecycle",
        "firstname": "Cascade",
        "email": "lifecycle104@example.com",
        "validityPeriod": {
          "start": "2080-01-01T00:00:00Z",
          "end": null
        },
        "organizationalUnit": "00000000-0000-4000-8000-00000000000a",
        "roleId": "00000000-0000-4000-8000-00000000f001",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'accountId' as '{{response.body.id}}' in context

    When I execute sql request "SELECT lfc_id FROM lifecycles WHERE act_id = $1 AND oun_id IS NULL" with values:
      """
      ["{{ctx.accountId}}"]
      """
    Then I expect 1 database results

    When I request '{{env.E2E_API_URL}}/accounts/{{ctx.accountId}}' with method 'DELETE'
    Then I expect status code is 204

    When I execute sql request "SELECT lfc_id FROM lifecycles WHERE act_id = $1" with values:
      """
      ["{{ctx.accountId}}"]
      """
    Then I expect 0 database results

  Scenario Outline: 105 - Should reject the account field <column> in the lifecycle of an organizational unit
    # The block raises 'row accepted' when the update passes, and swallows only the check violation.
    When I execute sql request "DO $$ BEGIN UPDATE lifecycles SET <column> = <value> WHERE oun_id = '{{ctx.rootId}}'; RAISE EXCEPTION 'row accepted'; EXCEPTION WHEN check_violation THEN NULL; END $$"
    And  I execute sql request "SELECT lfc_id FROM lifecycles WHERE oun_id = '{{ctx.rootId}}' AND <column> IS NULL"
    Then I expect 1 database results

    Examples:
      | column                 | value                  |
      | validity_period        | tstzrange(now(), NULL) |
      | activation_at          | now()                  |
      | deactivation_reason    | 'A'                    |
      | deactivation_subreason | 'B'                    |
      | deactivation_comment   | 'C'                    |

  ######################################################################
  ################## Requests (PUT /{resource}/{id}/lifecycle) #########
  ######################################################################

  Scenario Outline: 201 - Should return 404 for <action> of an organizational unit
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.rootId}}/lifecycle/<action>' with method 'PUT' with body:
      """
      { <fields> }
      """
    Then I expect status code is 404

    Examples:
      | action              | fields                                                                    |
      | deactivate          | "deactivationAt": "2090-01-01T00:00:00Z", "reason": "A", "subreason": "B" |
      | activate            | "activationAt": "2025-06-01T00:00:00Z"                                    |
      | schedule-activation | "validityStart": "2090-01-01T00:00:00Z"                                   |

  Scenario: 202 - Should return 400 when the reactivation of an organizational unit has a validity end
    When I request '{{env.E2E_API_URL}}/organizational-units/{{ctx.rootId}}/lifecycle/reactivate' with method 'PUT' with body:
      """
      {
        "comment": "Reactivation",
        "validityEnd": "2099-12-31T00:00:00Z"
      }
      """
    Then I expect status code is 400
    And  I expect '{{response.body.errorKey}}' is 'error.lifecycle.account_field'

  Scenario Outline: 203 - Should return 400 when <action> of an <resource> has no <field>
    When I request '{{env.E2E_API_URL}}/<path>/lifecycle/<action>' with method 'PUT' with body:
      """
      { <fields> }
      """
    Then I expect status code is 400
    And  I expect '{{response.body.errorKey}}' is 'error.validation'

    Examples:
      | resource            | path                                          | action              | field            | fields                                                                                 |
      | account             | accounts/00000000-0000-4000-8000-00000000a013 | suspend             | suspensionPeriod | "reason": "A", "subreason": "B"                                                        |
      | account             | accounts/00000000-0000-4000-8000-00000000a013 | suspend             | reason           | "suspensionPeriod": { "start": "2090-01-01T00:00:00Z", "end": null }, "subreason": "B" |
      | account             | accounts/00000000-0000-4000-8000-00000000a013 | suspend             | subreason        | "suspensionPeriod": { "start": "2090-01-01T00:00:00Z", "end": null }, "reason": "A"    |
      | account             | accounts/00000000-0000-4000-8000-00000000a013 | reactivate          | comment          |                                                                                        |
      | account             | accounts/00000000-0000-4000-8000-00000000a013 | deactivate          | deactivationAt   | "reason": "A", "subreason": "B"                                                        |
      | account             | accounts/00000000-0000-4000-8000-00000000a013 | deactivate          | reason           | "deactivationAt": "2090-01-01T00:00:00Z", "subreason": "B"                             |
      | account             | accounts/00000000-0000-4000-8000-00000000a013 | deactivate          | subreason        | "deactivationAt": "2090-01-01T00:00:00Z", "reason": "A"                                |
      | account             | accounts/00000000-0000-4000-8000-00000000a013 | activate            | activationAt     |                                                                                        |
      | account             | accounts/00000000-0000-4000-8000-00000000a013 | schedule-activation | validityStart    |                                                                                        |
      | organizational unit | organizational-units/{{ctx.rootId}}           | suspend             | suspensionPeriod | "reason": "A", "subreason": "B"                                                        |
      | organizational unit | organizational-units/{{ctx.rootId}}           | suspend             | reason           | "suspensionPeriod": { "start": "2090-01-01T00:00:00Z", "end": null }, "subreason": "B" |
      | organizational unit | organizational-units/{{ctx.rootId}}           | suspend             | subreason        | "suspensionPeriod": { "start": "2090-01-01T00:00:00Z", "end": null }, "reason": "A"    |
      | organizational unit | organizational-units/{{ctx.rootId}}           | reactivate          | comment          |                                                                                        |
