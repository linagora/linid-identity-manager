# Database Initialization

This directory contains the PostgreSQL initialization scripts used by the Docker environment.

The initialization process creates and configures the databases required by the different applications, then populates them with development and test data.

## Directory structure

```text
docker/init-db/
├── README.md
├── init_db.sql
├── init_data.sh
└── scripts/
    ├── init_linid.sql
    ├── init_sync_api_linid_user.sql
    ├── init_lemon.sql
    └── init_datalake.sql
```

## Database architecture

The initialization creates five dedicated PostgreSQL databases:

| Database   | Purpose                       | Application user |
| ---------- | ----------------------------- | ---------------- |
| `linid`    | LinID application data        | `linid_user`     |
| `lemon`    | LemonLDAP::NG data            | `lemon_user`     |
| `superset` | Apache Superset metadata      | `superset_user`  |
| `datalake` | Analytical and dashboard data | `datalake_user`  |
| `sync_api` | `sync-api` batch jobs         | `sync_api_user`  |

The databases are logically isolated from each other.

`sync-api` also connects to the `linid` database with its own account, `sync_api_linid_user`, limited to the tables it
reads and writes (see [`scripts/init_sync_api_linid_user.sql`](#scriptsinit_sync_api_linid_usersql)).

In particular, Superset metadata and business/analytical data are stored separately:

```text
                         PostgreSQL
                             │
          ┌──────────────────┼──────────────────┐
          │                  │                  │
       linid               lemon             superset
          │                  │                  │
       LinID          LemonLDAP::NG       Superset metadata
                                             │
                                             │ reads
                                             ▼
                                          datalake
                                             │
                                      Authentication data
```

Superset therefore uses the `superset` database for its own metadata while querying the `datalake` database for dashboard data.

## Initialization flow

The PostgreSQL container first executes `init_db.sql`.

This script creates:

1. The application databases.
2. Dedicated PostgreSQL roles.
3. Database ownership.
4. Required PostgreSQL extensions.
5. Schema and table permissions.

Once the LinID application has created its schema, `init_data.sh` waits for the `account_payload_view` view to become
available.

The data initialization then runs:

```text
init_data.sh
    │
    ├── Wait for LinID schema
    │
    ├── init_linid.sql
    │
    ├── init_sync_api_linid_user.sql
    │
    ├── init_lemon.sql
    │
    └── init_datalake.sql
```

This ensures that the LinID seed data is inserted only after the application's database migrations have completed.

## `init_db.sql`

This script is responsible for PostgreSQL infrastructure initialization.

### Databases

The following databases are created:

```sql
CREATE DATABASE linid;
CREATE DATABASE lemon;
CREATE DATABASE superset;
CREATE DATABASE datalake;
CREATE DATABASE sync_api;
```

### PostgreSQL roles

A dedicated login role is created for each application:

```text
linid_user
lemon_user
superset_user
datalake_user
sync_api_user
sync_api_linid_user
```

`sync_api_linid_user` is the account of `sync-api` in the `linid` database, granted by
`scripts/init_sync_api_linid_user.sql`. It has the `BYPASSRLS` attribute, so that `sync-api` reads every row whatever
the Row-Level Security policies of the `linid` tables: the API migrations do not know the name of this account.

`linid_user`, the account of the API, is a member of the `linid_runtime_role` role, created here so that it can be
granted before the migrations: only the members of this role can run the `SECURITY DEFINER` functions of the API
migrations that read what the Row-Level Security policies hide.

Each database is owned by its corresponding application role, except `sync_api`, owned by the administrator so that
`sync_api_user` cannot create tables in it. Only `linid_user` and `sync_api_linid_user` connect to `linid`, besides the
administrator: a second barrier besides the migrations, which already revoke `EXECUTE` from `PUBLIC` on the
`SECURITY DEFINER` functions of the API, such as `search_accounts()`.

This provides logical separation between applications and avoids using the PostgreSQL superuser from application containers.

### PostgreSQL extensions

The `pgcrypto` extension is enabled in the databases that require UUID generation and cryptographic functions.

It provides functions such as:

```sql
gen_random_uuid()
digest(...)
```

which are used by the initialization scripts.

### Permissions

The application users receive access to the `public` schema and CRUD permissions on existing tables.

Default privileges are also configured so that newly created tables and sequences receive the appropriate permissions automatically.

For example, `linid_user` receives:

```text
SELECT
INSERT
UPDATE
DELETE
```

on tables and sequence access required by the application.

The same principle is applied to the other application databases.

## `init_data.sh`

`init_data.sh` orchestrates the population of the databases.

The script first exports:

```text
PGPASSWORD=$POSTGRES_PASSWORD
```

so that `psql` can authenticate against PostgreSQL without interactive password prompts.

### Waiting for the LinID schema

The script waits until the LinID application's `account_payload_view` view exists:

```sql
SELECT to_regclass('public.account_payload_view');
```

This is important because the LinID schema is created by the application itself, typically through its database migration mechanism.

It waits for the most recent relation used by the seed scripts: update this wait when a script uses a newer one.

The initialization script therefore does not attempt to create the LinID schema.

It only waits for the schema to become available before inserting development data.

### Initialization order

Once the schema is available, the script executes:

```text
scripts/init_linid.sql
scripts/init_sync_api_linid_user.sql
scripts/init_lemon.sql
scripts/init_datalake.sql
```

against their respective databases: `init_linid.sql` and `init_sync_api_linid_user.sql` both run against the `linid`
database.

## `scripts/init_linid.sql`

This script populates the LinID database with development and test data.

### Test accounts

The script creates:

```text
admin
user1
user2
user3
user4
user5
user6
user7
user8
user9
user10
```

The accounts are created with generated UUIDs and development email addresses.

It also creates `norole` (`00000000-0000-4000-8000-00000000a013`), an account without any role: it holds no global
role and, attached to no organizational unit, no functional role. The E2E tests call with it the endpoints that every
authenticated user can call.

It also creates the technical account of `sync-api`, recorded as the author of its writes, with the fixed UUID
`00000000-0000-4000-8000-00000000a012` set as `SYNC_TECHNICAL_ACCOUNT_ID` in the dev and E2E environments.

The `lifecycles` table is also populated for the regular test users.

The `admin` account intentionally does not receive an initial lifecycle entry. This allows specific application behavior, such as testing a missing account lifecycle resource.

`admin`, the account of most E2E scenarios, holds every global role, so that the Row-Level Security policies let it
call every endpoint. It also manages the root organizational unit, and so every organizational unit, since no global
role lets it update an organizational unit, change its status or attach accounts to it, and the seeded applications,
since no global role lets it manage the rules and the roles of an application. It is not the SUPER_ADMIN, so its calls
go through the policies, and its `*_ADMIN` roles make it a protected account, which only the SUPER_ADMIN updates.

### Row-level security test accounts

For the Row-Level Security scenarios, the script creates one account per global role and three managers, with a
status and fixed UUIDs, attached to no organizational unit and to no group:

| Account                      | UUID                                   | Global role                                          |
| ---------------------------- | -------------------------------------- | ---------------------------------------------------- |
| `rls-accounts-admin`         | `00000000-0000-4000-8000-00000000c001` | `ACCOUNTS_ADMIN`                                     |
| `rls-accounts-auditor`       | `00000000-0000-4000-8000-00000000c002` | `ACCOUNTS_AUDITOR`                                   |
| `rls-ou-admin`               | `00000000-0000-4000-8000-00000000c003` | `ORGANIZATIONAL_UNITS_ADMIN`                         |
| `rls-ou-auditor`             | `00000000-0000-4000-8000-00000000c004` | `ORGANIZATIONAL_UNITS_AUDITOR`                       |
| `rls-groups-admin`           | `00000000-0000-4000-8000-00000000c005` | `GROUPS_ADMIN`                                       |
| `rls-groups-auditor`         | `00000000-0000-4000-8000-00000000c006` | `GROUPS_AUDITOR`                                     |
| `rls-roles-admin`            | `00000000-0000-4000-8000-00000000c007` | `ROLES_ADMIN`                                        |
| `rls-roles-auditor`          | `00000000-0000-4000-8000-00000000c008` | `ROLES_AUDITOR`                                      |
| `rls-applications-admin`     | `00000000-0000-4000-8000-00000000c009` | `APPLICATIONS_ADMIN`                                 |
| `rls-applications-auditor`   | `00000000-0000-4000-8000-00000000c00a` | `APPLICATIONS_AUDITOR`                               |
| `rls-administrators-manager` | `00000000-0000-4000-8000-00000000c00b` | `ADMINISTRATORS_MANAGER`                             |
| `rls-ou-manager`             | `00000000-0000-4000-8000-00000000c00c` | None, manager of the organizational unit `Company B` |
| `rls-group-manager`          | `00000000-0000-4000-8000-00000000c00d` | None, manager of the group `IT Department`           |
| `rls-application-manager`    | `00000000-0000-4000-8000-00000000c00e` | None, manager of the application `Intranet`          |

All of them have a LemonLDAP::NG account (see [`scripts/init_lemon.sql`](#scriptsinit_lemonsql)), with which the
`RowLevelSecurity*.feature` and `AccountSearch.feature` scenarios call the API.

`superadmin` (`00000000-0000-4000-8000-00000000a014`) is the SUPER_ADMIN of the E2E environment, declared by
`LINID_SUPER_ADMIN_SUB` in `docker/e2e/env/api.env`. In the development environment, it is an account without any
role.

### Lifecycle/dialog test accounts

Additional accounts are created to exercise account lifecycle and UI dialog scenarios:

```text
dialog-d1
dialog-d2
dialog-d3
dialog-d4
dialog-d5
dialog-d6
dialog-d7
dialog-d8
dialog-d9
```

Each account is configured with a specific state designed to trigger a particular lifecycle operation or UI dialog.

Examples include:

```text
Activation
Suspension
Deactivation
Reactivation
Scheduled activation
Scheduled suspension
Scheduled deactivation
Modification of a scheduled deactivation
Modification of a suspension
```

The dates are generally calculated relative to `now()` so that the test cases remain valid when the environment is recreated.

### Organizational Unit hierarchy

The script also creates a development Organizational Unit tree:

```text
root
├── Company A
│   ├── Division A1
│   │   ├── Dept A1-1
│   │   │   └── Team Alpha
│   │   └── Dept A1-2
│   │       └── Team Beta
│   └── Division A2
│       └── Dept A2-1
│           └── Team Gamma
│
└── Company B
    └── Division B1
        └── Dept B1-1
            └── Team Delta
```

The hierarchy is intentionally more complex than a simple tree.

Some teams have multiple parents in order to exercise DAG-related behavior:

```text
Dept A1-2 ──┐
            ├── Team Gamma
Dept A2-1 ──┘

Dept A2-1 ──┐
            ├── Team Delta
Dept B1-1 ──┘
```

### User-to-OU assignments

Test users are associated with different organizational units.

For example:

```text
admin  -> root
user1  -> Company A
user2  -> Company B
user3  -> Division A1
user4  -> Division A2
user5  -> Division B1
```

Additional users are inserted into `Team Beta`, while lifecycle and dialog test accounts are associated with `Team Alpha`.

This provides realistic data for testing organizational-unit-based authorization and filtering.

### Suspended organizational units

Two additional organizational units are created to test suspension scenarios:

```text
SuspendedOuNoEnd
SuspendedOuWithEnd
```

The first has an open-ended suspension:

```text
start = now() - 5 days
end   = infinity
```

The second has a finite suspension:

```text
start = now() - 5 days
end   = now() + 30 days
```

The relative dates ensure that these test cases remain valid regardless of when the database is initialized.

### Applications

Three applications are created with their roles, enabled rules, script and claims template, so that `sync-api` has rights to
compute:

```text
intranet
dev-platform
helpdesk
```

Their UUIDs are fixed, from `00000000-0000-4000-8000-00000000e001` to `00000000-0000-4000-8000-00000000e003`.

They are not deployed: `sync-api` computes their rights once linid-api has published their policies on OPA.

Their script is copied from the template `opa-policy.rego.j2` of linid-api: apply any change of this template to
`init_linid.sql` as well.

## `scripts/init_sync_api_linid_user.sql`

This script gives `sync_api_linid_user` the grants `sync-api` needs in the `linid` database:

| Table or view                                                                                           | Grants                       |
| ------------------------------------------------------------------------------------------------------- | ---------------------------- |
| `accounts`, `applications`, `application_roles`, `account_computed_rights_view`, `account_payload_view` | `SELECT`                     |
| `account_payloads`, `computed_rights`                                                                   | `SELECT`, `INSERT`, `UPDATE` |

`sync_api_linid_user` cannot change the other tables, nor create or alter a table.

## `scripts/init_lemon.sql`

This script creates a minimal LemonLDAP::NG development account table:

```text
lemonldap_accounts
```

The table contains:

| Column     | Description                       |
| ---------- | --------------------------------- |
| `username` | User identifier                   |
| `password` | Development password              |
| `cn`       | Common name                       |
| `mail`     | Email address                     |
| `roles`    | Comma-separated development roles |

The script creates the following test logins, all with the password `password`. The last column tells what each one
sees in the interface of the development and E2E environments, after the login (see the
[access control of the interface](../../docs/configuration/ui/access-control.md)). Until the `LifecyclePanel` of
LinPulsar replaces the two lifecycle panels of LinID, the lifecycle actions (suspend, deactivate, etc.) of an account
or an organizational unit are shown to every user who opens it, "read-only" users included; the API refuses them to
the users who cannot change it:

| Login                                        | LinID roles                                                                                                    | Interface                                                                         |
| -------------------------------------------- | -------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------- |
| `admin`                                      | Every global role, manager of the root organizational unit and of the seeded applications; not the SUPER_ADMIN | Every tab, lands on the accounts                                                  |
| `superadmin`                                 | SUPER_ADMIN in the E2E environment, no role in the development environment                                     | E2E: every tab; development: the Accounts tab, listing only their own account     |
| `user1`, `user2`                             | No global role; functional role `MANAGER` in `Company A`, `Company B`                                          | The Accounts tab, listing only their own account, read-only                       |
| `norole`                                     | None                                                                                                           | The Accounts tab, listing only their own account, read-only                       |
| `rls-accounts-admin`, `rls-accounts-auditor` | `ACCOUNTS_ADMIN`, `ACCOUNTS_AUDITOR`                                                                           | Accounts, read-only for the auditor                                               |
| `rls-ou-admin`                               | `ORGANIZATIONAL_UNITS_ADMIN`                                                                                   | Organizational units, created but not edited, and the roles read-only             |
| `rls-ou-auditor`                             | `ORGANIZATIONAL_UNITS_AUDITOR`                                                                                 | Organizational units, read-only                                                   |
| `rls-groups-admin`, `rls-groups-auditor`     | `GROUPS_ADMIN`, `GROUPS_AUDITOR`                                                                               | Groups, read-only for the auditor                                                 |
| `rls-roles-admin`, `rls-roles-auditor`       | `ROLES_ADMIN`, `ROLES_AUDITOR`                                                                                 | Roles, read-only for the auditor                                                  |
| `rls-applications-admin`                     | `APPLICATIONS_ADMIN`                                                                                           | Applications, without their rules and roles, changed by their managers only       |
| `rls-applications-auditor`                   | `APPLICATIONS_AUDITOR`                                                                                         | Applications, read-only                                                           |
| `rls-administrators-manager`                 | `ADMINISTRATORS_MANAGER`                                                                                       | Administrations                                                                   |
| `rls-ou-manager`                             | Manager of `Company B`                                                                                         | Accounts, organizational units and groups of `Company B`, and the roles read-only |
| `rls-group-manager`                          | Manager of `IT Department`                                                                                     | Groups: `IT Department` and its child groups                                      |
| `rls-application-manager`                    | Manager of `Intranet`                                                                                          | Applications: `Intranet` only                                                     |
| `noaccount`, `impostor`                      | No LinID account                                                                                               | None: E2E tests of the API only                                                   |

`noaccount` and `impostor` have no LinID account and are only used by the E2E tests of the API, which check that it
rejects their tokens, even though `impostor` carries the email of `admin`: do not use them to log in to the interface.

All credentials in this script are intended exclusively for development/test environments.

They must not be reused in production.

## `scripts/init_datalake.sql`

This script initializes the analytical database consumed by Apache Superset.

### Authentication events

The main table is:

```text
authentication_events
```

It stores authentication events with fields including:

```text
id
event_date
rls_id
authentication_source
authentication_method
client_id
target_application
ip_address
success
session_id
extra_parameters
insert_date
```

The table is designed to provide data for authentication dashboards.

### Indexes

Indexes are created for the main dashboard query dimensions:

```text
event_date
rls_id
success
```

This improves filtering and aggregation performance for common dashboard queries.

### Demo data

The script generates one year of development authentication data.

The generated data includes:

* Multiple users.
* Multiple authentication methods.
* Multiple applications.
* Successful and failed authentications.
* Randomized IP addresses.
* Browser and operating system information.
* Random event timestamps.
* Session identifiers.

The generated applications include:

```text
linid-ui
grafana
superset
gitlab
```

Authentication methods include:

```text
OIDC
SAML
```

The data is generated dynamically using PostgreSQL functions such as:

```sql
generate_series()
random()
gen_random_uuid()
md5()
jsonb_build_object()
```

This makes it possible to recreate a reasonably realistic dataset without storing a large static SQL dump.

## Row Level Security test data

The `rls_id` column in `authentication_events` is intended to support dashboard-level Row Level Security.

For example:

```text
admin
user1
user2
...
user10
dialog-d1
...
dialog-d9
```

This allows Superset dashboards to associate authentication events with the identity represented by a guest token.

The dashboard configuration can therefore use the `rls_id` value when applying Superset RLS rules.

## Development vs production

These scripts are designed primarily for development, integration testing, demonstrations, and automated environments.

They contain intentionally simplified credentials such as:

```text
password
```

and development email addresses.

**Do not use these credentials in production.**

Production deployments should:

* Generate strong random passwords.
* Retrieve credentials from the project's secret-management system.
* Avoid committing secrets to source control.
* Restrict database permissions to the minimum required by each application.
* Avoid exposing PostgreSQL directly to untrusted networks.
* Review the permissions granted to application roles.
* Review and restrict Superset datasource access.

## Reinitializing the environment

The exact reset procedure depends on the Docker Compose configuration.

For a complete development reset, the PostgreSQL volume can be removed so that PostgreSQL initialization scripts are executed again:

```bash
docker compose down -v
docker compose up -d
```

**Warning:** removing the volume permanently deletes the PostgreSQL data stored in the Docker volume.

After PostgreSQL starts, the initialization sequence recreates the databases and development data.

## Adding new seed data

Application-specific seed data should be added to the corresponding script:

```text
scripts/init_linid.sql
scripts/init_lemon.sql
scripts/init_datalake.sql
```

Database-level configuration such as:

* databases;
* PostgreSQL roles;
* ownership;
* extensions;
* default privileges;

belongs in:

```text
init_db.sql
```

The distinction keeps PostgreSQL infrastructure configuration separate from application test data.

## Responsibilities

| File                           | Responsibility                                         |
| ------------------------------ | ------------------------------------------------------ |
| `init_db.sql`                  | Create databases, users, permissions and extensions    |
| `init_data.sh`                 | Orchestrate data initialization                        |
| `init_linid.sql`               | Seed LinID development/test data                       |
| `init_sync_api_linid_user.sql` | Grant `sync_api_linid_user` access to the LinID tables |
| `init_lemon.sql`               | Seed LemonLDAP::NG development/test data               |
| `init_datalake.sql`            | Create and populate analytical authentication data     |
| `README.md`                    | Document the database initialization process           |
