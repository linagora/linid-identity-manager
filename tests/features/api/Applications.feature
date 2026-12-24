Feature: Test API Application endpoints

  # Note: Background handles authentication before each Scenario.
  # Endpoint authorization behavior is covered by a dedicated authorization feature.

  ################## Create (POST /applications) #####################
  ## 101 Should create an application with valid data
  ## 102 Should return 400 with a bad request payload (missing required fields)
  ## 103 Should return 400 with another application with same code
  ## 104 Should return 400 with invalid application code
  ## 105 Should create an application with empty extra parameters when they are omitted
  ## 106 Should create an application with the openid scope and empty specific claims when both are omitted
  ## 107 Should return 400 with invalid scopes
  ## 108 Should create an application with scopes and store a blank specific claims template as {}
  ## 109 Should add the openid scope when the scopes omit it, on creation and on update

  ################## Find All (GET /applications) ####################
  ## 201 Should return paginated list of applications

  ################## Find By Id (GET /applications/{id}) #############
  ## 301 Should return 200 for existing application
  ## 302 Should return 404 for unknown application id

  ################## Delete (DELETE /applications/{id}) ##############
  ## 401 Should return 204 when deleting existing application
  ## 402 Should return 404 when deleting unknown application

  ################## Update (PUT /applications/{id}) #################
  ## 501 Should return 200 updating an application
  ## 502 Should return 404 when updating an unknown application
  ## 503 Should return 400 when updating with a code used by another application
  ## 504 Should return 400 with a bad request payload (missing required fields)
  ## 505 Should keep the extra parameters when the update payload omits them
  ## 506 Should keep the scopes and the specific claims when the update payload omits them
  ## 507 Should change the claims template checksum when only the scopes change

  ################## Deploy (POST /applications/{id}/deploy) ##########
  ## 601 Should trigger deployment of an application no force
  ## 602 Should trigger deployment of an application force true
  ## 603 Should return 404 when deploying an unknown application

  ################## Export Script (GET /applications/{id}/script) #####
  ## 701 Should export application Rego script
  ## 702 Should return 404 when application script is empty
  ## 703 Should return 404 when application does not exist

  ################## System application (code LINID) #################
  ## 801 Should expose the seeded LINID system application
  ## 802 Should return 400 when updating the LINID system application
  ## 803 Should return 400 when deleting the LINID system application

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

  ####################################################
  ################## Create (POST /applications) #####
  ####################################################

  Scenario: 101 - Should create an application with valid data
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-101",
        "name": "Application 101",
        "description": "An application for tests",
        "type": "OIDC",
        "claimsTemplate": "{ \"sub\": \"id\" }",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I expect '{{response.body.id}}' is not empty
    And  I expect '{{response.body.code}}' is 'app-101'
    And  I expect '{{response.body.name}}' is 'Application 101'
    And  I expect '{{response.body.description}}' is 'An application for tests'
    And  I expect '{{response.body.type}}' is 'OIDC'
    And  I expect '{{response.body.scopes | dump}}' is '["openid"]'
    And  I expect '{{response.body.extraParameters | dump}}' is '{}'
    And  I expect '{{response.body.createdBy}}' is not empty
    And  I expect '{{response.body.updatedBy}}' is not empty
    And  I expect '{{response.body.insertDate}}' is not empty
    And  I expect '{{response.body.updateDate}}' is not empty

    When I request '{{env.E2E_API_URL}}/applications/{{response.body.id}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario Outline: 102 - Should return 400 with a bad request payload (missing <field>)
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": <code>,
        "name": <name>,
        "type": <type>,
        "claimsTemplate": <claimsTemplate>,
        "extraParameters": {}
      }
      """
    Then I expect status code is 400
    And  I expect '{{response.body.error}}' is 'Validation failed'
    And  I expect '{{response.body.errorKey}}' is 'error.validation'
    And  I expect '{{response.body.status}}' is '400'

    Examples:
      | field          | code      | name   | type   | claimsTemplate |
      | code           | null      | "name" | "OIDC" | "{}"           |
      | name           | "app-102" | null   | "OIDC" | "{}"           |
      | type           | "app-102" | "name" | null   | "{}"           |

  Scenario: 103 - Should return 400 with another application with same code
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-103",
        "name": "Application 103",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'app103Id' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-103",
        "name": "Another Application 103",
        "type": "SAML",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 400
    And  I expect '{{response.body.errorKey}}' is 'error.application.code.already_exists'

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app103Id}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 104 - Should return 400 with invalid application code
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app/104",
        "name": "Application 104",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 400
    And  I expect '{{response.body.error}}' is 'Validation failed'
    And  I expect '{{response.body.errorKey}}' is 'error.validation'
    And  I expect '{{response.body.status}}' is '400'

  Scenario: 105 - Should create an application with empty extra parameters when they are omitted
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-105",
        "name": "Application 105",
        "type": "OIDC",
        "claimsTemplate": "{}"
      }
      """
    Then I expect status code is 201
    And  I expect '{{response.body.extraParameters | dump}}' is '{}'
    And  I store 'app105Id' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app105Id}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.extraParameters | dump}}' is '{}'

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app105Id}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 106 - Should create an application with the openid scope and empty specific claims when both are omitted
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-106",
        "name": "Application 106",
        "type": "OIDC"
      }
      """
    Then I expect status code is 201
    And  I expect '{{response.body.scopes | dump}}' is '["openid"]'
    And  I expect '{{response.body.claimsTemplate}}' is '{}'
    And  I store 'app106Id' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app106Id}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.scopes | dump}}' is '["openid"]'
    And  I expect '{{response.body.claimsTemplate}}' is '{}'

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app106Id}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario Outline: 107 - Should return 400 with invalid scopes (<case>)
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-107",
        "name": "Application 107",
        "type": "OIDC",
        "scopes": <scopes>
      }
      """
    Then I expect status code is 400
    And  I expect '{{response.body.errorKey}}' is '<errorKey>'

    # No application is created
    When I request '{{env.E2E_API_URL}}/applications?code=app-107' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.totalElements}}' is '0'

    Examples:
      | case               | scopes               | errorKey                          |
      | non-standard scope | ["openid", "groups"] | error.application.scope.invalid   |
      | duplicate scope    | ["openid", "openid"] | error.application.scope.duplicate |

  Scenario: 108 - Should create an application with scopes and store a blank specific claims template as {}
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-108",
        "name": "Application 108",
        "type": "OIDC",
        "scopes": ["openid", "profile", "email"],
        "claimsTemplate": "  "
      }
      """
    Then I expect status code is 201
    And  I expect '{{response.body.scopes | dump}}' is '["openid","profile","email"]'
    And  I expect '{{response.body.claimsTemplate}}' is '{}'
    And  I store 'app108Id' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app108Id}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 109 - Should add the openid scope when the scopes omit it, on creation and on update
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-109",
        "name": "Application 109",
        "type": "OIDC",
        "scopes": []
      }
      """
    Then I expect status code is 201
    And  I expect '{{response.body.scopes | dump}}' is '["openid"]'
    And  I store 'app109Id' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app109Id}}' with method 'PUT' with body:
      """
      {
        "code": "app-109",
        "name": "Application 109",
        "type": "OIDC",
        "scopes": ["email"]
      }
      """
    Then I expect status code is 200
    And  I expect '{{response.body.scopes | dump}}' is '["openid","email"]'

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app109Id}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.scopes | dump}}' is '["openid","email"]'

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app109Id}}' with method 'DELETE'
    Then I expect status code is 204

  ####################################################
  ################## Find All (GET /applications) ####
  ####################################################

  Scenario: 201 - Should return paginated list of applications
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-201",
        "name": "Application 201",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'app201Id' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/applications?code=app-201' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.totalElements}}' is '1'
    And  I expect '{{response.body.content[0].id}}' is '{{ctx.app201Id}}'
    And  I expect '{{response.body.content[0].code}}' is 'app-201'
    And  I expect '{{response.body.content[0].name}}' is 'Application 201'
    And  I expect '{{response.body.content[0].type}}' is 'OIDC'
    And  I expect '{{response.body.content[0].extraParameters | dump}}' is '{}'
    And  I expect '{{response.body.content[0].createdBy}}' is 'admin_fn admin_ln'

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app201Id}}' with method 'DELETE'
    Then I expect status code is 204

  ####################################################
  ################## Find By Id (GET /applications/{id}) #############
  ####################################################

  Scenario: 301 - Should return 200 for existing application
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-301",
        "name": "Application 301",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'app301Id' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app301Id}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.id}}' is '{{ctx.app301Id}}'
    And  I expect '{{response.body.code}}' is 'app-301'
    And  I expect '{{response.body.name}}' is 'Application 301'
    And  I expect '{{response.body.type}}' is 'OIDC'
    And  I expect '{{response.body.extraParameters | dump}}' is '{}'
    And  I expect '{{response.body.createdBy}}' is 'admin_fn admin_ln'
    And  I expect '{{response.body.updatedBy}}' is 'admin_fn admin_ln'
    And  I expect '{{response.body.insertDate}}' is not empty
    And  I expect '{{response.body.updateDate}}' is not empty

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app301Id}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 302 - Should return 404 for unknown application id
    When I request '{{env.E2E_API_URL}}/applications/00000000-0000-0000-0000-000000000000' with method 'GET'
    Then I expect status code is 404
    And  I expect '{{response.body.errorKey}}' is 'error.application.not_found'

  ####################################################
  ################## Delete (DELETE /applications/{id}) ##############
  ####################################################

  Scenario: 401 - Should return 204 when deleting existing application
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-401",
        "name": "Application 401",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201

    When I request '{{env.E2E_API_URL}}/applications/{{response.body.id}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 402 - Should return 404 when deleting unknown application
    When I request '{{env.E2E_API_URL}}/applications/00000000-0000-0000-0000-000000000000' with method 'DELETE'
    Then I expect status code is 404
    And  I expect '{{response.body.errorKey}}' is 'error.application.not_found'

  ####################################################
  ################## Update (PUT /applications/{id}) #################
  ####################################################

  Scenario: 501 - Should return 200 updating an application
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-501",
        "name": "Application 501",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'app501Id' as '{{response.body.id}}' in context
    And  I store 'lastInsertDate' as '{{response.body.insertDate}}' in context

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app501Id}}' with method 'PUT' with body:
      """
      {
        "code": "app-501-updated",
        "name": "Application 501 updated",
        "description": "Updated description",
        "type": "SAML",
        "claimsTemplate": "{ \"sub\": \"id\" }",
        "extraParameters": { "test": "test" }
      }
      """
    Then I expect status code is 200

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app501Id}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.id}}' is '{{ctx.app501Id}}'
    And  I expect '{{response.body.code}}' is 'app-501-updated'
    And  I expect '{{response.body.name}}' is 'Application 501 updated'
    And  I expect '{{response.body.description}}' is 'Updated description'
    And  I expect '{{response.body.type}}' is 'SAML'
    And  I expect '{{response.body.extraParameters | dump}}' is '{"test":"test"}'
    And  I expect '{{response.body.insertDate}}' is "{{ctx.lastInsertDate}}"
    And  I expect '{{response.body.updateDate}}' is not empty

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app501Id}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 502 - Should return 404 when updating an unknown application
    When I request '{{env.E2E_API_URL}}/applications/00000000-0000-0000-0000-000000000000' with method 'PUT' with body:
      """
      {
        "code": "app-502",
        "name": "Application 502",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 404
    And  I expect '{{response.body.errorKey}}' is 'error.application.not_found'

  Scenario: 503 - Should return 400 when updating with a code used by another application
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-503-a",
        "name": "Application 503 A",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'app503aId' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-503-b",
        "name": "Application 503 B",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'app503bId' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app503bId}}' with method 'PUT' with body:
      """
      {
        "code": "app-503-a",
        "name": "Application 503 B",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 400
    And  I expect '{{response.body.errorKey}}' is 'error.application.code.already_exists'

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app503aId}}' with method 'DELETE'
    Then I expect status code is 204

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app503bId}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario Outline: 504 - Should return 400 with a bad request payload (missing <field>)
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-504-<field>",
        "name": "Application 504",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'app504Id' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app504Id}}' with method 'PUT' with body:
      """
      {
        "code": <code>,
        "name": <name>,
        "type": <type>,
        "claimsTemplate": <claimsTemplate>,
        "extraParameters": {}
      }
      """
    Then I expect status code is 400
    And  I expect '{{response.body.error}}' is 'Validation failed'
    And  I expect '{{response.body.errorKey}}' is 'error.validation'
    And  I expect '{{response.body.status}}' is '400'

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app504Id}}' with method 'DELETE'
    Then I expect status code is 204

    Examples:
      | field          | code      | name   | type   | claimsTemplate |
      | code           | null      | "name" | "OIDC" | "{}"           |
      | name           | "app-504" | null   | "OIDC" | "{}"           |
      | type           | "app-504" | "name" | null   | "{}"           |

  Scenario: 505 - Should keep the extra parameters when the update payload omits them
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-505",
        "name": "Application 505",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": { "test": "test" }
      }
      """
    Then I expect status code is 201
    And  I store 'app505Id' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app505Id}}' with method 'PUT' with body:
      """
      {
        "code": "app-505",
        "name": "Application 505 updated",
        "type": "OIDC",
        "claimsTemplate": "{}"
      }
      """
    Then I expect status code is 200
    And  I expect '{{response.body.extraParameters | dump}}' is '{"test":"test"}'

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app505Id}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.extraParameters | dump}}' is '{"test":"test"}'

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app505Id}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 506 - Should keep the scopes and the specific claims when the update payload omits them
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-506",
        "name": "Application 506",
        "type": "OIDC",
        "scopes": ["openid", "email"],
        "claimsTemplate": "{ \"level\": 1 }"
      }
      """
    Then I expect status code is 201
    And  I store 'app506Id' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app506Id}}' with method 'PUT' with body:
      """
      {
        "code": "app-506",
        "name": "Application 506 updated",
        "type": "OIDC"
      }
      """
    Then I expect status code is 200
    And  I expect '{{response.body.scopes | dump}}' is '["openid","email"]'
    And  I expect '{{response.body.claimsTemplate}}' is '{ "level": 1 }'

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app506Id}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.name}}' is 'Application 506 updated'
    And  I expect '{{response.body.scopes | dump}}' is '["openid","email"]'
    And  I expect '{{response.body.claimsTemplate}}' is '{ "level": 1 }'

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app506Id}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 507 - Should change the claims template checksum when only the scopes change
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-507",
        "name": "Application 507",
        "type": "OIDC",
        "scopes": ["openid"],
        "claimsTemplate": "{}"
      }
      """
    Then I expect status code is 201
    And  I store 'app507Id' as '{{response.body.id}}' in context

    # The checksum is not exposed by the API: it is read in the database, and compared with the SHA-256 of the scopes,
    # joined by line breaks, of a "---" line and of the claims template, the input of ChecksumService
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When I execute sql request "SELECT claims_template_checksum AS checksum, claims_template_checksum = encode(sha256(convert_to(array_to_string(scopes, chr(10)) || chr(10) || '---' || chr(10) || claims_template, 'UTF8')), 'hex') AS checksum_matches FROM applications WHERE app_id = $1" with values:
      """
      [
        "{{ctx.app507Id}}"
      ]
      """
    Then I expect 1 database results
    And  I expect '{{ctx.dbResults[0].checksum_matches}}' is 'true'
    And  I store 'oldChecksum' as '{{ctx.dbResults[0].checksum}}' in context

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app507Id}}' with method 'PUT' with body:
      """
      {
        "code": "app-507",
        "name": "Application 507",
        "type": "OIDC",
        "scopes": ["openid", "email"],
        "claimsTemplate": "{}"
      }
      """
    Then I expect status code is 200

    When I execute sql request "SELECT claims_template_checksum AS checksum, claims_template_checksum = encode(sha256(convert_to(array_to_string(scopes, chr(10)) || chr(10) || '---' || chr(10) || claims_template, 'UTF8')), 'hex') AS checksum_matches FROM applications WHERE app_id = $1" with values:
      """
      [
        "{{ctx.app507Id}}"
      ]
      """
    Then I expect 1 database results
    And  I expect '{{ctx.dbResults[0].checksum_matches}}' is 'true'
    And  I expect '{{ctx.dbResults[0].checksum}}' is not '{{ctx.oldChecksum}}'

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app507Id}}' with method 'DELETE'
    Then I expect status code is 204

  ####################################################
  ################## Deploy (POST /applications/{id}/deploy) ##########
  ####################################################

  Scenario: 601 - Should trigger deployment of an application no force
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-601-no-force",
        "name": "Application 601",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'app601Id' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app601Id}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "00000000-0000-4000-8000-00000000a001"
      }
      """
    Then I expect status code is 201

    # Create a rule
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app601Id}}/rules' with method 'POST' with body:
      """
      {
        "code": "RULE_ADMIN_601",
        "priority": 1,
        "script": "signals contains \"allow\" if input.user.organizationalUnit == \"public\"",
        "disabled": false
      }
      """application/json
    Then I expect status code is 201

    # Deploy the application (this will publish the generated script to OPA)
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app601Id}}/deploy' with method 'POST'
    Then I expect status code is 200
    And  I expect '{{response.body.deployedAt}}' is not empty

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app601Id}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 602 - Should trigger deployment of an application force true
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-602-force",
        "name": "Application 602",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'app602Id' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app602Id}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "00000000-0000-4000-8000-00000000a001"
      }
      """
    Then I expect status code is 201

    # Create a rule
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app602Id}}/rules' with method 'POST' with body:
      """
      {
        "code": "RULE_ADMIN_602",
        "priority": 1,
        "script": "signals contains \"allow\" if input.user.organizationalUnit == \"public\"",
        "disabled": false
      }
      """
    Then I expect status code is 201

    # Deploy the application for the first time
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app602Id}}/deploy' with method 'POST'
    Then I expect status code is 200
    And  I expect '{{response.body.deployedAt}}' is not empty

    # Redeploy with force=true to force redeployment
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app602Id}}/deploy?force=true' with method 'POST'
    Then I expect status code is 200
    And  I expect '{{response.body.deployedAt}}' is not empty

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app602Id}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 603 - Should return 404 when deploying an unknown application
    When I request '{{env.E2E_API_URL}}/applications/00010000-0000-0000-0000-000000000000/deploy' with method 'POST'
    Then I expect status code is 404
    And  I expect '{{response.body.errorKey}}' is 'error.application.not_found'

  ############################################################################
  ################## Export Script (GET /applications/{id}/script) ###########
  ############################################################################
  Scenario: 701 - Should export application Rego script
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-701",
        "name": "Application 701",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'app701Id' as '{{response.body.id}}' in context
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app701Id}}/managers' with method 'POST' with body:
      """
      {
        "accountId": "00000000-0000-4000-8000-00000000a001"
      }
      """
    Then I expect status code is 201

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app701Id}}/rules' with method 'POST' with body:
      """
      {
        "code": "RULE_ADMIN_701",
        "priority": 1,
        "script": "signals contains \"allow\" if input.user.admin == true",
        "disabled": false
      }
      """
    Then I expect status code is 201
    And  I store 'rule701Id' as '{{response.body.id}}' in context

    # Regenerate policy
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app701Id}}/rules/{{ctx.rule701Id}}' with method 'PUT' with body:
      """
      {
        "code": "RULE_ADMIN_701",
        "priority": 1,
        "script": "signals contains \"allow\" if input.user.admin == true",
        "disabled": false
      }
      """
    Then I expect status code is 200

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app701Id}}/script' with method 'GET'
    Then I expect status code is 200
    And  I expect http header "Content-Type" contains "text/plain"
    And  I expect http header "Content-Disposition" contains "attachment; filename=\"app-701.rego\""
    And  I expect "{{response.body}}" contains "package authz[\"app-701\"]"
    And  I expect "{{response.body}}" contains "input.user.admin == true"

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app701Id}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 702 - Should return 404 when application script is empty
    When I request '{{env.E2E_API_URL}}/applications' with method 'POST' with body:
      """
      {
        "code": "app-702",
        "name": "Application 702",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 201
    And  I store 'app702Id' as '{{response.body.id}}' in context

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app702Id}}/script' with method 'GET'
    Then I expect status code is 404
    And  I expect '{{response.body.errorKey}}' is 'error.application.script.not_found'

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.app702Id}}' with method 'DELETE'
    Then I expect status code is 204

  Scenario: 703 - Should return 404 when application does not exist
    When I request '{{env.E2E_API_URL}}/applications/00000000-0000-0000-0000-000000000000/script' with method 'GET'
    Then I expect status code is 404
    And  I expect '{{response.body.errorKey}}' is 'error.application.not_found'

  ####################################################
  ################## System application (LINID) ######
  ####################################################

  Scenario: 801 - Should expose the seeded LINID system application
    When I request '{{env.E2E_API_URL}}/applications?code=LINID' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.totalElements}}' is '1'
    And  I expect '{{response.body.content[0].name}}' is 'LINID - Identity Manager'
    And  I expect '{{response.body.content[0].description}}' is 'System identity manager application'
    And  I expect '{{response.body.content[0].domain}}' is 'Security'
    And  I expect '{{response.body.content[0].type}}' is 'System'
    And  I expect '{{response.body.content[0].scopes | dump}}' is '["openid"]'
    # The claims template spans several lines: its line breaks are removed to compare it on one line
    And  I expect '{{response.body.content[0].claimsTemplate | replace("\n", "")}}' is '{% raw %}{  "sub": {{ payload.external_id | tojson }},  "email": {{ payload.email | tojson }}}{% endraw %}'

    # The checksum is not exposed by the API: it is read in the database, and compared with the SHA-256 of the scopes,
    # joined by line breaks, of a "---" line and of the claims template, the input of ChecksumService
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When I execute sql request "SELECT claims_template_checksum = encode(sha256(convert_to(array_to_string(scopes, chr(10)) || chr(10) || '---' || chr(10) || claims_template, 'UTF8')), 'hex') AS checksum_matches FROM applications WHERE code = 'LINID'"
    Then I expect 1 database results
    And  I expect '{{ctx.dbResults[0].checksum_matches}}' is 'true'

  Scenario: 802 - Should return 400 when updating the LINID system application
    When I request '{{env.E2E_API_URL}}/applications?code=LINID' with method 'GET'
    Then I expect status code is 200
    And  I store 'linidId' as '{{response.body.content[0].id}}' in context

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.linidId}}' with method 'PUT' with body:
      """
      {
        "code": "LINID",
        "name": "Renamed system application",
        "type": "OIDC",
        "claimsTemplate": "{}",
        "extraParameters": {}
      }
      """
    Then I expect status code is 400
    And  I expect '{{response.body.errorKey}}' is 'error.application.system_reserved'

    # The application must be left untouched.
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.linidId}}' with method 'GET'
    Then I expect status code is 200
    And  I expect '{{response.body.name}}' is 'LINID - Identity Manager'

  Scenario: 803 - Should return 400 when deleting the LINID system application
    When I request '{{env.E2E_API_URL}}/applications?code=LINID' with method 'GET'
    Then I expect status code is 200
    And  I store 'linidId' as '{{response.body.content[0].id}}' in context

    When I request '{{env.E2E_API_URL}}/applications/{{ctx.linidId}}' with method 'DELETE'
    Then I expect status code is 400
    And  I expect '{{response.body.errorKey}}' is 'error.application.system_reserved'

    # The application must still exist.
    When I request '{{env.E2E_API_URL}}/applications/{{ctx.linidId}}' with method 'GET'
    Then I expect status code is 200
