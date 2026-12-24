# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.14.0] - 2026-12-24

### Added

#### Backend

- Added the **hierarchy paths of the organizational units** (`hierarchyPaths`) to `GET /organizational-units` and
  `GET /organizational-units/{id}`: each path lists the identifiers of its ancestors from the top-most ancestor (a unit
  without parent, normally the root) down to its parent.
- Added the **computed rights of an account**: `GET /accounts/{id}/applications` lists, page by page, the applications
  `sync-api` computed rights for, with the access, the application roles, the date of the computation and whether it is
  outdated (the payload, the script or the claims template changed since), filtered on `allow`, `name`, `code` and
  `outdated` and sorted on `name` (default), `code`, `allow` or `computedAt`, but never the claims. The account itself,
  the SUPER_ADMIN, the accounts administrators and auditors and the managers of the account read them, any other caller
  gets `404`. The `computed_rights_select` policy is extended to these callers, and `account_application_rights_view`
  reads the application and the payload through the `computed_right_application(UUID, UUID)` function.
- Added the **computed rights on an application**: `GET /applications/{id}/accounts` lists, page by page, the accounts
  `sync-api` computed rights for on the application, with their identity and status, the access, the application roles,
  the date of the computation and whether it is outdated, filtered on `allow`, `status`, `outdated`, `role` (any of the
  given roles) and `search` (external identifier, first name, last name or email), and sorted on `lastname` (default),
  `firstname`, `externalId`, `email`, `allow` or `computedAt`, but never the claims. The SUPER_ADMIN, the applications
  administrators and auditors and the managers of the application read them, the identity of the accounts they cannot
  read included, through the `computed_right_accounts(UUID)` function; any other caller gets `404`. The
  `computed_rights_select` policy is extended to these callers.
- Added the **first parent** (`parentId`) of an organizational unit to the response of `GET /organizational-units` and
  `GET /organizational-units/{id}`: the first of its `parents`, sorted by name, or `null` for the root.
- Added the **status of a recomputation of the rights**: `GET /accounts/{id}/recompute-rights` and
  `GET /applications/{id}/recompute-rights` answer `{ "running": true }` from the request of a recomputation to the end
  of its job, on any `sync-api` instance, which exposes the same endpoints.
- Added the **scopes** of the applications: a list of standard OpenID Connect scopes (`openid`, `profile`, `email`,
  `address`, `phone`), stored in that order, set when an application is created or updated. Every application holds
  `openid`, the `LINID` application included: it is the default on creation, and the API adds it when a request omits
  it. Changing the scopes computes the claims of the application again.
- Added the **claims of the scopes** to the claims computed by `sync-api`: each scope adds its standard claims,
  rendered from the templates of the new `sync-data.job.scopes` property (defaults in `application.yaml`, each one
  overridable in the file of `EXTERNAL_CONFIGURATION`) and checked against OpenID Connect Core 1.0, then the specific
  claims template of the application overrides them. A claim rendered as `null` or as an empty string is left out.
  `sync-api` no longer starts when a template of the scopes breaks these rules. A change of these templates only
  applies to the claims computed afterwards.

#### Frontend

- Added the **tree of the organizational units** below the table of the Organizational units page, with a search that
  keeps the ancestors of the matching units. A click on a unit opens its page. A unit with several parents is shown
  once, under the first one.
- Added the **Applications card** to the account page, also on the profile of the connected user: the applications the
  account is allowed on, with the access, the application roles, the date of the computation and whether the rights are
  outdated.
- Added the **Accounts card** to the application page, for the applications administrators and auditors and the managers
  of the application: the accounts allowed on the application, with their identity and status, the access, the
  application roles, the date of the computation and whether the rights are outdated; the name of an account opens its
  page for its owner and the accounts administrators and auditors.
- The **recompute buttons** of the account and application pages wait for the end of the recomputation, then reload
  these cards.
- Added the **standard OIDC scopes** to the creation form of the applications, and an **Application scopes** section to
  their details page, showing the standard OIDC scopes and the specific scopes (the specific claims template), with a
  button editing both. `openid`, always added by the API, is not offered among the scopes to check.
- Added a **pattern validation on the external identifier** of the account creation form: only printable ASCII
  characters (without accents), up to 255, are accepted.

#### Documentation

- Described the endpoints of the computed rights, their row-level security and the `outdated` flag in
  `docs/advanced/sync-api.md` and `api/README.md`, and their components in the C3 diagram of the API.
- Described the endpoints of the status of the recomputations in `docs/advanced/sync-api.md` and `sync-api/README.md`,
  with their relay in the C2 and C3 diagrams, and the cards of the computed rights in `docs/usage/overview.md` and
  `docs/configuration/ui/access-control.md`.

### Changed

#### Backend

- Changed the **migrations** of the database in place, as before 1.0.0: the views of the computed rights are inserted
  as V34 and V35, the following migrations are renumbered, and V17, V32 and the policies of the applications are
  edited. V4, V21 and V40 are edited to precompute the hierarchy paths of the organizational units in the new table
  `organizational_unit_paths`, which `init_sync_api_linid_user.sql` grants to sync-api. A database created by an
  earlier version fails the Flyway validation and must be recreated.
- Changed the **database connections of `linid-api`** to run with `jit=off`: PostgreSQL compiled the plans of the views
  under row-level security on every query, which took about 500 ms (about 1 s for `GET /organizational-units`) for
  queries running in about 15 ms.
- Changed the **storage of the lifecycles**: the `account_status` and `organizational_unit_status` tables are replaced
  by a single `lifecycles` table, whose rows belong to exactly one account or one organizational unit and are deleted
  with it, with its own Row-Level Security policies (`V41__create_policies_lifecycles.sql`). The existing migrations
  were renumbered: existing development and E2E databases must be recreated.
- Changed the **lifecycle endpoints**, now handled by a single `LifecycleController`:
  `PUT /accounts/{id}/lifecycle/{suspend,reactivate,deactivate,activate,schedule-activation}` and
  `PUT /organizational-units/{id}/lifecycle/{suspend,reactivate}` replace `PUT /accounts/{id}/status/*` and
  `PUT /organizational-units/{id}/status/*`. They answer the lifecycle, without the computed status, instead of the
  account or the organizational unit. The reactivation of an organizational unit with a `validityEnd` gets
  `400 Bad Request`.
- Made the **claims template** of the applications optional: an absent or blank one is stored as `{}`, and an update
  without it keeps the stored one, as an update without `scopes` keeps the stored scopes. It now holds the specific
  claims only, added after the claims of the scopes.
- Computed `claims_template_checksum` from the scopes and the claims template, so that a change of the scopes also
  makes the computed rights of the application outdated. The migrations `V10`, `V13`, `V17`, `V23`, `V32`, `V34` and
  `V35` are edited in place: the existing dev and e2e databases must be recreated.
- Added `firstname` and `lastname` to the payload `mapping` of the dev and e2e `sync-api` configurations, read by the
  default template of the `profile` scope: a deployment with its own `mapping` must add them for `profile` to give the
  names of the accounts.

#### Frontend

- Moved the **claims template** of the applications from the creation form and the edit form of the profile panel to
  the **Application scopes** section of the details page. The `claims` section of `ApplicationCreationPage.json` and
  `ApplicationDetailsPage.json` is renamed `scopes`, with its translations (`formSections.claims`, `sections.claims`)
  and design keys (`form-section-claims`, `sections.claims`): an override of the former keys no longer applies.
- Moved the **lifecycle** of the account and organizational unit details pages to the `LifecyclePanel` of LinPulsar:
  its banners, info texts, dropdowns, dialogs and requests are configured by the `props` of a `LinPulsar/LifecyclePanel`
  zone, its translations by the `LifecyclePanel` key of the details pages, and its design by the `lifecycle-panel`
  namespace of the new `design/lifecycle.json` file, shared by both pages. Its actions are now shown only to the users
  who edit the account, or who manage the organizational unit: read-only users no longer see them.
- Changed the **notifications of the lifecycle actions**: a refused action shows the generic error of the
  `LifecyclePanel` instead of the message of the API, the success of a scheduled account action no longer shows its
  date, and the deactivation warning banner says "today" instead of "in 0 days".
- Moved the **Recompute rights** button of the account details page from the
  `moduleAccountDetailsPage.account-lifecycle-panel.actions` zone to the
  `moduleAccountDetailsPage.lifecycle-panel.lifecycle-buttons-card.append` zone, and its design from the
  `moduleAccountDetailsPage.lifecycle-actions` namespace to the
  `moduleAccountDetailsPage.lifecycle-panel.lifecycle-buttons-card` namespace of `design/account-details.json`: a
  module configuration adding a component to the former zone must use the new one, and an overridden
  `account-details.json` must move the design of the button.
- Replaced the **lifecycle translations** of the account and organizational unit details pages (`AccountLifecyclePanel`,
  `OrganizationalUnitLifecyclePanel`, the `*Banner`, `*InfoText`, `*Actions` and `*Dialog` keys) by the
  `LifecyclePanel` key of `moduleAccountDetailsPage` and `moduleOrganizationalUnitDetailsPage`: an i18n override of the
  former keys no longer applies.
- Replaced the `account-deactivated-warning-banner` **CSS class** of the deactivation warning banner by
  `lifecycle-banners-card--deactivationWarning`, set by the `LifecyclePanel`: a custom `theme-style.css` styling the
  former class must use the new one.
- Changed the **organizational unit filter of the organizational units list** to keep the ticked organizational units
  instead of their children.
- Changed the **lifecycle actions** of the `LinPulsar/LifecyclePanel` zones of `AccountDetailsPage.json` and
  `OrganizationalUnitDetailsPage.json` to call the `PUT /accounts/{id}/lifecycle/*` and
  `PUT /organizational-units/{id}/lifecycle/*` endpoints: a module configuration overriding these actions must do the
  same.
- Upgraded `@linagora/lin-pulsar-core` to **0.1.19** and the `linagora/lin-pulsar` image to **v0.4.12**.
- Changed the **advanced search of the lists**, brought by this upgrade, to keep one chip per filter: searching again on
  the same filter adds the values to its chip for a list or a tree, and replaces its value for a text, a number or a
  date.

#### Documentation

- Described the scopes of the applications, the claims they add and the `sync-data.job.scopes` property in the claims,
  `sync-api` and configuration files documentation.

### Removed

#### Frontend

- Removed the `immediateActionDelay`, `accountLifecycleFields` and `organizationalUnitLifecycleFields` settings of
  `config.json`, replaced by the props of the `LinPulsar/LifecyclePanel` zones.
- Removed the `design/account-banner.json`, `design/organizational-unit-banner.json`, `design/account-info-text.json`
  and `design/organizational-unit-info-text.json` design files, replaced by `design/lifecycle.json`: a `config.json`
  still listing them fails to load the UI design, and it must list `design/lifecycle.json`.
- Removed the `AccountLifecyclePanel` and `OrganizationalUnitLifecyclePanel` local components, with their banners and
  info texts.

### Fixed

#### Security

- Rendered the **templates of `sync-api`** (payload `mapping`, specific claims templates of the applications and
  templates of the scopes) without nested interpretation: Jinja code held by a value, such as the name of an account,
  was rendered too, and could add or replace keys of the payload, such as the `external_id` the `sub` claim is usually
  rendered from.
- Fixed CVE-2026-150246 affecting the shadow-utils packages (`login`, `passwd` and `login.defs`), removed from the
  images of `linid-api` and `sync-api`, which do not use them.
- Fixed CVE-2026-118028 affecting Tomcat, upgraded to **11.0.30** in `linid-api` and `sync-api`.
- Fixed CVE-2026-59414 affecting Spring Boot, upgraded to **4.2.1**, with Spring Cloud **2026.0.1**, in `linid-api` and
  `sync-api`.
- Fixed the **privileges on the `audit` table**: the API database user could add, change or erase audit records through
  the default privileges of the database, which the migrations now revoke on this table. `V2__create_table_audit.sql`
  was changed in place: existing development and E2E databases must be recreated, as `flyway repair` would not apply
  this fix.

#### Backend

- Fixed the **audit of the rows deleted through an `ON DELETE CASCADE`**: the `DELETE` record of such a row kept `null`
  for the deleted related row, and now keeps it as it was before the deletion, read from the latest audit record of
  that row (`null` when it has none). `V2__create_table_audit.sql` was changed in place: existing development and E2E
  databases must be recreated, as `flyway repair` would not apply this fix.

#### Frontend

- Fixed the **advanced search of the lists**, through the `linagora/lin-pulsar` image `v0.4.12`: a search with an empty
  input no longer adds a filter, and the filters of a URL or a favorite holding several filters on the same field are
  now all applied, instead of the last one only.

## [0.13.0] - 2026-12-15

### Added

#### Backend

- Added the **reading of the secrets from OpenBao** (or HashiCorp Vault) at startup in `linid-api` and `sync-api`,
  through Spring Cloud Vault, disabled by default: each application reads its own secret and a secret shared by both,
  with the environment variables `VAULT_ENABLED`, `VAULT_URI`, `VAULT_AUTHENTICATION`, `VAULT_TOKEN`,
  `VAULT_APPLICATION_NAME`, `VAULT_KV_BACKEND` and `VAULT_DEFAULT_CONTEXT`.
- Added the **declaration of the SUPER_ADMIN through configuration** (`LINID_SUPER_ADMIN_SUB`): the account whose
  `external_id` equals this value is the SUPER_ADMIN, without anything written to the database, and the API logs a
  warning naming it at each startup while the variable is set.
- Added the **global roles** (`global_roles` table, audited in the `audit` table) and their endpoints
  (`GET /global-roles`, `GET /accounts/{accountId}/global-roles`, `POST /accounts/{accountId}/global-roles/{role}`,
  `DELETE /accounts/{accountId}/global-roles/{role}`). The Row-Level Security of the global roles restricts these
  endpoints. The lists sort the global roles as asked, then by last name, first name, email and identifier.
- Added the **managers of an organizational unit**, stored in the `managers` table, and the endpoints to list
  (`GET /organizational-units/{id}/managers`), add (`POST /organizational-units/{id}/managers`) and remove
  (`DELETE /organizational-units/{id}/managers/{accountId}`) a manager. A manager does not need to be attached to the
  organizational unit, can remove themselves, and the last manager can be removed. Deleting an organizational unit or an
  account removes its managers. The Row-Level Security of the organizational units restricts these endpoints.
- Added the **managers of an application**, stored in the `managers` table, and the endpoints to list
  (`GET /applications/{id}/managers`), add (`POST /applications/{id}/managers`) and remove
  (`DELETE /applications/{id}/managers/{accountId}`) a manager. A manager can remove themselves, and the last manager
  can be removed. Deleting an application or an account removes its managers. The Row-Level Security of the
  applications restricts these endpoints.
- Added the **managers of a group**, stored in the `managers` table, and the endpoints to list
  (`GET /groups/{id}/managers`), add (`POST /groups/{id}/managers`) and remove
  (`DELETE /groups/{id}/managers/{accountId}`) a manager. A manager does not need to be a member of the group, can
  remove themselves, and the last manager can be removed. Deleting a group or an account removes its managers. A manager
  of an organizational unit, or of one of its parent units, who creates a group in this unit (`POST /groups`) becomes a
  manager of the new group. The Row-Level Security of the groups restricts these endpoints.
- Added the **`managers` table**, shared by the managers of the organizational units, groups and applications: each row
  references exactly one managed resource through its own foreign key (`oun_id`, `grp_id` or `app_id`), and the
  database generates `resource_type` and `resource_id` from it. Its changes are audited in the `audit` table, and the
  `managers_view` SQL view gives the identity of each manager. The managers endpoints of the three resources return
  the managed resource as `resourceType` (`ORGANIZATIONAL_UNIT`, `GROUP` or `APPLICATION`) and `resourceId`.
- Added the **Row-Level Security (RLS) context of each transaction**: the API sets the `linid.account_id`,
  `linid.is_super_admin` and `linid.super_admin_sub` variables, local to the transaction so they never leak to the next
  request using the same connection, for the authenticated account, or a full-access context for the operations not
  bound to a user (resolution of the account at authentication, read of the root organizational unit, OPA deployment
  scheduler). The `current_account_id()` and `is_super_admin()` SQL functions read the first two.
- Added the **permissions of the current user**: the `account_permissions_view` SQL view, one row per permission of an
  account (its global roles, and the organizational units, groups and applications it manages, including the child
  units of a managed unit, the child groups of a managed group and the groups of the managed units with their child
  groups, each once), and the endpoint `GET /me/permissions`, which returns the `accountId` of the caller, the
  `superAdmin` flag, read from `LINID_SUPER_ADMIN_SUB`, and the `globalRoles`, `organizationalUnitIds`, `groupIds` and
  `applicationIds` of the caller only, without pagination. It is open to every authenticated user, and a user without
  any role gets empty lists.
- Added the **search of the accounts** for the callers who name accounts: the endpoint `GET /accounts/search?term=...`
  returns a page of the `id`, `firstname`, `lastname` and `email` of the accounts, among all of them, whose first name,
  last name or email contains the term (2 to 100 characters once trimmed, case ignored), or of every account without
  term, sorted by last name, first name, then email. It is open to the SUPER_ADMIN, the administrators manager, the
  accounts, organizational units, groups and applications administrators and any manager of an organizational unit, a
  group or an application; the roles administrators, the auditors and the users without role get `403 Forbidden`. A
  term holding a control character gets `400 Bad Request`.
- Added the **organizational units and the administrator role of the accounts** to the endpoints returning accounts
  (`GET /accounts`, `GET /accounts/{id}`, `PUT /accounts/{id}` and the lifecycle endpoints
  `PUT /accounts/{id}/status/{suspend,deactivate,reactivate,activate,schedule-activation}`): `organizationalUnitIds`,
  the identifiers of the organizational units of the account, and `hasAdministratorRole`, `true` when the account is
  the SUPER_ADMIN, an administrators manager or the administrator of a domain, which only the SUPER_ADMIN may change.
  `hasAdministratorRole` is given only to the users who could update the account, protection apart: the SUPER_ADMIN,
  the accounts administrators and the managers of one of its organizational units; it is `null` for the others, such
  as the auditors.

#### Frontend

- Added the **Administrations tab**: it lists the global roles held by the accounts, with the translated label of each
  role and a badge coloured by the category of the role, explained by a legend above the list, filters on the role, the
  last name and the email, and lets the user grant a role to any account, found with an account picker based on
  `GET /accounts/search`, and revoke it after a confirmation. The role filter, its chip and the grant dialog list the
  roles by their label. The legend and the labels of the role chip need the `linagora/lin-pulsar` image `v0.4.3`.
- Added the **access control of the interface**: each user sees only the tabs, pages and actions that their permissions
  allow, loaded from `GET /me/permissions` after the login and reloaded before each change of page. The module
  configurations carry `acl` rules calling the ACL functions of LinId (`ui/src/acl/rules.ts`). Auditors get read-only
  pages, the Administrations tab is shown to the SUPER_ADMIN and the administrators manager only, the rules and roles of
  an application are managed by its managers only, and the edit form of an account is shown to the accounts
  administrator and the managers of one of its organizational units, except on an account holding an administrator role.
  A user given no other tab gets the accounts tab, listing only their own account. After the login, the user lands on
  the first tab they can access, or on their own account when the configuration gives them none; opening a refused
  page redirects to this landing page, and opening an object out of scope too, with the message
  `notFoundOrAccessDenied`. The attach dialogs of the organizational units and the groups list every account through
  `GET /accounts/search`, so that their managers and the groups administrators can attach an account they cannot read.
  The lifecycle actions are not restricted yet.
- Added a **Managers card** to the organizational unit, group and application details pages, to list, add and remove
  their managers. A manager can remove themselves, and the last manager can be removed. The add and remove buttons are
  only shown to the SUPER_ADMIN, the administrator of the domain (`ORGANIZATIONAL_UNITS_ADMIN`, `GROUPS_ADMIN` or
  `APPLICATIONS_ADMIN`) and the managers of the object: the other users who can read the managers, such as the
  auditors, see the card without them. Its account picker is based on `GET /accounts/search`: it lists every account,
  with its last name, first name and email only, even those the user cannot read in the Accounts tab.
- Added the **ACL file**: the ACL functions called by the `acl` rules of the module configurations are loaded at
  startup from `/acl.js`, a JavaScript file served with the SPA, or from the path set in the new `aclFile` entry of
  `config.json`, resolved against the root of the application. A deployment changes the access control of the interface
  by mounting its own file at `/app/spa/acl.js`, without rebuilding the image or restarting the server: the change
  applies on the next page load. A `config.json` without `aclFile` loads the file of the image and behaves as before.

#### Documentation

- Added the **access control of the interface** to the UI configuration documentation
  (`docs/configuration/ui/access-control.md`), and what each test login of the development and E2E environments sees
  in the interface (`docker/init-db/README.md`).
- Added the **ACL file** to the access control documentation (`docs/configuration/ui/access-control.md`): replacing the
  file, its format and its security, and the `Cache-Control` of the JavaScript files to the UI server configuration
  (`docs/configuration/ui/server-config.md`).

### Changed

#### Backend

- Changed the **audit of the database**: the 14 `*_audit` tables and their trigger functions are replaced by a single
  `audit` table, filled by the generic trigger function `f_audit()`. A table is audited when the migration that creates
  it also creates its trigger, whose arguments name the related rows to keep in the payload (for instance
  `'account=act_id'`). The payload holds the changed row under `row`, the author under `changed_by` and one entry per
  related row. The author is the account calling the API, read with `current_account_id()`: a deletion is now credited
  to the account deleting the row, not to the last one that updated it. Without any context, the author of an insert
  or an update is the account in the `updated_by` (or `created_by`) column of the row, and a deletion has no author. A
  change in the system context (OPA deployment scheduler) has no author either.
- Changed the migrations of the **SQL views** to create every view with `CREATE OR REPLACE VIEW`.
- Changed the **claims template of the `LINID` application** to produce the `sub` (the `external_id` of the account)
  and `email` claims.
- Changed the **group hierarchy** to be stored in the `group_closures` closure table, maintained by triggers on
  `groups` when a group is created, moved or deleted. The database now rejects any parent closing a cycle of any
  length, and `group_ancestors_view` reads this table instead of a recursive query. Each statement creating, moving
  or deleting groups first takes a transaction-level advisory lock, so that concurrent changes of the hierarchy run
  one at a time, without deadlocking, and can neither close a cycle nor leave wrong paths.
- Changed the **loading of the root organizational unit** to happen at startup instead of on first use: the API now
  refuses to start when the root organizational unit is missing, instead of answering `500 Internal Server Error` when
  an organizational unit is updated or deleted.
- Changed the **access to the accounts** to be restricted by Row-Level Security on `accounts`, `account_status` and
  `account_payloads`, according to the global roles of the caller and the organizational units and groups they
  manage, as described in `api/README.md`. In the development, demo and E2E environments, `admin` now holds every
  global role, and the E2E environment declares `superadmin` as the SUPER_ADMIN.
- Changed the **answer to an update or a deletion that matches no row**, because a Row-Level Security policy forbids
  it to the caller or a concurrent request changed or deleted the row: the API now answers `403 Forbidden`, with the
  key `error.access.denied`, instead of `500 Internal Server Error`. A creation that a Row-Level Security policy
  rejects, such as an account created by a caller who may not create accounts, now gets the same answer.
- Changed the **recomputation of the rights of an account** to require the right to update the account: a caller who
  cannot read the account now gets `404 Not Found`, the others `403 Forbidden`.
- Changed the **access to the organizational units** to be restricted by Row-Level Security on `organizational_units`,
  `organizational_unit_status`, `organizational_unit_relations`, `organizational_unit_accounts`,
  `organizational_unit_closures` and the `managers` of the organizational units, according to the global roles of the
  caller and the organizational units and groups they manage, as described in `api/README.md`. In the development,
  demo and E2E environments, `admin` now also manages the root organizational unit.
- Changed the **access to the groups** to be restricted by Row-Level Security on `groups`, `group_accounts`,
  `group_closures` and the `managers` of the groups, according to the global roles of the caller and the organizational
  units and groups they manage, as described in `api/README.md`. A manager also reads the parent of each group they
  manage, without changing it, so that they can update a group whose parent they do not manage. Only the OU managers
  move a group, inside their scope: a group manager updates the groups they manage without moving them.
- Changed the **access to the functional roles** to be restricted by Row-Level Security on `roles`, according to the
  global roles of the caller and the organizational units they manage, as described in `api/README.md`.
- Changed the **access to the applications** to be restricted by Row-Level Security on `applications`,
  `application_rules`, `application_roles`, the `managers` of the applications and `computed_rights`, according to the
  global roles of the caller and the applications they manage, as described in `api/README.md`. Only the SUPER_ADMIN and
  the managers of an application now manage its rules and its application roles. In the development and E2E
  environments, `admin` now also manages the seeded applications. Deploying an application and recomputing its rights
  now require the right to update it.
- Changed the **access to the global roles** to be restricted by Row-Level Security on `global_roles`: only the
  SUPER_ADMIN and the administrators managers grant and revoke them, and any other user reads only their own.
- Changed the **creation of an account** (`POST /accounts`): the `organizationalUnit` and `roleId` fields are now
  optional. The account is attached to the organizational unit, with the functional role, only when an organizational
  unit is given; a functional role without organizational unit answers `400 Bad Request`, with the key
  `error.account.creation.role_without_organizational_unit`.
- Changed the **existence check of the account** that is attached to an organizational unit or a group, named manager,
  or whose global roles are granted, listed or revoked: the callers who may search accounts now reach an account that
  Row-Level Security hides from them, instead of getting `404 Not Found`, such as a group manager attaching an account
  outside their groups or the administrators manager granting a global role.
- Changed the **global roles and managers views** to read the first name, last name and email of the account through
  the `account_identity()` SQL function, so that a caller who cannot read the account, such as an applications auditor
  listing the managers of an application, still gets them, instead of not getting the row at all.

#### Frontend

- Upgraded `@linagora/lin-pulsar-core` to `0.1.17` and the `linagora/lin-pulsar` image to `v0.4.1`, which bring the
  ACL of the pages and components. A details page whose entity is not found (`404`) or refused (`403`) now redirects to
  the landing page with a message, instead of going back.
- Changed the **actions column of the tables**: it is shown only when one of the rows has an action, such as the see
  button or an edit button, instead of staying empty. The roles tab has none for the users who cannot edit the roles,
  and the accounts tab of an OU manager has none when none of the listed accounts can be opened.
- Moved the **ACL functions of LinId** from `ui/src/acl/rules.ts`, built into the image, to `ui/public/acl.js`, a module
  that imports nothing, type-checked with `// @ts-check`.
- The **UI server** sends the JavaScript files (`.js`, `.mjs`) served outside `/assets/`, such as `/acl.js`, with the
  `Cache-Control` of `index.html` (`cache.html`), so that the browser does not keep an old version of a replaced file,
  and answers `404` instead of `index.html` when one of them is missing. The fingerprinted `remoteEntry-<hash>.js` gets
  the `Cache-Control` of the assets (`cache.assets`).
- Changed the **theme of the interface**, in the Twake identity: a deep navy to Twake blue gradient header with pill
  tabs and translucent version and profile pills, white rounded cards lifted by soft shadows, tables with muted
  uppercase headers and tinted hovered rows, a floating search field, softer lifecycle buttons without capitals and
  tinted role badges. The palette of `themeVariables` is harmonized (slate secondary, violet accent, navy dark, emerald
  positive, coral negative, amber warning, cyan info) in `ui/public/config.json` and in the e2e and demo configurations,
  and `theme-style.css` now starts with `--lid-*` design tokens to adapt the theme per deployment.

### Removed

#### Backend

- Removed the `Administrator` application role of the `LINID` application, replaced by the global roles.
- Removed the **application of a group**: the `app_id` column of `groups`, the `applicationId` and `applicationName`
  fields of the groups and of the groups of an account in the API, and the reading of the groups linked to their
  applications by the managers of these applications.

#### Frontend

- Removed the application of a group from the group pages: the selector of the creation and edit forms, the column of
  the groups list and the card of the details page.
- Removed the organizational unit and functional role selectors from the account creation page: the account is
  attached to an organizational unit afterwards.

### Fixed

#### Security

- Restricted the **`SECURITY DEFINER` functions of the Row-Level Security policies** (`has_global_role()`,
  `holds_administrator_role()`, `managed_organizational_units()`, `managed_groups()`, `parents_of_managed_groups()`,
  `managed_applications()` and `applications_with_accounts()`) to the new `linid_runtime_role` role, created by the
  migrations when it does not exist, so that no other database account reads through them what the policies hide. The
  API database account (`DATABASE_USER`) must be granted this role; the development, demo and E2E environments grant it
  to `linid_user`. The existing migrations were changed: existing development and E2E databases must be recreated.
- Restricted the **connections to the `linid` database** of the development and E2E environments to the LinID
  accounts: `init_db.sql` revokes `CONNECT` from `PUBLIC`, a second barrier besides the migrations, which already
  revoke `EXECUTE` from `PUBLIC` on the `SECURITY DEFINER` functions, such as `search_accounts()`, that read the
  identity of the accounts. The demo database has no other account.
- Resolved the authenticated account from the **`sub` claim** of the access token, matched against
  `accounts.external_id`, instead of the `email` claim, which could be changed to impersonate another account. The
  `sub` claim issued by the OIDC provider must equal the `external_id` of the account, otherwise its requests get
  `401 Unauthorized`.
- Made the **external identifier** of an account read-only once the account is created: `PUT /accounts/{id}` ignores
  `externalId` and the account edit dialog no longer shows it, since an account administrator could otherwise bind an
  account to the subject of another one and act with its rights. A database administrator can still fix a wrong
  `external_id` with an SQL `UPDATE`, described in `docs/configuration/authentication/oidc.md`.
- Fixed CVE-2026-97044, CVE-2026-97047, CVE-2026-97048, CVE-2026-97049 and CVE-2026-97053 affecting the Go standard
  library of `pebble`, removed from the images of `linid-api` and `sync-api`, which do not use it.

#### Backend

- Renamed the PostgreSQL role **`audit_trigger_role` to `linid_audit_trigger_role`**: PostgreSQL roles are global to
  the cluster, so a role of another application with the same name was taken for the LinID one and given the audit
  functions and `BYPASSRLS`. The existing migrations were changed: existing development and E2E databases must be
  recreated.
- Fixed the **deletion of an organizational unit relation**, which left in `organizational_unit_closures` the paths
  from the former ancestors to the child and its descendants: they are now rebuilt from
  `organizational_unit_relations`, keeping the paths still reached through another parent.
- Refused to delete a functional role still held by an account, instead of silently removing it from that account.
- Fixed the **concurrent changes of the organizational unit hierarchy**, which could close a cycle, or leave missing or
  stale paths in `organizational_unit_closures`: each statement inserting or deleting relations, or deleting
  organizational units, now first takes a transaction-level advisory lock, so that these changes run one at a time,
  without deadlocking.
- Fixed the **update of an account with an email already used** by an account that the caller cannot read, or taken by
  a concurrent request after the check: the API now answers `400 Bad Request`, with the key
  `error.account.email_already_used`, instead of `500 Internal Server Error`.
- Fixed the **creation and update of an organizational unit with a name and a type already used** by an
  organizational unit that the caller cannot read, or taken by a concurrent request after the check: the API now
  answers `400 Bad Request`, with the key `error.organizational.unit.already_exists`, instead of
  `500 Internal Server Error`.
- Fixed the **creation of a group with a code already used** by a group that the caller cannot read, or taken by a
  concurrent request after the check: the API now answers `400 Bad Request`, with the key
  `error.group.code.already_exists`, instead of `500 Internal Server Error`.
- Fixed the **creation and update of an application with a code already used** by an application that the caller
  cannot read, or taken by a concurrent request after the check: the API now answers `400 Bad Request`, with the key
  `error.application.code.already_exists`, instead of `500 Internal Server Error`.

#### Frontend

- Fixed the **colours of the e2e and demo pages**: their configurations kept the default colours instead of those of
  the design, and lacked its `background` and `background-search-bar` theme variables.
- Fixed the **renaming of a smart-filter favorite**, which replaced its saved filter with the current search, or
  emptied it when no filter was active and hid the favorite: renaming now only changes its name. Renaming a favorite to
  its current name is allowed, and a name made only of spaces is refused when creating or renaming a favorite, with the
  new `validation.pattern` message of the `CreateFavoriteDialog` and `RenameFavoriteDialog` name fields. Added the
  missing `CreateFavoriteDialog.duplicateName` message. Brought by the `linagora/lin-pulsar` image `v0.4.2`.

## [0.12.3] - 2026-12-07

### Fixed

#### Backend

- The first Flyway migration (`V1__init.sql`) **no longer fails when the `audit_trigger_role` role already exists**,
  for instance when it is created beforehand by the database administrator: it creates the role only when it is
  missing, as the migration of the accounts audit already did. It also grants `CREATE` on the `public` schema to this
  role, required to make it the owner of the audit functions on PostgreSQL 15 and later.
- Since the checksum of `V1__init.sql` changes, a database already migrated by a previous version must be repaired
  with `flyway repair` before starting this version.

#### Documentation

- Listed the **PostgreSQL roles needed by the LinId database** (`DATABASE_ADMIN_USER`, `DATABASE_USER` and
  `audit_trigger_role`) in the prerequisites, with the two ways of creating `audit_trigger_role`: by the Flyway
  migrations or beforehand.
- Stated that `DATABASE_ADMIN_USER` of LinId backend **must be a PostgreSQL superuser**.

## [0.12.2] - 2026-12-02

### Fixed

#### Security

- Fixed CVE-2026-140009 affecting `ws`, used by the UI server and by `@module-federation/dts-plugin`.

## [0.12.1] - 2026-12-01

### Changed

#### Frontend

- Upgraded `@linagora/lin-pulsar-core` to **0.1.13** and the dependencies of the UI and of the UI server, including
  Quasar 2.35.6, Vue 3.5.46, Vue Router 5.5, Vue I18n 11.4.23, Vite 8.3.8 and Vitest 5.1.
- The generic tables **no longer sort their rows by last update date** until a column is sorted
  (`@linagora/lin-pulsar-core` 0.1.12): the lists without a default order in the API, such as the applications list,
  are now displayed in the order returned by the database. The accounts list keeps this order through the
  `defaultSort` option of `AccountsPage.json`, available since lin-pulsar 0.3.14.
- Removed the `@module-federation/dts-plugin>undici` **override** of the UI: `@module-federation/dts-plugin` 2.9.4
  now depends on undici 7.30.1 itself, which keeps the fixes of the undici CVEs announced in 0.12.0.

## [0.12.0] - 2026-11-16

### Added

#### Backend

- Added the **avatar upload and deletion endpoints** (`POST /avatars/{entity}/{id}`, `DELETE /avatars/{entity}/{id}`)
  for accounts, applications, organizational units and groups, including:
  - Validation of the entity type, of the entity existence, of the file extension (`avatar.extension`) and of
    the file size (`AVATAR_MAX_SIZE`, in MB, through the Spring multipart limits).
  - Validation of the file content: the real type is detected from the bytes, and the image is re-encoded from
    its pixels only before being stored.
  - Storage under `{avatar.location}/{entity}/{id}.{avatar.extension}`, replacing any existing avatar through a
    temporary file, so a failed upload never leaves the entity without its previous image.
  - A `docker/avatars` directory shared between the API and Nginx, which serves it under `/avatars` without content
    sniffing and fully sandboxed, seeded with a default administrator avatar.
- Added a **claims template checksum** on applications (`applications.claims_template_checksum`), computed by the
  API when an application is created or its claims template is updated, so that template changes can be detected.
- Added the **sync-api** application, built with Spring Boot and Spring Batch to compute the rights of the accounts,
  with its `sync_api` database and the environment variables `DATABASE_*`, `SSL_*`, `SYNC_CRON`, `LOGGING_LEVEL` and
  `EXTERNAL_CONFIGURATION`.
- Added the **synchronization tables** `account_payloads` and `computed_rights`, with their audit tables, to store the
  payload of each account and the rights computed by `sync-api` for each account and application pair.
- Added the **mutual TLS between linid-api and sync-api**, with the environment variables `SYNC_API_*`,
  `SSL_CLIENT_TRUSTSTORE_*` and `SYNC_ALLOWED_CLIENT`.
- Added a **checksum service** to sync-api, computing the SHA-256 checksum of the account payloads with the same
  algorithm as the API, so that both applications return the same checksum for the same input.
- Added the **Spring Batch tables** of `sync-api`, created by its Flyway migrations with the environment variables
  `DATABASE_ADMIN_USER` and `DATABASE_ADMIN_PASSWORD`.
- Added the **connection of sync-api to the linid-api database**, with its own PostgreSQL account
  `sync_api_linid_user`, limited to reading the accounts and the applications and to writing the payloads and the
  computed rights, and a technical account recorded as the author of its writes, with the environment variables
  `LINID_DATABASE_*` and `SYNC_TECHNICAL_ACCOUNT_ID`.
- Added the **`account_computed_rights_view` view**, with one row per account and deployed application, read by
  `sync-api` to list the accounts whose payload is built and to select the account and application pairs whose rights
  must be computed, and the `SELECT` grant of `sync_api_linid_user` on it.
- Added an **OPA service** to sync-api, evaluating the policy of an application for an account with the account
  payload as the OPA input, configured by the environment variables `OPA_SERVER_URL`, `OPA_EVALUATION_PATH`,
  `OPA_CONNECT_TIMEOUT` and `OPA_READ_TIMEOUT`.
- Added the **selection of the account and application pairs to compute** to `sync-api`: the pairs whose
  `to_compute` is true, for the global job, for one account or for one application, read by windows of
  `SYNC_COMPUTE_CHUNK_SIZE` pairs (default `100`), each one starting after the last pair read.
- Added the **build of the account payloads** in `sync-api`, from the tables and views of the linid-api database
  listed in the `sync-data` section of its external configuration, now required (`EXTERNAL_CONFIGURATION`), and a
  Jinjava JSON template, with the **`account_payload_view` view**, gathering the organizational units and the groups of
  each account in sorted arrays, and the environment variable `SYNC_PAYLOAD_CHUNK_SIZE` (default `500`).
- Added the **writing of the account payloads** in `sync-api`: the payload of each account is written in
  `account_payloads` only when its checksum, computed on its JSON with sorted keys, changed, with the environment
  variables `SYNC_JDBC_BATCH_SIZE` (default `50`) and `SYNC_INSTANCE_ID` (default: the host name).
- Added the **computation of the rights and claims** of each account and application pair in `sync-api`: the `allow`
  and the `roles` returned by OPA, and the claims rendered from the claims template of the application with the
  `payload`, `allow` and `roles` variables, stored in `computed_rights` with the checksums used. A pair in error keeps
  its previous result and is computed again at the next cycle. No component reads them yet: they will be pushed to the
  LDAP in a later release.
- Added the **scheduled synchronization** in `sync-api`: at the time of the cron `SYNC_CRON` (default `0 0 2 * * *`, in
  UTC), the global job builds the payloads of all the accounts, then computes the rights of the pairs to compute, only
  when the payloads were built. Several instances can run at the same time: only one of them runs each cycle, a cycle
  never starts while the previous one is running, and two processings never write the same account at the same time.
  A failed cycle is not restarted: the next cycle computes everything again. `SYNC_LOCK_TIMEOUT` (default `30m`) limits
  the wait for the accounts locked by another processing.
- Added the **immediate recomputation of the rights of an account** with `POST /accounts/{id}/recompute-rights`, answering
  `202` at once: `sync-api` rebuilds the payload of the account, then computes its rights on the deployed applications
  whose pair changed, in the background, without calling OPA when nothing changed. `alreadyRunning` is `true` when a
  recomputation of the account is already running, on any instance, and no new one is started. An instance runs 8
  recomputations at a time and keeps 16 waiting: beyond them, the endpoint answers `503`.
- Added `GET /sync/cycle`, answering `running: true` while the daily synchronization cycle runs. Both endpoints answer
  `503` when `sync-api` cannot be reached or does not answer within `SYNC_API_CONNECT_TIMEOUT` (default `5s`) and
  `SYNC_API_READ_TIMEOUT` (default `10s`), and `502` when it answers with an error or an empty body.
- Added the **immediate recomputation of the rights of all the accounts on an application** with
  `POST /applications/{id}/recompute-rights`, answering `202` at once: `sync-api` rebuilds the payloads of all the
  accounts, then computes the rights on the application of the accounts whose pair changed, in the background, without
  calling OPA when nothing changed. `alreadyRunning` is `true` when a recomputation of the application is already
  running, on any instance, and no new one is started. The endpoint answers `400` when the application has no script or
  is not deployed, `404` when it is unknown, and `503` and `502` like `POST /accounts/{id}/recompute-rights`, with which
  it shares the limit of 8 recomputations running and 16 waiting per instance.
- Added the **Swagger documentation of sync-api**, enabled with the environment variable `SWAGGER_ENABLED`, required
  like in linid-api. It sits behind the mutual TLS, like the other endpoints of `sync-api`.

#### Frontend

- Added a **Recompute rights** button on the account details page: a confirmation dialog triggers
  `POST /accounts/{id}/recompute-rights` and shows a notification once the recomputation is requested.
- Added a **Recompute rights** button on the application details page: a confirmation dialog triggers
  `POST /applications/{id}/recompute-rights` and shows a notification once the recomputation is requested.
  The button is disabled while the application has no script or is not deployed.
- Added the **avatar image import** on the account, application, organizational unit and group details pages: the
  stored image is displayed instead of the generated avatar, and can be uploaded or deleted from the profile
  panel.
- Displayed the **claims template** of the application details page as an indented Jinja template, over the full
  width of the card.

### Changed

#### Frontend

- Moved the **Export script** button of the application details page from the profile panel to the rules card.
- Integrated the smart filter configuration that **manages how filter values are displayed** in the filter chips.
- Replaced `@linagora/linid-im-front-corelib` by **`@linagora/lin-pulsar-core`** and the `catalogUI` Module Federation
  remote by **`LinPulsar`** (served under `/lin-pulsar`).
- Renamed the `CATALOG_UI_UPSTREAM` environment variable of the UI server to **`LIN_PULSAR_UPSTREAM`**.
- Upgraded `@linagora/lin-pulsar-core` to **0.1.6** and the dependencies of the UI and of the UI server, including
  ESLint 10, Pinia 4, Quasar 2.35, Vue Router 5.4, Vite 8.3 and Vitest 5.
- Upgraded `@quasar/app-vite` to **3.10.3**: the Quasar wrappers are now imported from `#q-app` and the folder aliases
  (`src`, `boot`, `components`...) are declared in `quasar.config.ts`.
- Raised the minimum Node.js version to **22.22** and dropped Node.js 20, as required by `@quasar/app-vite` 3.

#### Documentation

- Stated that the **pre-configured LemonLDAP::NG** of the Docker environments is for development only, listed its
  hard-coded secrets and test accounts, and described what to replace and keep before a real deployment.
- Added the **sync-api page** (`docs/advanced/sync-api.md`), describing its synchronization cycle, its recomputations,
  its locks between instances, its deployment constraints and its alerts, which the README of `sync-api` now links to.

### Removed

#### Backend

- Removed the `payload` and `checksum` columns of the `accounts` table, moved to `account_payloads`.

#### Frontend

- Removed the unused `@quasar/quasar-app-extension-testing-unit-vitest`, `@testing-library/jest-dom` and
  `@testing-library/vue` dependencies.

### Fixed

#### Security

- Fixed CVE-2026-102554 affecting com.google.guava:guava, in sync-api.
- Fixed CVE-2026-89407 and CVE-2026-89425 affecting Jackson Core.
- Fixed CVE-2026-91776 and CVE-2026-91777 affecting Jackson Databind.
- Fixed CVE-2026-75140 affecting org.jsoup:jsoup, shaded in com.hubspot.jinjava:jinjava, in sync-api.
- Fixed CVE-2026-39244, CVE-2026-77301, CVE-2026-92000, CVE-2026-102282 and CVE-2026-114102 affecting adm-zip.
- Fixed CVE-2026-101898, CVE-2026-101901, CVE-2026-101903, CVE-2026-101905, CVE-2026-101906, CVE-2026-101907 and
  CVE-2026-101909 affecting axios.
- Fixed CVE-2026-111181 affecting body-parser.
- Fixed CVE-2026-110095, CVE-2026-110180, CVE-2026-110306 and CVE-2026-110725 affecting fast-uri, used by the UI server.
- Fixed CVE-2026-111755, CVE-2026-111756 and CVE-2026-116689 affecting follow-redirects.
- Fixed CVE-2025-61927, CVE-2026-33943, CVE-2026-34226, CVE-2026-115895 and CVE-2026-118660 affecting happy-dom.
- Fixed CVE-2026-118772 affecting joi, used by the UI server.
- Fixed CVE-2026-106102 and CVE-2026-106104 affecting Quasar.
- Fixed CVE-2026-106105, CVE-2026-106106 and CVE-2026-106107 affecting `@quasar/app-vite`.
- Fixed CVE-2026-93749 affecting source-map-js.
- Fixed CVE-2026-13697, CVE-2026-19534, CVE-2026-84961, CVE-2026-87018, CVE-2026-109383, CVE-2026-109829 and
  CVE-2026-109869 affecting undici, used by `@module-federation/dts-plugin`.
- Fixed CVE-2026-112942 affecting Vite.
- Fixed CVE-2026-118257 affecting vue-i18n, `@intlify/core-base` and `@intlify/shared`.
- Fixed GHSA-g2v6-rqmx-r4w6 affecting `@vue/server-renderer`.
- Fixed CVE-2026-109518 affecting apt and libapt-pkg7.0, in the sync-api image.

#### Frontend

- Enabled the **Export script** button of the application details page as soon as a rule is created, without
  reloading the page.

### Build

- Replaced the **linagora/linid-catalog-ui** Docker image by **linagora/lin-pulsar** in the demo and E2E environments.
- Update E2E-test-runner to version 2.2.0
- Added `sync-api` to the E2E environment and its database to the dev environment, built, tested and scanned it in the
  CI, and published the **linagora/linid-sync-api** Docker image.
- Generated the client certificate of linid-api in `task setup:certs`, mounted it in the E2E environment, and made the
  shared server certificate an end-entity certificate, so that it cannot sign a client certificate accepted by
  `sync-api`.
- Ran the CI jobs on the Linagora runner instead of the GitHub-hosted runners, the Node.js and Maven jobs in containers.
- Upgraded the **linagora/lin-pulsar** Docker image to version 0.3.6 in the demo and E2E environments.
- Seeded the **intranet**, **dev-platform** and **helpdesk** applications, with their roles, rules, claims templates
  and scripts, in the development and E2E databases.
- Routed the Maven Central downloads of the CI jobs and of the API and Sync API image builds through the Linagora
  Reposilite proxy, with read-only credentials passed as a BuildKit secret to the image builds.

## [0.11.4] - 2026-11-05

### Fixed

#### Security

- Fixed CVE-2026-118772 affecting joi, used by the UI server.
- Fixed CVE-2026-109518 affecting apt and libapt-pkg7.0, in the API image.

#### Frontend

- Added the **`contentSecurityPolicy` option** to `server-config.json` (the UI server config), set with the
  `CONTENT_SECURITY_POLICY` variable in the E2E and demo configurations.

## [0.11.3] - 2026-10-30

### Fixed

#### Security

- Fixed CVE-2026-75140 affecting org.jsoup:jsoup, shaded in com.hubspot.jinjava:jinjava.
- Fixed CVE-2026-109383, CVE-2026-109829, CVE-2026-109869 and CVE-2026-87018 affecting undici, used by the UI server.
- Fixed CVE-2026-102276, CVE-2026-102278, CVE-2026-13149, CVE-2026-14257 and CVE-2026-69152 affecting brace-expansion,
  shipped with npm in the UI image.
- Fixed CVE-2026-69192 affecting ip-address, shipped with npm in the UI image.
- Fixed CVE-2026-9496 affecting pacote, shipped with npm in the UI image.
- Fixed CVE-2026-33671 affecting picomatch, shipped with npm in the UI image.
- Fixed CVE-2026-48815 affecting sigstore, shipped with npm in the UI image.
- The CVEs affecting packages shipped with npm are fixed by **removing npm, corepack and yarn from the UI image**, which
  only needs node at runtime.

### Build

- Changed the **Security - Container** CI job to scan the API and UI images in parallel, each job building only the
  image it scans.

## [0.11.2] - 2026-10-28

### Fixed

#### Security

- Fixed CVE-2026-102554 affecting com.google.guava:guava.

## [0.11.1] - 2026-10-23

### Fixed

#### Frontend

- The SPA **no longer starts before the redirection to the login page**: when the user is not authenticated, the next
  boot files are no longer run and the application is no longer mounted while the browser leaves the page.

## [0.11.0] - 2026-10-20

### Added

#### Frontend

- Added the **OIDC authentication** to the UI server, following the Backend For Frontend pattern: the server handles
  the login, the logout and the refresh of the tokens with the SSO, keeps the tokens in a server-side session and sends
  the access token to the API. The browser only has a session cookie.
- Added the **UI server** to `task start:dev`, and its stop to `task stop:dev`.

### Changed

#### Frontend

- The SPA **delegates its authentication** to the UI server: the `oidc` section of `config.json` is removed, and the
  OIDC client declared in the SSO must use the `/auth/callback` redirect URI, the `/auth/logged-out` post logout
  redirect URI and allow the refresh tokens.

### Fixed

#### Security

- The **JWT tokens are no longer exposed to the browser**: the access, refresh and ID tokens stay in the server-side
  session of the UI server, so a script injected in the SPA can no longer read them.

## [0.10.1] - 2026-10-08

### Fixed

#### Security

- Fixed CVE-2026-89407 and CVE-2026-89425 affecting Jackson Core.
- Fixed CVE-2026-91776 and CVE-2026-91777 affecting Jackson Databind.
- Fixed CVE-2026-47884 and CVE-2026-47890 affecting Spring Framework.
- Fixed CVE-2026-49844 affecting Apache Log4j API.

## [0.10.0] - 2026-09-29

### Added

#### Backend

- Added **groups management API** (`/groups`), including:
  - Unique code, name, optional parent group, description, email and extra-parameters.
  - Optional relationships with an organizational unit and an application.
  - Groups audit table, SQL view and recursive ancestors view.
- Added **roles management API** (`/roles`), including:
  - Unique code, name, description and extra-parameters.
  - Roles audit table and SQL view.
- Added a **mandatory functional role** when creating an account (`POST /accounts`) or attaching one to an
  organizational unit (`POST /organizational-units/{id}/accounts`): the accounts of an organizational unit expose
  their role, and the roles endpoints expose the organizational units in which each role is held.
- Exposed the **audit information** of the relationship (`createdBy`, `updatedBy`, `insertDate`, `updateDate`) on the
  organizational units of an account (`GET /accounts/{id}/organizational-units`) and on the accounts of an
  organizational unit (`GET /organizational-units/{id}/accounts`).
- Exposed the **functional role** held by an account on each of its organizational units
  (`GET /accounts/{id}/organizational-units`), and allowed to change it through the relationship update
  (`PUT /organizational-units/{id}/accounts/{accountId}`).
- Exposed the **functional roles held** in each organizational unit (`roleNames`, filterable) and whether a role
  **can be deleted** (`deletable`); deleting a role held by an account is refused with a 400 error.
- Added the **accounts of a group**: a relationship table between groups and accounts with its audit table and SQL
  views, and the endpoints to list (`GET /groups/{id}/accounts`), attach (`POST /groups/{id}/accounts`) and detach
  (`DELETE /groups/{id}/accounts/{accountId}`) an account. Deleting a group or an account detaches it.
- Exposed the **groups of an account** (`GET /accounts/{id}/groups`), with the group code, name, parent group,
  organizational unit, application and the audit information of the relationship.

#### Frontend

- Added the **logout entry** of the user profile menu.
- Added the **functional role** column to the accounts table of the organizational unit details page, and a role
  selector to its attach dialog and to the account creation page.
- Added the **functional roles pages**: a list with text filters and an inline label and description editor, and a
  creation page (code, label, description).
- Added the **organizational units** column and filter to the roles list, and a **delete** action guarded by a
  confirmation and disabled while the role is held by an account.
- Added a **functional role** filter to the organizational units list, the role column to the organizational units
  table of the account details page, and the edition of the role held by an account from the accounts table of the
  organizational unit details page.
- Added the **groups list page** (`/groups`), with its navigation menu entry, its columns (code, label, parent
  group, description, organizational unit, application, email) and its search filters.
- Added the **group creation page** (`/groups/new`), with its required-field and code format validation and its
  parent group, organizational unit and application selectors.
- Added the **group details page** (`/groups/{id}`), displaying the group label, its parent group, email,
  description, organizational unit and application, its audit metadata, and an edit dialog reusing the creation
  form.
- Added the **accounts table** to the group details page, with the attach dialog picking an existing account and
  the detach action guarded by a confirmation.
- Added the read-only **groups table** to the account details page, listing the code, label and parent group of
  each group the account belongs to.

### Changed

#### Frontend

- Reordered the **navigation bar entries** to list the entities handled daily first (accounts, organizational units,
  groups), then the access configuration (roles, applications). The entries follow the order of the `modules` array
  of `config.json`, whose declarations were regrouped by entity.

### Fixed

#### Backend

- Defaulted `extraParameters` to an empty object on creation of accounts, organizational units, applications, groups and account relationships, instead of failing with a 500 error.
- Kept the stored `extraParameters` when an update payload omits it, on organizational units, applications, groups and account relationships.

#### Security

- Validated the **audience** and **type** of the access tokens received by the API (`AUTH_AUDIENCE`, `AUTH_JWT_EXPECTED_TYPE`).
- Returned **401 Unauthorized** when the access token is valid but no account matches it.
- Issued the SSO cookie with the **Secure** flag and stopped exposing the LemonLDAP portal over plain HTTP.

#### Frontend

- Made the **RP-initiated logout** work end to end through the LemonLDAP logout confirmation page.
- Paginated the **tables of the details pages** (organizational units of an account, accounts of an organizational
  unit, roles of an application) on the server side, instead of displaying only the first ten rows.

### Build

- Seeded a **group hierarchy** in the development and E2E databases, linked to the organizational unit tree.
- Served the **CA-signed development certificate** from the Quasar dev server.
- Fixed flaky E2E tests caused by shared state between front and API scenarios.
- Reformatted the E2E feature files with aligned step keywords for better readability.
- Seeded functional roles, held on the organizational unit accounts of the E2E and demo databases, and waited for
  the roles table before seeding the E2E one.
- Published Docker images for **linagora/linid-api** and **linagora/linid-ui**.
- Updated the deployment stack to use the published **linagora/linid-catalog-ui** Docker image instead of building it locally.

## [0.9.0] - 2026-09-08

### Added

#### Backend

- Added **account update API endpoint**.
- Added **organizational unit account relationship management**, including:
  - Attach account to organizational unit.
  - Detach account from organizational unit.
  - Update relationship metadata between accounts and organizational units.
- Added API endpoint to **list organizational units attached to an account**.
- Added support for **computed organizational unit status** in organizational unit views.
- Added optional **domain field** support for applications.
- Added support for **extraParameters** on configurable entities.
- Added support for **Apache Superset integration**, including dedicated backend services and controllers.
- Exposed organizational unit fields on accounts and parent fields on organizational units through the distinct value views.

#### Frontend

- Added complete **Account creation page** based on Generic Creation Page.
- Introduced **Entity Profile Panel** across multiple entities, providing:
  - Avatar display and generation.
  - Entity editing capabilities.
  - Consistent profile layout.
- Added **DiceBear avatar generation** for accounts, applications and organizational units.
- Added management of **account memberships in organizational units** directly from organizational unit details pages.
- Added display of **organizational unit relationships** from account pages.
- Added support for **parent organizational unit visualization**.
- Added support for loading additional UI zones through application configuration.
- Added **language switcher** in the user profile menu.
- Added support for **entity extra parameters** in UI components.
- Added **Apache Superset dashboard integration**.
- Displayed organizational units in the accounts list and parent organizational units in the organizational units list.

### Changed

#### Frontend

- Migrated **Account Details Page** to the Generic Details Page architecture.
- Migrated **Organizational Unit Details Page** to the Generic Details Page architecture.
- Migrated **Organizational Unit Creation Page** to the Generic Creation Page architecture.
- Replaced dedicated account and organizational unit pages with configuration-driven implementations.
- Added lifecycle components and configurable zones for account and organizational unit pages.
- Improved application details pages by integrating the Entity Profile Panel.
- Reworked date field rendering and formatting behavior.
- Split translations into multiple files to improve maintainability.
- Moved OIDC, theme, remotes, modules, and runtime configuration into `config.json`.
- Updated Row-Level Security (RLS) configuration to use Jinja templates for clause rendering.
- Restyled **design configurations** across all pages and dialogs for a more consistent user experience.
- Harmonized **i18n labels** across the application.
- Reordered **Application page sections** to improve content organization and usability.
- Removed the dedicated **Application Edition page**, replacing it with editing capabilities directly integrated into the **EntityProfilePanel**.
- Changed the **remote module lifecycle architecture** to bootstrap modules through `linidModuleFederation.init`.

### Fixed

#### Security

- Updated Tomcat to **11.0.25** to address critical vulnerabilities.
- Fixed vulnerabilities in PostgreSQL dependencies.
- Fixed vulnerabilities in Nginx Alpine images.
- Improved CI security validation workflows.

#### Frontend

- Fixed infinite OIDC redirect loops by clearing invalid user sessions on authentication failures.
- Fixed internationalization issues in organizational unit labels.
- Improved E2E test reliability and independence.

### Build

- Added dedicated CI jobs for security validation.
- Unified TLS handling by introducing a **single CA-signed certificate** shared across all services.
- Improved E2E environment configuration and test execution.
- Updated CoreLib and Community Plugins dependencies.
- Centralized database initialization and configuration management.

## [0.8.0] - 2026-08-05

### Added

#### Backend

- Introduced **Application management**, allowing applications to be created, viewed, updated, and deleted through dedicated API endpoints.
- Introduced **application rules management**, enabling CRUD operations for OPA-based authorization rules associated with applications.
- Added **OPA policy generation and deployment workflow**:
  - Generate Rego policies from application rules.
  - Automatically regenerate policies when application rules are modified.
  - Trigger policy deployment directly from an application.
- Added **application script export**, allowing generated OPA Rego policies to be exported as files.
- Added protection for the **LINID system application**, preventing unauthorized mutations of the system application and its administrator role.
- Introduced dedicated **application roles management**, supporting role creation, update, deletion, and association with applications.

#### Frontend

- Introduced a complete **Application management UI**, including:
  - Applications list page.
  - Application creation page.
  - Application edition page.
  - Application details page.
- Added **generic application creation page integration**, providing a reusable creation layout for application resources.
- Added **generic application edition page integration**, providing a reusable edition layout for application resources.
- Added **generic application details page integration**, providing a reusable details layout for application resources.
- Added **application roles management interface**:
  - Editable roles table.
  - Role creation, edition and deletion workflows.
- Added **application rules management interface**:
  - Editable rules list.
  - Reordering and enabling/disabling rules.
  - Rules creation, edition and deletion workflows.
- Added **application rules management interface** through a sortable list card.
- Added **OPA script export button** from application pages.

### Fixed

- Fixed CI security workflow issues and improved vulnerability handling (shai-hulud).

## [0.7.0] - 2026-07-21

### Added

- Introduced **Generic Resource Pages**, providing a configurable way to build resource home pages from runtime configuration.
- Added **Smart Filter component** support through community plugins, enabling advanced filtering capabilities on generic resource pages.
- Added support for **user preference management**, allowing UI preferences to be stored and retrieved dynamically.
- Added **child Organizational Unit creation** directly from the organizational unit details page.

### Changed

- Migrated the **Accounts home page** to the new Generic Page architecture.
- Migrated the **Organizational Units home page** to the new Generic Page architecture.
- Moved internationalization configuration into `config.json`, allowing runtime customization.
- Updated user preference handling to dynamically manage UI internationalization settings.
- Updated community plugins dependencies to include the latest generic page and smart filter capabilities.

### Fixed

- Fixed OIDC configuration issues.
- Fixed SSL certificate handling issues with Alpine-based images.
- Fixed health checks by replacing unavailable `wget` usage.

### Build

- Added dependency update automation with Dependabot targeting the appropriate branches.
- Updated frontend core library and community plugins versions.
- Added content hash versioning for generated assets.
- Improved environment variable handling for OIDC configuration.

## [0.6.0] - 2026-06-17

### Added

* Introduced full **Organizational Units (OU) management system**, including creation, viewing, and hierarchical tree navigation.
* Added **OU lifecycle management**, supporting suspension, reactivation, and detailed status tracking.
* Added **OU details page** with lifecycle dialogs and dedicated actions.
* Introduced **OU tree view** as the primary navigation model for organizational units.
* Added **account-to-OU association**, enabling accounts to be linked and filtered by organizational unit.
* Added ability to retrieve **accounts scoped to an organizational unit**.
* Introduced **account lifecycle reactivation flow**, requiring mandatory comments for reactivation.
* Added support for **configurable form fields**, including select-type fields driven by runtime configuration (`config.json`).
* Added startup warnings for missing **i18n loader paths**.
* Introduced environment-aware configuration improvements for UI and build system.

### Changed

* Refactored **UI architecture for Organizational Units**, moving from flat pages to a tree-driven model.
* Externalized multiple UI configuration layers for **accounts and OUs lifecycle pages**, improving modularity and maintainability.
* Unified and improved **status badge component**, shared across account and OU lifecycle states.
* Improved **internationalization structure**, including missing labels for tree and lifecycle UI components.
* Enhanced **accounts page behavior**, including OU-driven filtering and request cancellation on OU changes.
* Improved Docker and development tooling with better environment variable handling and service lifecycle management.
* Improved TaskFile and build scripts for more reliable container execution and configuration handling.

### Fixed

* Fixed account visibility when an **organizational unit is present in URL context**.
* Fixed UI inconsistencies in **account lifecycle dialogs and deactivated account banners**.
* Fixed incorrect API behavior around **OU updates and suspension status handling**.
* Fixed i18n issues including missing tree and lifecycle labels.
* Fixed cancellation of stale API requests when switching organizational units.
* Fixed edge cases in account reactivation flows (optional justification / reason handling alignment).
* Fixed UI layout issues in authentication callback page rendering.

### Build

* Improved Docker integration environment configuration.
* Enhanced TaskFile execution reliability (env handling, service shutdown, port configuration).
* Reduced container naming verbosity and cleaned up environment variables.
* Improved handling of secrets (passwords sourced from env files).

## [0.5.0] - 2026-06-02

### Added

- You can now create, view, and delete accounts directly through the application.
- The account list has been enhanced with pagination, allowing you to browse results more easily.
- Filtering options have been added to help you quickly find specific accounts.
- Input validation has been improved to reduce errors when managing accounts.
- Add account suspension management feature.
- Add account deactivation management feature.

### Fixed

- Fixed an issue that could prevent initial database migrations from running correctly, which might have blocked setup or updates in some cases.

## [0.4.0] - 2026-04-14

### Added

#### Backend

- Introduced a modular database migration strategy with Flyway, allowing separate migration flows for the core system
  and custom client-specific extensions

### Changed

- Restructured the project into a monorepo architecture
- Set up the API with full Spring Boot ecosystem integration (security, Swagger/OpenAPI, JPA, etc.)
- Migrated the frontend repository into a dedicated ui/ folder with improved plugin management

## [0.3.0] - 2026-03-18

### Added

#### Backend

- Add label support in DynamicListPlugin
- Introduce plugin for dynamic list validation and routing
- Introduce plugin for static list validation
- HttpProviderPlugin now uses JsonParsingTaskPlugin
- Extract JSON parsing into a dedicated plugin

#### Frontend - Core

- Forward attributes in ZoneRenderer
- Add multiple design definitions from Quasar
- Add Nunjucks integration for module federation
- Add unique field validation
- Ensure single plugin instance per zone ("register once" mechanism)
- Add composable for dialog management

#### Frontend - Import Module

- Complete import data module:
  - Load multiple CSV files
  - Interact with rows before import
  - Display imported rows
  - Clear errors and imported rows

#### UI Component Catalog

- Add field for dynamic list management
- Add field for static list management

### Removed

#### Backend

- Remove PATCH support in HttpProviderPlugin

### Fixed

#### Backend

- Fix error handling in dynamic routing
- Remove unnecessary result check in delete response
- Skip validation for null or empty values in DynamicListValidationPlugin
- Skip validation for null or empty values in ListValidationPlugin

#### UI Component Catalog

- Fix active navigation tab prefix handling

### Build

#### Backend

- Migrate to Spring Boot 4
- Replace libraries with lighter alternatives

## [0.2.0] - 2026-02-11

### Added

#### Backend

- Support for **dynamic entity attribute validation**.
- Improved validation capabilities for configurable attributes.
- Improved task execution engine.
- Enhanced provider management logic.

#### Frontend – Core

- Modular frontend architecture based on **Module Federation**.
- Shared Axios HTTP client across modules.
- Shared Vue Router instance.
- Pinia store setup.
- Express-based mock backend with filtering and pagination.
- Docker-based development environment.
- Global design configuration.
- Theme import system.
- CSS override mechanism for custom theming.
- Dynamic route management.
- Internationalization (i18n) setup with dynamic language loading.

#### Frontend – User Module

- Complete **User Management module**:
  - Users list page
  - User details page
  - User creation page
  - User edition page

- User creation and edition forms.
- Date picker field support.
- Advanced search integration.
- Integration into main navigation.

#### UI Component Catalog

- Introduction of reusable UI components:
  - AdvancedSearchCard
  - GenericEntityTable
  - EntityDetailsCard
  - InformationCard
  - ButtonsCard
  - BlurLoader

- Enhanced BaseLayout with header and navigation menu.
- Simple field validation support.
- Improved slot forwarding and configurability.

#### Testing & Quality

- End-to-end testing improvements (`data-cy` attributes).
- CI now fails on unit test failures.
- General stability improvements.

---

### Fixed

#### Backend

- Handle null configuration in TaskEngine.
- Rename provider resolution method for clarity.
- Improved error timestamp handling.
- Return 404 for non-existing i18n files.
- Added missing dependencies.

#### Frontend

- Routing configuration fixes.
- Dependency corrections (Module Federation, Vue, Quasar).
- Fixed translation key issues.
- Fixed loading state handling.
- Removed obsolete configuration fields.
- Improved Docker build reliability.

## [0.1.0] - 2025-12-09

### Added

- API support for managing entities in the system.
- Various back-end plugins for enhanced functionality:
  - **Route Management Plugin** – Handles API routing.
  - **Validation Plugins** – Ensure data integrity, including a regex-based validator.
  - **Provider Plugins** – Connect to different data sources, currently supporting an external API.
  - **Task Plugins** – Enable shared context management for background tasks.
  - **Authorization Plugin** – Manage user permissions and access control.
- Initial front-end setup, including a **component catalog** for modular UI development.
- End-to-end tests implemented to validate the entire platform.
- Comprehensive documentation created, both **global** and **per project**.

[0.1.0]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.1.0
[0.2.0]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.2.0
[0.3.0]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.3.0
[0.4.0]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.4.0
[0.5.0]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.5.0
[0.6.0]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.6.0
[0.7.0]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.7.0
[0.8.0]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.8.0
[0.9.0]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.9.0
[0.10.0]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.10.0
[0.10.1]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.10.1
[0.11.0]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.11.0
[0.11.1]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.11.1
[0.11.2]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.11.2
[0.11.3]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.11.3
[0.11.4]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.11.4
[0.12.0]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.12.0
[0.12.1]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.12.1
[0.12.2]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.12.2
[0.12.3]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.12.3
[0.13.0]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.13.0
[0.14.0]: https://github.com/linagora/linid-identity-manager/releases/tag/v0.14.0
