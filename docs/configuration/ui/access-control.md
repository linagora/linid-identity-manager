# UI Access Control

## 🎯 Purpose

This guide explains how the interface shows each user **only the tabs, pages and actions they can use**, and how to
restrict a module configuration with **ACL rules**.

The interface only hides what the user cannot use: the API and the row-level security of the database still enforce
the rights. A hidden button does not prevent calling the API.

---

## 🧩 Permissions of the User

After the login, the interface loads the permissions of the user from `GET /me/permissions`, through the BFF:

| Field                   | Description                                                                         |
| ----------------------- | ----------------------------------------------------------------------------------- |
| `accountId`             | LinId account of the user                                                           |
| `superAdmin`            | Whether the user is the SUPER_ADMIN, who holds every global role                    |
| `globalRoles`           | Global roles of the user (`ACCOUNTS_ADMIN`, `GROUPS_AUDITOR`...)                    |
| `organizationalUnitIds` | Organizational units managed by the user, with their child units                    |
| `groupIds`              | Groups managed by the user, directly or through a managed unit, with their children |
| `applicationIds`        | Applications managed by the user                                                    |

- The permissions are reloaded **before each change of page**, so that a group created by a manager, or a manager
  added to an object, is taken into account on the next page. A change made on the current page, such as adding
  oneself as a manager, shows on the next page.
- The change of page waits for the reload, 3 seconds at most: when the permissions cannot be reloaded in this time,
  the previous ones are kept.
- A user authenticated by the SSO but without LinId account cannot use the interface: the API rejects all their
  requests.

---

## 🗂️ Tabs and Landing Page

| Role                            | Accounts  | OU        | Groups    | Roles     | Applications | Administrations |
| ------------------------------- | --------- | --------- | --------- | --------- | ------------ | --------------- |
| SUPER_ADMIN                     | ✅        | ✅        | ✅        | ✅        | ✅           | ✅              |
| Accounts administrator, auditor | ✅        | ❌        | ❌        | ❌        | ❌           | ❌              |
| OU administrator                | ❌        | ✅        | ❌        | read-only | ❌           | ❌              |
| OU auditor                      | ❌        | read-only | ❌        | ❌        | ❌           | ❌              |
| Manager of an OU                | its scope | its scope | its scope | read-only | ❌           | ❌              |
| Groups administrator, auditor   | ❌        | ❌        | ✅        | ❌        | ❌           | ❌              |
| Manager of a group              | ❌        | ❌        | its scope | ❌        | ❌           | ❌              |
| Roles administrator, auditor    | ❌        | ❌        | ❌        | ✅        | ❌           | ❌              |
| Applications administrator      | ❌        | ❌        | ❌        | ❌        | ✅           | ❌              |
| Manager of an application       | ❌        | ❌        | ❌        | ❌        | its scope    | ❌              |
| Applications auditor            | ❌        | ❌        | ❌        | ❌        | read-only    | ❌              |
| Administrators manager          | ❌        | ❌        | ❌        | ❌        | ❌           | ✅              |
| No role                         | its own   | ❌        | ❌        | ❌        | ❌           | ❌              |

- A user holding several roles gets the tabs of each of them.
- The test logins of the development and E2E environments, and what each one sees, are listed in
  [docker/init-db/README.md](../../../docker/init-db/README.md#scriptsinit_lemonsql).
- Auditors see no create, edit or delete action.
- The administrations tab, which grants and revokes the global roles, is shown to the SUPER_ADMIN and the
  administrators manager only: the API lets no one else read or change the roles of the other accounts.
- A user given no other tab, such as a user without role, gets the accounts tab: it lists only their own account, which
  the row-level security lets every user read.
- After the login, the user lands on the **first tab** they can access, in the order of the `modules` of `config.json`.
  A user given no tab by the configuration lands on **their own account**. The homepage stays reachable through the
  logo and the title of the header.
- Opening the URL of a refused tab, or of the creation page of a refused object, redirects to the landing page.
- Opening an object out of the scope of the user redirects to the landing page with the message
  `<instanceId>.notFoundOrAccessDenied`, for example "Account not found or access denied.".
- An account page is opened by its owner, the accounts administrator and auditor, and the managers of one of its
  organizational units. The other users, such as a manager of a group the account belongs to, are redirected. The
  accounts tab shows the see button only on these accounts: an OU manager also lists the members of the groups of
  their organizational units, without opening them.
- A table shows its actions column only when one of its rows has an action, such as the see button or an edit button.
  The groups, applications and organizational units tabs give every row the see button, with no `see` rule: they keep
  the column even on an empty table, so that their header does not change when the rows load. The roles tab has no
  actions column for the users who cannot edit the roles, and the accounts tab of an OU manager has none when none of
  the listed accounts can be opened.
- The edit form of an account is shown to the accounts administrator and to the managers of one of its organizational
  units, and hidden on an account holding an administrator role, except for the SUPER_ADMIN.
- The edit form and the accounts of an organizational unit are changed by its managers only: the OU administrator
  creates organizational units but does not edit them, as the row-level security of the API. They still name and
  remove the managers of every organizational unit.
- The managers card of an organizational unit, a group or an application is shown only to the users who read its
  managers: the administrator and the auditor of the domain, and the managers of the object. The other users who read
  the object, such as the accounts administrators, do not see the card.
- The applications card of an account, with the applications it is allowed on, is shown on the account page, to the
  users who open it: they are the users the API lets read these rights. The accounts card of an application is shown to
  the users who read the rights on it, the applications administrator and auditor and the managers of the application;
  the name of an account opens its page only for its owner and the accounts administrator and auditor
  (`canSeeAccountOfComputedRight`), since a row does not give the organizational units of the account: a manager of one
  of these units sees the name as text.
- A manager who removes themselves stays on the page. When they no longer read the object, the API answers the reload
  of the managers list with `404`: the card shows the load error toast after the success one, for example "Unable to
  load the application managers. Please try again later.", and an empty list. The card and its buttons disappear on
  the next page.
- The attach dialog of an organizational unit or a group lists every account, page by page, through
  `GET /accounts/search`: the row-level security lets its managers, and the groups administrators, read only the
  accounts of their scope, but attach any account.

The lifecycle actions (activate, suspend, deactivate, etc.) of an account, and its **Recompute rights** button, are
shown to the users who edit it (`canEditAccount`). Those of an organizational unit are shown to its managers
(`canManageOrganizationalUnit`), not to the OU administrator. The other users still see the banners and the info
texts of the lifecycle.

---

## 🔐 ACL Functions

The ACL file of the interface (`ui/public/acl.js`, served at `/acl.js`, see [ACL File](#-acl-file)) defines the
following functions. A module configuration calls them by name in its ACL rules. LinId roles are not in the token: do
not use the `hasRole` function of LinPulsar.

| Function                                                                                                                                                  | Arguments             | Allows                                                                                           |
| --------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------- | ------------------------------------------------------------------------------------------------ |
| `canAccessAccountTab`, `canAccessOrganizationalUnitTab`, `canAccessGroupTab`, `canAccessRoleTab`, `canAccessApplicationTab`, `canAccessAdministrationTab` | —                     | The users having the tab (see the table above); the administrators manager for `Administration`  |
| `canCreateAccount`, `canCreateOrganizationalUnit`, `canCreateGroup`, `canCreateRole`, `canCreateApplication`                                              | —                     | The administrator of the domain; for the groups, also the managers of an OU or a group           |
| `isSuperAdmin`                                                                                                                                            | —                     | The SUPER_ADMIN                                                                                  |
| `hasGlobalRole`                                                                                                                                           | roles                 | The users holding one of the roles                                                               |
| `canManageOrganizationalUnit`                                                                                                                             | id of the object      | The managers of the organizational unit, not the OU administrator                                |
| `canManageOrganizationalUnitManagers`, `canManageGroup`, `canManageApplication`                                                                           | id of the object      | The administrator of the domain and the managers of the object                                   |
| `canSeeOrganizationalUnit`, `canSeeGroup`, `canSeeApplication`                                                                                            | id of the object      | The administrator and the auditor of the domain, and the managers of the object                  |
| `isApplicationManager`                                                                                                                                    | id of the application | The managers of the application, not the applications administrator                              |
| `canSeeAccount`                                                                                                                                           | — (reads the entity)  | The owner of the account, the accounts administrator and auditor, the managers of one of its OUs |
| `canEditAccount`                                                                                                                                          | — (reads the entity)  | The accounts administrator and the managers of one of its OUs, except on a protected account     |
| `canSeeAccountOfComputedRight`                                                                                                                            | — (reads the entity)  | The owner of the account (`accountId` of the row), the accounts administrator and auditor        |

---

## 📄 ACL File

The ACL functions are not built into the interface: lin-pulsar-core loads them at startup from the **ACL file**, a
JavaScript file served with the SPA. A deployment changes them by replacing this file, without rebuilding the image or
restarting the server: the change applies on the next page load.

### Replacing the File

Mount the file over the one of the image, at `/app/spa/acl.js`:

```yaml
services:
  ui:
    image: linagora/linid-ui
    volumes:
      - ./acl.js:/app/spa/acl.js:ro
```

| `config.json` entry | Description                                                                                |
| ------------------- | ------------------------------------------------------------------------------------------ |
| `aclFile`           | Optional, `/acl.js` by default. Path of the ACL file, resolved against the root of the SPA |

- Start from a copy of the file of the image (`ui/public/acl.js`): a function missing from the file hides every element
  that calls it, as any unknown function.
- At each upgrade of the image, port the changes of its `ui/public/acl.js` into the mounted file: an element of the new
  version calling a new function stays hidden until the mounted file defines it, without any error.
- Edit the mounted file **in place**. A bind mount of a single file keeps the old file when an editor replaces it, as
  `sed -i` does, and a Kubernetes `subPath` mount is never updated: mount a directory and point `aclFile` to the file
  in it if the file is replaced.
- The UI server sends the JavaScript files (`.js`, `.mjs`) outside `/assets/`, such as the ACL file, with the
  `Cache-Control` of `index.html` (`cache.html` of [server-config.json](server-config.md)), so that the browser does
  not keep an old version, and answers `404` when one of them is missing.
- When the file cannot be loaded, the browser console logs `[LinPulsar Core] Failed to load ACL file: <file>`, and the
  interface hides every element that has an ACL rule, all the tabs included.

### Format

The file is a JavaScript module that **imports nothing**: the browser cannot resolve `@linagora/lin-pulsar-core` from
it. Its default export holds the ACL functions and, optionally, a `setup` function run once at startup, whose result is
merged into the user attributes:

```js
export default {
  functions: {
    // Same contract as the AclFunction of lin-pulsar-core: synchronous, returns a boolean
    isSuperAdmin: ({ user }) =>
      user.attributes.permissions?.superAdmin === true,
    canManageGroup: ({ user }, id) =>
      user.attributes.permissions?.groupIds.includes(id) === true,
  },
};
```

- The functions read the permissions of the user in `user.attributes.permissions` (see
  [Permissions of the User](#-permissions-of-the-user)). The interface reloads this attribute before each change of
  page: a `setup` must not return a `permissions` attribute, which would be replaced on the next page.
- The format is described in the ACL documentation of
  [lin-pulsar-core](https://github.com/linagora/lin-pulsar-core/blob/main/docs/acl.md#31-acl-file).

### Security

The ACL file runs as code of the page, with the privileges of the user: it can call the API and read the user data.

- It must be provided by the operator of the deployment, never by a user upload, and served from the same origin as
  the SPA, never from an external URL. When the
  [Content Security Policy](server-config.md#contentsecuritypolicy) of the UI server is set, as in the demo and E2E
  configurations, its `script-src 'self'` blocks the other origins; the option is not set by default, and then nothing
  blocks them.
- The ACL rules only hide elements of the interface: the API and the row-level security of the database still enforce
  the rights, whatever the file allows.

---

## ⚙️ Restricting a Module

An ACL rule is an array: the name of a function, prefixed with `!` to negate it, followed by its arguments, rendered
with `{ entity, user }`. The format, and the rules accepted by each LinPulsar component, are described in the ACL
documentation of [lin-pulsar-core](https://github.com/linagora/lin-pulsar-core/blob/main/docs/acl.md) and
[LinPulsar](https://github.com/linagora/lin-pulsar/blob/main/docs/acl.md).

```json
{
  "instanceId": "moduleGroupsPage",
  "acl": ["canAccessGroupTab"],
  "options": {
    "page": "LinPulsar/GenericTablePage",
    "acl": { "create": ["canCreateGroup"] }
  }
}
```

| Where                      | Effect                                                                                |
| -------------------------- | ------------------------------------------------------------------------------------- |
| Root of a list module      | Tab and pages of the module, evaluated without entity                                 |
| Root of a creation module  | Creation page                                                                         |
| `options.acl` of a page    | Actions of the page; `view` of a details page decides whether its entity is displayed |
| Zone entry                 | Display of the entry, evaluated with the entity of the page, or with the row          |
| `props.acl` of a component | Actions of the component, or its display for a component without actions              |

- Do not put an `acl` at the root of a **details** module: it is evaluated without the entity, and would refuse the
  page to the owner of an account or to the manager of an object. Use the `view` type of its `options.acl`.
- The `acl` of a component does not apply to the entries of its zones: each entry carries its own rule.
- Put the rule of a row action on its entry of the `row-actions` zone, not in its `props.acl`. The actions column of a
  table is left out when no row has an action: it counts the see button and the entries allowed by their rule, so a
  component hiding itself through its `props.acl` still counts and leaves an empty column.
