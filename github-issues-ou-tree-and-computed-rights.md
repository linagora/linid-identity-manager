# GitHub issues: organizational unit tree and computed rights

Three issues, ready to copy into GitHub (template: feature request).

---

## Issue 1: [FEATURE] - Display the organizational unit tree below the organizational unit list

### Feature summary

Show the organizational units as a tree, below the table of the organizational unit list page.

### Detailed description

The organizational unit list page only shows a flat table. With a deep hierarchy (company, departments, teams), the
user cannot see how the units are nested without opening them one by one.

LinPulsar already provides the `GenericTreeCard` component, used the same way by other LinID-based projects. The work
is mostly configuration:

- **UI**: add a `LinPulsar/GenericTreeCard` zone to the `moduleOrganizationalUnitsPage.content.after` zone of
  `ui/public/modules/OrganizationalUnitPage.json`:
  - `url`: `/organizational-units`, every page fetched by the component (`nodesQuerySize`: 100);
  - `idKey`: `id`, `parentIdKey`: `parentId`, `typeKey`: `type`;
  - one node type per organizational unit type (`COMPANY`, `DIVISION`, `DEPARTMENT`, `TEAM`) and `root`;
  - search enabled, no actions;
  - a click on a node opens the organizational unit page (`/organizational-units/{{ item.id }}`).
- **i18n**: `moduleOrganizationalUnitsPage.GenericTreeCard` in `fr-FR` and `en-US` (`organizational-units.json`):
  title, load error, empty and no-result labels, search label and hint, node label per type.
- **API**: `GenericTreeCard` builds the tree from a single flat parent property. `GET /organizational-units` only
  returns the `parents` array. Add a `parentId` field to `OrganizationalUnitViewDTO`, filled by
  `OrganizationalUnitMapper` with the first parent of `parents`, `null` for the root.

### Limits

- An organizational unit with several parents is shown once, under its first parent.
- A user who reads only part of the units sees their topmost readable units as roots of the tree.

### Acceptance criteria

- [ ] The organizational unit list page shows the tree below the table, in French and English.
- [ ] The tree shows every readable organizational unit, nested under its parent, with a label per type.
- [ ] Searching filters the tree and keeps the ancestors of the matching units.
- [ ] A click on a node opens the organizational unit page.
- [ ] `GET /organizational-units` returns `parentId`, `null` for the root; the OpenAPI documentation describes it.
- [ ] Unit tests of the mapper cover a unit without parent, with one parent and with several parents.

### Benefits

The hierarchy is visible at a glance, without extra API endpoint.

### Scope

UI configuration, i18n, one API field.

---

## Issue 2: [FEATURE] - List the applications and the computed rights of an account

### Feature summary

For one account, list the applications sync-api computed rights for, with the result: access allowed or not, the
application roles and the claims.

### Detailed description

sync-api writes, for each account and deployed application, the result of the OPA policy and of the claims template in
the `computed_rights` table (`allow`, `roles`, `claims`, `update_date`). Today, nothing in the API or the UI reads it:
neither the user nor an administrator can see which applications an account has access to, and with which roles.

#### Endpoints

Same style as the existing sub-resources of an account (`/accounts/{accountId}/groups`,
`/accounts/{accountId}/organizational-units`).

**`GET /accounts/{accountId}/applications`**: paginated list (`page`, `size`, `sort`).

| Query parameter | Description |
|---|---|
| `allow` | `true` or `false`: only the applications the account can or cannot access. Default: all |
| `name`, `code` | Filter on the application, same matching as `GET /applications` |
| `outdated` | `true`: only the rights waiting for a recomputation (see `outdated` below) |
| `sort` | `name` (default), `code`, `allow`, `computedAt` |

```json
{
  "content": [
    {
      "applicationId": "0f8e6c4a-…",
      "code": "gitlab",
      "name": "GitLab",
      "allow": true,
      "roles": ["developer"],
      "computedAt": "2026-12-16T02:00:41Z",
      "outdated": false
    }
  ],
  "page": { "size": 20, "number": 0, "totalElements": 9, "totalPages": 1 }
}
```

**`GET /accounts/{accountId}/applications/{applicationId}`**: one application, with the claims.

```json
{
  "applicationId": "0f8e6c4a-…",
  "code": "gitlab",
  "name": "GitLab",
  "allow": true,
  "roles": ["developer"],
  "claims": { "sub": "jdupont", "email": "jdupont@example.com", "roles": ["developer"] },
  "computedAt": "2026-12-16T02:00:41Z",
  "outdated": false
}
```

- The claims are only returned by the detail endpoint: they can be large, and the list does not need them.
- `computedAt` is `computed_rights.update_date`, the date of the last successful computation.
- `outdated` is `true` when the payload of the account, the script or the claims template of the application changed
  since that computation (same checksums as `account_computed_rights_view.to_compute`): the rights shown are those of
  the previous version, until the next cycle or a recomputation (`POST /accounts/{id}/recompute-rights`).
- An application with no `computed_rights` row for the account (never computed yet) is not listed.

#### Data

A read-only view, for example `account_application_rights_view`, joining `computed_rights`, `applications`,
`account_payloads` for the `outdated` flag, with `security_invoker = true` so that the row-level security of
`computed_rights` applies.

#### Access rights

| Caller | List and detail |
|---|---|
| The account itself | ✅ |
| SUPER_ADMIN | ✅ |
| `ACCOUNTS_ADMIN`, `ACCOUNTS_AUDITOR` | ✅ |
| Manager of an organizational unit the account is attached to, or of one of its ancestors (`managed_accounts()`) | ✅ |
| Anyone else | `404`, as when the account cannot be read |

Today the policy `computed_rights_select` only lets the SUPER_ADMIN and the account itself read the rows. It has to be
extended to the accounts administrators and auditors and to the managers of the account (`managed_accounts()`). The
policy is shared with issue 3: both should be designed together.

#### UI

- An **Applications** tab on the account page: table with the application name, access (allowed or denied), roles,
  computation date and an "outdated" badge; a click on a row opens a dialog with the claims (JSON).
- The tab also appears on the profile page of the connected user (`/accounts/{own id}`).
- The existing "recompute rights" button of the account refreshes the table once the job is done.

### Acceptance criteria

- [ ] `GET /accounts/{accountId}/applications` returns the paginated computed rights of the account, with the filters
  and the sort above.
- [ ] `GET /accounts/{accountId}/applications/{applicationId}` returns the claims; `404` when the pair has no computed
  rights or cannot be read.
- [ ] `outdated` is `true` after a change of the account payload, of the script or of the claims template, and
  `false` again after the recomputation.
- [ ] The account itself, the SUPER_ADMIN, the accounts administrators and auditors and the managers of the account
  read the rights; any other caller gets `404`. Covered by the row-level security tests.
- [ ] The Applications tab shows the rights on the account page and on the profile of the connected user, in French
  and English.
- [ ] OpenAPI documentation and `docs/` updated.

### Benefits

Users see which applications they can access and with which roles. Administrators and managers can explain an access,
or its absence, without reading the database.

### Scope

API (view, row-level security, endpoints), UI (tab on the account page), documentation.

---

## Issue 3: [FEATURE] - List the accounts and their computed rights on an application

### Feature summary

On the application page, a table of every account sync-api computed rights for on this application, with access,
roles and computation date.

### Detailed description

The other side of issue 2: from an application, see who has access, who has not, and with which roles. It answers the
questions of the application owner ("who is administrator of GitLab?") and lets them check a policy change before and
after its deployment.

#### Endpoints

Same style as the existing sub-resources of an application (`/applications/{applicationId}/managers`,
`/applications/{applicationId}/roles`).

**`GET /applications/{applicationId}/accounts`**: paginated list (`page`, `size`, `sort`).

| Query parameter | Description |
|---|---|
| `allow` | `true` or `false`. Default: all |
| `role` | Only the accounts with this application role (repeatable: any of them) |
| `status` | Status of the account (`ACTIVE`, `SUSPENDED`, `INACTIVE`…), as in `GET /accounts` |
| `search` | Text search on the external id, first name, last name and email |
| `outdated` | `true`: only the rights waiting for a recomputation |
| `sort` | `lastname` (default), `firstname`, `externalId`, `email`, `allow`, `computedAt` |

```json
{
  "content": [
    {
      "accountId": "a1b2…",
      "externalId": "jdupont",
      "firstname": "Jeanne",
      "lastname": "Dupont",
      "email": "jdupont@example.com",
      "status": "ACTIVE",
      "allow": true,
      "roles": ["developer", "maintainer"],
      "computedAt": "2026-12-16T02:00:41Z",
      "outdated": false
    }
  ],
  "page": { "size": 20, "number": 0, "totalElements": 412, "totalPages": 21 }
}
```

**`GET /applications/{applicationId}/accounts/{accountId}`**: one account, with the claims. Same body as the detail
of issue 2, from the application side. Both detail endpoints read the same data: one service, two routes.

- An application has one row per account once deployed: the list can hold every account. Pagination is mandatory, and
  the queries go through the existing index `idx_computed_rights_app_id`.
- Only the deployed applications (script and `deployed_at` set) have computed rights; for the others, the list is
  empty.

#### Access rights

| Caller | List and detail |
|---|---|
| SUPER_ADMIN | ✅ |
| `APPLICATIONS_ADMIN`, `APPLICATIONS_AUDITOR` | ✅ |
| Manager of the application (`managed_applications()`) | ✅ |
| Anyone else | `404`, as when the application cannot be read |

- The `computed_rights_select` policy is extended to these callers on `app_id IN (SELECT managed_applications())`
  and to the global roles above, together with the change of issue 2.
- An application manager reads the rights of accounts they cannot read through `accounts` (row-level security). The
  view must give the identity of the account (external id, names, email, status) without opening `accounts` to them:
  through a `SECURITY DEFINER` function, as `account_identity()` does for the managers and global roles views. Only
  the accounts with computed rights on an application they can read are exposed.
- A click on an account opens its page only when the caller can read it; otherwise the row is not clickable.

#### UI

- An **Accounts** tab on the application page: table with the name, external id, email, account status, access,
  roles, computation date and "outdated" badge; filters on access, role and status, and search.
- A click on a row opens a dialog with the claims.
- The existing "recompute rights" button of the application refreshes the table once the job is done.

### Acceptance criteria

- [ ] `GET /applications/{applicationId}/accounts` returns the paginated accounts with their computed rights, with the
  filters and the sort above.
- [ ] `GET /applications/{applicationId}/accounts/{accountId}` returns the claims; `404` when the pair has no computed
  rights or cannot be read.
- [ ] The SUPER_ADMIN, the applications administrators and auditors and the managers of the application read the
  list; any other caller gets `404`. Covered by the row-level security tests.
- [ ] An application manager sees the identity of the accounts of the list, and nothing more about the accounts they
  cannot read.
- [ ] The list stays fast with 10,000 accounts on one application (one page under 500 ms on the e2e environment).
- [ ] The Accounts tab shows the rights on the application page, in French and English.
- [ ] OpenAPI documentation and `docs/` updated.

### Benefits

Application owners know who has access to their application and with which roles, and can check the effect of a
policy change.

### Scope

API (view, identity function, row-level security, endpoints), UI (tab on the application page), documentation.
