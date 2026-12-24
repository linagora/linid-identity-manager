# LinID Identity Manager API

## Description

The **LINID Identity Manager API** provides management of user accounts, applications, roles, and organizational units within a company.
It is part of the **LinID** monorepo and serves as the central service for access control and authorization management for internal applications.

This API allows you to:

- Manage **user accounts**: create, update, activate, suspend, or delete accounts.
- Handle **applications**: register applications, manage their roles, and configure authentication types.
- Organize **organizational units (OUs)**: structure users and applications by departments or teams.
- Enforce **roles and permissions** within applications.

---

## Prerequisites

- Java 25+
- Maven 3.8+ (or use the included `./mvnw` wrapper)
- PostgreSQL 15+

---

## Build & Run

### Build

```bash
./mvnw clean package
```

### Run tests

```bash
./mvnw clean verify
```

### Run locally

```bash
./mvnw spring-boot:run
```

> All required environment variables must be set before running. See [Environment Variables](#environment-variables).

### Run the JAR

```bash
java -jar target/linid-identity-manager-api-0.1.0.jar
```

---

## API Documentation

When Swagger is enabled (`SWAGGER_ENABLED=true`), the full API documentation is available at:

```
https://localhost:8443/swagger-ui/index.html
```

---

## Security

The API uses **OAuth2 JWT** as a resource server (Spring Security). All endpoints except health, actuator, and Swagger are secured.

Authentication is configured via:

- `AUTH_ISSUER_URI`: OIDC issuer URI
- `AUTH_JWK_SET_URI`: JSON Web Key Set URI
- `AUTH_AUDIENCE`: expected `aud` claim of the access tokens, i.e. the audience declared for the API at the OIDC provider (not the client ID)
- `AUTH_JWT_EXPECTED_TYPE`: JOSE `typ` header required on access tokens (default `at+jwt`, compared case-insensitively); only change it if the OIDC provider issues another type. Leave the variable unset to use the default: an empty value is not the default and rejects every token

The `UserAuthenticationFilter` resolves the account whose `external_id` matches the `sub` claim of the JWT token and creates a `UserPrincipal` in the security context.
The `email` claim is never used to resolve the account: some OIDC providers let users change their own email address, whereas only the OIDC provider sets the subject.
The `external_id` is set when the account is created and cannot be changed afterwards through the API: `PUT /accounts/{id}` ignores it, since changing it would bind the account to another identity. A database administrator can still change it with SQL: see [Changing the External Identifier of an Account](../docs/configuration/authentication/oidc.md#-changing-the-external-identifier-of-an-account).
The subject is only as stable as the attribute the OIDC provider derives it from: see [Before a Real Deployment](../docs/configuration/authentication/oidc.md#-before-a-real-deployment).
When the token is valid but no account matches its `sub` claim, the API responds `401 Unauthorized` with a `WWW-Authenticate: Bearer` header, like any rejected bearer token, and logs a warning with the subject.

### SUPER_ADMIN

The SUPER_ADMIN is declared by configuration, never stored in the database: the account whose `external_id` (the `sub` claim of its tokens) equals `LINID_SUPER_ADMIN_SUB` has every right. The global roles, SUPER_ADMIN included, stay internal to the API and are not added to the tokens.

- The declared account must already exist, since a token matching no account gets a `401`.
- Each transaction run for this account sets `linid.is_super_admin` to `true` in its Row-Level Security (RLS) context, read by the `is_super_admin()` SQL function.
- At each startup, while the variable is set, the API logs a warning naming the declared `external_id`.
- To take the role away, for example once an administrators manager is named, remove the variable then restart the API: the account loses the role and the warning is no longer logged.

---

## Environment Variables

### Database

| Variable                  | Description                                                                                                                                                                                              | Required |
| ------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| `DATABASE_HOST`           | PostgreSQL host                                                                                                                                                                                          | Yes      |
| `DATABASE_PORT`           | PostgreSQL port                                                                                                                                                                                          | Yes      |
| `DATABASE_NAME`           | Database name                                                                                                                                                                                            | Yes      |
| `DATABASE_USER`           | Application database user, which must not be a superuser, own the tables or have the `BYPASSRLS` attribute, and must be a member of `linid_runtime_role` (see [Row-Level Security](#row-level-security)) | Yes      |
| `DATABASE_PASSWORD`       | Application database password                                                                                                                                                                            | Yes      |
| `DATABASE_ADMIN_USER`     | Admin user for Flyway migrations                                                                                                                                                                         | Yes      |
| `DATABASE_ADMIN_PASSWORD` | Admin password for Flyway migrations                                                                                                                                                                     | Yes      |

### Authentication

| Variable           | Description     | Required |
| ------------------ | --------------- | -------- |
| `AUTH_ISSUER_URI`  | OIDC issuer URI | Yes      |
| `AUTH_JWK_SET_URI` | JWK Set URI     | Yes      |
| `AUTH_AUDIENCE`    | Expected `aud`  | Yes      |
| `AUTH_JWT_EXPECTED_TYPE` | Required `typ` header (default `at+jwt`) | No |
| `LINID_SUPER_ADMIN_SUB` | `external_id` of the SUPER_ADMIN account, see [SUPER_ADMIN](#super_admin) | No |

### SSL

| Variable                  | Description                               | Required               |
| ------------------------- |-------------------------------------------|------------------------|
| `SSL_KEY_STORE`           | Path to keystore                          | Yes                    |
| `SSL_KEY_STORE_TYPE`      | Keystore type (`PKCS12` or `JKS`)         | No (default `PKCS12`)  |
| `SSL_KEY_PASSWORD`        | Password for private key and keystore     | Yes                    |
| `SSL_TRUSTSTORE_PATH`     | Path to truststore                        | Yes                    |
| `SSL_TRUSTSTORE_PASSWORD` | Truststore password                       | Yes                    |

### Sync API

The API calls `sync-api` with mutual TLS, presenting a client certificate to `sync-api` only. When `sync-api` does not
answer within the timeouts, it is considered unreachable and the API answers `503`.

| Variable                       | Description                                                           | Required   |
| ------------------------------ | --------------------------------------------------------------------- | ---------- |
| `SYNC_API_URL`                 | Base URL of `sync-api`                                                | Yes        |
| `SYNC_API_CLIENT_KEY_STORE`    | Path to the PKCS12 keystore of the client certificate                 | Yes        |
| `SYNC_API_CLIENT_KEY_PASSWORD` | Password for the client keystore and its key                          | Yes        |
| `SYNC_API_CONNECT_TIMEOUT`     | Maximum time to establish the connection to `sync-api`, as a duration | No (`5s`)  |
| `SYNC_API_READ_TIMEOUT`        | Maximum time to wait for the response of `sync-api`, as a duration    | No (`10s`) |

### Application

| Variable                         | Description                                  | Default                    |
| -------------------------------- | -------------------------------------------- | -------------------------- |
| `SWAGGER_ENABLED`                | Enable Swagger UI and API docs               | —                          |
| `LOGGING_LEVEL`                  | Root logging level                           | `INFO`                     |
| `I18N_EXTERNAL_PATH`             | Path to external i18n files                  | —                          |
| `I18N_MERGE_ORDER`               | i18n merge priority                          | `plugin,external,internal` |
| `PLUGIN_LOADER_PATH`             | Path to plugin JARs                          | —                          |
| `COPYRIGHT_MODE`                 | Copyright mode (`default`, `custom`, `none`) | `default`                  |
| `COPYRIGHT_CUSTOM`               | Custom copyright text                        | —                          |
| `EXTERNAL_CONFIGURATION`         | Path to external YAML config                 | —                          |
| `CLIENT_DATABASE_SCHEMA`         | Client Flyway schema                         | `public`                   |
| `CLIENT_DATABASE_MIGRATION_PATH` | Client Flyway migration path                 | —                          |

### OpenBao

The secrets can be read at startup from the KV engine of [OpenBao](https://openbao.org), or of HashiCorp Vault whose
API it shares, with Spring Cloud Vault. Each key of a secret is a property: a key named like a variable used as a
`${...}` placeholder in `application.yaml` (e.g. `DATABASE_PASSWORD`) replaces this variable, which can then be left
unset. Other keys are ignored, as are the `VAULT_*` variables and `EXTERNAL_CONFIGURATION`, read before
OpenBao. A variable that is set takes precedence over a key of the same name.

Two secrets are read: `<VAULT_KV_BACKEND>/<VAULT_APPLICATION_NAME>`, then `<VAULT_KV_BACKEND>/<VAULT_DEFAULT_CONTEXT>`
(`linid`), shared with `sync-api`. Any other `spring.cloud.vault.*` property can be set with its environment variable,
e.g. `SPRING_CLOUD_VAULT_APP_ROLE_ROLE_ID` and `SPRING_CLOUD_VAULT_APP_ROLE_SECRET_ID` for the `APPROLE` authentication,
or `SPRING_CLOUD_VAULT_SSL_TRUST_STORE` and `SPRING_CLOUD_VAULT_SSL_TRUST_STORE_PASSWORD` for an OpenBao certificate
signed by a private CA.

When OpenBao cannot be reached or refuses the access, the startup stops. A missing secret is ignored.

| Variable                 | Description                                                    | Default                |
| ------------------------ | -------------------------------------------------------------- | ---------------------- |
| `VAULT_ENABLED`          | Read the secrets from OpenBao                                  | `false`                |
| `VAULT_URI`              | URL of OpenBao                                                 | `https://openbao:8200` |
| `VAULT_AUTHENTICATION`   | Authentication method (`TOKEN`, `APPROLE`, `KUBERNETES`, ...)  | `TOKEN`                |
| `VAULT_TOKEN`            | Token, for the `TOKEN` authentication                          | —                      |
| `VAULT_APPLICATION_NAME` | Name of the secret of this application                         | `linid-api`            |
| `VAULT_KV_BACKEND`       | Mount path of the KV engine                                    | `secret`               |
| `VAULT_DEFAULT_CONTEXT`  | Name of the secret shared by both applications                 | `linid`                |

---

## Generate Certificates for HTTPS

The keystore and truststore are generated from the repository root, together with all
other development certificates:

```bash
task setup:certs:dev
```

This produces `src/main/resources/keystore.p12` (server certificate signed by the local
development CA) and `src/main/resources/truststore.jks` (trusting that CA).
See [docs/configuration/certificates](../docs/configuration/certificates.md) for details.

Set the keystore and truststore passwords in the corresponding environment variables.

---

## Database Migrations

The API uses **Flyway** for database migrations. Migration files are located in:

```
src/main/resources/db/migration/
```

Current migrations:

- `V1__init.sql` — pgcrypto extension, `update_timestamp()` trigger function
- `V2__create_table_audit.sql` — `linid_audit_trigger_role` role, `audit` table and `f_audit()` trigger function
- `V3__create_table_accounts.sql` — `accounts` table with indexes, triggers, and comments

### Audit

The trigger function `f_audit()` records every change of an audited table in the `audit` table. To audit a table,
create its trigger in the migration that creates the table:

```sql
GRANT SELECT ON group_accounts TO linid_audit_trigger_role;

CREATE TRIGGER tg_group_accounts_audit
    AFTER INSERT OR UPDATE OR DELETE
    ON group_accounts
    FOR EACH ROW
EXECUTE FUNCTION f_audit('group=grp_id', 'account=act_id');
```

The `payload` of each audit record holds:

- `row`: the changed row, or the deleted row for a `DELETE`
- `changed_by`: the account calling the API, read with `current_account_id()` from the RLS context of the transaction;
  for an `INSERT` or an `UPDATE` without any context (sync-api, SQL scripts), the account found in the `updated_by`
  column of the row, or in `created_by` when it is empty; `null` in the system context (OPA deployment scheduler) and
  for a `DELETE` without context, since the row only holds its last editor
- one entry per trigger argument `<key>=<column>`: the row referenced by the foreign key on `<column>`, without the
  columns listed after it with a `-` prefix, for instance `'application=app_id -script -configuration'`; `null` when
  `<column>` is empty, for instance the `group` and `application` entries of a manager of an organizational unit in
  the `managers` table. When this row is gone, because its deletion removed the changed row through an
  `ON DELETE CASCADE`, the entry of the `DELETE` record is its latest version recorded in `audit`, usually by its own
  `DELETE` record, without the excluded columns, or `null` when it has no audit record

The audited table needs a single-column UUID primary key, stored in `record_id`. `f_audit()` runs as
`linid_audit_trigger_role`, which reads the related rows: every audited table grants it `SELECT`, as does `audit`, and
its `BYPASSRLS` attribute keeps the RLS policies of the audited tables from hiding the author and the related rows. Its
search path is set to `public, pg_temp`, so that a temporary table named `audit` cannot receive the audit records. Only
`linid_audit_trigger_role`, its owner, can execute it, so that no database account can attach it to its own table to
write forged audit records. The migrations also revoke the `INSERT`, `UPDATE`, `DELETE` and `TRUNCATE` privileges on
`audit` that the default privileges of the database give to any role, such as `DATABASE_USER` or a group role it belongs
to, except `linid_audit_trigger_role` and the owner of the table: do not grant them again, for instance with a
`GRANT ... ON ALL TABLES` run after the migrations. The account running the migrations must be a superuser, to give
`BYPASSRLS` to `linid_audit_trigger_role` and to create the audit triggers.

### Row-Level Security

PostgreSQL Row-Level Security (RLS) restricts the rows each caller reads and writes. `DATABASE_USER` must not be a
superuser, own the tables or have the `BYPASSRLS` attribute, otherwise every policy is ignored: it must therefore differ
from `DATABASE_ADMIN_USER`, which creates the tables and so owns them. The account of `sync-api` in the database
(`LINID_DATABASE_USER`) has `BYPASSRLS`, since it computes the rights of every account.

The policies read the RLS context of the transaction (`current_account_id()`, `is_super_admin()` and the
`linid.super_admin_sub` variable), and these `SECURITY DEFINER` helper functions, which read the rows the caller may
not see:

- `has_global_role(VARIADIC TEXT[])`: whether the caller holds one of the given global roles
- `holds_administrator_role(UUID)`: whether an account is protected, i.e. is the declared SUPER_ADMIN or holds
  `ADMINISTRATORS_MANAGER` or a `*_ADMIN` global role; auditors are not protected
- `administrator_accounts()`: the protected accounts, which `accounts_view` reads once per query to fill
  `has_administrator_role`, instead of calling `holds_administrator_role(UUID)` on each row
- `managed_organizational_units()`: the organizational units managed by the caller, with their descendants
- `managed_groups()`: the groups managed by the caller, directly or through a managed organizational unit, with their
  descendants
- `managed_applications()`: the applications managed by the caller
- `updates_every_account()`: whether every account is in the update scope of the caller, protection apart, i.e. the
  caller is the SUPER_ADMIN or an accounts administrator
- `managed_accounts()`: the accounts attached to the organizational units managed by the caller, with their
  descendants, which are in their update scope, protection apart; with `updates_every_account()`, the update policies
  of the accounts and `accounts_view` read it, the view setting `has_administrator_role` to NULL outside this scope
- `applications_with_accounts()`: the applications on which an account has computed rights, without exposing these
  rights
- `computed_right_application(UUID, UUID)`: the code and name of the application of a computed right, and whether the
  right is outdated, which `account_application_rights_view` reads for each computed right, so that the RLS of the
  applications does not hide the application of a right the caller reads, and nobody reads the payloads of the accounts;
  it answers only when `reads_account_rights(UUID)` is true for the account or `reads_application_rights(UUID)` for the
  application
- `computed_right_accounts(UUID)`: the identity (external identifier, first name, last name, email) and the lifecycle
  status of each account with computed rights on an application, and whether these rights are outdated, which
  `application_account_rights_view` reads once per query for its application, so that the RLS of the accounts does not
  hide the account of a right the caller reads; it answers only when `reads_application_rights(UUID)` is true for the
  application, and exposes nothing else about the accounts

`DATABASE_USER` must be a member of `linid_runtime_role`, which the migrations create when it does not exist: these
functions and `parents_of_managed_groups()` revoke `EXECUTE` from `PUBLIC` and grant it to this role only, so that no
other database account reads through them what the policies hide. So do `search_accounts(TEXT)`,
`account_exists(UUID)` and `account_identity(UUID)`, which the API calls to read the identity of the accounts that the
RLS hides, described [below](#accounts-named-by-administrators-and-managers). The first two answer only when
`can_search_accounts()` is true, i.e. when the caller names other accounts: the SUPER_ADMIN, the administrators manager,
an accounts, organizational units, groups or applications administrator, or a manager of an organizational unit, a group
or an application; no database account runs it directly. `account_identity(UUID)` answers only for an account holding a
global role or managing a resource.

`V38__create_policies_accounts.sql` enables RLS on the account tables, with one policy per command. Whatever a policy
does not allow is denied, and a table with RLS returns no row when no context is set:

| Caller                                                                           | Read                        | Create            | Update                                    | Delete        |
| -------------------------------------------------------------------------------- | --------------------------- | ----------------- | ----------------------------------------- | ------------- |
| SUPER_ADMIN                                                                      | All                         | All               | All                                       | All           |
| `ACCOUNTS_ADMIN`                                                                 | All                         | All               | Not protected                             | Not protected |
| `ACCOUNTS_AUDITOR`, `ORGANIZATIONAL_UNITS_ADMIN`, `ORGANIZATIONAL_UNITS_AUDITOR` | All                         | -                 | -                                         | -             |
| Manager of an organizational unit                                                | Attached to a managed unit  | -                 | Attached to a managed unit, not protected | -             |
| `GROUPS_ADMIN`, `GROUPS_AUDITOR`                                                 | Attached to a group         | -                 | -                                         | -             |
| Manager of a group                                                               | Attached to a managed group | -                 | -                                         | -             |
| Any user                                                                         | Own account                 | -                 | -                                         | -             |

- `accounts` follows this table. One attachment to a managed organizational unit is enough, whatever the other
  attachments of the account, and detaching the account takes the right away.
- The organizational unit and the functional role of a new account are optional. When an organizational unit is given,
  the API creates the account with its attachment to the unit. A functional role given without organizational unit
  answers `400 Bad Request`.
- The lifecycle of an account, in the `lifecycles` table, follows the rights of the account, as described
  [below](#lifecycles).
- `account_payloads` has no policy: only `sync-api` reads and writes it.
- Recomputing the rights of an account (`POST /accounts/{id}/recompute-rights`) requires the right to update it: the
  API locks the account for update before calling `sync-api`, and answers `403 Forbidden` to a caller who can only
  read it.

`V40__create_policies_organizational_units.sql` enables RLS on the organizational unit tables, with one policy per
command:

| Caller                                                   | Read `organizational_units`                       | Create, delete | Update, change the status | Attach accounts | Name managers |
| -------------------------------------------------------- | ------------------------------------------------- | -------------- | ------------------------- | --------------- | ------------- |
| SUPER_ADMIN                                              | All                                               | All            | All                       | All             | All           |
| `ORGANIZATIONAL_UNITS_ADMIN`                             | All                                               | All            | -                         | -               | All           |
| `ORGANIZATIONAL_UNITS_AUDITOR`                           | All                                               | -              | -                         | -               | -             |
| Manager of an organizational unit                        | Managed units                                     | -              | Managed units             | Managed units   | Managed units |
| `ACCOUNTS_ADMIN`                                         | Units holding accounts                            | -              | -                         | All             | -             |
| `ACCOUNTS_AUDITOR`                                       | Units holding accounts                            | -              | -                         | -               | -             |
| `ROLES_ADMIN`, `ROLES_AUDITOR`                           | Units giving a functional role to an account      | -              | -                         | -               | -             |
| `GROUPS_ADMIN`, `GROUPS_AUDITOR`, manager of a group     | Units of the groups they can read                 | -              | -                         | -               | -             |
| Any user                                                 | Units they belong to                              | -              | -                         | -               | -             |

- A managed unit is a unit the caller manages, or one of its descendants.
- An OU administrator does not update a unit, change its status or attach accounts to it through this global role, but
  can name themselves manager of the unit, or of one of its ancestors, to get these rights.
- The lifecycle of a unit, in the `lifecycles` table, follows the rights of the unit, as described
  [below](#lifecycles).
- `organizational_unit_relations`, which holds the hierarchy, is read like its child unit and changed only by the
  SUPER_ADMIN and the OU administrators. The closure functions of the hierarchy are `SECURITY DEFINER`, so that the
  paths are computed from every relation, whatever the caller can read.
- `organizational_unit_closures`, which decides the scope of the managers, is read by every user and written only by
  these closure functions: its single policy is a `SELECT` policy.
- `organizational_unit_paths` holds the `hierarchyPaths` of every unit, precomputed by `SECURITY DEFINER` triggers
  when a unit is created or a relation is added or removed, instead of walking up the relations on every read of
  `organizational_units_view`. Like the closures, it is read by every user and written only by these triggers.
- `organizational_unit_accounts` is read by the OU, accounts and roles administrators and auditors, by the managers of
  the unit and by the attached account. The roles administrators and auditors read it so that `roles_view.deletable`
  counts every account holding a role. The SUPER_ADMIN, the accounts administrators and the managers of the unit attach
  an account to it, so that an accounts administrator creates an account in any unit; only the SUPER_ADMIN and the
  managers of the unit change or remove the attachment.
- The managers of a unit, in the `managers` table, are read by the OU administrators and auditors, by the managers of
  the unit and by the manager themselves. A manager can remove themselves, and the last manager of a unit can be
  removed. `V42__create_policies_managers.sql` enables RLS on `managers`, with one policy per command that combines the
  rights of the organizational units, groups and applications.

#### Lifecycles

The lifecycles of the accounts and of the organizational units are stored in one table, `lifecycles`: each row belongs
to exactly one account (`act_id`) or one organizational unit (`oun_id`), and is deleted with it.
`V41__create_policies_lifecycles.sql` enables RLS on `lifecycles`, with one policy per command that combines the rights
of the accounts and of the organizational units:

- The lifecycle of an account is read like the account. It is created and updated (suspension, deactivation,
  reactivation, activation) like the account is updated, and deleted like the account: only the SUPER_ADMIN changes the
  lifecycle of a protected account.
- The lifecycle of a unit is read like the unit, and updated (suspension, reactivation) by the SUPER_ADMIN and the
  managers of the unit. Its initial lifecycle is created by the `SECURITY DEFINER` trigger
  `f_init_organizational_unit_lifecycle()`, so that an OU administrator creates a unit with its lifecycle.

`V43__create_policies_groups.sql` enables RLS on the group tables, with one policy per command:

| Caller                               | Read `groups`                              | Create                     | Update, change members and managers | Delete                     |
| ------------------------------------ | ------------------------------------------ | -------------------------- | ----------------------------------- | -------------------------- |
| SUPER_ADMIN, `GROUPS_ADMIN`          | All                                        | All                        | All                                 | All                        |
| `GROUPS_AUDITOR`                     | All                                        | -                          | -                                   | -                          |
| Manager of an organizational unit    | Groups of managed units, and their parents | In managed units           | Groups of managed units             | Groups of managed units    |
| Manager of a group                   | Managed groups, and their parents          | Children of managed groups | Managed groups                      | Children of managed groups |
| `ACCOUNTS_ADMIN`, `ACCOUNTS_AUDITOR` | Groups holding accounts                    | -                          | -                                   | -                          |
| Any user                             | Groups they belong to                      | -                          | -                                   | -                          |

- A managed group is a group the caller manages, or a group of a managed unit, or one of their descendants. A group
  manager therefore deletes the children of the groups they manage, but not these groups themselves.
- A groups administrator has every right on every group, and does not need to name themselves manager, unlike the OU
  and applications administrators. They create or move a group only in an organizational unit they read, that is a
  unit already holding a group.
- A manager reads the parent of each group they manage, through the `SECURITY DEFINER` function
  `parents_of_managed_groups()`, without changing it: the API checks that the caller reads the parent of the group it
  updates.
- Only the SUPER_ADMIN, the groups administrators and the OU managers change the organizational unit or the parent of
  a group. An OU manager moves a group of a unit they manage, or under a group of such a unit, such as a subgroup
  without unit, to a unit or under a group they manage, without leaving their scope; a group manager updates the
  groups they manage but does not move them: the trigger `tg_groups_check_move` rejects the other moves, and the API
  answers `403 Forbidden`. Deleting a parent group or an organizational unit still sets `parent_id` or `oun_id` of its
  groups to `NULL`.
- A manager creates a group in a unit they manage, under a group they manage, or both, and the API answers
  `403 Forbidden` otherwise: a group manager creates subgroups of the groups they manage, without organizational unit
  unless they also manage it.
- The closure functions of the group hierarchy are `SECURITY DEFINER`, so that the paths are computed from every group,
  whatever the caller can read. `group_closures`, which decides the scope of the managers, is read by every user and
  written only by these functions: its single policy is a `SELECT` policy.
- A group only references an organizational unit and a parent that its author can read, whatever the policies allow:
  the API answers `404 Not Found` otherwise.
- `group_accounts` is read by the groups and accounts administrators and auditors, by the managers of the group and by
  the member. The managers of a group, in `managers`, are read by the groups administrators and auditors, by the
  managers of the group and by the manager themselves. A manager can remove themselves, and the last manager of a group
  can be removed.

`V44__create_policies_roles.sql` enables RLS on `roles`, with one policy per command:

| Caller                                                                                                           | Read                     | Create, update, delete |
| ---------------------------------------------------------------------------------------------------------------- | ------------------------ | ---------------------- |
| SUPER_ADMIN, `ROLES_ADMIN`                                                                                       | All                      | All                    |
| `ROLES_AUDITOR`, `ORGANIZATIONAL_UNITS_ADMIN`, `ORGANIZATIONAL_UNITS_AUDITOR`, manager of an organizational unit | All                      | -                      |
| `ACCOUNTS_ADMIN`, `ACCOUNTS_AUDITOR`                                                                             | Roles held by an account | -                      |
| Any user                                                                                                         | Roles they hold          | -                      |

The foreign key of `organizational_unit_accounts` still refuses to delete a role held by an account, whatever the
caller can read: the API answers `400 Bad Request`, with the key `error.role.in_use`.

`V45__create_policies_applications.sql` enables RLS on the application tables, with one policy per command:

| Caller                               | Read `applications`                                  | Create, delete | Update               | Rules, application roles | Managers             |
| ------------------------------------ | ---------------------------------------------------- | -------------- | -------------------- | ------------------------ | -------------------- |
| SUPER_ADMIN                          | All                                                  | All            | All                  | All                      | All                  |
| `APPLICATIONS_ADMIN`                 | All                                                  | All            | All                  | Read                     | All                  |
| `APPLICATIONS_AUDITOR`               | All                                                  | -              | -                    | Read                     | Read                 |
| Manager of an application            | Managed applications                                 | -              | Managed applications | Managed applications     | Managed applications |
| `ACCOUNTS_ADMIN`, `ACCOUNTS_AUDITOR` | Applications on which an account has computed rights | -              | -                    | -                        | -                    |
| Any user                             | Applications on which they have computed rights      | -              | -                    | -                        | Own rows             |

- Only the SUPER_ADMIN and the managers of an application manage its rules and its application roles: the
  applications administrator creates, updates and deletes the applications and names their managers, but only reads
  their rules and roles. They can name themselves manager of an application to manage its rules and roles.
- `computed_rights` is written only by `sync-api`, which has the `BYPASSRLS` attribute. The computed rights of an
  account are read by the account itself, the SUPER_ADMIN, the accounts administrators and auditors and the managers of
  an organizational unit the account is attached to, or of one of its ancestors (`managed_accounts()`); those on an
  application by the SUPER_ADMIN, the applications administrators and auditors and the managers of the application
  (`managed_applications()`), whatever the other global roles. `GET /accounts/{id}/applications` returns them from the
  account side, through `account_application_rights_view`, and `GET /applications/{id}/accounts` from the application
  side, through `application_account_rights_view`, never with the claims: a manager edits the claims template, which
  could otherwise render the payload of any account. `reads_account_rights(UUID)` and
  `reads_application_rights(UUID)` tell the API whether the caller reads the computed rights from the side of the route,
  so that a caller who reads the account or the application but not these rights, such as a manager of one of the groups
  of the account, or an accounts administrator on an application, gets `404` as for an account or an application they
  cannot read.
- Deleting an application still deletes its rules, application roles, managers and computed rights. The OPA deployment
  scheduler reads the pending applications in a system context.
- Deploying an application (`POST /applications/{id}/deploy`) and recomputing its rights
  (`POST /applications/{id}/recompute-rights`) require the right to update it: the API locks the application for
  update before publishing its policy on OPA or calling `sync-api`, and answers `403 Forbidden` to a caller who can
  only read it.

`V46__create_policies_global_roles.sql` enables RLS on `global_roles`, with one policy per command:

| Caller                   | Read      | Grant, revoke | Update |
| ------------------------ | --------- | ------------- | ------ |
| SUPER_ADMIN              | All       | All           | All    |
| `ADMINISTRATORS_MANAGER` | All       | All           | -      |
| Any user                 | Own roles | -             | -      |

`has_global_role()` and `holds_administrator_role()` are `SECURITY DEFINER`: the other policies keep reading every
global role, whatever the caller can read. An administrators manager grants and revokes the roles of any account, even
one that the accounts policies hide from them (see [below](#accounts-named-by-administrators-and-managers)).

A row that the caller cannot read answers `404 Not Found`, but for the existence checks and the views below. An update
or a deletion that a policy forbids matches no row: the API answers `403 Forbidden`, with the key `error.access.denied`.
A creation that a policy rejects fails in the database for lack of privilege: the API answers `403 Forbidden` too, with
the same key.

#### Accounts named by administrators and managers

RLS filters rows, not columns. So that the callers for whom `can_search_accounts()` is true can find any account to
attach it or name it manager, without reading the rest of the account:

- `GET /accounts/search?term=...` calls `search_accounts()`, and returns a page (`page`, `size`, at most 50) of the
  `id`, `firstname`, `lastname` and `email` of the accounts, among all of them, whose first name, last name or email
  contains the term, case ignored and matched literally (`%` and `_` are not wildcards), sorted by last name, first
  name, then email, whatever the `sort` asked. Without term, or with an empty term or only spaces, it returns every
  account, so that a list can be scrolled page by page. A term holds 2 to 100 characters once trimmed, otherwise the
  API answers `400 Bad Request` with the key `error.account.search.term_length`, and no control character, even at its
  ends, otherwise with the key `error.account.search.term_control_character`. The roles administrators, the auditors
  and the users without role get `403 Forbidden`, decided from their permissions (those of `GET /me/permissions`)
  before any search.
- Attaching an account to an organizational unit or a group, naming it manager of an organizational unit, a group or
  an application, and granting, listing or removing its global roles check that the account exists with
  `account_exists()` when the RLS hides it from the caller. These callers then reach any account; the others still
  get `404 Not Found` for an account they cannot read.
- `global_roles_view` and `managers_view` read the first name, last name and email of the account through
  `account_identity()`, which returns them only for an account that holds a global role or manages an organizational
  unit, a group or an application. An applications auditor thus lists the managers of an application with their
  names. The `created_by` and `updated_by` names of these views still follow the RLS: they are empty for an account
  the caller cannot read.
