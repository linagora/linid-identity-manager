# RLS and administration model: GitHub issues

Reference documents (French):
- `document-rls-droits.md`: the access-rights model (who can see and do what).
- `document-rls-analyse.md`: the analysis of the current database and its issues.

Order of work:
1. **Phase 1**: fix the current code. Issues are independent and can run in parallel.
2. **Phase 2**: administration model (tables, SUPER_ADMIN configuration, endpoints).
3. **Phase 3a** (back-end RLS) and **Phase 3b** (front-end) run in parallel once Phase 2 is done.

---

## 0. [Epic] Control who can see and change data in LinID

**Context**

LinID currently only checks that a user is authenticated: every authenticated user can read and change everything. We introduce a role model (SUPER_ADMIN, administrators manager, domain administrators and auditors, OU / group / application managers) enforced in PostgreSQL with Row-Level Security, plus API and UI checks.

The full rights model is described in `document-rls-droits.md`.

**Roles**

| Role | Scope |
|---|---|
| SUPER_ADMIN | Everything; declared by configuration |
| Administrators manager | New **Administrations** tab only: grants and revokes administrators, auditors and other administrators managers |
| Accounts administrator | All accounts and their lifecycle |
| OU administrator | All OUs, OU hierarchy, OU managers |
| Groups administrator | All groups, group managers |
| Roles administrator | All roles |
| Applications administrator | All applications and their lifecycle, application managers |
| Auditors (accounts, OUs, groups, roles, applications) | Read-only: everything the administrator of their domain sees, including linked information |
| OU manager | Their OUs, child OUs, all groups of those OUs, and the accounts attached to them (edit and lifecycle) |
| Group manager | Their groups and child groups |
| Application manager | Their applications, rules and application roles |
| User without role | Read-only access to their own account, OUs, groups, roles, applications and computed rights |

**Issues**

Phase 1: fixes
- [ ] #1 Remove outdated access when an OU is detached from its parent
- [ ] #2 Identify users by their token subject instead of their email
- [ ] #3 Prevent deleting a role still assigned to accounts
- [ ] #4 Prevent cycles in the group hierarchy and speed up ancestor lookups
- [ ] #5 Keep groups consistent with their OU and parent group

Phase 2: administration model
- [ ] #6 Store and manage global roles
- [ ] #7 Store and manage OU managers
- [ ] #8 Store and manage group managers
- [ ] #9 Store and manage application managers
- [ ] #10 Declare the SUPER_ADMIN through configuration
- [ ] #11 Add an endpoint to get the current user's permissions

Phase 3a: back-end RLS
- [ ] #12 Add an RlsInterceptor to set the current user on each transaction
- [ ] #437 Prepare the database for row-level access control
- [ ] #14 Restrict access to global roles according to user rights
- [ ] #15 Restrict access to accounts according to user rights
- [ ] #16 Let administrators and managers search accounts with limited details
- [ ] #17 Restrict access to organizational units according to user rights
- [ ] #18 Restrict access to groups according to user rights
- [ ] #19 Restrict access to roles according to user rights
- [ ] #20 Restrict access to applications according to user rights
- [ ] #21 Reject actions that the user's roles do not allow

Phase 3b: front-end
- [ ] #23 Add the Administrations tab
- [ ] #24 Manage managers from the OU, group and application pages
- [ ] #25 Store application data on the LinPulsar user
- [ ] #22 Show only the pages, zones and actions the user is allowed to use (ACL)

---

# Phase 1: fixes

## 1. Remove outdated access when an OU is detached from its parent

**Context**

`organizational_unit_closures_delete()` (`V6__create_table_organizational_units.sql`) reads `NEW.parent_id` / `NEW.child_id` in an `AFTER DELETE` trigger. `NEW` is `NULL` on `DELETE`, so the trigger deletes nothing: detaching an OU from its parent leaves stale ancestor → descendant rows in `organizational_unit_closures`.

Once RLS relies on this table, an OU manager would keep rights on an OU that is no longer below theirs.

The OU hierarchy is a graph (an OU can have several parents), so a path must only be removed when no other path still links the two OUs.

**Scope**
- New migration replacing the trigger function: use `OLD`, then rebuild the closure rows of the descendants of `OLD.child_id` from `organizational_unit_relations`.
- Clean up stale rows already present in existing databases (rebuild the whole closure table once in the migration).

**Acceptance criteria**
- Detaching A → B removes every A-ancestor → B-descendant path.
- With A → C → D and B → C, detaching A → C keeps B → D.
- After the migration, `organizational_unit_closures` matches a closure recomputed from `organizational_unit_relations`.
- Integration tests cover the cases above.

**Dependencies**: none.

---

## 2. Identify users by their token subject instead of their email

**Context**

`UserAuthenticationFilter` maps the JWT to an account using the `email` claim (`accountService.getAccountByEmail`). Anyone who can edit an account's email (e.g. an accounts administrator) can set their own email on a SUPER_ADMIN account and log in as that SUPER_ADMIN.

**Scope**
- Look the account up by `accounts.external_id` = JWT `sub` claim.
- Remove the email-based lookup from the authentication path.
- Check that `external_id` holds the real `sub` for existing accounts (sync / seeds / e2e data).

**Acceptance criteria**
- A token whose `sub` matches no `external_id` is rejected with `401`.
- Changing an account's email has no effect on which account a token resolves to.
- Unit tests on `UserAuthenticationFilter` updated.

**Dependencies**: none.

---

## 3. Prevent deleting a role still assigned to accounts

**Context**

`organizational_unit_accounts.rol_id` references `roles` with `ON DELETE SET NULL`: deleting a functional role silently removes it from every account holding it. Under RLS, `roles_view.deletable` would also be computed only on the rows visible to the current user, so a role could look deletable while still in use.

**Scope**
- New migration: change the foreign key to `ON DELETE RESTRICT`.
- Map the database error to an explicit API error (i18n key).

**Acceptance criteria**
- Deleting a role assigned to at least one account fails with a clear error, whatever the caller can see.
- Deleting an unused role still works.

**Dependencies**: none.

---

## 4. Prevent cycles in the group hierarchy and speed up ancestor lookups

**Context**

The group hierarchy is a simple `groups.parent_id` with only a `parent_id <> grp_id` check: longer cycles (A → B → A) are possible. `group_ancestors_view` resolves ancestors with a recursive query, which would run once per row inside RLS policies.

**Scope**
- Add a `group_closures (ancestor_id, descendant_id, depth)` table maintained by triggers on `groups` (insert, `parent_id` update, delete), following the OU model and its fix from #1.
- Reject any insert / update that would create a cycle.
- Backfill the table for existing groups.
- Replace `group_ancestors_view` usage with the closure table, or rebuild the view on top of it.

**Acceptance criteria**
- Creating a cycle of any length fails.
- Moving a group updates the closure for the whole subtree.
- Existing ancestor features keep working (tests).

**Dependencies**: none (reuse the approach of #1).

---

## 5. Keep groups consistent with their OU and parent group

**Context**

Nothing ensures that a child group belongs to the same OU as its parent, so a group manager could create a child group outside the OU (and the OU manager would not see it). `groups.oun_id` and `groups.parent_id` are also set to `NULL` when the OU or parent group is deleted, which moves groups out of their managers' scope.

**Scope**
- On create / update, reject a group whose `oun_id` differs from its parent's `oun_id`.
- Decide and implement what happens to groups when their OU or parent group is deleted (block the deletion while groups remain, or cascade).

**Acceptance criteria**
- Creating or moving a child group to another OU than its parent is rejected.
- Deleting an OU or a parent group follows the chosen rule; tests cover it.

**Dependencies**: none.

---

# Phase 2: administration model

## 6. Store and manage global roles

**Context**

There is no storage for global roles. The only related data is the `Administrator` application role of the `LINID` system application (`V23`), which is replaced by this model.

The SUPER_ADMIN is not stored: it is declared by configuration (#10).

The front needs these endpoints for the Administrations tab.

This ticket does not restrict access: every authenticated user can call these endpoints. RLS on this table is handled by #14, and endpoint authorization by #21.

**Scope: database**
- `global_roles (act_id, role)`, unique `(act_id, role)`, `role` ∈ `ADMINISTRATORS_MANAGER`, `ACCOUNTS_ADMIN`, `ACCOUNTS_AUDITOR`, `ORGANIZATIONAL_UNITS_ADMIN`, `ORGANIZATIONAL_UNITS_AUDITOR`, `GROUPS_ADMIN`, `GROUPS_AUDITOR`, `ROLES_ADMIN`, `ROLES_AUDITOR`, `APPLICATIONS_ADMIN`, `APPLICATIONS_AUDITOR`. An account can hold several roles, and gets the union of their rights.
- `global_roles_audit` table and audit trigger, following the existing `*_audit` pattern.
- Remove the `Administrator` application role of `LINID`.

**Scope: endpoints**

The endpoints follow the existing `POST /groups/{groupId}/accounts` model: pagination and query filters on lists, and the same error handling.

| Method | URL | Request body | Success response |
|---|---|---|---|
| `GET` | `/global-roles` | None | `200` or `206`: `Page<GlobalRoleViewDTO>` |
| `POST` | `/global-roles` | `GlobalRoleRecord` | `201`: `GlobalRoleDTO` |
| `DELETE` | `/global-roles/{id}` | None | `204`: no body |

Objects sent:

| Object | Field | Type | Rule |
|---|---|---|---|
| `GlobalRoleRecord` | `accountId` | `UUID` | Required |
| `GlobalRoleRecord` | `role` | `String` | Required, one of the `global_roles` values |

Objects received:

| Object | Fields |
|---|---|
| `GlobalRoleDTO` | `id`, `accountId`, `role`, `createdBy`, `updatedBy`, `insertDate`, `updateDate` |
| `GlobalRoleViewDTO` | `id`, `accountId`, `firstname`, `lastname`, `email`, `role`, `createdBy`, `updatedBy`, `insertDate`, `updateDate` |

Errors:

| Status | Case |
|---|---|
| `400` | Invalid body, unknown role (`SUPER_ADMIN` included), role already assigned to this account |
| `404` | Account not found on `POST`; global role not found on `DELETE` |

**Example: table**

Comments and audit follow the existing migrations.

```sql
CREATE TABLE global_roles
(
    gro_id      UUID PRIMARY KEY     DEFAULT gen_random_uuid(),
    act_id      UUID        NOT NULL REFERENCES accounts (act_id) ON DELETE CASCADE,
    role        VARCHAR(50) NOT NULL,
    created_by  UUID        NOT NULL,
    updated_by  UUID        NOT NULL,
    insert_date TIMESTAMPTZ NOT NULL DEFAULT now(),
    update_date TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uk_global_roles_act_id_role UNIQUE (act_id, role),
    CONSTRAINT ck_global_roles_role CHECK (role IN ('ADMINISTRATORS_MANAGER',
                                                    'ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR',
                                                    'ORGANIZATIONAL_UNITS_ADMIN', 'ORGANIZATIONAL_UNITS_AUDITOR',
                                                    'GROUPS_ADMIN', 'GROUPS_AUDITOR',
                                                    'ROLES_ADMIN', 'ROLES_AUDITOR',
                                                    'APPLICATIONS_ADMIN', 'APPLICATIONS_AUDITOR'))
);

CREATE TRIGGER tg_global_roles_set_update_date
    BEFORE UPDATE
    ON global_roles
    FOR EACH ROW
EXECUTE FUNCTION update_timestamp();
```

**Acceptance criteria**
- Migrations apply on an empty and on an existing database.
- Every insert and delete is audited.
- Every endpoint is covered by an integration test, called by a user without any role.
- OpenAPI documentation updated.

**Dependencies**: none.

---

## 7. Store and manage OU managers

**Context**

There is no storage for OU managers. The front needs these endpoints to manage them from the OU pages.

This ticket does not restrict access: every authenticated user can call these endpoints. RLS on this table is handled by #17, and endpoint authorization by #21.

**Scope: database**
- `organizational_unit_managers (oun_id, act_id)`, unique on the pair, `ON DELETE CASCADE` on both foreign keys, indexed on `act_id`.
- `organizational_unit_managers_audit` table and audit trigger, following the existing `*_audit` pattern.

**Scope: endpoints**

The endpoints follow the existing `POST /groups/{groupId}/accounts` model: pagination and query filters on lists, and the same error handling.

| Method | URL | Request body | Success response |
|---|---|---|---|
| `GET` | `/organizational-units/{organizationalUnitId}/managers` | None | `200` or `206`: `Page<OrganizationalUnitManagerViewDTO>` |
| `POST` | `/organizational-units/{organizationalUnitId}/managers` | `OrganizationalUnitManagerRecord` | `201`: `OrganizationalUnitManagerDTO` |
| `DELETE` | `/organizational-units/{organizationalUnitId}/managers/{accountId}` | None | `204`: no body |

Objects sent:

| Object | Field | Type | Rule |
|---|---|---|---|
| `OrganizationalUnitManagerRecord` | `accountId` | `UUID` | Required |

Objects received:

| Object | Fields |
|---|---|
| `OrganizationalUnitManagerDTO` | `id`, `organizationalUnitId`, `accountId`, `createdBy`, `updatedBy`, `insertDate`, `updateDate` |
| `OrganizationalUnitManagerViewDTO` | `id`, `accountId`, `firstname`, `lastname`, `email`, `createdBy`, `updatedBy`, `insertDate`, `updateDate` |

Errors:

| Status | Case |
|---|---|
| `400` | Invalid body, account already manager of this OU |
| `404` | OU or account not found; manager not found on `DELETE` |

Rules:
- A manager can remove themselves, and the last manager of an OU can be removed.

**Example: table**

Comments and audit follow the existing migrations.

```sql
CREATE TABLE organizational_unit_managers
(
    oum_id      UUID PRIMARY KEY     DEFAULT gen_random_uuid(),
    oun_id      UUID        NOT NULL REFERENCES organizational_units (oun_id) ON DELETE CASCADE,
    act_id      UUID        NOT NULL REFERENCES accounts (act_id) ON DELETE CASCADE,
    created_by  UUID        NOT NULL,
    updated_by  UUID        NOT NULL,
    insert_date TIMESTAMPTZ NOT NULL DEFAULT now(),
    update_date TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uk_organizational_unit_managers_oun_id_act_id UNIQUE (oun_id, act_id)
);

CREATE INDEX idx_organizational_unit_managers_act_id ON organizational_unit_managers (act_id);

CREATE TRIGGER tg_organizational_unit_managers_set_update_date
    BEFORE UPDATE
    ON organizational_unit_managers
    FOR EACH ROW
EXECUTE FUNCTION update_timestamp();
```

**Acceptance criteria**
- Migrations apply on an empty and on an existing database.
- Every insert and delete is audited.
- Every endpoint is covered by an integration test, called by a user without any role.
- OpenAPI documentation updated.

**Dependencies**: none.

---

## 8. Store and manage group managers

**Context**

There is no storage for group managers. The front needs these endpoints to manage them from the group pages.

This ticket does not restrict access: every authenticated user can call these endpoints. RLS on this table is handled by #18, and endpoint authorization by #21.

**Scope: database**
- `group_managers (grp_id, act_id)`, unique on the pair, `ON DELETE CASCADE` on both foreign keys, indexed on `act_id`.
- `group_managers_audit` table and audit trigger, following the existing `*_audit` pattern.

**Scope: endpoints**

The endpoints follow the existing `POST /groups/{groupId}/accounts` model: pagination and query filters on lists, and the same error handling.

| Method | URL | Request body | Success response |
|---|---|---|---|
| `GET` | `/groups/{groupId}/managers` | None | `200` or `206`: `Page<GroupManagerViewDTO>` |
| `POST` | `/groups/{groupId}/managers` | `GroupManagerRecord` | `201`: `GroupManagerDTO` |
| `DELETE` | `/groups/{groupId}/managers/{accountId}` | None | `204`: no body |

Objects sent:

| Object | Field | Type | Rule |
|---|---|---|---|
| `GroupManagerRecord` | `accountId` | `UUID` | Required |

Objects received:

| Object | Fields |
|---|---|
| `GroupManagerDTO` | `id`, `groupId`, `accountId`, `createdBy`, `updatedBy`, `insertDate`, `updateDate` |
| `GroupManagerViewDTO` | `id`, `accountId`, `firstname`, `lastname`, `email`, `createdBy`, `updatedBy`, `insertDate`, `updateDate` |

Errors:

| Status | Case |
|---|---|
| `400` | Invalid body, account already manager of this group |
| `404` | Group or account not found; manager not found on `DELETE` |

Rules:
- A manager can remove themselves, and the last manager of a group can be removed.
- `POST /groups` by an OU manager also makes the creator a manager of the new group.

**Example: table**

Comments and audit follow the existing migrations.

```sql
CREATE TABLE group_managers
(
    grm_id      UUID PRIMARY KEY     DEFAULT gen_random_uuid(),
    grp_id      UUID        NOT NULL REFERENCES groups (grp_id) ON DELETE CASCADE,
    act_id      UUID        NOT NULL REFERENCES accounts (act_id) ON DELETE CASCADE,
    created_by  UUID        NOT NULL,
    updated_by  UUID        NOT NULL,
    insert_date TIMESTAMPTZ NOT NULL DEFAULT now(),
    update_date TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uk_group_managers_grp_id_act_id UNIQUE (grp_id, act_id)
);

CREATE INDEX idx_group_managers_act_id ON group_managers (act_id);

CREATE TRIGGER tg_group_managers_set_update_date
    BEFORE UPDATE
    ON group_managers
    FOR EACH ROW
EXECUTE FUNCTION update_timestamp();
```

**Acceptance criteria**
- Migrations apply on an empty and on an existing database.
- Every insert and delete is audited.
- Every endpoint is covered by an integration test, called by a user without any role.
- A group created by an OU manager has this manager as a group manager.
- OpenAPI documentation updated.

**Dependencies**: #7.

---

## 9. Store and manage application managers

**Context**

There is no storage for application managers. The front needs these endpoints to manage them from the application pages.

This ticket does not restrict access: every authenticated user can call these endpoints. RLS on this table is handled by #20, and endpoint authorization by #21.

**Scope: database**
- `application_managers (app_id, act_id)`, unique on the pair, `ON DELETE CASCADE` on both foreign keys, indexed on `act_id`.
- `application_managers_audit` table and audit trigger, following the existing `*_audit` pattern.

**Scope: endpoints**

The endpoints follow the existing `POST /groups/{groupId}/accounts` model: pagination and query filters on lists, and the same error handling.

| Method | URL | Request body | Success response |
|---|---|---|---|
| `GET` | `/applications/{applicationId}/managers` | None | `200` or `206`: `Page<ApplicationManagerViewDTO>` |
| `POST` | `/applications/{applicationId}/managers` | `ApplicationManagerRecord` | `201`: `ApplicationManagerDTO` |
| `DELETE` | `/applications/{applicationId}/managers/{accountId}` | None | `204`: no body |

Objects sent:

| Object | Field | Type | Rule |
|---|---|---|---|
| `ApplicationManagerRecord` | `accountId` | `UUID` | Required |

Objects received:

| Object | Fields |
|---|---|
| `ApplicationManagerDTO` | `id`, `applicationId`, `accountId`, `createdBy`, `updatedBy`, `insertDate`, `updateDate` |
| `ApplicationManagerViewDTO` | `id`, `accountId`, `firstname`, `lastname`, `email`, `createdBy`, `updatedBy`, `insertDate`, `updateDate` |

Errors:

| Status | Case |
|---|---|
| `400` | Invalid body, account already manager of this application |
| `404` | Application or account not found; manager not found on `DELETE` |

Rules:
- A manager can remove themselves, and the last manager of an application can be removed.

**Example: table**

Comments and audit follow the existing migrations.

```sql
CREATE TABLE application_managers
(
    apm_id      UUID PRIMARY KEY     DEFAULT gen_random_uuid(),
    app_id      UUID        NOT NULL REFERENCES applications (app_id) ON DELETE CASCADE,
    act_id      UUID        NOT NULL REFERENCES accounts (act_id) ON DELETE CASCADE,
    created_by  UUID        NOT NULL,
    updated_by  UUID        NOT NULL,
    insert_date TIMESTAMPTZ NOT NULL DEFAULT now(),
    update_date TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uk_application_managers_app_id_act_id UNIQUE (app_id, act_id)
);

CREATE INDEX idx_application_managers_act_id ON application_managers (act_id);

CREATE TRIGGER tg_application_managers_set_update_date
    BEFORE UPDATE
    ON application_managers
    FOR EACH ROW
EXECUTE FUNCTION update_timestamp();
```

**Acceptance criteria**
- Migrations apply on an empty and on an existing database.
- Every insert and delete is audited.
- Every endpoint is covered by an integration test, called by a user without any role.
- OpenAPI documentation updated.

**Dependencies**: none.

---

## 10. Declare the SUPER_ADMIN through configuration

**Context**

The SUPER_ADMIN is declared by an API environment variable. The client can remove it from the configuration once an administrators manager is named, so that a contractor does not keep the role after leaving. LinID roles stay internal to the application: they are not in the JWT.

**Scope**
- New setting `LINID_SUPER_ADMIN_SUB`: an account whose `external_id` equals this value is SUPER_ADMIN. Nothing is written to the database.
- At every API startup, when the variable is set, log a warning stating that a SUPER_ADMIN is declared and who it is.
- Document the variable (README / deployment docs, docker compose files), including how to remove it. Also document that the declared account must already exist, since a token matching no account gets a `401` (#2). The initial import on an empty database is out of scope.

**Acceptance criteria**
- With the variable set, the matching account has every right and the warning is logged at each startup.
- After removing the variable and restarting, this account loses the role and no warning is logged.
- No row is added to the database.

**Dependencies**: #2.

---

## 11. Add an endpoint to get the current user's permissions

**Context**

The front must know which tabs and actions to show.

**Scope: database**
- New view `account_permissions_view`, with one row per permission of an account: its global roles, and the OUs, groups and applications it manages, including inherited ones (child OUs, child groups, groups of managed OUs).
- The view does not contain the SUPER_ADMIN, which is not stored (#10).

**Scope: endpoint**

| Method | URL | Request body | Success response |
|---|---|---|---|
| `GET` | `/me/permissions` | None | `200`: `UserPermissionsDTO` |

Object received:

| Field | Type | Content |
|---|---|---|
| `superAdmin` | `boolean` | `true` when the account is the SUPER_ADMIN declared by `LINID_SUPER_ADMIN_SUB` |
| `globalRoles` | `List<String>` | Rows of type `GLOBAL_ROLE` |
| `organizationalUnitIds` | `List<UUID>` | Rows of type `ORGANIZATIONAL_UNIT` |
| `groupIds` | `List<UUID>` | Rows of type `GROUP` |
| `applicationIds` | `List<UUID>` | Rows of type `APPLICATION` |

```json
{
  "superAdmin": false,
  "globalRoles": ["ROLES_AUDITOR"],
  "organizationalUnitIds": ["6920a3d4-3449-4724-91f2-f630f4c87ac1"],
  "groupIds": [],
  "applicationIds": []
}
```

Rules:
- The API always filters the view on the account of the caller: `WHERE act_id = :accountId`. RLS alone is not enough, since an administrators manager can read the global roles of other accounts.
- No pagination: the front needs all the permissions.
- A user without any role gets `200`, with `superAdmin` to `false` and empty lists.
- An unauthenticated call gets `401`, like the other endpoints.

**Example: view**

```sql
CREATE VIEW account_permissions_view WITH (security_invoker = true) AS
SELECT act_id::TEXT || ':GLOBAL_ROLE:' || role AS id,
       act_id,
       'GLOBAL_ROLE'                           AS type,
       role                                    AS value
FROM global_roles
UNION
SELECT m.act_id::TEXT || ':ORGANIZATIONAL_UNIT:' || c.descendant_id,
       m.act_id,
       'ORGANIZATIONAL_UNIT',
       c.descendant_id::TEXT
FROM organizational_unit_managers m
         JOIN organizational_unit_closures c ON c.ancestor_id = m.oun_id
UNION
SELECT m.act_id::TEXT || ':GROUP:' || c.descendant_id,
       m.act_id,
       'GROUP',
       c.descendant_id::TEXT
FROM group_managers m
         JOIN group_closures c ON c.ancestor_id = m.grp_id
UNION
SELECT m.act_id::TEXT || ':GROUP:' || gc.descendant_id,
       m.act_id,
       'GROUP',
       gc.descendant_id::TEXT
FROM organizational_unit_managers m
         JOIN organizational_unit_closures oc ON oc.ancestor_id = m.oun_id
         JOIN groups g ON g.oun_id = oc.descendant_id
         JOIN group_closures gc ON gc.ancestor_id = g.grp_id
UNION
SELECT act_id::TEXT || ':APPLICATION:' || app_id,
       act_id,
       'APPLICATION',
       app_id::TEXT
FROM application_managers;
```

**Acceptance criteria**
- Response is correct for each role of the model, including inheritance (tests).
- Endpoint is available to every authenticated user.
- A caller only gets their own permissions, even when they can read those of other accounts.
- A group or OU reachable through several paths appears only once.
- OpenAPI documentation updated.

**Dependencies**: #1, #4, #6, #7, #8, #9, #10.

---

# Phase 3a: back-end RLS

## 12. Add an RlsInterceptor to set the current user on each transaction

**Context**

RLS policies need to know who is calling. The API uses a shared connection pool with a single database user, so this context must be set on each transaction and must never leak to the next request using the connection.

**Scope**

New component `persistence/interceptor/RlsInterceptor`:

- `securize(UserPrincipal)`: sets the context of the authenticated user for the current transaction.
- `securizeAsSystem()`: sets a full-access context, for technical operations not bound to a user.
- Both throw `IllegalStateException` when no transaction is active (`TransactionSynchronizationManager.isActualTransactionActive()`).
- Values are bound as query parameters, never concatenated into the SQL.

| Variable | Value |
|---|---|
| `linid.account_id` | Id of the authenticated account; empty in a system context |
| `linid.is_super_admin` | `true` for the SUPER_ADMIN declared by #10 and in a system context |
| `linid.super_admin_sub` | Value of `LINID_SUPER_ADMIN_SUB`, used to protect the SUPER_ADMIN account (#15) |

Global roles and managed objects are not passed as variables: the helpers of #437 read them from the database, because these lists can be long and inheritance is resolved by the closure tables.

Integration in the API:

- `UserPrincipal` gets a `superAdmin` field, set by `UserAuthenticationFilter`.
- Call `securize(userPrincipal)` first in every transactional service method that receives a `UserPrincipal`.
- `OpaDeploymentScheduler.deployPendingApplications()` reads applications without a transaction: wrap this read in a transaction and call `securizeAsSystem()`.
- `OpaApplicationDeployerServiceImpl` uses `REQUIRES_NEW`, so it does not inherit the context: call `securizeAsSystem()` in it.
- Review the other service methods without a `UserPrincipal`, such as `OrganizationalUnitServiceImpl.getRoot()`.

**Example: interceptor**

```java
package io.github.linagora.linid.im.api.persistence.interceptor;

import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * Sets the PostgreSQL Row-Level Security (RLS) variables of the current transaction.
 *
 * <p>The variables are read by the RLS policies through the {@code current_account_id()} and
 * {@code is_super_admin()} SQL functions. They only last for the current transaction, so they never leak to the
 * next request using the same connection. Values are bound as query parameters, never concatenated into the SQL.
 *
 * <p>It must be called within an active transaction, otherwise an {@link IllegalStateException} is thrown.
 */
@Component
public class RlsInterceptor {

    private static final String SET_CONTEXT_QUERY = """
        SELECT set_config('linid.account_id', :accountId, true),
               set_config('linid.is_super_admin', :isSuperAdmin, true),
               set_config('linid.super_admin_sub', :superAdminSub, true)
        """;

    @PersistenceContext
    private EntityManager entityManager;

    @Value("${LINID_SUPER_ADMIN_SUB:}")
    private String superAdminSub;

    /**
     * Sets the RLS context of the given user for the current transaction.
     *
     * @param userPrincipal the authenticated user
     * @throws IllegalStateException if called outside of an active transaction
     */
    public void securize(final UserPrincipal userPrincipal) {
        setContext(userPrincipal.getId().toString(), userPrincipal.isSuperAdmin());
    }

    /**
     * Sets a full-access RLS context for the current transaction, for technical operations not bound to a user.
     *
     * @throws IllegalStateException if called outside of an active transaction
     */
    public void securizeAsSystem() {
        setContext("", true);
    }

    private void setContext(final String accountId, final boolean isSuperAdmin) {
        if (!TransactionSynchronizationManager.isActualTransactionActive()) {
            throw new IllegalStateException(
                "No active transaction: RLS variables can only be set inside a transaction"
            );
        }

        entityManager.createNativeQuery(SET_CONTEXT_QUERY)
            .setParameter("accountId", accountId)
            .setParameter("isSuperAdmin", String.valueOf(isSuperAdmin))
            .setParameter("superAdminSub", superAdminSub)
            .getResultList();
    }
}
```

**Example: call in a service**

```java
@Transactional(readOnly = true)
public AccountDistinctView findById(final UserPrincipal userPrincipal, final UUID id) {
    rlsInterceptor.securize(userPrincipal);
    // Existing code of the method.
}
```

**Example: SQL helpers**

```sql
CREATE FUNCTION current_account_id() RETURNS UUID
    LANGUAGE sql STABLE AS
$$
SELECT NULLIF(current_setting('linid.account_id', true), '')::UUID
$$;

CREATE FUNCTION is_super_admin() RETURNS BOOLEAN
    LANGUAGE sql STABLE AS
$$
SELECT COALESCE(current_setting('linid.is_super_admin', true), '') = 'true'
$$;
```

**Acceptance criteria**
- Inside a transaction, `current_account_id()` and `is_super_admin()` return the caller's values.
- With no context set, `current_account_id()` returns `NULL` and `is_super_admin()` returns `false`.
- After the transaction, the context is gone (test with a reused connection).
- Calling the interceptor outside a transaction throws `IllegalStateException`.
- Unit tests cover the bound parameters of both methods.

**Dependencies**: #10 (can start during Phase 2).

---

## 13. Prepare the database for row-level access control

**Context**

Several parts of the current schema would bypass or break under RLS (see `document-rls-analyse.md`, D1, D7, D9).

**Scope**
- Update the existing view migrations (V32 to V45), since the project is not yet in v1.0.0: add `WITH (security_invoker = true)` to the creation of every `*_view` (see the example). V32 and V33 keep their `CREATE OR REPLACE VIEW`. Otherwise views run with their owner's rights and ignore RLS. New views must do the same.
- This changes the Flyway checksums of V32 to V45: existing dev and e2e databases must be recreated.
- A view read by a database user requires `SELECT` for this user on the view and on everything it reads. In `docker/init-db/scripts/init_sync_api_linid_user.sql`, also grant `SELECT` to sync-api on `account_organizational_units_view`, `account_groups_view`, `organizational_units_view`, `groups_view`, `organizational_units`, `organizational_unit_status`, `organizational_unit_relations`, `organizational_unit_accounts`, `roles`, `groups` and `group_accounts`. Without these grants, reading `account_payload_view` fails with `permission denied`.
- Make sure the API database user (`DATABASE_USER`) is neither owner of the tables nor `BYPASSRLS`; document it.
- Turn `organizational_unit_self_closures`, `organizational_unit_closures_insert`, `organizational_unit_closures_delete`, `f_init_organizational_unit_status` and the new closure triggers into `SECURITY DEFINER`.
- Add a `SELECT` policy `TO audit_trigger_role USING (true)` on `accounts`, `organizational_units`, `groups` and `applications`. The audit functions read these tables, and run with this role: without these policies, RLS would silently remove information from the audit payloads, for sync-api too. RLS itself is enabled later by the ticket of each table.
- Account lookup at authentication (#422) through a `SECURITY DEFINER` function, since it runs before the identity is known.
- sync-api database user (`LINID_DATABASE_USER`) gets `BYPASSRLS`, in the deployment scripts, since the migrations do not know its name.
- Create the `STABLE SECURITY DEFINER` helper functions used by the policies (see the example):
  - `has_global_role(VARIADIC TEXT[])`: true when the current account holds one of the given global roles.
  - `holds_administrator_role(act_id)`: true for the account whose `external_id` equals `linid.super_admin_sub`, and for `ADMINISTRATORS_MANAGER` and every `*_ADMIN` role, not for auditors.
  - `managed_organizational_units()`: ids of the OUs managed by the current account, including child OUs.
  - `managed_groups()`: ids of the groups managed by the current account, including child groups and the groups of managed OUs.
  - `managed_applications()`: ids of the applications managed by the current account.
  - `applications_with_accounts()`: ids of the applications having computed rights, without exposing `computed_rights` rows.
- `organizational_unit_closures` and `group_closures` get RLS with a read policy only: they hold only ids, and only the `SECURITY DEFINER` triggers write there.
- `*_audit` tables have no RLS: the history is readable by every user for now. This includes the audit tables of #430, #432, #433 and #434: `global_roles_audit`, `organizational_unit_managers_audit`, `group_managers_audit` and `application_managers_audit`.
- The audit functions of #430, #432, #433 and #434 read `accounts`, `organizational_units`, `groups` and `applications`, already covered by the policies above. They use `OLD` and `NEW` for the audited row, so `global_roles` and the managers tables need no policy for `audit_trigger_role`. If one of these functions reads another table with RLS, add the same policy on this table.

**Example: view migration**

Same change in each view migration, here `V35__create_view_applications.sql`:

```sql
CREATE VIEW applications_view WITH (security_invoker = true) AS
SELECT a.app_id,
       a.code,
       a.name,
       -- The rest of the view does not change.
```

**Example: helper functions**

```sql
-- Global roles of the caller.
CREATE FUNCTION has_global_role(VARIADIC expected TEXT[]) RETURNS BOOLEAN
    LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS
$$
SELECT EXISTS (SELECT 1 FROM global_roles WHERE act_id = current_account_id() AND role = ANY (expected))
$$;

-- True for the declared SUPER_ADMIN, the administrators managers and the administrators, not for auditors.
CREATE FUNCTION holds_administrator_role(target UUID) RETURNS BOOLEAN
    LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS
$$
SELECT EXISTS (SELECT 1
               FROM accounts
               WHERE act_id = target
                 AND external_id = NULLIF(current_setting('linid.super_admin_sub', true), ''))
           OR EXISTS (SELECT 1
                      FROM global_roles
                      WHERE act_id = target
                        AND (role = 'ADMINISTRATORS_MANAGER' OR role LIKE '%\_ADMIN'))
$$;

-- Objects managed by the caller, with inheritance.
CREATE FUNCTION managed_organizational_units() RETURNS SETOF UUID
    LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS
$$
SELECT c.descendant_id
FROM organizational_unit_managers m
         JOIN organizational_unit_closures c ON c.ancestor_id = m.oun_id
WHERE m.act_id = current_account_id()
$$;

CREATE FUNCTION managed_groups() RETURNS SETOF UUID
    LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS
$$
SELECT c.descendant_id
FROM group_closures c
WHERE c.ancestor_id IN (SELECT grp_id
                        FROM group_managers
                        WHERE act_id = current_account_id()
                        UNION
                        SELECT grp_id
                        FROM groups
                        WHERE oun_id IN (SELECT managed_organizational_units()))
$$;

CREATE FUNCTION managed_applications() RETURNS SETOF UUID
    LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS
$$
SELECT app_id FROM application_managers WHERE act_id = current_account_id()
$$;

-- Applications linked to accounts: an accounts administrator must not read computed_rights rows.
CREATE FUNCTION applications_with_accounts() RETURNS SETOF UUID
    LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS
$$
SELECT app_id FROM computed_rights
$$;
```

**Requirements for every RLS ticket (#14, #15 and #17 to #20)**
- A new Flyway migration runs `ENABLE ROW LEVEL SECURITY` and creates one policy per command.
- Whatever a ticket does not allow is denied. `USING` and `WITH CHECK` apply the same scope unless stated otherwise, so a row cannot be moved out of the caller's scope.
- Policies read other RLS tables directly with a subquery, which RLS also filters for the caller. A `SECURITY DEFINER` helper is only used when a table's policy needs to read this same table, or when the caller must not see the rows being checked.
- Policies call helpers without arguments in a subquery, such as `(SELECT is_super_admin())`, so that PostgreSQL evaluates them once per query and not once per row.
- In the tables, "scope" is the condition on the row, and `-` means denied.
- The SQL examples are a starting point: they assume the tables of #424, #430, #432, #433 and #434 as described in these tickets. They were run on PostgreSQL 18.4 for each role, over migrations V1 to V45.
- Integration tests run with the API database user and cover each row of the ticket's table, allowed and denied.

**Acceptance criteria**
- With RLS enabled on a table, queries through its views are filtered.
- With no context set, a query on a table with RLS returns no row.
- Audit, closure and status triggers keep working for a restricted user.
- With RLS enabled, audit payloads stay complete when the caller cannot read the related row, for example a computed right written by sync-api still contains its application.
- Granting a global role or adding a manager writes a complete audit row, even when the caller cannot read the related account. For example, an administrators manager granting a role to an account outside their scope.
- sync-api runs unchanged.

**Dependencies**: #421, #424, #430, #432, #433, #434, #436.

---

## 14. Restrict access to global roles according to user rights

**Context**

`global_roles` (#430) stores who is administrators manager, administrator or auditor of a domain. Today every authenticated user can read and change this table, so anyone could grant themselves a role.

This ticket enables RLS on it: only the SUPER_ADMIN and the administrators managers grant and revoke roles, and every other user only reads their own roles. Rights model: `document-rls-droits.md`, §4 and §5. The general requirements of #437 apply.

**Scope**
- New Flyway migration that enables RLS on `global_roles` and creates the policies described below, one per command.
- Integration tests run with the API database user, for each row of the rights table, allowed and denied.

| Role | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| SUPER_ADMIN | All | All | All | All |
| Administrators manager | All | All | - | All |
| Any user | Own rows | - | - | - |

**Example: policies**

```sql
ALTER TABLE global_roles ENABLE ROW LEVEL SECURITY;

CREATE POLICY global_roles_select ON global_roles FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('ADMINISTRATORS_MANAGER'))
        OR act_id = current_account_id());

CREATE POLICY global_roles_insert ON global_roles FOR INSERT
    WITH CHECK ((SELECT is_super_admin()) OR (SELECT has_global_role('ADMINISTRATORS_MANAGER')));

CREATE POLICY global_roles_update ON global_roles FOR UPDATE
    USING ((SELECT is_super_admin()));

CREATE POLICY global_roles_delete ON global_roles FOR DELETE
    USING ((SELECT is_super_admin()) OR (SELECT has_global_role('ADMINISTRATORS_MANAGER')));
```

**Acceptance criteria**
- The SUPER_ADMIN and an administrators manager can grant and revoke any global role, including to themselves.
- Only the SUPER_ADMIN can update a row.
- An administrator, an auditor or a user without role only reads their own global roles, and is denied on every write.
- With no context set, the table returns no row.

**Dependencies**: #430, #437.

---

## 15. Restrict access to accounts according to user rights

**Context**

Today every authenticated user can read and change every account. The rights model gives each role its own scope on accounts (`document-rls-droits.md`, §3):

- the accounts administrator manages all accounts, except those holding an administrator role, reserved to the SUPER_ADMIN;
- an OU manager updates the accounts of their OUs and manages their lifecycle, without creating or deleting any;
- the other roles read the accounts they need to see, and a user without role only reads their own account.

This ticket enables RLS on the account tables. The general requirements of #437 apply.

**Scope**
- New Flyway migration that enables RLS on `accounts`, `account_status`, `user_preferences` and `account_payloads` and creates the policies described below, one per command.
- Integration tests run with the API database user, for each row of the rights tables, allowed and denied.

**Tables**: `accounts`, `account_status`, `user_preferences`, `account_payloads`.

### `accounts`

A protected account is one for which `holds_administrator_role(act_id)` is true.

| Role | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| SUPER_ADMIN | All | All | All | All |
| Accounts administrator | All | All | Not protected | Not protected |
| Accounts auditor | All | - | - | - |
| OU administrator, OU auditor | All | - | - | - |
| OU manager | Attached to a managed OU | - | Attached to a managed OU, not protected | - |
| Groups administrator, groups auditor | Attached to a group | - | - | - |
| Group manager | Attached to a managed group | - | - | - |
| Any user | Own account | - | - | - |

**Example: policies**

```sql
ALTER TABLE accounts ENABLE ROW LEVEL SECURITY;

CREATE POLICY accounts_select ON accounts FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR',
                                   'ORGANIZATIONAL_UNITS_ADMIN', 'ORGANIZATIONAL_UNITS_AUDITOR'))
        OR act_id = current_account_id()
        OR act_id IN (SELECT act_id FROM organizational_unit_accounts WHERE oun_id IN (SELECT managed_organizational_units()))
        OR act_id IN (SELECT act_id FROM group_accounts WHERE grp_id IN (SELECT managed_groups()))
        OR ((SELECT has_global_role('GROUPS_ADMIN', 'GROUPS_AUDITOR'))
            AND act_id IN (SELECT act_id FROM group_accounts)));

CREATE POLICY accounts_insert ON accounts FOR INSERT
    WITH CHECK ((SELECT is_super_admin()) OR (SELECT has_global_role('ACCOUNTS_ADMIN')));

CREATE POLICY accounts_update ON accounts FOR UPDATE
    USING ((SELECT is_super_admin())
        OR (((SELECT has_global_role('ACCOUNTS_ADMIN'))
                 OR act_id IN (SELECT act_id FROM organizational_unit_accounts WHERE oun_id IN (SELECT managed_organizational_units())))
            AND NOT holds_administrator_role(act_id)));

CREATE POLICY accounts_delete ON accounts FOR DELETE
    USING ((SELECT is_super_admin())
        OR ((SELECT has_global_role('ACCOUNTS_ADMIN')) AND NOT holds_administrator_role(act_id)));
```

### `account_status`

| Role | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| SUPER_ADMIN | All | All | All | All |
| Accounts administrator | All | Not protected | Not protected | Not protected |
| OU manager | Same as `accounts` | Attached to a managed OU, not protected | Attached to a managed OU, not protected | - |
| Other roles | Same as `accounts` | - | - | - |

**Example: policies**

```sql
ALTER TABLE account_status ENABLE ROW LEVEL SECURITY;

CREATE POLICY account_status_select ON account_status FOR SELECT
    USING (act_id IN (SELECT act_id FROM accounts));

CREATE POLICY account_status_insert ON account_status FOR INSERT
    WITH CHECK ((SELECT is_super_admin())
        OR (((SELECT has_global_role('ACCOUNTS_ADMIN'))
                 OR act_id IN (SELECT act_id FROM organizational_unit_accounts WHERE oun_id IN (SELECT managed_organizational_units())))
            AND NOT holds_administrator_role(act_id)));

CREATE POLICY account_status_update ON account_status FOR UPDATE
    USING ((SELECT is_super_admin())
        OR (((SELECT has_global_role('ACCOUNTS_ADMIN'))
                 OR act_id IN (SELECT act_id FROM organizational_unit_accounts WHERE oun_id IN (SELECT managed_organizational_units())))
            AND NOT holds_administrator_role(act_id)));

CREATE POLICY account_status_delete ON account_status FOR DELETE
    USING ((SELECT is_super_admin())
        OR ((SELECT has_global_role('ACCOUNTS_ADMIN')) AND NOT holds_administrator_role(act_id)));
```

### `user_preferences`

| Role | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| SUPER_ADMIN | All | All | All | All |
| Any user | Own rows | Own rows | Own rows | Own rows |

**Example: policies**

```sql
ALTER TABLE user_preferences ENABLE ROW LEVEL SECURITY;

CREATE POLICY user_preferences_all ON user_preferences FOR ALL
    USING ((SELECT is_super_admin()) OR act_id = current_account_id());
```

### `account_payloads`

The API does not use this table: only sync-api does, through `BYPASSRLS`. RLS is enabled with no policy, which denies every access to the API user.

**Example: migration**

```sql
-- No policy: every access is denied to the API user. sync-api goes through BYPASSRLS.
ALTER TABLE account_payloads ENABLE ROW LEVEL SECURITY;
```

**Acceptance criteria**
- One attachment to a managed OU is enough for an OU manager, even if the account is also attached elsewhere.
- Detaching the account removes this right immediately.
- An OU manager can update an account of a child OU, and is denied on an account outside their OUs and on a protected account.
- Full account details stay hidden from managers outside their scope.
- An OU manager can suspend, deactivate and reactivate an account of a child OU, and is denied on a protected account.
- Only the SUPER_ADMIN can suspend or deactivate a protected account.
- The API user reads and writes no row.
- sync-api runs unchanged.

**Dependencies**: #437.

---

## 16. Let administrators and managers search accounts with limited details

**Context**

RLS filters rows, not columns. Administrators and managers must find any account to attach a user or name a manager, without seeing its full details.

**Scope: database**
- New `SECURITY DEFINER` function `search_accounts(term)`, returning `act_id`, `firstname`, `lastname` and `email` among **all** accounts, at most 50, sorted by last name then first name. It returns no row when the caller is not allowed (see the example).
- New `SECURITY DEFINER` function `account_identity(act_id)`, returning `firstname`, `lastname` and `email` of an account, only if this account holds a global role or is a manager. It never exposes other accounts.
- Update the views behind `GET /global-roles` (#430) and `GET .../managers` (#432, #433, #434) to read `firstname`, `lastname` and `email` through `account_identity`. Otherwise RLS would hide these fields from callers who cannot read the account, such as an applications auditor listing the application managers.

**Scope: API**
- Repository method calling the function with a native query: `SELECT * FROM search_accounts(:term)`.
- Service method calling `RlsInterceptor.securize()` (#436), then the repository.
- Endpoint:

| Method | URL | Parameters | Success response |
|---|---|---|---|
| `GET` | `/accounts/search` | `term`: required, 2 to 100 characters after trim | `200`: `List<AccountSearchResultDTO>` |

`AccountSearchResultDTO` contains only `id`, `firstname`, `lastname` and `email`. Status, suspension reasons and `extra_parameters` are never exposed.

```json
[
  { "id": "550e8400-e29b-41d4-a716-446655440000", "firstname": "Jane", "lastname": "Doe", "email": "jane.doe@example.com" }
]
```

| Status | Case |
|---|---|
| `400` | `term` missing, shorter than 2 or longer than 100 characters |
| `403` | The caller is neither SUPER_ADMIN, administrator, administrators manager nor manager, based on the permissions of #435 |

- Allowed callers: SUPER_ADMIN, any administrator, administrators manager or manager. Auditors do not get this search, since they name nobody.
- No pagination: the function already limits the result to 50 rows, the front refines the term.
- OpenAPI documentation updated.

**Example: function**

```sql
CREATE FUNCTION search_accounts(term TEXT)
    RETURNS TABLE (act_id UUID, firstname VARCHAR, lastname VARCHAR, email VARCHAR)
    LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS
$$
SELECT a.act_id, a.firstname, a.lastname, a.email
FROM accounts a
WHERE (is_super_admin()
    OR has_global_role('ADMINISTRATORS_MANAGER', 'ACCOUNTS_ADMIN', 'ORGANIZATIONAL_UNITS_ADMIN',
                       'GROUPS_ADMIN', 'ROLES_ADMIN', 'APPLICATIONS_ADMIN')
    OR EXISTS (SELECT managed_organizational_units())
    OR EXISTS (SELECT managed_groups())
    OR EXISTS (SELECT managed_applications()))
  AND (position(lower(term) IN lower(a.firstname)) > 0
    OR position(lower(term) IN lower(a.lastname)) > 0
    OR position(lower(term) IN lower(a.email)) > 0)
ORDER BY a.lastname, a.firstname
LIMIT 50
$$;
```

```sql
CREATE FUNCTION account_identity(target UUID)
    RETURNS TABLE (firstname VARCHAR, lastname VARCHAR, email VARCHAR)
    LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS
$$
SELECT a.firstname, a.lastname, a.email
FROM accounts a
WHERE a.act_id = target
  AND (EXISTS (SELECT 1 FROM global_roles WHERE act_id = target)
    OR EXISTS (SELECT 1 FROM organizational_unit_managers WHERE act_id = target)
    OR EXISTS (SELECT 1 FROM group_managers WHERE act_id = target)
    OR EXISTS (SELECT 1 FROM application_managers WHERE act_id = target))
$$;
```

**Acceptance criteria**
- A manager finds an account outside their scope and only gets the four fields.
- An auditor and a user without role get `403`.
- A term shorter than 2 characters gets `400`.
- At most 50 accounts are returned, sorted by last name then first name.
- An applications auditor listing the application managers gets their first name, last name and email.
- `account_identity` returns nothing for an account that holds no global role and manages nothing.

**Dependencies**: #430, #432, #433, #434, #435, #436, #437.

---

## 17. Restrict access to organizational units according to user rights

**Context**

Today every authenticated user can read and change every OU. In the rights model (`document-rls-droits.md`, §3):

- the OU administrator creates and deletes OUs, and is the only one to change their hierarchy;
- an OU manager updates their OUs and child OUs, manages their lifecycle and attaches accounts to them;
- the other roles read the OUs they belong to or that are linked to what they manage.

This ticket enables RLS on the OU tables. The general requirements of #437 apply.

**Scope**
- New Flyway migration that enables RLS on `organizational_units`, `organizational_unit_status`, `organizational_unit_relations`, `organizational_unit_accounts` and `organizational_unit_managers` and creates the policies described below, one per command.
- Integration tests run with the API database user, for each row of the rights tables, allowed and denied.

**Tables**: `organizational_units`, `organizational_unit_status`, `organizational_unit_relations`, `organizational_unit_accounts`, `organizational_unit_managers`.

### `organizational_units`

| Role | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| SUPER_ADMIN | All | All | All | All |
| OU administrator | All | All | - | All |
| OU auditor | All | - | - | - |
| OU manager | Managed OUs | - | Managed OUs | - |
| Accounts administrator, accounts auditor | OUs of accounts | - | - | - |
| Roles administrator, roles auditor | OUs linked to roles | - | - | - |
| Groups administrator, groups auditor, group manager | OUs of the groups they can read | - | - | - |
| Any user | OUs they belong to | - | - | - |

**Example: policies**

```sql
ALTER TABLE organizational_units ENABLE ROW LEVEL SECURITY;

CREATE POLICY organizational_units_select ON organizational_units FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN', 'ORGANIZATIONAL_UNITS_AUDITOR'))
        OR oun_id IN (SELECT managed_organizational_units())
        OR oun_id IN (SELECT oun_id FROM organizational_unit_accounts WHERE act_id = current_account_id())
        OR oun_id IN (SELECT oun_id
                       FROM groups
                       WHERE (SELECT has_global_role('GROUPS_ADMIN', 'GROUPS_AUDITOR'))
                          OR grp_id IN (SELECT managed_groups()))
        OR ((SELECT has_global_role('ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR'))
            AND oun_id IN (SELECT oun_id FROM organizational_unit_accounts))
        OR ((SELECT has_global_role('ROLES_ADMIN', 'ROLES_AUDITOR'))
            AND oun_id IN (SELECT oun_id FROM organizational_unit_accounts WHERE rol_id IS NOT NULL)));

CREATE POLICY organizational_units_insert ON organizational_units FOR INSERT
    WITH CHECK ((SELECT is_super_admin()) OR (SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN')));

CREATE POLICY organizational_units_update ON organizational_units FOR UPDATE
    USING ((SELECT is_super_admin()) OR oun_id IN (SELECT managed_organizational_units()));

CREATE POLICY organizational_units_delete ON organizational_units FOR DELETE
    USING ((SELECT is_super_admin()) OR (SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN')));
```

### `organizational_unit_status`

The initial status is written by the `SECURITY DEFINER` trigger of #437.

| Role | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| SUPER_ADMIN | All | All | All | All |
| OU manager | Managed OUs | - | Managed OUs | - |
| Other roles | Same as `organizational_units` | - | - | - |

**Example: policies**

```sql
ALTER TABLE organizational_unit_status ENABLE ROW LEVEL SECURITY;

CREATE POLICY organizational_unit_status_select ON organizational_unit_status FOR SELECT
    USING (oun_id IN (SELECT oun_id FROM organizational_units));

CREATE POLICY organizational_unit_status_insert ON organizational_unit_status FOR INSERT
    WITH CHECK ((SELECT is_super_admin()));

CREATE POLICY organizational_unit_status_update ON organizational_unit_status FOR UPDATE
    USING ((SELECT is_super_admin()) OR oun_id IN (SELECT managed_organizational_units()));

CREATE POLICY organizational_unit_status_delete ON organizational_unit_status FOR DELETE
    USING ((SELECT is_super_admin()));
```

### `organizational_unit_relations`

Only the SUPER_ADMIN and the OU administrator change the hierarchy.

| Role | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| SUPER_ADMIN, OU administrator | All | All | All | All |
| Other roles | Relations whose child OU they can read | - | - | - |

**Example: policies**

```sql
ALTER TABLE organizational_unit_relations ENABLE ROW LEVEL SECURITY;

CREATE POLICY organizational_unit_relations_select ON organizational_unit_relations FOR SELECT
    USING (child_id IN (SELECT oun_id FROM organizational_units));

CREATE POLICY organizational_unit_relations_insert ON organizational_unit_relations FOR INSERT
    WITH CHECK ((SELECT is_super_admin()) OR (SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN')));

CREATE POLICY organizational_unit_relations_update ON organizational_unit_relations FOR UPDATE
    USING ((SELECT is_super_admin()) OR (SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN')));

CREATE POLICY organizational_unit_relations_delete ON organizational_unit_relations FOR DELETE
    USING ((SELECT is_super_admin()) OR (SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN')));
```

### `organizational_unit_accounts`

| Role | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| SUPER_ADMIN | All | All | All | All |
| OU administrator, OU auditor | All | - | - | - |
| OU manager | Managed OUs | Managed OUs | Managed OUs | Managed OUs |
| Accounts administrator, accounts auditor | All | - | - | - |
| Roles administrator, roles auditor | All | - | - | - |
| Any user | Own rows | - | - | - |

**Example: policies**

```sql
ALTER TABLE organizational_unit_accounts ENABLE ROW LEVEL SECURITY;

CREATE POLICY organizational_unit_accounts_select ON organizational_unit_accounts FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN', 'ORGANIZATIONAL_UNITS_AUDITOR',
                                   'ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR', 'ROLES_ADMIN', 'ROLES_AUDITOR'))
        OR oun_id IN (SELECT managed_organizational_units())
        OR act_id = current_account_id());

CREATE POLICY organizational_unit_accounts_insert ON organizational_unit_accounts FOR INSERT
    WITH CHECK ((SELECT is_super_admin()) OR oun_id IN (SELECT managed_organizational_units()));

CREATE POLICY organizational_unit_accounts_update ON organizational_unit_accounts FOR UPDATE
    USING ((SELECT is_super_admin()) OR oun_id IN (SELECT managed_organizational_units()));

CREATE POLICY organizational_unit_accounts_delete ON organizational_unit_accounts FOR DELETE
    USING ((SELECT is_super_admin()) OR oun_id IN (SELECT managed_organizational_units()));
```

### `organizational_unit_managers`

| Role | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| SUPER_ADMIN, OU administrator | All | All | All | All |
| OU auditor | All | - | - | - |
| OU manager | Managed OUs | Managed OUs | - | Managed OUs |
| Any user | Own rows | - | - | - |

**Example: policies**

```sql
ALTER TABLE organizational_unit_managers ENABLE ROW LEVEL SECURITY;

CREATE POLICY organizational_unit_managers_select ON organizational_unit_managers FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN', 'ORGANIZATIONAL_UNITS_AUDITOR'))
        OR oun_id IN (SELECT managed_organizational_units())
        OR act_id = current_account_id());

CREATE POLICY organizational_unit_managers_insert ON organizational_unit_managers FOR INSERT
    WITH CHECK ((SELECT is_super_admin())
        OR (SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN'))
        OR oun_id IN (SELECT managed_organizational_units()));

CREATE POLICY organizational_unit_managers_update ON organizational_unit_managers FOR UPDATE
    USING ((SELECT is_super_admin()) OR (SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN')));

CREATE POLICY organizational_unit_managers_delete ON organizational_unit_managers FOR DELETE
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('ORGANIZATIONAL_UNITS_ADMIN'))
        OR oun_id IN (SELECT managed_organizational_units()));
```

**Acceptance criteria**
- An OU administrator can create and delete an OU, and is denied on updating one.
- An OU manager can change the lifecycle of a child OU.
- An OU administrator is denied on changing the lifecycle of an OU.
- Creating an OU as OU administrator still initializes its status.
- An OU manager trying to attach or detach an OU is denied, on their own OUs too.
- An OU manager can attach an account with any role, and cannot move a row to an OU they do not manage.
- An OU administrator can read attached accounts, and is denied on attaching or detaching one.
- `roles_view.deletable` stays correct for a roles administrator.
- A manager can remove themselves, and the last manager of an OU can be removed.

**Dependencies**: #421, #432, #437.

---

## 18. Restrict access to groups according to user rights

**Context**

Today every authenticated user can read and change every group. In the rights model (`document-rls-droits.md`, §3):

- the groups administrator manages all groups;
- an OU manager manages every group of their OUs and child OUs;
- a group manager manages their groups and child groups, and their members;
- an application manager does not manage the groups linked to their applications.

This ticket enables RLS on the group tables. The general requirements of #437 apply.

**Scope**
- New Flyway migration that enables RLS on `groups`, `group_accounts` and `group_managers` and creates the policies described below, one per command.
- Integration tests run with the API database user, for each row of the rights tables, allowed and denied.

**Tables**: `groups`, `group_accounts`, `group_managers`.

### `groups`

| Role | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| SUPER_ADMIN, groups administrator | All | All | All | All |
| Groups auditor | All | - | - | - |
| OU manager | Groups of managed OUs | `oun_id` in managed OUs | Groups of managed OUs | Groups of managed OUs |
| Group manager | Managed groups | `parent_id` in managed groups | Managed groups, `oun_id` and `parent_id` unchanged | `parent_id` in managed groups |
| Accounts administrator, accounts auditor | Groups of accounts | - | - | - |
| Application manager | Groups linked to their applications | - | - | - |
| Any user | Groups they belong to | - | - | - |

**Example: policies**

```sql
ALTER TABLE groups ENABLE ROW LEVEL SECURITY;

CREATE POLICY groups_select ON groups FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('GROUPS_ADMIN', 'GROUPS_AUDITOR'))
        OR grp_id IN (SELECT managed_groups())
        OR grp_id IN (SELECT grp_id FROM group_accounts WHERE act_id = current_account_id())
        OR app_id IN (SELECT managed_applications())
        OR ((SELECT has_global_role('ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR'))
            AND grp_id IN (SELECT grp_id FROM group_accounts)));

CREATE POLICY groups_insert ON groups FOR INSERT
    WITH CHECK ((SELECT is_super_admin())
        OR (SELECT has_global_role('GROUPS_ADMIN'))
        OR oun_id IN (SELECT managed_organizational_units())
        OR parent_id IN (SELECT managed_groups()));

CREATE POLICY groups_update ON groups FOR UPDATE
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('GROUPS_ADMIN'))
        OR grp_id IN (SELECT managed_groups()));

CREATE POLICY groups_delete ON groups FOR DELETE
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('GROUPS_ADMIN'))
        OR oun_id IN (SELECT managed_organizational_units())
        OR parent_id IN (SELECT managed_groups()));

-- A policy cannot compare old and new values: this trigger controls the moves of a group.
-- pg_trigger_depth() = 1 leaves out the ON DELETE SET NULL of the foreign keys.
CREATE FUNCTION f_groups_check_move() RETURNS TRIGGER
    LANGUAGE plpgsql AS
$$
BEGIN
    IF pg_trigger_depth() > 1
        OR (NEW.oun_id, NEW.parent_id) IS NOT DISTINCT FROM (OLD.oun_id, OLD.parent_id)
        OR is_super_admin()
        OR has_global_role('GROUPS_ADMIN') THEN
        RETURN NEW;
    END IF;

    -- Only an OU manager can move a group, and only inside their scope.
    IF (OLD.oun_id IN (SELECT managed_organizational_units())) IS NOT TRUE
        OR (NEW.oun_id IN (SELECT managed_organizational_units())) IS NOT TRUE
        OR (NEW.parent_id IS NOT NULL AND NEW.parent_id NOT IN (SELECT managed_groups())) THEN
        RAISE EXCEPTION 'Moving this group is not allowed' USING ERRCODE = 'insufficient_privilege';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER tg_groups_check_move
    BEFORE UPDATE OF oun_id, parent_id
    ON groups
    FOR EACH ROW
EXECUTE FUNCTION f_groups_check_move();
```

### `group_accounts`

| Role | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| SUPER_ADMIN, groups administrator | All | All | All | All |
| Groups auditor | All | - | - | - |
| OU manager, group manager | Managed groups | Managed groups | Managed groups | Managed groups |
| Accounts administrator, accounts auditor | All | - | - | - |
| Any user | Own rows | - | - | - |

**Example: policies**

```sql
ALTER TABLE group_accounts ENABLE ROW LEVEL SECURITY;

CREATE POLICY group_accounts_select ON group_accounts FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('GROUPS_ADMIN', 'GROUPS_AUDITOR', 'ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR'))
        OR grp_id IN (SELECT managed_groups())
        OR act_id = current_account_id());

CREATE POLICY group_accounts_insert ON group_accounts FOR INSERT
    WITH CHECK ((SELECT is_super_admin())
        OR (SELECT has_global_role('GROUPS_ADMIN'))
        OR grp_id IN (SELECT managed_groups()));

CREATE POLICY group_accounts_update ON group_accounts FOR UPDATE
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('GROUPS_ADMIN'))
        OR grp_id IN (SELECT managed_groups()));

CREATE POLICY group_accounts_delete ON group_accounts FOR DELETE
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('GROUPS_ADMIN'))
        OR grp_id IN (SELECT managed_groups()));
```

### `group_managers`

| Role | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| SUPER_ADMIN, groups administrator | All | All | All | All |
| Groups auditor | All | - | - | - |
| OU manager, group manager | Managed groups | Managed groups | - | Managed groups |
| Any user | Own rows | - | - | - |

**Example: policies**

```sql
ALTER TABLE group_managers ENABLE ROW LEVEL SECURITY;

CREATE POLICY group_managers_select ON group_managers FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('GROUPS_ADMIN', 'GROUPS_AUDITOR'))
        OR grp_id IN (SELECT managed_groups())
        OR act_id = current_account_id());

CREATE POLICY group_managers_insert ON group_managers FOR INSERT
    WITH CHECK ((SELECT is_super_admin())
        OR (SELECT has_global_role('GROUPS_ADMIN'))
        OR grp_id IN (SELECT managed_groups()));

CREATE POLICY group_managers_update ON group_managers FOR UPDATE
    USING ((SELECT is_super_admin()) OR (SELECT has_global_role('GROUPS_ADMIN')));

CREATE POLICY group_managers_delete ON group_managers FOR DELETE
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('GROUPS_ADMIN'))
        OR grp_id IN (SELECT managed_groups()));
```

**Acceptance criteria**
- A group manager can update a managed group, including a child group, and is denied on changing its `oun_id` or `parent_id` (`tg_groups_check_move`).
- A group manager can delete a child group, but not a group they manage directly at the top of their scope.
- An OU manager cannot move a group (`oun_id`, `parent_id`) out of their scope.
- Deleting a group or an OU still applies the `ON DELETE` rule chosen in #429 for the child groups.
- Inheritance through child groups and child OUs is tested.
- An application manager cannot attach or detach an account on a group linked to their application.
- An OU manager creating a group can name themselves manager of this group (#433).
- A manager can remove themselves, and the last manager of a group can be removed.

**Dependencies**: #424, #429, #433, #437.

---

## 19. Restrict access to roles according to user rights

**Context**

Today every authenticated user can read and change every functional role. In the rights model (`document-rls-droits.md`, §3), only the roles administrator manages them. The OU administrator and the OU managers read all roles, to choose the role of an account in an OU, and the other users only read the roles they hold.

This ticket enables RLS on `roles`. The general requirements of #437 apply.

**Scope**
- New Flyway migration that enables RLS on `roles` and creates the policies described below, one per command.
- Integration tests run with the API database user, for each row of the rights table, allowed and denied.

| Role | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| SUPER_ADMIN, roles administrator | All | All | All | All |
| Roles auditor | All | - | - | - |
| OU administrator, OU manager | All | - | - | - |
| OU auditor | All (linked information only: no Roles tab) | - | - | - |
| Accounts administrator, accounts auditor | Roles held by accounts | - | - | - |
| Any user | Roles they hold | - | - | - |

**Example: policies**

```sql
ALTER TABLE roles ENABLE ROW LEVEL SECURITY;

CREATE POLICY roles_select ON roles FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('ROLES_ADMIN', 'ROLES_AUDITOR',
                                   'ORGANIZATIONAL_UNITS_ADMIN', 'ORGANIZATIONAL_UNITS_AUDITOR'))
        OR EXISTS (SELECT managed_organizational_units())
        OR rol_id IN (SELECT rol_id FROM organizational_unit_accounts WHERE act_id = current_account_id())
        OR ((SELECT has_global_role('ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR'))
            AND rol_id IN (SELECT rol_id FROM organizational_unit_accounts)));

CREATE POLICY roles_insert ON roles FOR INSERT
    WITH CHECK ((SELECT is_super_admin()) OR (SELECT has_global_role('ROLES_ADMIN')));

CREATE POLICY roles_update ON roles FOR UPDATE
    USING ((SELECT is_super_admin()) OR (SELECT has_global_role('ROLES_ADMIN')));

CREATE POLICY roles_delete ON roles FOR DELETE
    USING ((SELECT is_super_admin()) OR (SELECT has_global_role('ROLES_ADMIN')));
```

**Acceptance criteria**
- Deleting a role still assigned to an account fails, whatever the caller can see (#423).

**Dependencies**: #423, #437.

---

## 20. Restrict access to applications according to user rights

**Context**

Today every authenticated user can read and change every application, its rules and its application roles. In the rights model (`document-rls-droits.md`, §3):

- the applications administrator creates applications, manages their lifecycle and deletes them, but does not manage their rules nor their application roles;
- an application manager manages their applications, and is the only one to manage their rules and application roles;
- each user only reads their own computed rights.

This ticket enables RLS on the application tables. The general requirements of #437 apply.

**Scope**
- New Flyway migration that enables RLS on `applications`, `application_rules`, `application_roles`, `application_managers` and `computed_rights` and creates the policies described below, one per command.
- Integration tests run with the API database user, for each row of the rights tables, allowed and denied.

**Tables**: `applications`, `application_rules`, `application_roles`, `application_managers`, `computed_rights`.

### `applications`

| Role | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| SUPER_ADMIN, applications administrator | All | All | All | All |
| Applications auditor | All | - | - | - |
| Application manager | Managed applications | - | Managed applications | - |
| Accounts administrator, accounts auditor | Applications linked to accounts, through a `SECURITY DEFINER` helper | - | - | - |
| Any user | Applications they have computed rights on | - | - | - |

**Example: policies**

```sql
ALTER TABLE applications ENABLE ROW LEVEL SECURITY;

CREATE POLICY applications_select ON applications FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('APPLICATIONS_ADMIN', 'APPLICATIONS_AUDITOR'))
        OR app_id IN (SELECT managed_applications())
        OR app_id IN (SELECT app_id FROM computed_rights WHERE act_id = current_account_id())
        OR ((SELECT has_global_role('ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR'))
            AND app_id IN (SELECT applications_with_accounts())));

CREATE POLICY applications_insert ON applications FOR INSERT
    WITH CHECK ((SELECT is_super_admin()) OR (SELECT has_global_role('APPLICATIONS_ADMIN')));

CREATE POLICY applications_update ON applications FOR UPDATE
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('APPLICATIONS_ADMIN'))
        OR app_id IN (SELECT managed_applications()));

CREATE POLICY applications_delete ON applications FOR DELETE
    USING ((SELECT is_super_admin()) OR (SELECT has_global_role('APPLICATIONS_ADMIN')));
```

### `application_rules`

Only application managers manage rules: the applications administrator can only read them.

| Role | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| SUPER_ADMIN | All | All | All | All |
| Applications administrator, applications auditor | All | - | - | - |
| Application manager | Managed applications | Managed applications | Managed applications | Managed applications |

**Example: policies**

```sql
ALTER TABLE application_rules ENABLE ROW LEVEL SECURITY;

CREATE POLICY application_rules_select ON application_rules FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('APPLICATIONS_ADMIN', 'APPLICATIONS_AUDITOR'))
        OR app_id IN (SELECT managed_applications()));

CREATE POLICY application_rules_insert ON application_rules FOR INSERT
    WITH CHECK ((SELECT is_super_admin()) OR app_id IN (SELECT managed_applications()));

CREATE POLICY application_rules_update ON application_rules FOR UPDATE
    USING ((SELECT is_super_admin()) OR app_id IN (SELECT managed_applications()));

CREATE POLICY application_rules_delete ON application_rules FOR DELETE
    USING ((SELECT is_super_admin()) OR app_id IN (SELECT managed_applications()));
```

### `application_roles`

Only application managers manage application roles: the applications administrator can only read them.

| Role | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| SUPER_ADMIN | All | All | All | All |
| Applications administrator, applications auditor | All | - | - | - |
| Application manager | Managed applications | Managed applications | Managed applications | Managed applications |

**Example: policies**

```sql
ALTER TABLE application_roles ENABLE ROW LEVEL SECURITY;

CREATE POLICY application_roles_select ON application_roles FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('APPLICATIONS_ADMIN', 'APPLICATIONS_AUDITOR'))
        OR app_id IN (SELECT managed_applications()));

CREATE POLICY application_roles_insert ON application_roles FOR INSERT
    WITH CHECK ((SELECT is_super_admin()) OR app_id IN (SELECT managed_applications()));

CREATE POLICY application_roles_update ON application_roles FOR UPDATE
    USING ((SELECT is_super_admin()) OR app_id IN (SELECT managed_applications()));

CREATE POLICY application_roles_delete ON application_roles FOR DELETE
    USING ((SELECT is_super_admin()) OR app_id IN (SELECT managed_applications()));
```

### `application_managers`

| Role | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| SUPER_ADMIN, applications administrator | All | All | All | All |
| Applications auditor | All | - | - | - |
| Application manager | Managed applications | Managed applications | - | Managed applications |
| Any user | Own rows | - | - | - |

**Example: policies**

```sql
ALTER TABLE application_managers ENABLE ROW LEVEL SECURITY;

CREATE POLICY application_managers_select ON application_managers FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('APPLICATIONS_ADMIN', 'APPLICATIONS_AUDITOR'))
        OR app_id IN (SELECT managed_applications())
        OR act_id = current_account_id());

CREATE POLICY application_managers_insert ON application_managers FOR INSERT
    WITH CHECK ((SELECT is_super_admin())
        OR (SELECT has_global_role('APPLICATIONS_ADMIN'))
        OR app_id IN (SELECT managed_applications()));

CREATE POLICY application_managers_update ON application_managers FOR UPDATE
    USING ((SELECT is_super_admin()) OR (SELECT has_global_role('APPLICATIONS_ADMIN')));

CREATE POLICY application_managers_delete ON application_managers FOR DELETE
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('APPLICATIONS_ADMIN'))
        OR app_id IN (SELECT managed_applications()));
```

### `computed_rights`

Only sync-api writes this table, through `BYPASSRLS`. Cascades from an application deletion still apply.

| Role | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| SUPER_ADMIN | All | - | - | - |
| Any user | Own rows | - | - | - |

**Example: policies**

```sql
-- Written only by sync-api, through BYPASSRLS. No write policy for the API user.
ALTER TABLE computed_rights ENABLE ROW LEVEL SECURITY;

CREATE POLICY computed_rights_select ON computed_rights FOR SELECT
    USING ((SELECT is_super_admin()) OR act_id = current_account_id());
```

**Acceptance criteria**
- Deleting an application as applications administrator also removes its rules, application roles and computed rights.
- The OPA deployment scheduler still sees pending applications, in a system context (#436).
- A manager can remove themselves, and the last manager of an application can be removed.
- A user never sees another user's computed rights, including as applications administrator or application manager.

**Dependencies**: #434, #437.

---

## 21. Reject actions that the user's roles do not allow

**Context**

Rights are enforced by RLS (#14 to #20): the API does not repeat them in `@PreAuthorize` checks or in the services. It only has to turn the refusals of PostgreSQL into the right HTTP answers.

When a user has no read right on an object, they must not know it exists: a `404` is the expected answer, and RLS already gives it. The other refusals currently end in a `500`:

| Case | Example | PostgreSQL | Expected answer |
|---|---|---|---|
| Cannot read the object | An OU manager on an account outside their OUs | The read returns no row | `404`, already the case |
| Creates or moves a row out of their scope | An OU manager attaching an account to an OU they do not manage | Error `42501` (`insufficient_privilege`) | `403` |
| Can read, but cannot change | An auditor updating an account; an accounts administrator suspending a protected account; an OU administrator renaming an OU | No error: the `UPDATE` or `DELETE` affects 0 rows, and Hibernate throws `ObjectOptimisticLockingFailureException` | `403` |

Tab visibility stays handled by the front (#22).

**Scope**
- In `GlobalExceptionHandler`, map a `DataAccessException` whose SQL state is `42501` to a `403`, with an i18n key.
- In `GlobalExceptionHandler`, map `ObjectOptimisticLockingFailureException` to a `403`, with an i18n key. Entities with a `@Version`, such as `Application`, raise the same exception on a real concurrent update: it then also answers `403`, which is accepted.
- `ApplicationRepository.updatePolicy` is a JPQL `@Modifying` query: it returns 0 updated rows instead of throwing. Check its result and answer `403` when nothing was updated, so that the API never answers success without changing anything.
- No `@PreAuthorize` and no role check in the services: RLS stays the only place where rights are defined.
- Audit endpoints stay readable by every authenticated user.

**Acceptance criteria**
- Each of the three cases of the table returns the expected answer, tested for each role of `document-rls-droits.md`, including an auditor on every write.
- An accounts administrator suspending, updating or deleting a protected account gets `403`.
- Regenerating the policy of an application without the right gets `403`, and the policy is unchanged.
- A user without role and an accounts administrator can read their linked information without any `403`.

**Dependencies**: #14, #15, #17, #18, #19, #20.

---

# Phase 3b: front-end

## 23. Add the Administrations tab

**Context**

Global roles (administrators managers, administrators and auditors of each domain) are granted and revoked from a new **Administrations** tab (`document-rls-droits.md`, §4). Only the SUPER_ADMIN and the administrators managers can see it.

The tab uses the global roles endpoints of #430.

**Scope**

The UI is built like the other pages: JSON modules in `ui/public/modules/` using the LinPulsar plugins, without new Vue component.

- Two new modules, registered in `ui/public/config.json` (`modules`):
  - `AdministrationsPage.json`: list of the global role holders (`LinPulsar/GenericTablePage`), like `RolesPage.json`.
  - `AdministrationCreationPage.json`: form to grant a role (`LinPulsar/GenericCreationPage`), like `RoleCreationPage.json`.
- **List**: one row per role held by an account, from `GET /global-roles` (#430). Columns: role (translated label), last name, first name, email. Filters on last name and email (`text`), and on role (`list` with the 11 values, like the `status` filter of `AccountsPage.json`). Default sort on role, then last name.
- **Revoke**: row action `LinPulsar/ConfirmDialogButton` calling `DELETE /global-roles/{id}`, with a confirmation naming the account, then the table reloads.
- **Grant**: the creation page posts `{ accountId, role }` to `POST /global-roles`, then goes back to the list.
  - The account field uses the account picker of #24, based on `GET /accounts/search` (#16). It must not use `/accounts`: RLS hides most accounts from an administrators manager.
  - The role field is a `List` with the 11 values of `global_roles`. `SUPER_ADMIN` is never proposed.
- **Labels**: new `administrations.json` files in `ui/public/i18n/fr-FR/` and `ui/public/i18n/en-US/`. The role codes are never shown: each one has a translated label.
- **Errors**: `400` (role already held by this account) and `403` (#21) show a clear message, not a generic error.
- **Visibility**: the menu entry and the pages are only available to the SUPER_ADMIN and the administrators managers, using the `acl` field of #22. Another user typing the URL is sent back to the homepage.
- The SUPER_ADMIN and the OU, group and application managers are not managed here.

**Mock-up**

```text
+--------------------------------------------------------------------------------+
| Administrations                                         [ Attribuer un rôle ]  |
+--------------------------------------------------------------------------------+
| Filtres : [ Rôle      ] [ Nom      ] [ E-mail      ]                            |
+------------------------------------+-----------+---------+---------------+-----+
| Rôle                               | Nom       | Prénom  | E-mail        |     |
+------------------------------------+-----------+---------+---------------+-----+
| Gestionnaire des administrateurs   | Martin    | Claire  | c.martin@...  | [x] |
| Administrateur des comptes         | Dupont    | Jean    | j.dupont@...  | [x] |
| Auditeur des comptes               | Bernard   | Luc     | l.bernard@... | [x] |
+------------------------------------+-----------+---------+---------------+-----+
[x] = Retirer, avec une confirmation

Attribuer un rôle (/administrations/new)
  Compte * [ Rechercher par nom, prénom ou e-mail...   v ]   <- account picker (#24)
  Rôle   * [ Administrateur des comptes                v ]
                                        [ Annuler ] [ Attribuer ]
```

**Example: `AdministrationsPage.json`**

```json
{
  "instanceId": "moduleAdministrationsPage",
  "remoteName": "LinPulsar",
  "entity": "global-roles",
  "lifecycleRemote": "LinPulsar/PageLifecycle",
  "routesRemote": "LinPulsar/PageRoutes",
  "i18nRemote": "LinPulsar/EmptyI18n",
  "apiEndpoint": "global-roles",
  "basePath": "/administrations",
  "zones": [
    {
      "zone": "moduleAdministrationsPage.row-actions",
      "plugin": "LinPulsar/ConfirmDialogButton",
      "props": {
        "url": "/global-roles/{{ entity.id }}",
        "method": "DELETE",
        "emitOnSubmit": "global-role-revoked"
      }
    }
  ],
  "options": {
    "layout": "LinPulsar/BaseLayout",
    "addNavigationMenu": true,
    "page": "LinPulsar/GenericTablePage",
    "pagePath": "",
    "idKey": "id",
    "enableActions": true,
    "enableSeeButton": false,
    "creationPagePath": "/administrations/new",
    "reloadTableOn": [
      "global-role-revoked"
    ],
    "filters": [
      {
        "name": "role",
        "type": "list",
        "options": {
          "items": [
            {
              "label": "ADMINISTRATORS_MANAGER",
              "value": "ADMINISTRATORS_MANAGER"
            },
            {
              "label": "ACCOUNTS_ADMIN",
              "value": "ACCOUNTS_ADMIN"
            },
            {
              "label": "ACCOUNTS_AUDITOR",
              "value": "ACCOUNTS_AUDITOR"
            },
            {
              "label": "ORGANIZATIONAL_UNITS_ADMIN",
              "value": "ORGANIZATIONAL_UNITS_ADMIN"
            },
            {
              "label": "ORGANIZATIONAL_UNITS_AUDITOR",
              "value": "ORGANIZATIONAL_UNITS_AUDITOR"
            },
            {
              "label": "GROUPS_ADMIN",
              "value": "GROUPS_ADMIN"
            },
            {
              "label": "GROUPS_AUDITOR",
              "value": "GROUPS_AUDITOR"
            },
            {
              "label": "ROLES_ADMIN",
              "value": "ROLES_ADMIN"
            },
            {
              "label": "ROLES_AUDITOR",
              "value": "ROLES_AUDITOR"
            },
            {
              "label": "APPLICATIONS_ADMIN",
              "value": "APPLICATIONS_ADMIN"
            },
            {
              "label": "APPLICATIONS_AUDITOR",
              "value": "APPLICATIONS_AUDITOR"
            }
          ]
        }
      },
      {
        "name": "lastname",
        "type": "text"
      },
      {
        "name": "email",
        "type": "text"
      }
    ],
    "columns": [
      {
        "label": "columns.role",
        "name": "role",
        "field": "role",
        "sortable": true,
        "align": "left"
      },
      {
        "label": "columns.lastname",
        "name": "lastname",
        "field": "lastname",
        "sortable": true,
        "align": "left"
      },
      {
        "label": "columns.firstname",
        "name": "firstname",
        "field": "firstname",
        "sortable": true,
        "align": "left"
      },
      {
        "label": "columns.email",
        "name": "email",
        "field": "email",
        "sortable": true,
        "align": "left"
      },
      {
        "label": "columns.actions",
        "name": "table_actions",
        "field": "",
        "sortable": false,
        "align": "center"
      }
    ]
  }
}
```

**Example: `AdministrationCreationPage.json`**

```json
{
  "instanceId": "moduleAdministrationCreationPage",
  "remoteName": "LinPulsar",
  "entity": "global-roles",
  "lifecycleRemote": "LinPulsar/PageLifecycle",
  "routesRemote": "LinPulsar/PageRoutes",
  "i18nRemote": "LinPulsar/EmptyI18n",
  "apiEndpoint": "global-roles",
  "basePath": "/administrations",
  "options": {
    "layout": "LinPulsar/BaseLayout",
    "page": "LinPulsar/GenericCreationPage",
    "pagePath": "new",
    "parentPath": "/administrations",
    "successPath": "/administrations",
    "idKey": "id",
    "formSections": [
      {
        "id": "general",
        "fields": [
          {
            "name": "accountId",
            "input": "DynamicList",
            "required": true,
            "inputSettings": {
              "route": "/accounts/search",
              "optionLabel": "{{ lastname }} {{ firstname }} ({{ email }})",
              "optionValue": "{{ id }}",
              "size": 50
            }
          },
          {
            "name": "role",
            "input": "List",
            "required": true,
            "inputSettings": {
              "values": [
                "ADMINISTRATORS_MANAGER",
                "ACCOUNTS_ADMIN",
                "ACCOUNTS_AUDITOR",
                "ORGANIZATIONAL_UNITS_ADMIN",
                "ORGANIZATIONAL_UNITS_AUDITOR",
                "GROUPS_ADMIN",
                "GROUPS_AUDITOR",
                "ROLES_ADMIN",
                "ROLES_AUDITOR",
                "APPLICATIONS_ADMIN",
                "APPLICATIONS_AUDITOR"
              ]
            }
          }
        ]
      }
    ]
  }
}
```

**Example: `i18n/fr-FR/administrations.json` (extract)**

```json
{
  "moduleAdministrationsPage": {
    "NavigationMenu": {
      "label": "Administrations"
    },
    "ButtonsCard": {
      "create": "Attribuer un rôle"
    },
    "roles": {
      "ADMINISTRATORS_MANAGER": "Gestionnaire des administrateurs",
      "ACCOUNTS_ADMIN": "Administrateur des comptes",
      "ACCOUNTS_AUDITOR": "Auditeur des comptes",
      "ORGANIZATIONAL_UNITS_ADMIN": "Administrateur des OU",
      "ORGANIZATIONAL_UNITS_AUDITOR": "Auditeur des OU",
      "GROUPS_ADMIN": "Administrateur des groupes",
      "GROUPS_AUDITOR": "Auditeur des groupes",
      "ROLES_ADMIN": "Administrateur des rôles",
      "ROLES_AUDITOR": "Auditeur des rôles",
      "APPLICATIONS_ADMIN": "Administrateur des applications",
      "APPLICATIONS_AUDITOR": "Auditeur des applications"
    },
    "ConfirmDialogButton": {
      "title": "Retirer",
      "submitSuccess": "Le rôle a été retiré.",
      "ConfirmationDialog": {
        "title": "Retirer le rôle",
        "content": "Voulez-vous vraiment retirer ce rôle à {firstname} {lastname} ?"
      }
    }
  },
  "moduleAdministrationCreationPage": {
    "errors": {
      "400": "Ce compte a déjà ce rôle.",
      "403": "Vous n'avez pas le droit d'attribuer ce rôle."
    }
  }
}
```

The exact props of each plugin (role label translation in the table, error messages) must be checked against the LinPulsar version in use.

**Acceptance criteria**
- As SUPER_ADMIN and as administrators manager: grant an administrator role, then an auditor role, see them in the list, then revoke them (E2E, `tests/features/front/AdministrationsPage.feature` and `AdministrationCreationPage.feature`).
- Granting a role already held shows the `400` message, and the list is unchanged.
- An administrator, an auditor or a user without role does not see the menu entry, and is sent back to the homepage when opening `/administrations`.
- The account picker finds an account the administrators manager cannot read through `/accounts`.
- Every label is translated in French and English.

**Dependencies**: #430, #21, #22, #24.

---

## 24. Manage managers from the OU, group and application pages

**Context**

OU, group and application managers are not named from the Administrations tab, but directly on the object they manage (`document-rls-droits.md`, §4 and §5). The OU, group and application pages get a "Managers" card to list, add and remove them, using the endpoints of #432, #433 and #434.

To name a manager or attach a user, administrators and managers must find any account, even outside their scope and without access to the Accounts tab (§1). They must only see the last name, first name and email of these accounts. The account selection therefore uses the restricted search of #16, and no longer `/accounts`, which RLS filters.

**Scope**

The UI is built like the other pages: JSON modules in `ui/public/modules/` using the LinPulsar plugins, without new Vue component.

- **Managers card**: new `LinPulsar/GenericEditableTableCard` zone in `content.after`, like the accounts card of `GroupDetailsPage.json`, in:

| Module | `find` / `create` | `delete` |
|---|---|---|
| `OrganizationalUnitDetailsPage.json` | `/organizational-units/{{ entity.id }}/managers` | `/organizational-units/{{ entity.id }}/managers/{{ item.accountId }}` |
| `GroupDetailsPage.json` | `/groups/{{ entity.id }}/managers` | `/groups/{{ entity.id }}/managers/{{ item.accountId }}` |
| `ApplicationDetailsPage.json` | `/applications/{{ entity.id }}/managers` | `/applications/{{ entity.id }}/managers/{{ item.accountId }}` |

- Columns: last name, first name, email. Row action: remove, with a confirmation naming the account. A user can remove themselves, and the last manager can be removed.
- Each card has its own `i18nScope` and `uiNamespace` (`<module>.managers`), like the groups card of `AccountDetailsPage.json`, so that its labels do not mix with the accounts card of the same page.
- **Account picker**: a `DynamicList` field on `GET /accounts/search` (#16), showing `lastname firstname (email)`. It is used in:
  - the 3 managers cards;
  - the existing "attach an account" fields of `OrganizationalUnitDetailsPage.json` and `GroupDetailsPage.json`, which currently use `/accounts`;
  - the Administrations creation page (#23).
- Check how `DynamicList` sends the typed text: #16 expects a `term` parameter of at least 2 characters. If `DynamicList` uses another parameter, or loads the list without any text, align the parameter of #16 or adapt the field.
- **Read-only for auditors**: add and remove are only shown to the SUPER_ADMIN, the administrator of the domain and the managers of the object, using the `createAcl` and `deleteAcl` props of #22, for example `["canManageGroup", "{{ entity.id }}"]`. The other users who can read the list, such as the auditor of the domain, see it without buttons.
- **Labels**: new keys in `ui/public/i18n/fr-FR/` and `ui/public/i18n/en-US/` (`organizational-units.json`, `groups.json`, `applications.json`).

**Mock-up**

```text
Page d'un groupe (même principe sur la page d'une OU et d'une application)
+-------------------------+------------------------------------------------------+
| [profil du groupe]      | Comptes                          [ Attacher un compte ] |
|                         | ...                                                  |
|                         +------------------------------------------------------+
|                         | Gestionnaires                [ Ajouter un gestionnaire ] |
|                         | Nom      | Prénom | E-mail          |                |
|                         | Martin   | Claire | c.martin@...    | [ Retirer ]    |
|                         | Dupont   | Jean   | j.dupont@...    | [ Retirer ]    |
+-------------------------+------------------------------------------------------+

Ajouter un gestionnaire
  Compte * [ Rechercher par nom, prénom ou e-mail...   v ]   <- /accounts/search
           Dupont Jean (j.dupont@example.com)
           Durand Marie (m.durand@example.com)
                                        [ Annuler ] [ Ajouter ]
```

**Example: managers card of `GroupDetailsPage.json`**

```json
{
  "zone": "moduleGroupDetailsPage.content.after",
  "plugin": "LinPulsar/GenericEditableTableCard",
  "props": {
    "rowKey": "accountId",
    "i18nScope": "moduleGroupDetailsPage.managers",
    "uiNamespace": "moduleGroupDetailsPage.managers",
    "columns": [
      {
        "name": "lastname",
        "label": "columns.lastname",
        "field": "lastname",
        "align": "left"
      },
      {
        "name": "firstname",
        "label": "columns.firstname",
        "field": "firstname",
        "align": "left"
      },
      {
        "name": "email",
        "label": "columns.email",
        "field": "email",
        "align": "left"
      }
    ],
    "formFields": [
      {
        "name": "accountId",
        "type": "String",
        "input": "DynamicList",
        "required": true,
        "inputSettings": {
          "route": "/accounts/search",
          "optionLabel": "{{ lastname }} {{ firstname }} ({{ email }})",
          "optionValue": "{{ id }}",
          "size": 50
        }
      }
    ],
    "endpoints": {
      "find": "/groups/{{ entity.id }}/managers",
      "create": "/groups/{{ entity.id }}/managers",
      "delete": "/groups/{{ entity.id }}/managers/{{ item.accountId }}"
    }
  }
}
```

**Example: `i18n/fr-FR/groups.json` (extract)**

```json
{
  "moduleGroupDetailsPage": {
    "managers": {
      "GenericEditableTableCard": {
        "title": "Gestionnaires",
        "deleteButton": "Retirer",
        "loadError": "Impossible de charger les gestionnaires du groupe. Veuillez réessayer plus tard.",
        "createSuccess": "Gestionnaire ajouté avec succès.",
        "createError": "Impossible d'ajouter le gestionnaire. Veuillez réessayer plus tard.",
        "deleteSuccess": "Gestionnaire retiré avec succès.",
        "deleteError": "Impossible de retirer le gestionnaire. Veuillez réessayer plus tard.",
        "columns": {
          "lastname": "Nom",
          "firstname": "Prénom",
          "email": "Email"
        },
        "ButtonsCard": {
          "add": "Ajouter un gestionnaire"
        },
        "CreateFormDialog": {
          "title": "Ajouter un gestionnaire",
          "fields": {
            "accountId": {
              "label": "Compte *",
              "validation": {
                "required": "Ce champ est requis."
              }
            }
          }
        },
        "DeleteConfirmationDialog": {
          "title": "Retirer le gestionnaire {lastname} {firstname}",
          "content": "Voulez-vous vraiment retirer {lastname} {firstname} des gestionnaires de ce groupe ?"
        },
        "GenericEntityTable": {
          "noData": "Aucun gestionnaire pour ce groupe."
        }
      }
    }
  }
}
```

The exact props of each plugin (parameter sent by `DynamicList`) must be checked against the LinPulsar version in use.

**Acceptance criteria**
- For each object type (OU, group, application), E2E test: add a manager, see them in the card, then remove them.
- A manager can remove themselves, and the last manager can be removed.
- The auditor of the domain sees the managers without the add and remove buttons.
- The account picker finds an account outside the caller's scope, and only shows its last name, first name and email.
- The "attach an account" fields of the OU and group pages use the account picker.
- Every label is translated in French and English.

**Dependencies**: #16, #21, #22, #432, #433, #434.

---

## 25. Store application data on the LinPulsar user

**Context**

`lin-pulsar-core` already has a user store, `useLinPulsarUserStore` (`src/stores/linPulsarUserStore.ts`). It is filled from the OIDC token by `setUserFromClaims`, and only holds `username`, `email`, `fullName` and `roles`. It is used by `HeaderProfile` in `lin-pulsar` and by `ui/src/boot/auth.ts` in `linid-identity-manager`.

An application cannot store its own data about the user there. For example, LinID needs the permissions returned by `GET /me/permissions` (#435), which are not in the token. The ACL of #22 need this data, through the `user` of their context.

There is no need to create a new store: this ticket adds a generic field to the existing one, so that each application puts what it needs there, without application-specific notion in `lin-pulsar-core`.

**Scope: `lin-pulsar-core`**
- `src/types/linPulsarUser.ts`: add `attributes: Record<string, unknown>` to `LinPulsarUser`.
- `src/stores/linPulsarUserStore.ts`:
  - initial state: `attributes: {}`;
  - `setUserFromClaims` keeps the existing `attributes`, so that a token renewal does not erase the data of the application;
  - new action `setUserAttributes(attributes: Record<string, unknown>)`, merging the given keys into `attributes`;
  - new getter `getUserAttribute<T>(key: string): T | undefined`, to read a typed value in TypeScript, for example in an ACL function.
- The `user` exposed to the templates and to the ACL functions (#22) is `useLinPulsarUserStore().user`: the attributes are available in templates as `{{ user.attributes.<key> }}`.
- Documentation: update `docs/types-and-interfaces.md` and `docs/getting-started.md` (how to fill and read the attributes).
- Unit tests of the store.

```ts
export interface LinPulsarUser {
  username: string;
  email: string;
  fullName: string;
  roles: string[];
  /** Data of the application about the user, free per application. */
  attributes: Record<string, unknown>;
}
```

Usage in an application, for example LinID:

```ts
const userStore = useLinPulsarUserStore();
userStore.setUserAttributes({ permissions: await getMyPermissions() });

const permissions = userStore.getUserAttribute<UserPermissions>('permissions');
```

In an ACL function or a template:

```ts
isSuperAdmin: ({ user }) => (user.attributes.permissions as UserPermissions)?.superAdmin === true,
```

```json
"acl": ["isSuperAdmin"],
"props": { "title": "{{ user.attributes.permissions.globalRoles | join(', ') }}" }
```

**Scope: `lin-pulsar`**
- Upgrade `@linagora/lin-pulsar-core`, and update the test fixtures that build a `LinPulsarUser`, which now need `attributes`.

**Acceptance criteria**
- `setUserAttributes` adds or replaces the given keys, and keeps the other ones.
- `setUserFromClaims` does not erase the attributes.
- `getUserAttribute` returns the value of a key, or `undefined` when it is missing.
- An ACL function and a template can read `user.attributes`.

**Dependencies**: none.

---

## 22. Show only the pages, zones and actions the user is allowed to use (ACL)

**Context**

Today the front shows every tab and every action to every user. With the rights model, each role only has access to some tabs (`document-rls-droits.md`, §2), auditors are read-only, and some actions depend on the object (for example, only the managers of a group can add a manager to it).

The UI is built from JSON modules rendered by LinPulsar. This ticket adds an `acl` field to pages, zones and components, so that each JSON file states who can see what. The API and RLS still enforce the rights (#21): hiding an element is only for usability.

This ticket touches three repositories: `lin-pulsar-core`, `lin-pulsar` and `linid-identity-manager`.

**ACL format**

```json
"acl": ["canManageGroup", "{{ entity.id }}"]
```

- First element: name of a registered ACL function. A `!` prefix negates the result: `["!canManageGroup", "{{ entity.id }}"]`.
- Following elements: arguments, rendered as Nunjucks templates with `{ entity, user }` when the element is displayed.
- No `acl`: the element is always shown, as today.
- Unknown function: the element is hidden, and an error is logged in the console.

**Scope: `lin-pulsar-core`**

1. New service `src/services/aclService.ts`, exported in `src/index.ts`: registry of the ACL functions, with a default `hasRole` function based on the token roles.

```ts
export interface AclContext { user: LinPulsarUser; entity: Record<string, unknown> }
export type AclFunction = (context: AclContext, ...args: string[]) => boolean;

const aclFunctions: Record<string, AclFunction> = {
  hasRole: ({ user }, role) => user.roles.includes(role),
};

export function registerAclFunctions(functions: Record<string, AclFunction>): void {
  Object.assign(aclFunctions, functions);
}
```

2. New composable `src/composables/useLinPulsarAcl.ts`, exported in `src/index.ts`:

```ts
export function useLinPulsarAcl() {
  const userStore = useLinPulsarUserStore();
  const { renderString } = useNunjucks();

  function isAllowed(acl: string[] | undefined, entity: Record<string, unknown> = {}): boolean {
    if (!acl?.length) return true;
    const [rawName, ...templates] = acl;
    const negate = rawName.startsWith('!');
    const fn = aclFunctions[negate ? rawName.slice(1) : rawName];
    if (!fn) {
      console.error(`[LinPulsar Core] Unknown ACL function: ${rawName}`);
      return false;
    }
    const context = { user: userStore.user, entity };
    const allowed = fn(context, ...templates.map((template) => renderString(template, context)));
    return negate ? !allowed : allowed;
  }

  return { isAllowed };
}
```

3. User store: the `user` of the ACL context is `useLinPulsarUserStore().user`, with the `attributes` added by #25.
4. Zones and components:
   - add `acl?: string[]` to `BaseModuleZoneDefinition` (`src/types/module.ts`) and to `BaseLinPulsarZoneEntry` (`src/types/linPulsarZone.ts`);
   - `registerZones` (`src/lifecycle/linPulsarModuleFederation.ts`) passes the `acl` to the zone store, and `isModuleZoneDefinition` checks that it is an array of strings;
   - the `register*` actions of `src/stores/linPulsarZoneStore.ts` accept the `acl`;
   - `src/components/LinPulsarZoneRenderer.vue` filters its entries with `isAllowed(entry.acl, $attrs.entity)`. Its list becomes a `computed`: it is currently computed once, and would not update when a details page loads its entity. When every entry is refused, the existing fallback `<slot>` is rendered, as for an empty zone.
5. Pages and navigation menu:
   - add `acl?: string[]` at the root of the module configuration (`ModuleHostConfig`, `src/types/module.ts`);
   - `toRouteRecordRaw` sets `config.acl` in `meta.acl` **after** `renderMeta`, without rendering it: `renderMeta` renders every template at startup with `config` only, and would lose `user`;
   - `init` adds a `router.beforeEach` guard: a route is refused when one `meta.acl` of the matched records is false, and the user is redirected to a configurable route (default `/`). A page has no entity at this point: its ACL only uses `user`;
   - `ModulePageLifecycle.postInit` (`src/lifecycle/modulePageLifecycle.ts`) copies the `acl` into the menu item, and `NavigationMenuItem` (`src/types/linPulsarUi.ts`) gets an `acl?: string[]` field.
6. Documentation: new `docs/acl.md`, and update `docs/components-plugin-zones.md` and `docs/module-lifecycle.md`.
7. Unit tests: ACL service and composable (allowed, refused, negation, unknown function, templated arguments), renderer filtering and update when the entity changes, route guard, menu item `acl`.

**Scope: `lin-pulsar`**

1. Upgrade `@linagora/lin-pulsar-core` to the version delivering the ACL.
2. `src/components/menu/NavigationMenu.vue`: filter `props.items` with `isAllowed(item.acl)`.
3. **Every component** of `src/components/` and every page of `src/pages/` gets an `acl?: string[]` prop. When it is refused, the component renders nothing, except `EntityLink` (see below). This covers the components used directly inside other components, which are not rendered through a zone. The check uses `useLinPulsarAcl().isAllowed(props.acl, props.entity)`.
4. Components with internal actions get one ACL prop per action, evaluated with the same entity. They are combined with the existing options: an action is shown only when its `enable*` option is true **and** its ACL is allowed.

| Component | New props | Controlled element |
|---|---|---|
| `GenericTablePage` (module `options`) | `createAcl`, `seeAcl` | Create button (`creationPagePath`), see button (`enableSeeButton`) |
| `GenericDetailsPage` (module `options`) | `editAcl`, `actionsAcl` | Edit button (`editPath`), actions (`enableActions`) |
| `GenericEditableTableCard` | `createAcl`, `updateAcl`, `deleteAcl` | Add button, edit and delete row actions |
| `GenericSortableListCard` | `createAcl`, `updateAcl`, `deleteAcl` | Add button, reorder and edit, delete |
| `GenericTreeCard` | `actionsAcl` | Actions (`enableActions`) |
| `EntityProfilePanel` | `updateAcl`, `avatarAcl` | Edit form (`updateEndpoint`), avatar upload and deletion (`importOptions`) |
| `ConfirmDialogButton`, `FormDialogButton`, `RedirectButton`, `MenuButton`, `DropdownButton` | `acl` only | The button itself; the existing `disable` option is kept |
| `EntityAttribute*Field` | `acl` only | The field in a form |
| `EntityLink` | `acl` only | The link: when refused, the label is still shown, as plain text without link (the existing `entity-link--unresolved` rendering), instead of hiding the component |

5. `EntityLink` example, showing the name of the OU to everyone but linking to it only for the users who can open the OU page:

```json
{
  "plugin": "LinPulsar/EntityLink",
  "props": {
    "to": "/organizational-units/{{ entity.id }}",
    "acl": ["hasGlobalRole", "ORGANIZATIONAL_UNITS_ADMIN", "ORGANIZATIONAL_UNITS_AUDITOR"]
  }
}
```

6. Row actions of the tables are zones (`<module>.row-actions`): their `acl` is evaluated by `LinPulsarZoneRenderer` with the row as `entity`, without component change.
7. Documentation: document the `acl` prop and the `*Acl` props of each component.
8. Unit tests: for each component, the element is shown when its ACL is allowed and hidden when refused, including combined with the `enable*` options.

**Scope: `linid-identity-manager`**

1. Upgrade `@linagora/lin-pulsar-core` and the LinPulsar remote in `ui`.
2. `ui/src/boot/auth.ts`: after `setUserFromClaims`, call `GET /me/permissions` (#435), then `userStore.setUserAttributes({ permissions })` (#25).
3. New boot `ui/src/boot/acl.ts`, declared in `ui/quasar.config.ts` after `auth`, registering the LinID functions:

```ts
const permissionsOf = (user: LinPulsarUser) => user.attributes.permissions as UserPermissions;

registerAclFunctions({
  isSuperAdmin: ({ user }) => permissionsOf(user).superAdmin,
  hasGlobalRole: ({ user }, ...roles) =>
    permissionsOf(user).superAdmin || roles.some((role) => permissionsOf(user).globalRoles.includes(role)),
  canManageOrganizationalUnit: ({ user }, id) =>
    permissionsOf(user).superAdmin
      || permissionsOf(user).globalRoles.includes('ORGANIZATIONAL_UNITS_ADMIN')
      || permissionsOf(user).organizationalUnitIds.includes(id),
  canManageGroup: ({ user }, id) =>
    permissionsOf(user).superAdmin
      || permissionsOf(user).globalRoles.includes('GROUPS_ADMIN')
      || permissionsOf(user).groupIds.includes(id),
  canManageApplication: ({ user }, id) =>
    permissionsOf(user).superAdmin
      || permissionsOf(user).globalRoles.includes('APPLICATIONS_ADMIN')
      || permissionsOf(user).applicationIds.includes(id),
});
```

4. `ui/public/modules/*.json`: add the `acl` fields according to `document-rls-droits.md`:
   - at the root of each module, for the tabs of §2 (for example `["hasGlobalRole", "ACCOUNTS_ADMIN", "ACCOUNTS_AUDITOR"]` on `AccountsPage.json`, with the OU managers for their limited view);
   - on the create, edit, delete and lifecycle actions, so that auditors get read-only pages.
5. Landing page: a user without role lands on their own account; an administrators manager lands on the Administrations tab (#23).
6. Tests:
   - E2E per role checking the visible tabs and actions (`tests/features/front/`);
   - opening the URL of a refused page redirects to the landing page.

**Example: module JSON**

A page restricted to the administrators managers:

```json
{
  "instanceId": "moduleAdministrationsPage",
  "acl": ["hasGlobalRole", "ADMINISTRATORS_MANAGER"],
  "options": {
    "page": "LinPulsar/GenericTablePage",
    "createAcl": ["hasGlobalRole", "ADMINISTRATORS_MANAGER"]
  }
}
```

A card readable by everyone who can see the group, with buttons only for its managers:

```json
{
  "zone": "moduleGroupDetailsPage.content.after",
  "plugin": "LinPulsar/GenericEditableTableCard",
  "props": {
    "createAcl": ["canManageGroup", "{{ entity.id }}"],
    "deleteAcl": ["canManageGroup", "{{ entity.id }}"]
  }
}
```

A row action shown only on the rows the user manages (`entity` is the row):

```json
{
  "zone": "moduleGroupsPage.row-actions",
  "plugin": "LinPulsar/ConfirmDialogButton",
  "acl": ["canManageGroup", "{{ entity.id }}"],
  "props": { "url": "/groups/{{ entity.id }}", "method": "DELETE" }
}
```

**Limits**
- ACL functions are synchronous and only read the store, to avoid a network call at each rendering.
- Arguments are rendered as strings: functions compare strings or convert them.

**Acceptance criteria**
- An element with an `acl` is shown only when its function returns `true`, and updates when the entity of the page is loaded.
- A refused page is absent from the menu, and opening its URL redirects to the landing page.
- An unknown ACL function hides the element and logs an error.
- In LinID, each role of `document-rls-droits.md`, §2 only sees its tabs, and auditors see no create, edit, delete or lifecycle action.
- Every component of `lin-pulsar` accepts the `acl` prop, and the components of the table above accept their `*Acl` props.
- Documentation and unit tests are delivered in `lin-pulsar-core` and `lin-pulsar`.

**Dependencies**: #25, #435.
