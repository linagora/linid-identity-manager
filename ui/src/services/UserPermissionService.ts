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
import type { UserPermissions } from 'src/types/userPermissions';

/**
 * Creates permissions granting nothing, with new lists.
 *
 * @returns The empty permissions.
 */
export function createEmptyPermissions(): UserPermissions {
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
 * Loads the permissions of the current user from the API.
 *
 * The request does not use the API client of `boot/axios`: the API answers `401` to a user without LinID account, and
 * the interceptor of that client would send them back to the login in a loop.
 *
 * @param timeout The timeout of the request, in milliseconds.
 * @returns The permissions of the current user.
 * @throws {AxiosError} The error of the request.
 */
export async function fetchUserPermissions(
  timeout = 30000
): Promise<UserPermissions> {
  const { data } = await axios.get<UserPermissions>('/backend/me/permissions', {
    timeout,
  });
  return data;
}

/**
 * Returns the permissions of the current user, loaded at boot. On any error, the user gets empty permissions, so that
 * the interface shows them no page instead of failing to start.
 *
 * @returns The permissions of the current user, or empty permissions when they cannot be loaded.
 */
export async function getUserPermissions(): Promise<UserPermissions> {
  try {
    return await fetchUserPermissions();
  } catch (error) {
    console.error(
      'Error during loading the permissions of the current user',
      error
    );
    return createEmptyPermissions();
  }
}
