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

import { useLinPulsarUserStore } from '@linagora/lin-pulsar-core';
import { fetchUserPermissions } from 'src/services/UserPermissionService';
import { START_LOCATION, type RouteLocationNormalized } from 'vue-router';

/**
 * Timeout of the reload, in milliseconds. The navigation waits for the reload: a slow API delays a change of page by
 * this time at most, after which the previous permissions are kept.
 */
export const RELOAD_TIMEOUT = 3000;

/** Number of the last reload started, the reloads being numbered in the order of the navigations. */
let lastStartedReload = 0;

/** Number of the reload whose permissions the store holds. */
let lastAppliedReload = 0;

/**
 * First location of the last navigation that reloaded the permissions: the location it was redirected from by a route
 * record, otherwise its target. A navigation redirected by a guard receives this location as `redirectedFrom` from
 * vue-router.
 */
let lastReloadedNavigation: object | undefined;

/**
 * Route guard reloading the permissions of the current user before they open another page, so that the ACL of that page
 * reads up-to-date permissions: a group created by a manager, whom the API makes one of its managers, or a manager
 * added to an object since the boot.
 *
 * The initial navigation keeps the permissions loaded by `boot/auth.ts`, and a navigation changing only the query of
 * the page, such as the filters of a table, keeps the current ones. A navigation redirected by a guard, such as the ACL
 * guard sending a refused page to the landing route, keeps the permissions just reloaded for the navigation it
 * redirects. When the permissions cannot be reloaded within `RELOAD_TIMEOUT`, the previous ones are kept, and the
 * permissions of a navigation answering after those of a later one are dropped.
 *
 * @param to The target route.
 * @param from The current route.
 * @returns `true`, to keep the navigation, once the permissions are reloaded.
 */
export async function refreshPermissionsOnNavigation(
  to: Pick<RouteLocationNormalized, 'path' | 'redirectedFrom'>,
  from: Pick<RouteLocationNormalized, 'path'>
): Promise<true> {
  if (
    from === START_LOCATION ||
    to.path === from.path ||
    (to.redirectedFrom !== undefined &&
      to.redirectedFrom === lastReloadedNavigation)
  ) {
    return true;
  }

  lastReloadedNavigation = to.redirectedFrom ?? to;
  const reload = ++lastStartedReload;

  try {
    const permissions = await fetchUserPermissions(RELOAD_TIMEOUT);
    if (reload > lastAppliedReload) {
      lastAppliedReload = reload;
      useLinPulsarUserStore().setUserAttributes({ permissions });
    }
  } catch (error) {
    console.error(
      'Error during reloading the permissions of the current user',
      error
    );
  }

  return true;
}
