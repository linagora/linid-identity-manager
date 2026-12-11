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

import {
  RELOAD_TIMEOUT,
  refreshPermissionsOnNavigation,
} from 'src/acl/permissions';
import { fetchUserPermissions } from 'src/services/UserPermissionService';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { START_LOCATION } from 'vue-router';

const mockSetUserAttributes = vi.fn();

vi.mock('@linagora/lin-pulsar-core', () => ({
  useLinPulsarUserStore: () => ({ setUserAttributes: mockSetUserAttributes }),
}));

vi.mock('src/services/UserPermissionService', () => ({
  fetchUserPermissions: vi.fn(),
}));

const PERMISSIONS = {
  accountId: '11111111-1111-4111-8111-111111111111',
  superAdmin: false,
  globalRoles: [],
  organizationalUnitIds: [],
  groupIds: ['33333333-3333-4333-8333-111111111111'],
  applicationIds: [],
};

const GROUPS = { path: '/groups' };
const GROUP = { path: '/groups/33333333-3333-4333-8333-111111111111' };

describe('Test function: refreshPermissionsOnNavigation', () => {
  beforeEach(() => {
    mockSetUserAttributes.mockReset();
    vi.mocked(fetchUserPermissions).mockReset();
    vi.mocked(fetchUserPermissions).mockResolvedValue(PERMISSIONS);
    vi.spyOn(console, 'error').mockImplementation(() => {});
  });

  afterEach(() => {
    vi.restoreAllMocks();
  });

  it('should reload the permissions before opening another page', async () => {
    await expect(refreshPermissionsOnNavigation(GROUP, GROUPS)).resolves.toBe(
      true
    );

    expect(fetchUserPermissions).toHaveBeenCalledOnce();
    expect(fetchUserPermissions).toHaveBeenCalledWith(RELOAD_TIMEOUT);
    expect(mockSetUserAttributes).toHaveBeenCalledWith({
      permissions: PERMISSIONS,
    });
  });

  it('should not reload the permissions on the initial navigation, after the boot loaded them', async () => {
    await expect(
      refreshPermissionsOnNavigation(GROUP, START_LOCATION)
    ).resolves.toBe(true);

    expect(fetchUserPermissions).not.toHaveBeenCalled();
  });

  it('should not reload the permissions when only the query of the page changes', async () => {
    await expect(refreshPermissionsOnNavigation(GROUPS, GROUPS)).resolves.toBe(
      true
    );

    expect(fetchUserPermissions).not.toHaveBeenCalled();
  });

  it('should not wait for the reload longer than a few seconds, the navigation being blocked meanwhile', () => {
    expect(RELOAD_TIMEOUT).toBe(3000);
  });

  it('should keep the previous permissions and the navigation when they cannot be reloaded', async () => {
    const error = { response: { status: 500 } };
    vi.mocked(fetchUserPermissions).mockRejectedValue(error);

    await expect(refreshPermissionsOnNavigation(GROUP, GROUPS)).resolves.toBe(
      true
    );

    expect(mockSetUserAttributes).not.toHaveBeenCalled();
    expect(console.error).toHaveBeenCalledWith(
      'Error during reloading the permissions of the current user',
      error
    );
  });
});
