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

import type { AclFunction, LinPulsarUser } from '@linagora/lin-pulsar-core';
import { createEmptyPermissions } from 'src/services/UserPermissionService';
import type { UserPermissions } from 'src/types/userPermissions';
import type { Router } from 'vue-router';

/**
 * ACL rules of LinID, from the rights model of the RLS: the tabs of each role, the creation rights, and the actions
 * depending on the object. They read the permissions of the user attributes, loaded at boot (see `boot/auth.ts`) and
 * reloaded before each change of page (see `acl/permissions.ts`).
 *
 * They only decide what the interface shows: the API and the row-level security still enforce the rights.
 */

/** Rule reading only the permissions of the user. */
type PermissionRule = (permissions: UserPermissions) => boolean;

/**
 * Returns the permissions of a user, or empty permissions when they were not loaded.
 *
 * @param user The user.
 * @returns The permissions of the user.
 */
function permissionsOf(user: LinPulsarUser): UserPermissions {
  return (
    (user.attributes?.permissions as UserPermissions | undefined) ??
    createEmptyPermissions()
  );
}

/**
 * Tells whether the user holds one of the given global roles. The SUPER_ADMIN holds every role.
 *
 * @param permissions The permissions of the user.
 * @param roles The global roles.
 * @returns `true` when the user holds one of the roles.
 */
function hasAnyRole(permissions: UserPermissions, ...roles: string[]): boolean {
  return (
    permissions.superAdmin ||
    roles.some((role) => permissions.globalRoles.includes(role))
  );
}

/**
 * Tells whether the user manages one of the given organizational units.
 *
 * @param permissions The permissions of the user.
 * @param organizationalUnitIds The identifiers of the organizational units, read from an entity.
 * @returns `true` when the user manages one of them.
 */
function managesOneOf(
  permissions: UserPermissions,
  organizationalUnitIds: unknown
): boolean {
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
 * @param p The permissions of the user.
 * @returns `true` when the user manages an organizational unit.
 */
const managesOrganizationalUnits: PermissionRule = (p) =>
  p.organizationalUnitIds.length > 0;

/**
 * Tells whether the user manages at least one group.
 *
 * @param p The permissions of the user.
 * @returns `true` when the user manages a group.
 */
const managesGroups: PermissionRule = (p) => p.groupIds.length > 0;

/**
 * Tells whether the user manages at least one application.
 *
 * @param p The permissions of the user.
 * @returns `true` when the user manages an application.
 */
const managesApplications: PermissionRule = (p) => p.applicationIds.length > 0;

/** Tabs other than the accounts one. */
const otherTabRules: Record<string, PermissionRule> = {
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
 * @param p The permissions of the user.
 * @returns `true` when the user has an account and no other tab.
 */
const hasOnlyTheirAccount: PermissionRule = (p) =>
  p.accountId !== '' && !Object.values(otherTabRules).some((rule) => rule(p));

const tabRules: Record<string, PermissionRule> = {
  // A user without any other tab gets this one, listing their own account: the row-level security lets them read it
  canAccessAccountTab: (p) =>
    hasAnyRole(p, 'ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR') ||
    managesOrganizationalUnits(p) ||
    hasOnlyTheirAccount(p),
  ...otherTabRules,
};

const creationRules: Record<string, PermissionRule> = {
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
 * @param rule The rule.
 * @returns The ACL function.
 */
const withPermissions =
  (rule: PermissionRule): AclFunction =>
  ({ user }) =>
    rule(permissionsOf(user));

/** ACL functions of LinID, registered by `boot/acl.ts`. LinID roles are not in the token: no rule reads it. */
export const linidAclFunctions: Record<string, AclFunction> = {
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
  // Managers of an organizational unit: also the OU administrator, who names the managers of every organizational unit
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
};

/**
 * Returns the route of a user allowed to use no tab: their own account, or the homepage when they have no LinID account
 * or when no route serves the account pages, such as with a configuration listing no module.
 *
 * @param user The user.
 * @param router The router, whose routes include those of the modules.
 * @returns The fallback route.
 */
export function getFallbackRedirect(
  user: LinPulsarUser,
  router: Pick<Router, 'resolve'>
): string {
  const { accountId } = permissionsOf(user);
  if (!accountId) {
    return '/';
  }
  const accountPath = `/accounts/${accountId}`;
  return router.resolve(accountPath).matched.length > 0 ? accountPath : '/';
}
