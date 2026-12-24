# Prerequisites

## 🎯 Purpose

This guide lists all **requirements and prerequisites** before installing or running **LinId Identity Manager**.

Ensuring these are met will allow a smooth setup and avoid common issues.

---

## 🧩 System Requirements

* **Operating System**: Linux or macOS (Windows for development is supported via Docker)
* **CPU / Memory**: Minimum 2 cores, 8GB RAM (12GB recommended)
* **Disk Space**: Minimum 20GB free

---

## 💾 Software Requirements

### 1️⃣ Database

* **PostgreSQL** (version 18 or later)
* Database accessible from the LinId backend

The LinId database needs the following PostgreSQL roles:

| Role                       | Login | Used by                              | Purpose                                                                                                                                |
| -------------------------- | ----- | ------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------- |
| `DATABASE_ADMIN_USER`      | Yes   | Flyway migrations of LinId backend   | Creates the tables, views, functions and triggers                                                                                      |
| `DATABASE_USER`            | Yes   | LinId backend at runtime             | Reads and writes the tables, except `audit`, which it only reads, with the grants of [`init_db.sql`](../../docker/init-db/init_db.sql) |
| `linid_audit_trigger_role` | No    | Owner of the audit trigger functions | Lets the audit triggers write the `*_audit` tables                                                                                     |
| `linid_runtime_role`       | No    | Granted to `DATABASE_USER`           | Lets LinId backend run the `SECURITY DEFINER` functions that read what Row-Level Security hides                                        |

`DATABASE_USER` must not be a superuser, own the tables or have the `BYPASSRLS` attribute, since PostgreSQL then
ignores the Row-Level Security policies (see [Row-Level Security](../../api/README.md#row-level-security)). It must
therefore differ from `DATABASE_ADMIN_USER`, which creates the tables and so owns them. It must also be a member of
`linid_runtime_role`, the only role allowed to run the `SECURITY DEFINER` functions of the API that read what the
policies hide. The migrations create this role when it does not exist, but do not know `DATABASE_USER`:

```sql
CREATE ROLE linid_runtime_role NOLOGIN;
GRANT linid_runtime_role TO <DATABASE_USER>;
```

The `SECURITY DEFINER` functions that read the accounts run with the rights of `DATABASE_ADMIN_USER`, and some of them,
such as `search_accounts()`, return the identity of every account. So only `DATABASE_USER` and the `LINID_DATABASE_USER`
of `sync-api` may connect to the database, besides `DATABASE_ADMIN_USER`: revoke `CONNECT` from `PUBLIC`, as
[`init_db.sql`](../../docker/init-db/init_db.sql) does. The migrations also revoke `EXECUTE` on `search_accounts()`,
`account_exists()`, `account_identity()` and `can_search_accounts()` from `PUBLIC`, and grant it on the first three to
`linid_runtime_role` only.

`linid_audit_trigger_role` can be created in one of two ways:

* **By the Flyway migrations** (default): the first migration creates it when it does not exist. `DATABASE_ADMIN_USER`
  must then be a superuser, or have `CREATEROLE` with `createrole_self_grant` set to `set, inherit`, so it can give the
  audit functions to this role:

  ```sql
  ALTER ROLE <DATABASE_ADMIN_USER> CREATEROLE;
  ALTER ROLE <DATABASE_ADMIN_USER> SET createrole_self_grant = 'set, inherit';
  ```
* **Beforehand, by the database administrator**: the migrations detect the existing role and do not create it.
  `DATABASE_ADMIN_USER` must then be a member of this role:

  ```sql
  CREATE ROLE linid_audit_trigger_role NOLOGIN;
  GRANT linid_audit_trigger_role TO <DATABASE_ADMIN_USER>;
  ```

In both cases, the migrations grant `CREATE` on the `public` schema to `linid_audit_trigger_role`, required to make it
the owner of the audit functions: `DATABASE_ADMIN_USER` must own the database (and so its `public` schema), or be a
superuser. `sync-api` needs no such role.

`sync-api` has its own `sync_api` database, with two accounts:

* An **administrator account** (`DATABASE_ADMIN_USER`), owner of the database, which runs the migrations of `sync-api`
* A **runtime account** (`DATABASE_USER`), which must not own it, with the grants of
  [`init_db.sql`](../../docker/init-db/init_db.sql), run as `DATABASE_ADMIN_USER` before the first start of `sync-api`

> ⚠️ Check the [deployment constraints](../advanced/sync-api.md#%EF%B8%8F-deployment-constraints) of `sync-api` (PgBouncer,
> `idle_session_timeout`, `max_connections`).

> ⚠️ Keep **JIT compilation disabled** for the connections of LinId API: with the Row-Level Security policies, PostgreSQL
> would compile the plans on every query, which takes about 500 ms. The default configuration of the API already does
> it, see [PostgreSQL JIT compilation](../configuration/application/config-files.md#postgresql-jit-compilation).

### 2️⃣ Java Runtime

* **Java 25** (LTS) or later
* Required for **backend Spring Boot application**

### 3️⃣ Node.js / Frontend

* **Node.js 22.22** or later (for development and local builds)
* **pnpm 11**

> ⚠️ Required only if you plan to build or customize the frontend locally. Docker images include prebuilt frontend.

### 4️⃣ Docker (Optional for demo)

* **Docker 24+**
* **Docker Compose 2+**
* Used to run the demo environment quickly without installing dependencies manually

---

## 🔑 Environment Variables

Some configuration depends on environment variables:
* `DATABASE_HOST`, `DATABASE_PORT`, `DATABASE_NAME`, `DATABASE_USER`, `DATABASE_PASSWORD`
* `AUTH_ISSUER_URI` (URL of the OIDC issuer / LemonLDAP)
* `AUTH_JWK_SET_URI` (URL of the JSON Web Key Set of the OIDC issuer / LemonLDAP)
* `AUTH_AUDIENCE` (expected `aud` claim of the access tokens, i.e. the audience declared for the API at the OIDC provider, distinct from the client ID)
* `AUTH_JWT_EXPECTED_TYPE` (optional, JOSE `typ` header required on access tokens, default `at+jwt`)
* `LINID_SUPER_ADMIN_SUB` (optional, `external_id` of an existing account declared SUPER_ADMIN, see
  [SUPER_ADMIN](../configuration/application/config-files.md#9-super_admin))
* `I18N_EXTERNAL_PATH` (optional, for backend/plugin translations)
* `LINID_DATABASE_*` and `SYNC_TECHNICAL_ACCOUNT_ID` for `sync-api`, see
  [sync-api access to the LinId database](#-sync-api-access-to-the-linid-database)

> ⚠️ A `.env` file can be used for local development

---

## 🌐 Network & Access

* Ports required by LinId backend and frontend (default `8443` for backend) must be accessible
* LemonLDAP OIDC endpoint must be reachable by the backend and applications
* LemonLDAP must issue access tokens carrying a `typ` header whose value matches
  `AUTH_JWT_EXPECTED_TYPE` (default `at+jwt`, compared case-insensitively). Access tokens without a `typ` header are rejected with `401`.
* The OIDC provider must issue ID tokens with an audience different from the one of the access tokens
  (`AUTH_AUDIENCE`), otherwise an ID token with the expected `typ` would be accepted as a bearer token.
  LemonLDAP::NG copies the additional audiences (`oidcRPMetaDataOptionsAdditionalAudiences`) into its ID tokens
  as well, so with the shipped configuration the `typ` header is what keeps ID tokens out.

---

## 🔐 Certificates

LinId backend calls `sync-api` with mutual TLS, which requires:

* A **client certificate** for LinId backend (`clientAuth`), in a PKCS12 keystore (`SYNC_API_CLIENT_KEY_STORE`)
* A **truststore** for `sync-api`, holding the CA of this certificate (`SSL_CLIENT_TRUSTSTORE_PATH`): the other
  certificates issued by this CA must not be CA certificates
* A **certificate for `sync-api`**, covering the hostname of `SYNC_API_URL` and trusted by LinId backend
  (`SSL_TRUSTSTORE_PATH`)

---

## 🔄 sync-api access to the LinId database

`sync-api` connects to the LinId database with its own account (`LINID_DATABASE_USER`), which must not create nor alter
any table:

* Created like `sync_api_linid_user` in [`init_db.sql`](../../docker/init-db/init_db.sql), with the `BYPASSRLS`
  attribute: `sync-api` computes the rights of every account, whatever the Row-Level Security policies. The LinId
  migrations do not know the name of this account, so this attribute is set by the deployment
* Granted `CONNECT` on the LinId database, since `PUBLIC` no longer has it
* Granted with [`init_sync_api_linid_user.sql`](../../docker/init-db/scripts/init_sync_api_linid_user.sql), once LinId
  backend has created its tables. Among them, `lifecycles` is read through the views of the organizational units, and
  also holds the lifecycles of the accounts (suspension and deactivation reasons and comments), which `sync-api` can
  read since it bypasses the Row-Level Security
* With the `SELECT` grant on each source of the account payloads (`sync-data.job.sources`)

Its writes have a **technical account** of LinId as author: create it, then set the returned `act_id` as
`SYNC_TECHNICAL_ACCOUNT_ID`:

```sql
INSERT INTO accounts (external_id, email, lastname, firstname, created_by, updated_by)
VALUES ('sync-api', 'sync-api@<your-domain>', 'API', 'Sync', '<act_id of an administrator>', '<act_id of an administrator>')
RETURNING act_id;
```

---

## 📝 Best Practices

* Install and verify **PostgreSQL and Java** before running LinId
* Use **Docker** for an isolated, reproducible environment during development or demo
* Keep environment variables **secure and versioned** carefully
* Test network access to backend and LemonLDAP before configuring applications

---

## ➡️ Next Steps

* Proceed with **installation**:
  👉 [installation/setup](setup.md)

* Configure **environment variables**:
  👉 [configuration/application/config-files](../configuration/application/config-files.md)

* Verify **frontend build requirements** (if needed):
  👉 [configuration/ui/theming](../configuration/ui/theming.md)
