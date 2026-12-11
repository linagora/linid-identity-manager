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

import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { linidAclFunctions } from 'src/acl/rules';
import { describe, expect, it } from 'vitest';

const MODULES_DIR = join(__dirname, '../../../public/modules');

/**
 * Collects the ACL rules of a module configuration: `acl` and `linkAcl` keys, given as a rule or as a rule per ACL
 * type.
 *
 * @param {unknown} node The configuration, or one of its values.
 * @param {string} path The path of the node, for the error messages.
 * @returns {{ path: string; rule: unknown }[]} The rules found.
 */
const collectRules = (node, path = '') => {
  if (Array.isArray(node)) {
    return node.flatMap((child, index) =>
      collectRules(child, `${path}[${index}]`)
    );
  }
  if (node === null || typeof node !== 'object') {
    return [];
  }
  return Object.entries(node).flatMap(([key, value]) => {
    const childPath = `${path}.${key}`;
    if (key !== 'acl' && key !== 'linkAcl') {
      return collectRules(value, childPath);
    }
    if (Array.isArray(value)) {
      return [{ path: childPath, rule: value }];
    }
    return Object.entries(value).map(([type, rule]) => ({
      path: `${childPath}.${type}`,
      rule,
    }));
  });
};

const rules = readdirSync(MODULES_DIR)
  .filter((file) => file.endsWith('.json'))
  .flatMap((file) =>
    collectRules(
      JSON.parse(readFileSync(join(MODULES_DIR, file), 'utf8')),
      file
    )
  );

describe('Test configurations: ACL of the modules', () => {
  it('should find the ACL rules of the modules', () => {
    expect(rules.length).toBeGreaterThan(20);
  });

  it.each(rules.map(({ path, rule }) => [path, rule]))(
    '%s should call a registered ACL function of LinID',
    (_, rule) => {
      expect(Array.isArray(rule)).toBe(true);
      expect(rule.length).toBeGreaterThan(0);
      expect(rule.every((element) => typeof element === 'string')).toBe(true);

      const name = rule[0].replace(/^!/, '');
      expect(Object.keys(linidAclFunctions)).toContain(name);
    }
  );
});
