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

import { execFileSync } from 'node:child_process';
import { copyFileSync, mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { describe, expect, it } from 'vitest';
import aclFile from '../../../public/acl.js';

const ACL_FILE_PATH = join(__dirname, '../../../public/acl.js');

const linidAclFunctions = aclFile.functions;

const ACCOUNT_ID = '11111111-1111-4111-8111-111111111111';
const OTHER_ACCOUNT_ID = '11111111-1111-4111-8111-222222222222';
const OU_ID = '22222222-2222-4222-8222-111111111111';
const OTHER_OU_ID = '22222222-2222-4222-8222-222222222222';
const GROUP_ID = '33333333-3333-4333-8333-111111111111';
const OTHER_GROUP_ID = '33333333-3333-4333-8333-222222222222';
const APPLICATION_ID = '44444444-4444-4444-8444-111111111111';
const OTHER_APPLICATION_ID = '44444444-4444-4444-8444-222222222222';

/**
 * Builds a LinPulsar user holding the given permissions.
 *
 * @param {object} permissions The permissions overriding the empty ones.
 * @returns {object} The user.
 */
const userWith = (permissions = {}) => ({
  username: 'user',
  email: 'user@example.com',
  fullName: 'User',
  roles: [],
  attributes: {
    permissions: {
      accountId: ACCOUNT_ID,
      superAdmin: false,
      globalRoles: [],
      organizationalUnitIds: [],
      groupIds: [],
      applicationIds: [],
      ...permissions,
    },
  },
});

const SUPER_ADMIN = userWith({ superAdmin: true });
const NO_ROLE = userWith();
const withRole = (role) => userWith({ globalRoles: [role] });
const OU_MANAGER = userWith({ organizationalUnitIds: [OU_ID] });
const GROUP_MANAGER = userWith({ groupIds: [GROUP_ID] });
const APPLICATION_MANAGER = userWith({ applicationIds: [APPLICATION_ID] });

/**
 * Evaluates a registered ACL function.
 *
 * @param {string} name The name of the ACL function.
 * @param {object} user The user.
 * @param {object} entity The entity.
 * @param {...string} args The arguments of the rule.
 * @returns {boolean} Whether the rule allows the user.
 */
const evaluate = (name, user, entity = {}, ...args) =>
  linidAclFunctions[name]({ user, entity }, ...args);

/** Names of the ACL functions of the file: the ones called by the module configurations and by the deployments. */
const ACL_FUNCTION_NAMES = [
  'canAccessAccountTab',
  'canAccessOrganizationalUnitTab',
  'canAccessGroupTab',
  'canAccessRoleTab',
  'canAccessApplicationTab',
  'canAccessAdministrationTab',
  'canCreateAccount',
  'canCreateOrganizationalUnit',
  'canCreateGroup',
  'canCreateRole',
  'canCreateApplication',
  'isSuperAdmin',
  'hasGlobalRole',
  'canManageOrganizationalUnit',
  'canManageOrganizationalUnitManagers',
  'canManageGroup',
  'canManageApplication',
  'canSeeOrganizationalUnit',
  'canSeeGroup',
  'canSeeApplication',
  'canSeeAccount',
  'canEditAccount',
  'canSeeAccountOfComputedRight',
  'isApplicationManager',
];

const TABS = [
  'canAccessAccountTab',
  'canAccessOrganizationalUnitTab',
  'canAccessGroupTab',
  'canAccessRoleTab',
  'canAccessApplicationTab',
  'canAccessAdministrationTab',
];

describe('Test file: acl.js', () => {
  describe('Test file', () => {
    it('should define functions only, without setup', () => {
      expect(aclFile.setup).toBeUndefined();
      expect(Object.keys(aclFile.functions).sort()).toEqual(
        [...ACL_FUNCTION_NAMES].sort()
      );
      expect(
        Object.values(aclFile.functions).every(
          (aclFunction) => typeof aclFunction === 'function'
        )
      ).toBe(true);
    });

    it('should load as a native module importing nothing, as in the browser', () => {
      // Copied out of the project, where no node_modules resolves a package that the browser could not resolve either
      const dir = mkdtempSync(join(tmpdir(), 'linid-acl-file-'));
      try {
        const copy = join(dir, 'acl.mjs');
        copyFileSync(ACL_FILE_PATH, copy);

        const output = execFileSync(
          process.execPath,
          [
            '--input-type=module',
            '-e',
            `const { default: aclFile } = await import(${JSON.stringify(pathToFileURL(copy).href)});
            console.log(Object.keys(aclFile.functions).length);`,
          ],
          { encoding: 'utf8', stdio: 'pipe' }
        );

        expect(Number(output.trim())).toBe(
          Object.keys(aclFile.functions).length
        );
      } finally {
        rmSync(dir, { recursive: true, force: true });
      }
    });
  });

  describe('Test tabs', () => {
    it.each([
      ['SUPER_ADMIN', SUPER_ADMIN, TABS],
      [
        'administrators manager',
        withRole('ADMINISTRATORS_MANAGER'),
        ['canAccessAdministrationTab'],
      ],
      ['user without role', NO_ROLE, ['canAccessAccountTab']],
      [
        'accounts administrator',
        withRole('ACCOUNTS_ADMIN'),
        ['canAccessAccountTab'],
      ],
      [
        'accounts auditor',
        withRole('ACCOUNTS_AUDITOR'),
        ['canAccessAccountTab'],
      ],
      [
        'organizational units administrator',
        withRole('ORGANIZATIONAL_UNITS_ADMIN'),
        ['canAccessOrganizationalUnitTab', 'canAccessRoleTab'],
      ],
      [
        'organizational unit manager',
        OU_MANAGER,
        [
          'canAccessAccountTab',
          'canAccessOrganizationalUnitTab',
          'canAccessGroupTab',
          'canAccessRoleTab',
        ],
      ],
      [
        'organizational units auditor',
        withRole('ORGANIZATIONAL_UNITS_AUDITOR'),
        ['canAccessOrganizationalUnitTab'],
      ],
      ['groups administrator', withRole('GROUPS_ADMIN'), ['canAccessGroupTab']],
      ['group manager', GROUP_MANAGER, ['canAccessGroupTab']],
      ['groups auditor', withRole('GROUPS_AUDITOR'), ['canAccessGroupTab']],
      ['roles administrator', withRole('ROLES_ADMIN'), ['canAccessRoleTab']],
      ['roles auditor', withRole('ROLES_AUDITOR'), ['canAccessRoleTab']],
      [
        'applications administrator',
        withRole('APPLICATIONS_ADMIN'),
        ['canAccessApplicationTab'],
      ],
      ['application manager', APPLICATION_MANAGER, ['canAccessApplicationTab']],
      [
        'applications auditor',
        withRole('APPLICATIONS_AUDITOR'),
        ['canAccessApplicationTab'],
      ],
    ])('should give the %s access to its tabs only', (_, user, allowedTabs) => {
      const tabs = TABS.filter((tab) => evaluate(tab, user));

      expect(tabs).toEqual(allowedTabs);
    });

    it('should give no tab to a user without LinID account', () => {
      const tabs = TABS.filter((tab) =>
        evaluate(tab, userWith({ accountId: '' }))
      );

      expect(tabs).toEqual([]);
    });

    it('should give the union of the tabs of several roles', () => {
      const user = userWith({
        globalRoles: ['ACCOUNTS_AUDITOR', 'ROLES_ADMIN'],
        applicationIds: [APPLICATION_ID],
      });

      const tabs = TABS.filter((tab) => evaluate(tab, user));

      expect(tabs).toEqual([
        'canAccessAccountTab',
        'canAccessRoleTab',
        'canAccessApplicationTab',
      ]);
    });
  });

  describe('Test creation', () => {
    const CREATIONS = [
      'canCreateAccount',
      'canCreateOrganizationalUnit',
      'canCreateGroup',
      'canCreateRole',
      'canCreateApplication',
    ];

    it.each([
      ['SUPER_ADMIN', SUPER_ADMIN, CREATIONS],
      ['user without role', NO_ROLE, []],
      [
        'accounts administrator',
        withRole('ACCOUNTS_ADMIN'),
        ['canCreateAccount'],
      ],
      ['accounts auditor', withRole('ACCOUNTS_AUDITOR'), []],
      [
        'organizational units administrator',
        withRole('ORGANIZATIONAL_UNITS_ADMIN'),
        ['canCreateOrganizationalUnit'],
      ],
      ['organizational unit manager', OU_MANAGER, ['canCreateGroup']],
      [
        'organizational units auditor',
        withRole('ORGANIZATIONAL_UNITS_AUDITOR'),
        [],
      ],
      ['groups administrator', withRole('GROUPS_ADMIN'), ['canCreateGroup']],
      ['group manager', GROUP_MANAGER, ['canCreateGroup']],
      ['groups auditor', withRole('GROUPS_AUDITOR'), []],
      ['roles administrator', withRole('ROLES_ADMIN'), ['canCreateRole']],
      ['roles auditor', withRole('ROLES_AUDITOR'), []],
      [
        'applications administrator',
        withRole('APPLICATIONS_ADMIN'),
        ['canCreateApplication'],
      ],
      ['application manager', APPLICATION_MANAGER, []],
      ['applications auditor', withRole('APPLICATIONS_AUDITOR'), []],
      ['administrators manager', withRole('ADMINISTRATORS_MANAGER'), []],
    ])('should let the %s create only its objects', (_, user, allowed) => {
      const creations = CREATIONS.filter((rule) => evaluate(rule, user));

      expect(creations).toEqual(allowed);
    });
  });

  describe('Test global roles', () => {
    it.each([
      ['holds one of the roles', withRole('ROLES_AUDITOR'), true],
      ['is the SUPER_ADMIN', SUPER_ADMIN, true],
      ['holds another role', withRole('GROUPS_ADMIN'), false],
      ['has no role', NO_ROLE, false],
    ])('hasGlobalRole should be %s when the user %s', (_, user, expected) => {
      expect(
        evaluate('hasGlobalRole', user, {}, 'ROLES_ADMIN', 'ROLES_AUDITOR')
      ).toBe(expected);
    });

    it.each([
      ['SUPER_ADMIN', SUPER_ADMIN, true],
      ['administrators manager', withRole('ADMINISTRATORS_MANAGER'), false],
    ])('isSuperAdmin should be %s for the %s', (_, user, expected) => {
      expect(evaluate('isSuperAdmin', user)).toBe(expected);
    });
  });

  describe('Test management of an object', () => {
    it.each([
      ['the SUPER_ADMIN', true, SUPER_ADMIN, OU_ID],
      ['a manager of the organizational unit', true, OU_MANAGER, OU_ID],
      [
        'a manager of another organizational unit',
        false,
        OU_MANAGER,
        OTHER_OU_ID,
      ],
      [
        'the organizational units administrator',
        false,
        withRole('ORGANIZATIONAL_UNITS_ADMIN'),
        OU_ID,
      ],
      [
        'the organizational units auditor',
        false,
        withRole('ORGANIZATIONAL_UNITS_AUDITOR'),
        OU_ID,
      ],
      ['a user without role', false, NO_ROLE, OU_ID],
    ])(
      'canManageOrganizationalUnit for %s should be %s, as the RLS',
      (_, expected, user, id) => {
        expect(evaluate('canManageOrganizationalUnit', user, {}, id)).toBe(
          expected
        );
      }
    );

    it.each([
      [
        'canManageOrganizationalUnitManagers',
        'ORGANIZATIONAL_UNITS_ADMIN',
        OU_MANAGER,
        OU_ID,
        OTHER_OU_ID,
      ],
      [
        'canManageGroup',
        'GROUPS_ADMIN',
        GROUP_MANAGER,
        GROUP_ID,
        OTHER_GROUP_ID,
      ],
      [
        'canManageApplication',
        'APPLICATIONS_ADMIN',
        APPLICATION_MANAGER,
        APPLICATION_ID,
        OTHER_APPLICATION_ID,
      ],
    ])(
      '%s should allow the administrator and the manager of the object only',
      (rule, adminRole, manager, id, otherId) => {
        const auditorRole = adminRole.replace('_ADMIN', '_AUDITOR');

        expect(evaluate(rule, SUPER_ADMIN, {}, id)).toBe(true);
        expect(evaluate(rule, withRole(adminRole), {}, id)).toBe(true);
        expect(evaluate(rule, manager, {}, id)).toBe(true);
        expect(evaluate(rule, manager, {}, otherId)).toBe(false);
        expect(evaluate(rule, withRole(auditorRole), {}, id)).toBe(false);
        expect(evaluate(rule, NO_ROLE, {}, id)).toBe(false);
      }
    );

    it('canManageGroup should refuse the manager of the organizational unit of a group, whose groups are in groupIds', () => {
      expect(evaluate('canManageGroup', OU_MANAGER, {}, GROUP_ID)).toBe(false);
    });

    it.each([
      ['the SUPER_ADMIN', SUPER_ADMIN, APPLICATION_ID, true],
      [
        'a manager of the application',
        APPLICATION_MANAGER,
        APPLICATION_ID,
        true,
      ],
      [
        'a manager of another application',
        APPLICATION_MANAGER,
        OTHER_APPLICATION_ID,
        false,
      ],
      [
        'the applications administrator',
        withRole('APPLICATIONS_ADMIN'),
        APPLICATION_ID,
        false,
      ],
      [
        'the applications auditor',
        withRole('APPLICATIONS_AUDITOR'),
        APPLICATION_ID,
        false,
      ],
    ])('isApplicationManager should allow %s: %s', (_, user, id, expected) => {
      expect(evaluate('isApplicationManager', user, {}, id)).toBe(expected);
    });
  });

  describe('Test links', () => {
    it.each([
      [
        'canSeeOrganizationalUnit',
        'ORGANIZATIONAL_UNITS',
        OU_MANAGER,
        OU_ID,
        OTHER_OU_ID,
      ],
      ['canSeeGroup', 'GROUPS', GROUP_MANAGER, GROUP_ID, OTHER_GROUP_ID],
      [
        'canSeeApplication',
        'APPLICATIONS',
        APPLICATION_MANAGER,
        APPLICATION_ID,
        OTHER_APPLICATION_ID,
      ],
    ])(
      '%s should allow the administrator, the auditor and the manager of the target only',
      (rule, domain, manager, id, otherId) => {
        expect(evaluate(rule, SUPER_ADMIN, {}, id)).toBe(true);
        expect(evaluate(rule, withRole(`${domain}_ADMIN`), {}, id)).toBe(true);
        expect(evaluate(rule, withRole(`${domain}_AUDITOR`), {}, id)).toBe(
          true
        );
        expect(evaluate(rule, manager, {}, id)).toBe(true);
        expect(evaluate(rule, manager, {}, otherId)).toBe(false);
        expect(evaluate(rule, withRole('ACCOUNTS_ADMIN'), {}, id)).toBe(false);
      }
    );
  });

  describe('Test account page', () => {
    const account = (overrides = {}) => ({
      id: OTHER_ACCOUNT_ID,
      organizationalUnitIds: [OTHER_OU_ID, OU_ID],
      hasAdministratorRole: false,
      ...overrides,
    });

    it.each([
      [
        'the owner of the account',
        NO_ROLE,
        account({ id: ACCOUNT_ID, organizationalUnitIds: [] }),
        true,
      ],
      [
        'the accounts administrator',
        withRole('ACCOUNTS_ADMIN'),
        account(),
        true,
      ],
      ['the accounts auditor', withRole('ACCOUNTS_AUDITOR'), account(), true],
      [
        'the manager of one of its organizational units',
        OU_MANAGER,
        account(),
        true,
      ],
      ['the SUPER_ADMIN', SUPER_ADMIN, account(), true],
      ['a group manager', GROUP_MANAGER, account(), false],
      [
        'the organizational units administrator',
        withRole('ORGANIZATIONAL_UNITS_ADMIN'),
        account(),
        false,
      ],
      [
        'the manager of another organizational unit',
        OU_MANAGER,
        account({ organizationalUnitIds: [OTHER_OU_ID] }),
        false,
      ],
      [
        'an OU manager, on an account without organizational unit',
        OU_MANAGER,
        account({ organizationalUnitIds: undefined }),
        false,
      ],
      ['a user without role, on another account', NO_ROLE, account(), false],
    ])('canSeeAccount should allow %s: %s', (_, user, entity, expected) => {
      expect(evaluate('canSeeAccount', user, entity)).toBe(expected);
    });

    it.each([
      ['the owner of the account', NO_ROLE, { accountId: ACCOUNT_ID }, true],
      [
        'the accounts administrator',
        withRole('ACCOUNTS_ADMIN'),
        { accountId: OTHER_ACCOUNT_ID },
        true,
      ],
      [
        'the accounts auditor',
        withRole('ACCOUNTS_AUDITOR'),
        { accountId: OTHER_ACCOUNT_ID },
        true,
      ],
      ['the SUPER_ADMIN', SUPER_ADMIN, { accountId: OTHER_ACCOUNT_ID }, true],
      [
        'an OU manager, the row not giving the organizational units',
        OU_MANAGER,
        { accountId: OTHER_ACCOUNT_ID },
        false,
      ],
      [
        'the applications auditor',
        withRole('APPLICATIONS_AUDITOR'),
        { accountId: OTHER_ACCOUNT_ID },
        false,
      ],
      [
        'a user without role, on another account',
        NO_ROLE,
        { accountId: OTHER_ACCOUNT_ID },
        false,
      ],
    ])(
      'canSeeAccountOfComputedRight should allow %s: %s',
      (_, user, entity, expected) => {
        expect(evaluate('canSeeAccountOfComputedRight', user, entity)).toBe(
          expected
        );
      }
    );

    it.each([
      [
        'the accounts administrator',
        withRole('ACCOUNTS_ADMIN'),
        account(),
        true,
      ],
      [
        'the manager of one of its organizational units',
        OU_MANAGER,
        account(),
        true,
      ],
      ['the SUPER_ADMIN', SUPER_ADMIN, account(), true],
      [
        'the SUPER_ADMIN, on a protected account',
        SUPER_ADMIN,
        account({ hasAdministratorRole: true }),
        true,
      ],
      [
        'the accounts administrator, on a protected account',
        withRole('ACCOUNTS_ADMIN'),
        account({ hasAdministratorRole: true }),
        false,
      ],
      [
        'an OU manager, on a protected account',
        OU_MANAGER,
        account({ hasAdministratorRole: true }),
        false,
      ],
      [
        'the SUPER_ADMIN, on an account without administrator role given',
        SUPER_ADMIN,
        account({ hasAdministratorRole: null }),
        true,
      ],
      [
        'the accounts administrator, on an account without administrator role given',
        withRole('ACCOUNTS_ADMIN'),
        account({ hasAdministratorRole: null }),
        false,
      ],
      [
        'the manager of one of its organizational units, on an account without administrator role given',
        OU_MANAGER,
        account({ hasAdministratorRole: null }),
        false,
      ],
      ['the accounts auditor', withRole('ACCOUNTS_AUDITOR'), account(), false],
      [
        'the manager of another organizational unit',
        OU_MANAGER,
        account({ organizationalUnitIds: [OTHER_OU_ID] }),
        false,
      ],
      [
        'the owner of the account, without role',
        NO_ROLE,
        account({ id: ACCOUNT_ID }),
        false,
      ],
    ])('canEditAccount should allow %s: %s', (_, user, entity, expected) => {
      expect(evaluate('canEditAccount', user, entity)).toBe(expected);
    });
  });

  describe('Test permissions absent', () => {
    const user = {
      username: 'user',
      email: '',
      fullName: '',
      roles: [],
      attributes: {},
    };

    it.each(Object.keys(linidAclFunctions))(
      '%s should refuse a user without permissions',
      (name) => {
        expect(
          evaluate(name, user, { id: '', organizationalUnitIds: [] }, '')
        ).toBe(false);
      }
    );
  });
});
