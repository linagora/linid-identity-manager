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

import { getFallbackRedirect, redirectInitialLanding } from 'src/acl/landing';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { START_LOCATION } from 'vue-router';

const mockResolveRedirect = vi.fn();

vi.mock('@linagora/lin-pulsar-core', () => ({
  useLinPulsarAcl: () => ({ resolveRedirect: mockResolveRedirect }),
}));

const HOMEPAGE = { path: '/' };
const ACCOUNTS = { path: '/accounts' };

describe('Test function: redirectInitialLanding', () => {
  beforeEach(() => {
    mockResolveRedirect.mockReset();
    mockResolveRedirect.mockReturnValue('/groups');
  });

  it('should redirect the initial navigation to the homepage to the landing route of the user', () => {
    expect(redirectInitialLanding(HOMEPAGE, START_LOCATION)).toBe('/groups');
  });

  it('should let the user open the homepage from the application', () => {
    expect(redirectInitialLanding(HOMEPAGE, ACCOUNTS)).toBe(true);
    expect(mockResolveRedirect).not.toHaveBeenCalled();
  });

  it('should keep the initial navigation to another page', () => {
    expect(redirectInitialLanding(ACCOUNTS, START_LOCATION)).toBe(true);
    expect(mockResolveRedirect).not.toHaveBeenCalled();
  });

  it.each([
    ['a path', '/'],
    ['a location', { path: '/' }],
  ])(
    'should keep the homepage when the landing route, given as %s, is the homepage',
    (_, landing) => {
      mockResolveRedirect.mockReturnValue(landing);

      expect(redirectInitialLanding(HOMEPAGE, START_LOCATION)).toBe(true);
    }
  );

  it('should redirect to a landing route given as a location', () => {
    mockResolveRedirect.mockReturnValue({ path: '/groups' });

    expect(redirectInitialLanding(HOMEPAGE, START_LOCATION)).toEqual({
      path: '/groups',
    });
  });
});

describe('Test function: getFallbackRedirect', () => {
  const ACCOUNT_ID = '11111111-1111-4111-8111-111111111111';

  /**
   * Builds a LinPulsar user whose permissions name the given account.
   *
   * @param {string} accountId The LinID account of the user.
   * @returns {object} The user.
   */
  const userOfAccount = (accountId) => ({
    attributes: {
      permissions: {
        accountId,
        superAdmin: false,
        globalRoles: [],
        organizationalUnitIds: [],
        groupIds: [],
        applicationIds: [],
      },
    },
  });

  /**
   * Builds a router resolving the given paths only.
   *
   * @param {...string} paths The paths matched by a route.
   * @returns {object} The router.
   */
  const routerMatching = (...paths) => ({
    resolve: (path) => ({ matched: paths.includes(path) ? [{ path }] : [] }),
  });

  it('should redirect to the account of the user', () => {
    expect(
      getFallbackRedirect(
        userOfAccount(ACCOUNT_ID),
        routerMatching('/', `/accounts/${ACCOUNT_ID}`)
      )
    ).toBe(`/accounts/${ACCOUNT_ID}`);
  });

  it('should redirect to the homepage when the user has no account', () => {
    const router = routerMatching('/', '/accounts/');

    expect(getFallbackRedirect(userOfAccount(''), router)).toBe('/');
    expect(getFallbackRedirect({ attributes: {} }, router)).toBe('/');
  });

  it('should redirect to the homepage when no route serves the account', () => {
    expect(
      getFallbackRedirect(userOfAccount(ACCOUNT_ID), routerMatching('/'))
    ).toBe('/');
  });
});
