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
- A manager who removes themselves stays on the page. When they no longer read the object, the API answers the reload
  of the managers list with `404`: the card shows the load error toast after the success one, for example "Unable to
  load the application managers. Please try again later.", and an empty list. The card and its buttons disappear on
  the next page.
- The attach dialog of an organizational unit or a group lists every account, page by page, through
  `GET /accounts/search`: the row-level security lets its managers, and the groups administrators, read only the
  accounts of their scope, but attach any account.

The lifecycle actions of the accounts and of the organizational units are not restricted yet: they will be with the
lifecycle panel of LinPulsar.

---

## 🔐 ACL Functions

The interface registers the following functions (`ui/src/acl/rules.ts`). A module configuration calls them by name in
its ACL rules. LinId roles are not in the token: do not use the `hasRole` function of LinPulsar.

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
