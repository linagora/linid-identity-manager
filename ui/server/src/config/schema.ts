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

import type { FastifyOAuth2Options } from '@fastify/oauth2';
import type { Session } from 'fastify';
import type { LRUCache } from 'lru-cache';

/** Reverse proxy route. */
export interface ProxyRoute {
  /** Public URL prefix. */
  prefix: string;
  /** Base URL of the proxied service. */
  upstream: string;
  /** Keeps the prefix in the upstream path. */
  keepPrefix?: boolean;
  /** Replaces the prefix with this path in the upstream path. */
  rewritePrefix?: string;
  /** Sends the access token of the user session in the `Authorization` header. */
  withAccessToken?: boolean;
}

/** Content of `server-config.json`, with `__APP_ENV__` replaced. */
export interface ServerConfig {
  /** Environment name. */
  environment: string;
  /** Listening options. */
  http: {
    /** Listening port. */
    port: number;
    /** Trusts the `X-Forwarded-*` headers of a reverse proxy, see the `trustProxy` option of Fastify. */
    trustProxy?: boolean | string | string[];
    /** Certificate and private key paths. */
    tls?: {
      /** Path of the certificate. */
      cert: string;
      /** Path of the private key. */
      key: string;
    };
  };
  /** OpenID Connect client used to authenticate users. */
  oidc: {
    /** Options of `@fastify/oauth2`, without `name` (set by the server). */
    oauth2: Omit<FastifyOAuth2Options, 'name'>;
    /** URL of the end session endpoint, where the user is redirected to log out. */
    logoutUrl: string;
    /** URL where the identity provider sends the user back after the logout. */
    postLogoutRedirectUri: string;
    /** The access token is renewed when it expires in less than this number of milliseconds, `30000` by default. */
    refreshMarginMilliseconds?: number;
  };
  /** User session, stored in server memory and identified by a cookie. */
  session: {
    /** Secret used to sign the session cookie, at least 32 characters. */
    secret: string;
    /** Name of the session cookie. */
    cookieName: string;
    /** Sends the session cookie over HTTPS only, `true` by default. */
    secure?: boolean;
    /** `SameSite` attribute of the session cookie, `lax` by default. */
    sameSite?: 'lax' | 'strict' | 'none';
    /** Lifetime of the session cookie from the login, in milliseconds. */
    maxAgeMilliseconds: number;
    /** Options of `lru-cache`, the store of the sessions in memory. */
    lruCache: LRUCache.Options<string, Session, unknown>;
  };
  /** Reverse proxy routes. */
  proxies: ProxyRoute[];
  /** Directory of the built SPA. */
  staticDir: string;
  /** SPA configuration served at `/config.json`, with `__APP_ENV__` substituted. */
  configJsonPath: string;
  /** Cache headers of the static files. */
  cache: {
    /**
     * `Cache-Control` of `index.html`, `config.json` and the JavaScript files (`.js`, `.mjs`) outside `/assets/`,
     * except `remoteEntry-<hash>.js`.
     */
    html: string;
    /** `Cache-Control` of the fingerprinted build output: the files under `/assets/` and `remoteEntry-<hash>.js`. */
    assets: string;
  };
  /** Value of the `Content-Security-Policy` header of `index.html`, no header if not set. */
  contentSecurityPolicy?: string;
}
