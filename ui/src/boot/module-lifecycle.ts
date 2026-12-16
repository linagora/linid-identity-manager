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

import { linPulsarModuleFederation } from '@linagora/lin-pulsar-core';
import ExportApplicationScriptBtn from 'components/btn/ExportApplicationScriptBtn.vue';
import OrganizationalUnitCreateChildBtn from 'components/btn/OrganizationalUnitCreateChildBtn.vue';
import OrganizationalUnitParentField from 'components/field/OrganizationalUnitParentField.vue';
import AccountLifecyclePanel from 'components/panel/AccountLifecyclePanel.vue';
import OrganizationalUnitLifecyclePanel from 'components/panel/OrganizationalUnitLifecyclePanel.vue';
import { appConfig } from './config';
import { defineBoot } from '#q-app';

/** ACL file loaded when the configuration sets none: the one shipped with the application. */
const DEFAULT_ACL_FILE = '/acl.js';

/**
 * Application bootstrapping entry point.
 *
 * Delegates the whole Module Federation setup to the corelib: the remotes, module configuration files and extra zone
 * files declared in the application configuration are registered and loaded, the host-local components are made
 * available to zones, and all lifecycle phases are executed sequentially for each module.
 *
 * The ACL file (`aclFile`, `/acl.js` by default) is loaded, and its ACL functions registered, before the lifecycle
 * phases. Its path is resolved against the root of the application, so that a relative path does not depend on the page
 * the application was opened on. This boot runs after `auth`: the user is set when the `setup` of the file runs.
 *
 * The boot process is asynchronous and blocks application startup until all lifecycle phases have been completed.
 *
 * @param boot - The framework-provided boot context; the router is used to register module routes.
 * @returns Resolves once all modules have completed every lifecycle phase.
 */
export default defineBoot(async ({ router }): Promise<void> => {
  await linPulsarModuleFederation.init({
    router,
    remotes: appConfig.remotes,
    modules: appConfig.modules,
    extraZones: appConfig.extraZones,
    aclFile: new URL(
      appConfig.aclFile || DEFAULT_ACL_FILE,
      window.location.origin
    ).href,
    localComponents: {
      AccountLifecyclePanel,
      ExportApplicationScriptBtn,
      OrganizationalUnitCreateChildBtn,
      OrganizationalUnitLifecyclePanel,
      OrganizationalUnitParentField,
    },
  });
});
