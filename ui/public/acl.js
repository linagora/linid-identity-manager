/*
 * Copyright (C) 2026 Linagora
 *
 * This program is free software: you can redistribute it and/or modify it under the terms of the GNU Affero General
 * Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option)
 * any later version, provided you comply with the Additional Terms applicable for LinID Identity Manager software by
 * LINAGORA pursuant to Section 7 of the GNU Affero General Public License, subsections (b), (c), and (e), pursuant to
 * which these Appropriate Legal Notices must notably (i) retain the display of the "LinID™" trademark/logo at the top
 * of the interface window, the display of the “You are using the Open Source and free version of LinID™, powered by
 * Linagora © 2009–2013. Contribute to LinID R&D by subscribing to an Enterprise offer!” infobox and in the e-mails
 * sent with the Program, notice appended to any type of outbound messages (e.g. e-mail and meeting requests) as well
 * as in the LinID Identity Manager user interface, (ii) retain all hypertext links between LinID Identity Manager
 * and https://linid.org/, as well as between LINAGORA and LINAGORA.com, and (iii) refrain from infringing LINAGORA
 * intellectual property rights over its trademarks and commercial brands. Other Additional Terms apply, see
 * <http://www.linagora.com/licenses/> for more details.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied
 * warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU Affero General Public License for more
 * details.
 *
 * You should have received a copy of the GNU Affero General Public License and its applicable Additional Terms for
 * LinID Identity Manager along with this program. If not, see <http://www.gnu.org/licenses/> for the GNU Affero
 * General Public License version 3 and <http://www.linagora.com/licenses/> for the Additional Terms applicable to the
 * LinID Identity Manager software.
 */

// @ts-check

/**
 * ACL functions of LinID, from the rights model of the RLS: the tabs of each role, the creation rights, and the actions
 * depending on the object. They read the permissions of the user attributes, loaded at boot (see `boot/auth.ts`) and
 * reloaded before each change of page (see `acl/permissions.ts`).
 *
 * They only decide what the interface shows: the API and the row-level security still enforce the rights.
 *
 * This file is loaded at startup by lin-pulsar-core (`aclFile` of `config.json`, `/acl.js` by default). It is a plain
 * module that imports nothing: a deployment replaces it by mounting its own file at `/app/spa/acl.js`, and a change
 * applies on the next page load.
 */

/** @typedef {import('@linagora/lin-pulsar-core').AclFile} AclFile */
/** @typedef {import('@linagora/lin-pulsar-core').AclFunction} AclFunction */
/** @typedef {import('@linagora/lin-pulsar-core').LinPulsarUser} LinPulsarUser */
/** @typedef {import('src/types/userPermissions').UserPermissions} UserPermissions */

/**
 * Rule reading only the permissions of the user.
 *
 * @callback PermissionRule
 * @param {UserPermissions} permissions The permissions of the user.
 * @returns {boolean} Whether the rule allows the user.
 */

/**
 * Returns empty permissions: no account, no role, nothing managed. Copy of `createEmptyPermissions` of
 * `src/services/UserPermissionService.ts`, which this file cannot import: keep both in sync.
 *
 * @returns {UserPermissions} The empty permissions.
 */
function createEmptyPermissions() {
  return {
    accountId: '',
    superAdmin: false,
    globalRoles: [],
    organizationalUnitIds: [],
    groupIds: [],
    applicationIds: [],
  };
}

/**
 * Returns the permissions of a user, or empty permissions when they were not loaded.
 *
 * @param {LinPulsarUser} user The user.
 * @returns {UserPermissions} The permissions of the user.
 */
function permissionsOf(user) {
  return (
    /** @type {UserPermissions | undefined} */ (user.attributes?.permissions) ??
    createEmptyPermissions()
  );
}

/**
 * Tells whether the user holds one of the given global roles. The SUPER_ADMIN holds every role.
 *
 * @param {UserPermissions} permissions The permissions of the user.
 * @param {...string} roles The global roles.
 * @returns {boolean} `true` when the user holds one of the roles.
 */
function hasAnyRole(permissions, ...roles) {
  return (
    permissions.superAdmin ||
    roles.some((role) => permissions.globalRoles.includes(role))
  );
}

/**
 * Tells whether the user manages one of the given organizational units.
 *
 * @param {UserPermissions} permissions The permissions of the user.
 * @param {unknown} organizationalUnitIds The identifiers of the organizational units, read from an entity.
 * @returns {boolean} `true` when the user manages one of them.
 */
function managesOneOf(permissions, organizationalUnitIds) {
  return (
    Array.isArray(organizationalUnitIds) &&
    organizationalUnitIds.some((id) =>
      permissions.organizationalUnitIds.includes(id)
    )
  );
}

/**
 * Tells whether the user manages at least one organizational unit.
 *
 * @type {PermissionRule}
 */
const managesOrganizationalUnits = (p) => p.organizationalUnitIds.length > 0;

/**
 * Tells whether the user manages at least one group.
 *
 * @type {PermissionRule}
 */
const managesGroups = (p) => p.groupIds.length > 0;

/**
 * Tells whether the user manages at least one application.
 *
 * @type {PermissionRule}
 */
const managesApplications = (p) => p.applicationIds.length > 0;

/**
 * Tabs other than the accounts one.
 *
 * @type {Record<string, PermissionRule>}
 */
const otherTabRules = {
  canAccessOrganizationalUnitTab: (p) =>
    hasAnyRole(
      p,
      'ORGANIZATIONAL_UNITS_ADMIN',
      'ORGANIZATIONAL_UNITS_AUDITOR'
    ) || managesOrganizationalUnits(p),
  canAccessGroupTab: (p) =>
    hasAnyRole(p, 'GROUPS_ADMIN', 'GROUPS_AUDITOR') ||
    managesOrganizationalUnits(p) ||
    managesGroups(p),
  canAccessRoleTab: (p) =>
    hasAnyRole(
      p,
      'ROLES_ADMIN',
      'ROLES_AUDITOR',
      'ORGANIZATIONAL_UNITS_ADMIN'
    ) || managesOrganizationalUnits(p),
  canAccessApplicationTab: (p) =>
    hasAnyRole(p, 'APPLICATIONS_ADMIN', 'APPLICATIONS_AUDITOR') ||
    managesApplications(p),
  canAccessAdministrationTab: (p) => hasAnyRole(p, 'ADMINISTRATORS_MANAGER'),
};

/**
 * Tells whether the user has a LinID account and no tab other than the accounts one.
 *
 * @type {PermissionRule}
 */
const hasOnlyTheirAccount = (p) =>
  p.accountId !== '' && !Object.values(otherTabRules).some((rule) => rule(p));

/**
 * Tabs of the interface.
 *
 * @type {Record<string, PermissionRule>}
 */
const tabRules = {
  // A user without any other tab gets this one, listing their own account: the row-level security lets them read it
  canAccessAccountTab: (p) =>
    hasAnyRole(p, 'ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR') ||
    managesOrganizationalUnits(p) ||
    hasOnlyTheirAccount(p),
  ...otherTabRules,
};

/**
 * Creation rights.
 *
 * @type {Record<string, PermissionRule>}
 */
const creationRules = {
  canCreateAccount: (p) => hasAnyRole(p, 'ACCOUNTS_ADMIN'),
  canCreateOrganizationalUnit: (p) =>
    hasAnyRole(p, 'ORGANIZATIONAL_UNITS_ADMIN'),
  canCreateGroup: (p) =>
    hasAnyRole(p, 'GROUPS_ADMIN') ||
    managesOrganizationalUnits(p) ||
    managesGroups(p),
  canCreateRole: (p) => hasAnyRole(p, 'ROLES_ADMIN'),
  canCreateApplication: (p) => hasAnyRole(p, 'APPLICATIONS_ADMIN'),
};

/**
 * Turns a rule reading the permissions into an ACL function.
 *
 * @param {PermissionRule} rule The rule.
 * @returns {AclFunction} The ACL function.
 */
const withPermissions =
  (rule) =>
  ({ user }) =>
    rule(permissionsOf(user));

/**
 * ACL file of LinID: its functions are registered by lin-pulsar-core. LinID roles are not in the token: no rule reads
 * it.
 *
 * @type {AclFile}
 */
export default {
  functions: {
    ...Object.fromEntries(
      Object.entries({ ...tabRules, ...creationRules }).map(([name, rule]) => [
        name,
        withPermissions(rule),
      ])
    ),
    isSuperAdmin: ({ user }) => permissionsOf(user).superAdmin,
    hasGlobalRole: ({ user }, ...roles) =>
      hasAnyRole(permissionsOf(user), ...roles),
    // Edition and accounts of an organizational unit: its managers only, as the update and delete policies of the RLS.
    // The RLS also lets the accounts administrator attach an account, when creating it, and the OU administrator only
    // creates and deletes organizational units
    canManageOrganizationalUnit: ({ user }, id) =>
      permissionsOf(user).superAdmin ||
      permissionsOf(user).organizationalUnitIds.includes(id),
    // Managers of an organizational unit: also the OU administrator, who names the managers of every organizational
    // unit
    canManageOrganizationalUnitManagers: ({ user }, id) =>
      hasAnyRole(permissionsOf(user), 'ORGANIZATIONAL_UNITS_ADMIN') ||
      permissionsOf(user).organizationalUnitIds.includes(id),
    canManageGroup: ({ user }, id) =>
      hasAnyRole(permissionsOf(user), 'GROUPS_ADMIN') ||
      permissionsOf(user).groupIds.includes(id),
    canManageApplication: ({ user }, id) =>
      hasAnyRole(permissionsOf(user), 'APPLICATIONS_ADMIN') ||
      permissionsOf(user).applicationIds.includes(id),
    // Links: clickable only when the user can open the target. Managers cards: shown to the same users, those that the
    // managers policy of the RLS lets read the managers of the object
    canSeeOrganizationalUnit: ({ user }, id) =>
      hasAnyRole(
        permissionsOf(user),
        'ORGANIZATIONAL_UNITS_ADMIN',
        'ORGANIZATIONAL_UNITS_AUDITOR'
      ) || permissionsOf(user).organizationalUnitIds.includes(id),
    canSeeGroup: ({ user }, id) =>
      hasAnyRole(permissionsOf(user), 'GROUPS_ADMIN', 'GROUPS_AUDITOR') ||
      permissionsOf(user).groupIds.includes(id),
    canSeeApplication: ({ user }, id) =>
      hasAnyRole(
        permissionsOf(user),
        'APPLICATIONS_ADMIN',
        'APPLICATIONS_AUDITOR'
      ) || permissionsOf(user).applicationIds.includes(id),
    // Account page: the own account of the user, the accounts administrator and auditor, or a manager of one of the
    // organizational units of the account
    canSeeAccount: ({ user, entity }) => {
      const p = permissionsOf(user);
      return (
        (p.accountId !== '' && entity.id === p.accountId) ||
        hasAnyRole(p, 'ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR') ||
        managesOneOf(p, entity.organizationalUnitIds)
      );
    },
    // Account of a row of the computed rights of an application: the link opens the page of the account for the users
    // that canSeeAccount allows without the organizational units of the account, which the row does not give. A
    // manager of one of these units sees the account as text
    canSeeAccountOfComputedRight: ({ user, entity }) => {
      const p = permissionsOf(user);
      return (
        (p.accountId !== '' && entity.accountId === p.accountId) ||
        hasAnyRole(p, 'ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR')
      );
    },
    // Account edition and lifecycle: the accounts administrator or a manager of one of the organizational units of the
    // account, never on an account holding an administrator role, except for the SUPER_ADMIN. The API gives this role
    // only to the users who could update the account, null to the others: an account without it is not editable
    canEditAccount: ({ user, entity }) => {
      const p = permissionsOf(user);
      if (p.superAdmin) {
        return true;
      }
      if (entity.hasAdministratorRole !== false) {
        return false;
      }
      return (
        hasAnyRole(p, 'ACCOUNTS_ADMIN') ||
        managesOneOf(p, entity.organizationalUnitIds)
      );
    },
    // Rules and roles of an application: its managers only, not the applications administrator
    isApplicationManager: ({ user }, id) =>
      permissionsOf(user).superAdmin ||
      permissionsOf(user).applicationIds.includes(id),
  },
};
