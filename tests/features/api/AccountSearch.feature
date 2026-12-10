Feature: Test the search of accounts and the existence checks of the accounts the caller cannot read

  # Note: each scenario logs in its own caller, one of the seeded accounts of the row-level security scenarios:
  # - superadmin is the SUPER_ADMIN, declared by LINID_SUPER_ADMIN_SUB; the rls-* accounts hold only one global role;
  #   rls-ou-manager manages Company B, rls-group-manager manages IT Department, rls-application-manager manages
  #   Intranet; norole holds no role.
  # - user8 (00000000-0000-4000-8000-00000000a009) is attached to no organizational unit and to no group: only the
  #   SUPER_ADMIN and the accounts and organizational units administrators and auditors read it.
  # - Every scenario that attaches user8, names it manager or grants it a role undoes it before it ends.

  ################## Search (GET /accounts/search) ##################
  ## 101 Should return the identity of user8 only when <caller> searches it
  ## 102 Should return 403 when <caller> searches accounts
  ## 103 Should return 400 when the term is <case>
  ## 104 Should return the accounts page by page, sorted by last name, first name, then email, whatever the sort asked
  ## 105 Should match the term literally, case ignored, in the first name, the last name or the email
  ## 106 Should return every account when the term is <case>

  ################## Identity in the global roles and managers lists ##################
  ## 201 Should return the identity of the managers of Intranet to rls-applications-auditor
  ## 202 Should return the identity of the holder of a global role to rls-administrators-manager

  ################## Existence checks ##################
  ## 301 Should let <caller> name user8 manager of <entity>
  ## 302 Should let <caller> attach user8 to <entity>
  ## 303 Should let rls-administrators-manager grant, list and remove a global role of user8
  ## 304 Should return 404 when <caller> names user8 manager of IT Department
  ## 305 Should return 404 when rls-group-manager names an account that does not exist manager of IT Department
  ## 306 Should return 404 when <caller> reaches the avatar, the organizational units or the groups of user8
  ## 307 Should let rls-accounts-auditor list the global roles of an account it reads without searching accounts

  ######## Search (GET /accounts/search) ########

  Scenario Outline: 101 - Should return the identity of user8 only when <caller> searches it
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=<caller>&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'token' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.token}}'

    When  I request '{{env.E2E_API_URL}}/accounts/search?term=USER8_l' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.content | json}}' is '[{"id": "00000000-0000-4000-8000-00000000a009", "firstname": "user8_fn", "lastname": "user8_ln", "email": "user8@example.com"}]' as 'json'

    Examples:
      | caller                     |
      | superadmin                 |
      | rls-administrators-manager |
      | rls-accounts-admin         |
      | rls-ou-admin               |
      | rls-groups-admin           |
      | rls-applications-admin     |
      | rls-ou-manager             |
      | rls-group-manager          |
      | rls-application-manager    |

  Scenario Outline: 102 - Should return 403 when <caller> searches accounts
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=<caller>&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'token' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.token}}'

    When  I request '{{env.E2E_API_URL}}/accounts/search?term=user8' with method 'GET'
    Then  I expect status code is 403
    And   I expect '{{response.body.errorKey}}' is 'error.access.denied'

    Examples:
      | caller                   |
      | rls-accounts-auditor     |
      | rls-ou-auditor           |
      | rls-groups-auditor       |
      | rls-roles-auditor        |
      | rls-applications-auditor |
      | rls-roles-admin          |
      | norole                   |

  Scenario Outline: 103 - Should return 400 when the term is <case>
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=superadmin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'token' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.token}}'

    When  I request '{{env.E2E_API_URL}}/accounts/search<query>' with method 'GET'
    Then  I expect status code is 400
    And   I expect '{{response.body.errorKey}}' is '<key>'

    Examples:
      | case                         | query                                                                                                       | key                                         |
      | one character between spaces | ?term=%20a%20                                                                                               | error.account.search.term_length            |
      | 101 characters               | ?term=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa | error.account.search.term_length            |
      | a NUL character              | ?term=ab%00                                                                                                 | error.account.search.term_control_character |
      | only a tab and a line break  | ?term=%09%0A                                                                                                | error.account.search.term_control_character |

  Scenario: 104 - Should return the accounts page by page, sorted by last name, first name, then email, whatever the sort asked
    # 57 accounts match the term: the last names search-104-01 to search-104-55, first name f, and two more
    # search-104-01 whose first name, a, comes first, ordered between them by their emails search-104-0@ and
    # search-104-56@. They are inserted and deleted in SQL as the database administrator.
    Given I setup database with driver "postgres" host "{{env.E2E_DATABASE_HOST}}" port 5432 user "{{env.E2E_DATABASE_ADMIN_USER}}" password "{{env.E2E_DATABASE_ADMIN_PASSWORD}}" database "{{env.E2E_DATABASE_NAME}}"
    When  I execute sql request "DELETE FROM accounts WHERE external_id LIKE 'ext-search-104-%'"
    And   I execute sql request "INSERT INTO accounts (external_id, email, lastname, firstname, created_by, updated_by) SELECT 'ext-search-104-' || n, 'search-104-' || n || '@example.com', 'search-104-' || lpad((CASE WHEN n IN (0, 56) THEN 1 ELSE n END)::TEXT, 2, '0'), CASE WHEN n IN (0, 56) THEN 'a' ELSE 'f' END, '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001' FROM generate_series(0, 56) AS n"

    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-group-manager&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'token' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.token}}'

    # The sort asked is ignored: the accounts stay sorted by last name, first name, then email
    When  I request '{{env.E2E_API_URL}}/accounts/search?term=search-104-&size=50&sort=email,desc' with method 'GET'
    Then  I expect status code is 206
    And   I expect '{{response.body.totalElements}}' is '57'
    And   I expect '{{response.body.content.length}}' is '50'
    And   I expect '{{response.body.content[0].email}}' is 'search-104-0@example.com'
    And   I expect '{{response.body.content[1].email}}' is 'search-104-56@example.com'
    And   I expect '{{response.body.content[2].lastname}}' is 'search-104-01'
    And   I expect '{{response.body.content[2].firstname}}' is 'f'
    And   I expect '{{response.body.content[3].lastname}}' is 'search-104-02'
    And   I expect '{{response.body.content[49].lastname}}' is 'search-104-48'

    When  I request '{{env.E2E_API_URL}}/accounts/search?term=search-104-&size=50&page=1' with method 'GET'
    Then  I expect status code is 206
    And   I expect '{{response.body.content.length}}' is '7'
    And   I expect '{{response.body.content[0].lastname}}' is 'search-104-49'
    And   I expect '{{response.body.content[6].lastname}}' is 'search-104-55'

    When  I execute sql request "DELETE FROM accounts WHERE external_id LIKE 'ext-search-104-%'"

  Scenario: 105 - Should match the term literally, case ignored, in the first name, the last name or the email
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-ou-manager&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'token' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.token}}'

    # First name
    When  I request '{{env.E2E_API_URL}}/accounts/search?term=USER8_FN' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.content.length}}' is '1'
    And   I expect '{{response.body.content[0].id}}' is '00000000-0000-4000-8000-00000000a009'

    # Email
    When  I request '{{env.E2E_API_URL}}/accounts/search?term=user8%40example' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.content.length}}' is '1'
    And   I expect '{{response.body.content[0].id}}' is '00000000-0000-4000-8000-00000000a009'

    # % and _ are not wildcards: no account holds %_ in its name or email
    When  I request '{{env.E2E_API_URL}}/accounts/search?term=%25_' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '0'

  Scenario Outline: 106 - Should return every account when the term is <case>
    # The SUPER_ADMIN reads every account through /accounts: the search without term returns as many.
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=superadmin&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'token' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.token}}'

    When  I request '{{env.E2E_API_URL}}/accounts?size=1' with method 'GET'
    Then  I store 'accountCount' as '{{response.body.totalElements}}' in context

    When  I request '{{env.E2E_API_URL}}/accounts/search<query>' with method 'GET'
    Then  I expect status code is 206
    And   I expect '{{response.body.totalElements}}' is '{{ctx.accountCount}}'
    And   I expect '{{response.body.content.length}}' is '10'

    Examples:
      | case     | query      |
      | missing  |            |
      | empty    | ?term=     |
      | blank    | ?term=%20  |

  ######## Identity in the global roles and managers lists ########

  Scenario: 201 - Should return the identity of the managers of Intranet to rls-applications-auditor
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-applications-auditor&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'token' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.token}}'

    # rls-applications-auditor cannot read the account of rls-application-manager, which belongs to no group
    When  I request '{{env.E2E_API_URL}}/accounts/00000000-0000-4000-8000-00000000c00e' with method 'GET'
    Then  I expect status code is 404

    When  I request '{{env.E2E_API_URL}}/applications/00000000-0000-4000-8000-00000000e001/managers?accountId=00000000-0000-4000-8000-00000000c00e' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '1'
    And   I expect '{{response.body.content[0].firstname}}' is 'RLS'
    And   I expect '{{response.body.content[0].lastname}}' is 'rls-application-manager'
    And   I expect '{{response.body.content[0].email}}' is 'rls-application-manager@example.com'

  Scenario: 202 - Should return the identity of the holder of a global role to rls-administrators-manager
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-administrators-manager&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'token' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.token}}'

    # rls-administrators-manager cannot read the account of rls-applications-admin, which belongs to no group
    When  I request '{{env.E2E_API_URL}}/accounts/00000000-0000-4000-8000-00000000c009' with method 'GET'
    Then  I expect status code is 404

    When  I request '{{env.E2E_API_URL}}/global-roles?accountId=00000000-0000-4000-8000-00000000c009' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '1'
    And   I expect '{{response.body.content[0].role}}' is 'APPLICATIONS_ADMIN'
    And   I expect '{{response.body.content[0].lastname}}' is 'rls-applications-admin'
    And   I expect '{{response.body.content[0].email}}' is 'rls-applications-admin@example.com'

  ######## Existence checks ########

  Scenario Outline: 301 - Should let <caller> name user8 manager of <entity>
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=<caller>&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'token' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.token}}'
    And   I set http header 'Content-Type' with 'application/json'

    When  I request '{{env.E2E_API_URL}}/accounts/00000000-0000-4000-8000-00000000a009' with method 'GET'
    Then  I expect status code is 404

    # Removes user8 left manager by a failed run: 204 or 404
    When  I request '{{env.E2E_API_URL}}/<path>/managers/00000000-0000-4000-8000-00000000a009' with method 'DELETE'
    And   I request '{{env.E2E_API_URL}}/<path>/managers' with method 'POST' with body:
      """
      { "accountId": "00000000-0000-4000-8000-00000000a009" }
      """
    Then  I expect status code is 201

    When  I request '{{env.E2E_API_URL}}/<path>/managers?accountId=00000000-0000-4000-8000-00000000a009' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.content[0].lastname}}' is 'user8_ln'

    When  I request '{{env.E2E_API_URL}}/<path>/managers/00000000-0000-4000-8000-00000000a009' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller                  | entity        | path                                                      |
      | rls-ou-manager          | Company B     | organizational-units/00000000-0000-4000-8000-00000000000b |
      | rls-group-manager       | IT Department | groups/00000000-0000-4000-8000-000000009002               |
      | rls-groups-admin        | IT Department | groups/00000000-0000-4000-8000-000000009002               |
      | rls-application-manager | Intranet      | applications/00000000-0000-4000-8000-00000000e001         |
      | rls-applications-admin  | Intranet      | applications/00000000-0000-4000-8000-00000000e001         |

  Scenario Outline: 302 - Should let <caller> attach user8 to <entity>
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=<caller>&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'token' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.token}}'
    And   I set http header 'Content-Type' with 'application/json'

    # Detaches user8 left attached by a failed run: 204 or 404
    When  I request '{{env.E2E_API_URL}}/<path>/accounts/00000000-0000-4000-8000-00000000a009' with method 'DELETE'
    And   I request '{{env.E2E_API_URL}}/<path>/accounts' with method 'POST' with body:
      """
      { "accountId": "00000000-0000-4000-8000-00000000a009", "roleId": "00000000-0000-4000-8000-00000000f001" }
      """
    Then  I expect status code is 201

    When  I request '{{env.E2E_API_URL}}/<path>/accounts/00000000-0000-4000-8000-00000000a009' with method 'DELETE'
    Then  I expect status code is 204

    Examples:
      | caller            | entity        | path                                                      |
      | rls-ou-manager    | Company B     | organizational-units/00000000-0000-4000-8000-00000000000b |
      | rls-group-manager | IT Department | groups/00000000-0000-4000-8000-000000009002               |
      | rls-groups-admin  | IT Department | groups/00000000-0000-4000-8000-000000009002               |

  Scenario: 303 - Should let rls-administrators-manager grant, list and remove a global role of user8
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-administrators-manager&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'token' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.token}}'

    When  I request '{{env.E2E_API_URL}}/accounts/00000000-0000-4000-8000-00000000a009' with method 'GET'
    Then  I expect status code is 404

    # Removes the role left by a failed run: 204 or 404
    When  I request '{{env.E2E_API_URL}}/accounts/00000000-0000-4000-8000-00000000a009/global-roles/ROLES_AUDITOR' with method 'DELETE'
    And   I request '{{env.E2E_API_URL}}/accounts/00000000-0000-4000-8000-00000000a009/global-roles/ROLES_AUDITOR' with method 'POST'
    Then  I expect status code is 201

    When  I request '{{env.E2E_API_URL}}/accounts/00000000-0000-4000-8000-00000000a009/global-roles' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '1'
    And   I expect '{{response.body.content[0].role}}' is 'ROLES_AUDITOR'
    And   I expect '{{response.body.content[0].lastname}}' is 'user8_ln'

    When  I request '{{env.E2E_API_URL}}/accounts/00000000-0000-4000-8000-00000000a009/global-roles/ROLES_AUDITOR' with method 'DELETE'
    Then  I expect status code is 204

  Scenario Outline: 304 - Should return 404 when <caller> names user8 manager of IT Department
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=<caller>&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'token' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.token}}'
    And   I set http header 'Content-Type' with 'application/json'

    When  I request '{{env.E2E_API_URL}}/groups/00000000-0000-4000-8000-000000009002/managers' with method 'POST' with body:
      """
      { "accountId": "00000000-0000-4000-8000-00000000a009" }
      """
    Then  I expect status code is 404
    And   I expect '{{response.body.errorKey}}' is 'error.account.not_found'

    Examples:
      | caller             |
      | rls-groups-auditor |

  Scenario: 305 - Should return 404 when rls-group-manager names an account that does not exist manager of IT Department
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-group-manager&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'token' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.token}}'
    And   I set http header 'Content-Type' with 'application/json'

    When  I request '{{env.E2E_API_URL}}/groups/00000000-0000-4000-8000-000000009002/managers' with method 'POST' with body:
      """
      { "accountId": "00000000-0000-4000-8000-00000000ffff" }
      """
    Then  I expect status code is 404
    And   I expect '{{response.body.errorKey}}' is 'error.account.not_found'

  Scenario Outline: 306 - Should return 404 when <caller> reaches the avatar, the organizational units or the groups of user8
    # Searching accounts lets these callers name user8, not read or change it.
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=<caller>&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'token' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.token}}'

    When  I request '{{env.E2E_API_URL}}/avatars/accounts/00000000-0000-4000-8000-00000000a009' with method 'DELETE'
    Then  I expect status code is 404

    When  I request '{{env.E2E_API_URL}}/accounts/00000000-0000-4000-8000-00000000a009/organizational-units' with method 'GET'
    Then  I expect status code is 404

    When  I request '{{env.E2E_API_URL}}/accounts/00000000-0000-4000-8000-00000000a009/groups' with method 'GET'
    Then  I expect status code is 404

    Examples:
      | caller                     |
      | rls-ou-manager             |
      | rls-group-manager          |
      | rls-application-manager    |
      | rls-administrators-manager |

  Scenario: 307 - Should let rls-accounts-auditor list the global roles of an account it reads without searching accounts
    # The existence check keeps the accounts that row-level security lets the caller read, even when they may not
    # search accounts. The policies of global_roles then show them only their own roles.
    Given I set http header 'Authorization' with '{{ env.E2E_AUTH_TOKEN }}'
    And   I set http header 'Content-Type' with 'application/x-www-form-urlencoded'
    When  I request '{{env.E2E_AUTH_URL}}/oauth2/token' with method 'POST' with body:
      """
      grant_type=password&username=rls-accounts-auditor&password=password&scope=openid email profile roles
      """
    Then  I expect status code is 200
    And   I store 'token' as '{{response.body.access_token}}' in context
    And   I set http header 'Authorization' with 'Bearer {{ctx.token}}'

    When  I request '{{env.E2E_API_URL}}/accounts/search?term=rls-applications-admin' with method 'GET'
    Then  I expect status code is 403

    When  I request '{{env.E2E_API_URL}}/accounts/00000000-0000-4000-8000-00000000c009/global-roles' with method 'GET'
    Then  I expect status code is 200
    And   I expect '{{response.body.totalElements}}' is '0'
