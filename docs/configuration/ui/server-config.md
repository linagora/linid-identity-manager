# UI Server Configuration (`server-config.json`)

## 🎯 Purpose

`server-config.json` configures the **UI server** (`ui/server`).

---

## 📍 Location

| Environment   | File                                                                                         |
|---------------|----------------------------------------------------------------------------------------------|
| Development   | `ui/server/server-config.json`                                                               |
| E2E, demo     | Generated from `docker/<env>/resources/server-config.template.json` by `task setup:config`   |

* The path can be changed with `SERVER_CONFIG_PATH`.
* The file is read at startup: **restart the server** after a change.
* `__APP_ENV__` is replaced by the `APP_ENV` environment variable.

---

## 📄 Example

```json
{
  "environment": "__APP_ENV__",
  "http": { "port": 3000, "trustProxy": false },
  "oidc": {
    "oauth2": {
      "credentials": {
        "client": { "id": "linid-im-client", "secret": "linid-im-secret" },
        "options": { "authorizationMethod": "body" }
      },
      "discovery": { "issuer": "https://localhost:8080" },
      "scope": ["openid", "email", "profile", "roles"],
      "callbackUri": "https://localhost:9000/auth/callback",
      "pkce": "S256"
    },
    "logoutUrl": "https://localhost:8080/oauth2/logout",
    "postLogoutRedirectUri": "https://localhost:9000/auth/logged-out"
  },
  "session": {
    "secret": "dev-only-session-secret-do-not-use-in-production",
    "cookieName": "linid",
    "maxAgeMilliseconds": 28800000,
    "lruCache": { "max": 10000, "ttl": 28800000, "ttlAutopurge": true },
    "secure": false
  },
  "proxies": [
    { "prefix": "/backend", "upstream": "https://localhost:8443", "withAccessToken": true },
    {
      "prefix": "/auth/me",
      "upstream": "https://localhost:8080",
      "rewritePrefix": "/oauth2/userinfo",
      "withAccessToken": true
    },
    { "prefix": "/auth", "upstream": "https://localhost:8080" }
  ],
  "staticDir": "../dist/spa",
  "configJsonPath": "../dist/spa/config.json",
  "cache": {
    "html": "no-cache, no-store, must-revalidate",
    "assets": "public, max-age=604800, immutable"
  }
}
```

---

## ⚙️ Parameters

### General

| Parameter               | Description                                                                                               |
|-------------------------|-----------------------------------------------------------------------------------------------------------|
| `environment`           | Environment name, injected in the SPA `/config.json`                                                      |
| `http.port`             | Listening port                                                                                            |
| `http.tls`              | Optional. `cert` and `key` paths (PEM) to listen in HTTPS                                                 |
| `http.trustProxy`       | Optional, `false` by default. See below                                                                   |
| `staticDir`             | Directory of the built SPA                                                                                |
| `configJsonPath`        | SPA configuration served at `/config.json`                                                                |
| `cache.html`            | `Cache-Control` of `index.html`, `/config.json` and the other `.js` and `.mjs` files (see `cache.assets`) |
| `cache.assets`          | `Cache-Control` of the files under `/assets/` and of `remoteEntry-<hash>.js`                              |
| `contentSecurityPolicy` | Optional. `Content-Security-Policy` of `index.html`. See below                                            |

### `http.trustProxy`

Option `trustProxy` of Fastify, passed as is. Set it when the server is behind a reverse proxy that terminates TLS:
the server then receives HTTP, and without it, the session cookie (`secure` by default) is never sent.

| Value                         | Trusted proxies                                                  |
|-------------------------------|------------------------------------------------------------------|
| `false`                       | None: the server is reached directly                             |
| `true`                        | Any client: only if the server cannot be reached without a proxy |
| `"10.0.0.1"`, `"10.0.0.0/8"`  | The proxies with these addresses (string or array)               |

Prefer the addresses of the proxy to `true`.

### `contentSecurityPolicy`

Value of the `Content-Security-Policy` header, sent as is with `index.html`, so for every page of the SPA.

The responses of the `proxies` are not changed: each service keeps its own policy, like the login page of the SSO.

```json
"contentSecurityPolicy": "default-src 'self'; script-src 'self' 'unsafe-eval'; img-src 'self' data:; object-src 'none'; base-uri 'self'; form-action 'self'; frame-ancestors 'none'"
```

* `script-src` must allow `'unsafe-eval'`: Nunjucks compiles the templates of the SPA in the browser, and cannot render
  them without it.
* A remote served from another origin must be allowed in `connect-src` (its manifest), `script-src`, `style-src`,
  `font-src` (if it loads fonts) and `img-src` (if it loads images). Keep `'self'` in each of them: a directive
  replaces `default-src`, so with only the origin of the remote, the SPA can no longer load `/config.json`,
  `/auth/me`, `/backend/*`, its CSS or its fonts.
* The `SupersetWidgetCard` of the catalog displays its dashboard in an iframe: its `supersetDomain` must be allowed in
  `frame-src`.

The E2E and demo configurations use this value, set with the `CONTENT_SECURITY_POLICY` variable.

Adapt this example to the deployment, and check the browser console for blocked resources before using it in production.

### `oidc`

| Parameter                   | Default   | Description                                                                       |
|-----------------------------|-----------|-----------------------------------------------------------------------------------|
| `oauth2`                    | —         | Options of `@fastify/oauth2`, see below                                           |
| `logoutUrl`                 | —         | URL of the logout endpoint of the SSO (`end_session_endpoint`)                    |
| `postLogoutRedirectUri`     | —         | Where the SSO sends the user back after the logout: `{publicUrl}/auth/logged-out` |
| `refreshMarginMilliseconds` | `30000`   | Renews the access token this many milliseconds before it expires                  |

### `oidc.oauth2`

Options of `@fastify/oauth2` (type `FastifyOAuth2Options`), passed as is to the plugin, except `name` set by the server.
All the options are described in the [documentation of `@fastify/oauth2`](https://github.com/fastify/fastify-oauth2#readme).
The main ones:

| Parameter                                   | Description                                                                                        |
|---------------------------------------------|----------------------------------------------------------------------------------------------------|
| `credentials.client.id`                     | Client identifier declared in the SSO                                                              |
| `credentials.client.secret`                 | Client secret declared in the SSO, omitted for a public client                                     |
| `discovery.issuer`                          | URL of the SSO: the endpoints are read from `{issuer}/.well-known/openid-configuration` at startup |
| `credentials.options.authorizationMethod`   | `body` for a public client (no secret) or `client_secret_post`, `header` for `client_secret_basic` |
| `scope`                                     | Requested scopes: array, or string separated by spaces (`openid` is required)                      |
| `callbackUri`                               | `{publicUrl}/auth/callback`, declared as redirect URI in the SSO                                   |
| `pkce`                                      | `S256`                                                                                             |
| `cookie`                                    | Options of the `state`, PKCE verifier and `returnTo` cookies: `httpOnly`, `sameSite`, `secure`     |

`{publicUrl}` is the public URL of the application, without trailing slash (e.g. `https://linid.localtest.me:9000`).

The discovery runs once, when the server starts: the server does not start if the SSO cannot be reached. It only gives
the authorization and token endpoints, `logoutUrl` and the userinfo path of `/auth/me` are still configured.

When the SSO is served by the UI server itself (e.g. LemonLDAP::NG under `/auth` in e2e and demo), its public URL cannot
be reached while the server starts. The discovery then uses its internal URL, with the `Host` of its portal, sent with
every request to the SSO:

```json
"credentials": {
  "client": { "id": "linid-im-client", "secret": "linid-im-secret" },
  "options": { "authorizationMethod": "body" },
  "http": { "headers": { "host": "linid.localtest.me" } }
},
"discovery": { "issuer": "http://auth" }
```

Without discovery, the endpoints can be given with `credentials.auth` (`tokenHost`, `tokenPath`, `authorizePath`), see
the [documentation of `@fastify/oauth2`](https://github.com/fastify/fastify-oauth2#readme).

### `session`

| Parameter            | Default | Description                                                  |
|----------------------|---------|--------------------------------------------------------------|
| `secret`             | —       | Signs the session cookie. **At least 32 characters**         |
| `cookieName`         | —       | Name of the session cookie                                   |
| `maxAgeMilliseconds` | —       | Lifetime of the session cookie from the login, in ms         |
| `lruCache`           | —       | Options of `lru-cache`, see below                            |
| `secure`             | `true`  | Cookie sent over HTTPS only. Set `false` only for plain HTTP |
| `sameSite`           | `lax`   | `lax` (recommended), `strict` or `none`                      |

### `session.lruCache`

The sessions are stored in server memory in a `LRUCache`, created with these options as is (see the documentation of
`lru-cache`). For example:

| Parameter        | Description                                                                                     |
|------------------|-------------------------------------------------------------------------------------------------|
| `max`            | Maximum number of sessions, the least recently used are deleted beyond                          |
| `ttl`            | Lifetime of a session after its last change (login, token renewal), e.g. `maxAgeMilliseconds`   |
| `ttlAutopurge`   | `true` deletes each session as soon as it expires, otherwise only when it is read or evicted    |

### `proxies`

| Parameter           | Default   | Description                                               |
|---------------------|-----------|-----------------------------------------------------------|
| `prefix`            | —         | Public URL prefix                                         |
| `upstream`          | —         | Base URL of the proxied service                           |
| `keepPrefix`        | `false`   | Keeps the prefix in the upstream path                     |
| `rewritePrefix`     | —         | Replaces the prefix with this path in the upstream path   |
| `withAccessToken`   | `false`   | Adds the user's access token, `401` if not logged in      |
