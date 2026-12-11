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

import axios from 'axios';
import { api } from 'boot/axios';
import {
  createEmptyPermissions,
  fetchUserPermissions,
  getUserPermissions,
} from 'src/services/UserPermissionService';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

vi.mock('axios', () => ({
  default: {
    get: vi.fn(),
  },
}));

vi.mock('boot/axios', () => ({
  api: {
    get: vi.fn(),
  },
}));

const PERMISSIONS = {
  accountId: '11111111-1111-4111-8111-111111111111',
  superAdmin: false,
  globalRoles: ['GROUPS_ADMIN'],
  organizationalUnitIds: ['22222222-2222-4222-8222-222222222222'],
  groupIds: [],
  applicationIds: ['33333333-3333-4333-8333-333333333333'],
};

const EMPTY_PERMISSIONS = {
  accountId: '',
  superAdmin: false,
  globalRoles: [],
  organizationalUnitIds: [],
  groupIds: [],
  applicationIds: [],
};

describe('Test service: UserPermissionService', () => {
  beforeEach(() => {
    vi.mocked(axios.get).mockReset();
    vi.mocked(api.get).mockReset();
    vi.spyOn(console, 'error').mockImplementation(() => {});
  });

  afterEach(() => {
    vi.restoreAllMocks();
  });

  describe('Test function: createEmptyPermissions', () => {
    it('should return permissions granting nothing', () => {
      expect(createEmptyPermissions()).toEqual(EMPTY_PERMISSIONS);
    });

    it('should return new lists at each call', () => {
      const first = createEmptyPermissions();
      first.globalRoles.push('GROUPS_ADMIN');

      expect(createEmptyPermissions().globalRoles).toEqual([]);
    });
  });

  describe('Test function: fetchUserPermissions', () => {
    it('should return the permissions of the current user', async () => {
      vi.mocked(axios.get).mockResolvedValue({ data: PERMISSIONS });

      await expect(fetchUserPermissions()).resolves.toEqual(PERMISSIONS);
      expect(axios.get).toHaveBeenCalledWith('/backend/me/permissions', {
        timeout: 30000,
      });
      expect(api.get).not.toHaveBeenCalled();
    });

    it('should use the given timeout', async () => {
      vi.mocked(axios.get).mockResolvedValue({ data: PERMISSIONS });

      await expect(fetchUserPermissions(3000)).resolves.toEqual(PERMISSIONS);
      expect(axios.get).toHaveBeenCalledWith('/backend/me/permissions', {
        timeout: 3000,
      });
    });

    it('should propagate the errors to the caller', async () => {
      const error = { response: { status: 500 } };
      vi.mocked(axios.get).mockRejectedValue(error);

      await expect(fetchUserPermissions()).rejects.toBe(error);
      expect(console.error).not.toHaveBeenCalled();
    });
  });

  describe('Test function: getUserPermissions', () => {
    it('should return the permissions of the current user', async () => {
      vi.mocked(axios.get).mockResolvedValue({ data: PERMISSIONS });

      const permissions = await getUserPermissions();

      expect(permissions).toEqual(PERMISSIONS);
      expect(axios.get).toHaveBeenCalledWith('/backend/me/permissions', {
        timeout: 30000,
      });
    });

    it('should not call the API client, whose 401 interceptor would loop on the login of a user without account', async () => {
      vi.mocked(axios.get).mockResolvedValue({ data: PERMISSIONS });

      await getUserPermissions();

      expect(api.get).not.toHaveBeenCalled();
    });

    it.each([
      ['the user has no LinID account', { response: { status: 401 } }],
      ['the API fails', { response: { status: 500 } }],
      ['the API cannot be reached', new Error('Network Error')],
    ])(
      'should return empty permissions and log the error when %s',
      async (_, error) => {
        vi.mocked(axios.get).mockRejectedValue(error);

        const permissions = await getUserPermissions();

        expect(permissions).toEqual(EMPTY_PERMISSIONS);
        expect(console.error).toHaveBeenCalledWith(
          'Error during loading the permissions of the current user',
          error
        );
      }
    );
  });
});
