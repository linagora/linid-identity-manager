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
import { appConfig } from 'src/boot/config';
import boot from 'src/boot/module-lifecycle';
import { beforeEach, describe, expect, it, vi } from 'vitest';

vi.mock('@linagora/lin-pulsar-core', () => ({
  linPulsarModuleFederation: { init: vi.fn() },
}));
vi.mock('src/boot/config', () => ({ appConfig: {} }));
vi.mock('components/btn/ExportApplicationScriptBtn.vue', () => ({
  default: {},
}));
vi.mock('components/btn/OrganizationalUnitCreateChildBtn.vue', () => ({
  default: {},
}));
vi.mock('components/field/OrganizationalUnitParentField.vue', () => ({
  default: {},
}));
vi.mock('components/panel/AccountLifecyclePanel.vue', () => ({
  default: {},
}));
vi.mock('components/panel/OrganizationalUnitLifecyclePanel.vue', () => ({
  default: {},
}));

/**
 * Runs the boot file with the given ACL file in the configuration, and returns the ACL file given to `init`.
 *
 * @param {string | undefined} aclFile The `aclFile` entry of the configuration, absent when `undefined`.
 * @returns {Promise<string | undefined>} The `aclFile` option of `init`.
 */
const aclFileGivenToInit = async (aclFile) => {
  if (aclFile === undefined) {
    delete appConfig.aclFile;
  } else {
    appConfig.aclFile = aclFile;
  }
  await boot({ router: {} });
  return linPulsarModuleFederation.init.mock.calls[0][0].aclFile;
};

describe('Test boot: module-lifecycle', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    window.happyDOM.setURL('https://linid.example/accounts/42');
  });

  it('should pass the ACL file of the configuration to init, resolved against the root', async () => {
    expect(await aclFileGivenToInit('/custom/acl.js')).toBe(
      'https://linid.example/custom/acl.js'
    );
  });

  it('should resolve a relative ACL file against the root, not the current page', async () => {
    expect(await aclFileGivenToInit('acl.js')).toBe(
      'https://linid.example/acl.js'
    );
  });

  it('should load /acl.js when the configuration has no aclFile', async () => {
    expect(await aclFileGivenToInit(undefined)).toBe(
      'https://linid.example/acl.js'
    );
  });

  it('should load /acl.js when aclFile is empty', async () => {
    expect(await aclFileGivenToInit('')).toBe('https://linid.example/acl.js');
  });
});
