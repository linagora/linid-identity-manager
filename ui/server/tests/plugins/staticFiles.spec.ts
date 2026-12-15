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

import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fastify, type FastifyInstance } from 'fastify';
import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import type { ServerConfig } from '../../src/config/schema.js';
import { registerStaticFiles } from '../../src/plugins/staticFiles.js';

const HTML_CACHE = 'no-cache, no-store, must-revalidate';
const ASSETS_CACHE = 'public, max-age=604800, immutable';

describe('Test plugin: static files', () => {
  let staticDir: string;
  let app: FastifyInstance;

  beforeEach(async () => {
    staticDir = mkdtempSync(join(tmpdir(), 'linid-static-files-'));
    mkdirSync(join(staticDir, 'assets'));
    writeFileSync(
      join(staticDir, 'index.html'),
      '<!doctype html><html></html>'
    );
    writeFileSync(join(staticDir, 'config.json'), '{}');
    writeFileSync(
      join(staticDir, 'acl.js'),
      'export default { functions: {} }; // v1'
    );
    writeFileSync(join(staticDir, 'assets', 'app.js'), 'console.log(1);');

    app = fastify();
    registerStaticFiles(app, {
      staticDir,
      configJsonPath: join(staticDir, 'config.json'),
      environment: 'TEST',
      cache: { html: HTML_CACHE, assets: ASSETS_CACHE },
    } as unknown as ServerConfig);
    await app.ready();
  });

  afterEach(async () => {
    await app.close();
    rmSync(staticDir, { recursive: true, force: true });
  });

  it('should serve a .js file outside /assets/ with the Cache-Control of index.html', async () => {
    const response = await app.inject({ method: 'GET', url: '/acl.js' });

    expect(response.statusCode).toBe(200);
    expect(response.headers['cache-control']).toBe(HTML_CACHE);
    expect(response.headers['content-type']).toMatch(/javascript/);
  });

  it('should serve a .js file of /assets/ with the Cache-Control of the assets', async () => {
    const response = await app.inject({ method: 'GET', url: '/assets/app.js' });

    expect(response.statusCode).toBe(200);
    expect(response.headers['cache-control']).toBe(ASSETS_CACHE);
  });

  it('should serve the fingerprinted entry of the module federation with the Cache-Control of the assets', async () => {
    writeFileSync(join(staticDir, 'remoteEntry-B2sd_x-s.js'), 'export {};');

    const response = await app.inject({
      method: 'GET',
      url: '/remoteEntry-B2sd_x-s.js',
    });

    expect(response.statusCode).toBe(200);
    expect(response.headers['cache-control']).toBe(ASSETS_CACHE);
  });

  it('should serve an entry of the module federation without hash with the Cache-Control of index.html', async () => {
    writeFileSync(join(staticDir, 'remoteEntry.js'), 'export {};');

    const response = await app.inject({
      method: 'GET',
      url: '/remoteEntry.js',
    });

    expect(response.statusCode).toBe(200);
    expect(response.headers['cache-control']).toBe(HTML_CACHE);
  });

  it('should serve the new content of a .js file changed on disk without restarting', async () => {
    const before = await app.inject({ method: 'GET', url: '/acl.js' });
    writeFileSync(
      join(staticDir, 'acl.js'),
      'export default { functions: {} }; // v2'
    );
    const after = await app.inject({ method: 'GET', url: '/acl.js' });

    expect(before.body).toContain('// v1');
    expect(after.body).toContain('// v2');
    expect(after.headers['cache-control']).toBe(HTML_CACHE);
  });

  it('should serve a .mjs file outside /assets/ with the Cache-Control of index.html', async () => {
    writeFileSync(
      join(staticDir, 'acl.mjs'),
      'export default { functions: {} };'
    );

    const response = await app.inject({ method: 'GET', url: '/acl.mjs' });

    expect(response.statusCode).toBe(200);
    expect(response.headers['cache-control']).toBe(HTML_CACHE);
    expect(response.headers['content-type']).toMatch(/javascript/);
  });

  it('should answer 404 to a missing .mjs file instead of index.html', async () => {
    const response = await app.inject({ method: 'GET', url: '/missing.mjs' });

    expect(response.statusCode).toBe(404);
  });

  it('should serve an avatar named .js sandboxed, as any avatar', async () => {
    mkdirSync(join(staticDir, 'avatars'));
    writeFileSync(join(staticDir, 'avatars', 'avatar.js'), 'alert(1);');

    const response = await app.inject({
      method: 'GET',
      url: '/avatars/avatar.js',
    });

    expect(response.statusCode).toBe(200);
    expect(response.headers['cache-control']).toBe('no-cache');
    expect(response.headers['x-content-type-options']).toBe('nosniff');
    expect(response.headers['content-security-policy']).toBe(
      "default-src 'none'; sandbox"
    );
  });

  it('should answer 404 to a missing .js file instead of index.html', async () => {
    const response = await app.inject({ method: 'GET', url: '/missing.js' });

    expect(response.statusCode).toBe(404);
    expect(response.json().errorKey).toBe('error.router.unknown.route');
  });

  it('should answer 404 to a missing .js file requested with a query string', async () => {
    const response = await app.inject({
      method: 'GET',
      url: '/missing.js?v=2',
    });

    expect(response.statusCode).toBe(404);
  });

  it('should answer index.html to a page route', async () => {
    const response = await app.inject({ method: 'GET', url: '/accounts/42' });

    expect(response.statusCode).toBe(200);
    expect(response.headers['content-type']).toMatch(/text\/html/);
  });
});
