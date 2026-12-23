# Contrat des plugins SSO

> Note de conception — LinID Identity Manager et linid-im-api-corelib
> Date : 08/12/2026 · Statut : brouillon, à valider
> Complète [configuration-lemonldap.md](./configuration-lemonldap.md), qui reste la référence fonctionnelle pour LemonLDAP::NG.
> SSO analysés : LemonLDAP::NG 2.23.4 (API Manager) et Keycloak (Admin REST API).

## 1. Principe

- LinID Identity Manager (IM) stocke toute la configuration SSO dans sa base, dans un modèle générique.
- Un plugin SSO est un adaptateur **sans état** : il reçoit ce modèle et le traduit en appels à l'API d'administration de son SSO.
- Un seul plugin SSO est actif, choisi dans la configuration d'IM (`sso.provider=lemonldap`).
- `linid-im-api-corelib` contient le contrat : interfaces, modèle, erreurs. IM et les plugins ne dépendent que de lui.
- Le contrat ne contient **aucun nom d'option propre à un SSO**. Le modèle reprend les standards quand ils existent :
  - OIDC : métadonnées client de la RFC 7591 (`redirect_uris`, `grant_types`, `token_endpoint_auth_method`, `jwks_uri`…) ;
  - SAML : métadonnées SAML 2.0 et formats de NameID standard ;
  - CAS : protocole CAS 3.0.

## 2. Comparaison LemonLDAP::NG / Keycloak

### 2.1 Concepts

| Concept LinID | LemonLDAP::NG | Keycloak |
|---|---|---|
| Instance pilotée | Une configuration globale | Un realm (choisi dans la configuration du plugin) |
| Application OIDC | Relying party (`/providers/oidc/rp`) | Client `protocol: openid-connect` |
| Application SAML | Service provider (`/providers/saml/sp`), à partir des métadonnées | Client `protocol: saml`, créé à partir des métadonnées via `client-description-converter` |
| Application CAS | Application CAS (`/providers/cas/app`) | **Non supporté en natif** (extension communautaire) |
| Identifiant chez le SSO | `confKey`, choisi par LinID | UUID interne généré par Keycloak (≠ `clientId`) |
| Compte technique | RP confidentiel, `allowClientCredentialsGrant` | Client confidentiel, `serviceAccountsEnabled`, flux utilisateur désactivés |
| Scopes exposés par une application | `scopeRules` sur le client appelant + `additionalAudiences` | Client scopes du realm, avec un mapper d'audience, affectés au client appelant |
| Méthode d'authentification client | `authMethod` | `clientAuthenticatorType` (`client-secret`, `client-jwt`, `client-secret-jwt`, `client-x509`) |
| Génération du secret | **Par LinID** (l'API ne génère pas) | **Par Keycloak** (`POST /clients/{id}/client-secret`) |
| Rotation du secret | Remplacement, courte coupure | Remplacement, ou rotation avec période de grâce (client policies) |
| Expiration d'un compte technique | Règle `checkDate(...)` | **Pas d'équivalent natif** : désactivation (`enabled: false`) |
| Désactivation | `rule: "0"` | `enabled: false` |
| Durée de vie des jetons par client | `accessTokenExpiration`, `IDTokenExpiration` | Attributs `access.token.lifespan`, `client.session.*` |
| PKCE | `requirePKCE` | Attribut `pkce.code.challenge.method` |
| Menu du portail | Catégories et applications (`/menu/cat`, `/menu/app`) | Pas de menu : console de compte (`name`, `baseUrl`, `description`, `alwaysDisplayInConsole`), sans catégorie |
| Configuration générale | Clés de configuration (`/config`, ticket #100) | `RealmRepresentation` (`PUT /admin/realms/{realm}` partiel) |
| Clés de signature | Jeux séparés OIDC et SAML ; trois emplacements (ancienne, courante, en attente) (#101) | Clés du realm communes aux protocoles (`GET /keys`) ; statuts `ACTIVE` / `PASSIVE` / `DISABLED`, priorité par fournisseur de clés |
| Version de la configuration | `cfgNum` (#103) | Aucune (les événements d'administration ont un id) |
| Écriture concurrente | Échec de l'enregistrement, `409` avec #103 | Dernière écriture gagnante ; `409` seulement sur un doublon |
| Erreurs de validation | `400` + message de `Conf::Parser` | `400` + `errorMessage` |
| Authentification de l'adaptateur | mTLS sur le site `manager-api` | Jeton `client_credentials` d'un compte de service avec les rôles `realm-management` |

### 2.2 Conséquences sur le contrat

1. **L'identifiant externe est renvoyé par le plugin**, jamais calculé par IM : Keycloak impose un UUID. IM le stocke et le redonne à chaque appel.
2. **Le secret est généré par le plugin** : LemonLDAP le génère lui-même (`SecureRandom`), Keycloak le demande à Keycloak. IM le reçoit dans le résultat, l'affiche une fois et l'oublie (D9).
3. **Tout n'est pas supporté partout** : CAS, expiration des comptes, menu, rotation avec grâce. Le plugin déclare ses **capacités**, IM s'adapte : masquer un champ, ou compenser (désactiver un compte à sa date d'expiration par une tâche planifiée d'IM).
4. **La version est optionnelle** : renvoyée si le SSO en a une (LemonLDAP), absente sinon.
5. **Deux conflits différents** : « existe déjà » (ne pas réessayer) et « modification concurrente » (réessayer une fois).
6. **Les scopes sont portés par l'application cible** et les droits par le compte appelant : chaque plugin les place où son SSO les attend.
7. **Les clés sont regroupées en jeux déclarés par le plugin** : `oidc-signing` et `saml-signing` pour LemonLDAP, `realm-signing` pour Keycloak.
8. **Les notions communes aux SSO sont typées, le reste va dans `extraParameters`**, comme pour les autres objets d'IM (comptes, groupes, applications, rôles).

## 3. Le principe `extraParameters`

Le contrat et la base suivent le principe déjà appliqué aux autres objets d'IM :

- les données standard ont des champs typés (colonnes en base, champs dans les records) ;
- tout le reste va dans `extraParameters` (`Map<String, Object>` dans les objets, colonne `extra_parameters JSONB NOT NULL DEFAULT '{}'` en base) : options propres au SSO, ou attributs propres au déploiement ;
- IM stocke `extraParameters` sans l'interpréter, et ne le remplace que s'il est fourni dans la requête.

Pour les objets SSO, `extraParameters` est transmis tel quel au plugin, qui en lit les clés qu'il connaît :

| Objet | Exemples de clés LemonLDAP | Exemples de clés Keycloak |
|---|---|---|
| Application | `logoutType`, `bypassConsent` | `fullScopeAllowed`, `frontchannelLogout` |
| Configuration générale | `cookieName`, `captcha`, `portalSkin`, `corsAllow_Origin` | `loginTheme`, `registrationAllowed` |

- Un seul plugin SSO est actif : les clés ne sont pas préfixées par l'id du plugin.
- Le plugin valide les clés qu'il connaît. Une valeur refusée lève une `SsoException` `VALIDATION`, avec une erreur sur le champ `extraParameters.<clé>`.
- Le plugin ignore les clés qu'il ne connaît pas : elles peuvent servir au déploiement (front, scripts).
- Le plugin documente ses clés et fournit leurs libellés dans son `i18n/*.json`.

## 4. Le contrat dans corelib

Package `io.github.linagora.linid.im.corelib.sso`.

### 4.1 Interfaces

Une interface par domaine. Seule `SsoProvider` est obligatoire : IM n'active une fonctionnalité que si le plugin fournit le bean correspondant.

| Interface | Rôle | LemonLDAP | Keycloak |
|---|---|---|---|
| `SsoProvider` | Identité, capacités, test de connexion | ✅ | ✅ |
| `SsoApplicationRepository` | Configuration SSO d'une application | ✅ | ✅ (sans CAS) |
| `SsoTechnicalAccountRepository` | Comptes techniques | ✅ | ✅ |
| `SsoPortalRepository` | Entrée d'une application dans le portail | ✅ | ✅ (partiel) |
| `SsoSettingsRepository` | Configuration générale | ✅ (#100) | ✅ |
| `SsoKeyRepository` | Clés de signature | ✅ (#101) | ✅ |

```java
public interface SsoProvider {
    /** Id du plugin, comparé à la propriété sso.provider d'IM. Ex. : "lemonldap", "keycloak". */
    String id();
    SsoCapabilities capabilities();
    /** Vérifie l'accès à l'API d'administration ; lève une SsoException UNAVAILABLE sinon. */
    void checkConnection();
}

public interface SsoApplicationRepository {
    SsoWriteResult create(SsoApplication application);
    SsoWriteResult update(SsoReference reference, SsoApplication application);
    SsoWriteResult delete(SsoReference reference);
    /** État actuel chez le SSO, pour détecter les écarts. Vide si l'application n'existe plus. */
    Optional<SsoApplication> read(SsoReference reference);
}

public interface SsoTechnicalAccountRepository {
    /** Le résultat contient le secret si la méthode d'authentification en utilise un. */
    SsoWriteResult create(SsoTechnicalAccount account);
    SsoWriteResult update(SsoReference reference, SsoTechnicalAccount account);
    SsoWriteResult delete(SsoReference reference);
    Optional<SsoTechnicalAccount> read(SsoReference reference);
    /** Nouveau secret. gracePeriod n'est accepté que si la capacité secretRotationGracePeriod est vraie. */
    SsoWriteResult rotateSecret(SsoReference reference, Duration gracePeriod);
}

public interface SsoPortalRepository {
    SsoWriteResult put(SsoReference application, SsoPortalEntry entry);
    SsoWriteResult delete(SsoReference application);
}

public interface SsoSettingsRepository {
    /** Valeurs actuelles ; les secrets sont masqués. */
    SsoSettings read();
    /** Remplace toute la configuration générale ; un champ null rétablit la valeur par défaut du SSO. */
    SsoWriteResult update(SsoSettings settings);
}

public interface SsoKeyRepository {
    List<SsoKey> list(String keySet);
    SsoWriteResult rotate(String keySet);
}
```

- Toutes les méthodes sont synchrones (D5) et lèvent une `SsoException` en cas d'échec.
- Pas de méthode `list()` sur les applications et les comptes : IM ne cherche pas les objets créés directement dans le SSO.

### 4.2 Résultats et références

```java
/** Identifiant de l'objet chez le SSO : confKey (LemonLDAP), UUID (Keycloak). */
public record SsoReference(String externalId) { }

public record SsoWriteResult(
    SsoReference reference,     // null pour les opérations sans objet (configuration générale, rotation de clés)
    Optional<String> revision,   // cfgNum pour LemonLDAP ; vide pour Keycloak
    Optional<Secret> secret) { } // secret généré ou renouvelé
```

`Secret` ne révèle jamais sa valeur par accident : `toString()` renvoie `****`, la sérialisation Jackson aussi. Seul un appel explicite à `reveal()` donne la valeur, pour l'afficher une fois à l'utilisateur.

### 4.3 Erreurs

```java
public class SsoException extends ApiException {
    public enum Reason {
        VALIDATION,              // 400 : refus du SSO ; fieldErrors indique les champs
        ALREADY_EXISTS,          // 409 : clientId ou entityId déjà utilisé ; ne pas réessayer
        CONCURRENT_MODIFICATION, // 409 : configuration modifiée entre-temps ; IM réessaie une fois
        NOT_FOUND,               // 404 : l'objet n'existe plus chez le SSO
        UNAVAILABLE,             // 503 : SSO injoignable ou verrouillé
        UNEXPECTED               // 500 : autre erreur
    }
    Reason reason();
    /** Erreurs par champ du modèle, ex. "settings.redirectUris[1]", "extraParameters.cookieName". */
    Map<String, I18nMessage> fieldErrors();
}
```

### 4.4 Capacités

```java
public record SsoCapabilities(
    Set<SsoProtocol> protocols,                // LemonLDAP : OIDC, SAML, CAS ; Keycloak : OIDC, SAML
    Set<ClientAuthMethod> clientAuthMethods,
    boolean nativeAccountExpiration,           // LemonLDAP : oui ; Keycloak : non → IM désactive à la date
    boolean secretRotationGracePeriod,         // LemonLDAP : non ; Keycloak : oui
    Set<PortalField> portalFields,             // Keycloak : pas de CATEGORY
    Set<SettingField> settingFields,           // champs typés de SsoSettings gérés par le SSO
    List<KeySetDescriptor> keySets) { }

public record KeySetDescriptor(String id, Set<SsoProtocol> usedBy) { }
```

Le front n'affiche que les protocoles, méthodes, champs du portail et champs de la configuration générale déclarés. Il ne propose une durée de grâce à la rotation d'un secret que si `secretRotationGracePeriod` est vrai.

### 4.5 Application

```java
public record SsoApplication(
    String applicationCode,        // code de l'application dans LinID
    String displayName,
    boolean enabled,
    ProtocolSettings settings,     // OidcClientSettings | SamlServiceProviderSettings | CasServiceSettings
    String audience,               // identifiant d'audience pour les jetons d'accès
    List<SsoScope> exposedScopes,  // scopes que d'autres comptes peuvent demander
    Map<String, Object> extraParameters) { }

public sealed interface ProtocolSettings
    permits OidcClientSettings, SamlServiceProviderSettings, CasServiceSettings { }

public record OidcClientSettings(
    String clientId,
    ClientAuthMethod authMethod,          // NONE (client public), CLIENT_SECRET_BASIC, CLIENT_SECRET_POST,
                                          // CLIENT_SECRET_JWT, PRIVATE_KEY_JWT, TLS_CLIENT_AUTH (RFC 7591)
    JwksSource jwks,                      // URI ou JWKS ; null si secret
    Set<GrantType> grantTypes,            // AUTHORIZATION_CODE, REFRESH_TOKEN, CLIENT_CREDENTIALS…
    List<URI> redirectUris,
    List<URI> postLogoutRedirectUris,
    List<URI> webOrigins,
    boolean pkceRequired,
    boolean consentRequired,
    boolean offlineAccess,
    boolean jwtAccessToken,
    String idTokenSignatureAlgorithm,
    Duration accessTokenLifetime,         // null : valeur par défaut du SSO
    Duration idTokenLifetime,
    URI frontchannelLogoutUri,
    URI backchannelLogoutUri,
    URI logoUri) implements ProtocolSettings { }

public record SamlServiceProviderSettings(
    String metadata,                      // métadonnées XML du fournisseur de service (obligatoires)
    String entityId,                      // lu dans les métadonnées
    NameIdFormat nameIdFormat,            // UNSPECIFIED, EMAIL, PERSISTENT, TRANSIENT
    String nameIdAttribute,
    boolean signAssertions,
    boolean signResponses,
    boolean requireSignedRequests,
    boolean encryptAssertions,
    String signatureAlgorithm,
    Duration assertionLifetime,
    boolean idpInitiatedLogin,
    List<AttributeMapping> attributes) implements ProtocolSettings { }

public record CasServiceSettings(
    List<String> serviceUrls,
    String userAttribute,
    boolean singleLogout,
    boolean allowProxy,
    List<AttributeMapping> attributes) implements ProtocolSettings { }

public record SsoScope(String name, String description, Map<String, Object> extraParameters) { }
public record AttributeMapping(String userAttribute, String exportedName) { }
public record JwksSource(URI uri, String jwks) { }
```

Les **profils** OIDC (D13 : web confidentielle, SPA, mobile, machine) restent un concept d'IM : ce sont des préréglages du formulaire. Le plugin reçoit les valeurs résolues.

CAS reste dans le contrat, même si Keycloak ne le supporte pas en natif : il est déclaré par les capacités.

### 4.6 Compte technique

```java
public record SsoTechnicalAccount(
    String clientId,
    String ownerApplication,               // code de l'application qui fait les appels
    String description,
    ClientAuthMethod authMethod,           // jamais NONE
    JwksSource jwks,
    List<ScopeGrant> grants,               // applications cibles et scopes autorisés
    Duration accessTokenLifetime,
    Instant expiresAt,                     // null : sans expiration
    boolean enabled,
    Map<String, Object> extraParameters) { }

public record ScopeGrant(String targetAudience, Set<String> scopes) { }
```

- LemonLDAP : `additionalAudiences` ← audiences, `scopeRules` ← scopes, `rule` ← `checkDate(...)` ou `"0"`.
- Keycloak : un client scope par scope exposé (avec mapper d'audience), affecté comme scope optionnel au client du compte ; `expiresAt` ignoré, IM désactive le compte à la date.

### 4.7 Portail

```java
public record SsoPortalEntry(
    String category,       // ignoré si CATEGORY n'est pas dans portalFields
    String name,
    URI url,
    String description,
    URI logo,
    boolean visible,
    Map<String, Object> extraParameters) { }
```

- LemonLDAP : menu du portail (`/menu/cat`, `/menu/app/{catégorie}`).
- Keycloak : champs `name`, `baseUrl`, `description`, `alwaysDisplayInConsole` du client.

### 4.8 Configuration générale

Les notions communes sont des champs typés de `SsoSettings`. Les réglages propres au SSO (CORS, apparence, captcha, cookie…) vont dans `extraParameters`.

```java
public record SsoSettings(
    Duration sessionMaxLifetime,
    Duration sessionIdleTimeout,
    Duration accessTokenLifetime,
    Duration idTokenLifetime,
    Duration authorizationCodeLifetime,
    Duration offlineSessionLifetime,
    PasswordPolicy passwordPolicy,
    BruteForcePolicy bruteForcePolicy,
    MfaPolicy mfaPolicy,
    SmtpSettings smtp,
    URI oidcIssuer,
    Map<String, Object> extraParameters) { }

public record PasswordPolicy(boolean enabled, Integer minLength, Integer maxLength, Integer minLowercase,
                             Integer minUppercase, Integer minDigits, Integer minSpecial) { }
public record BruteForcePolicy(boolean enabled, Integer maxFailures, Duration lockDuration) { }
public record MfaPolicy(boolean otpEnabled, boolean webauthnEnabled, boolean emailCodeEnabled, boolean required) { }
public record SmtpSettings(String host, Integer port, boolean tls, String user, Secret password, String from) { }
```

| Champ | LemonLDAP | Keycloak |
|---|---|---|
| `sessionMaxLifetime` | `timeout` | `ssoSessionMaxLifespan` |
| `sessionIdleTimeout` | `timeoutActivity` | `ssoSessionIdleTimeout` |
| `accessTokenLifetime` | `oidcServiceAccessTokenExpiration` | `accessTokenLifespan` |
| `idTokenLifetime` | `oidcServiceIDTokenExpiration` | — (même valeur que l'access token) |
| `authorizationCodeLifetime` | `oidcServiceAuthorizationCodeExpiration` | `accessCodeLifespan` |
| `offlineSessionLifetime` | `oidcServiceOfflineSessionExpiration` | `offlineSessionIdleTimeout` |
| `passwordPolicy` | `passwordPolicy*` | `passwordPolicy` (`length(n)`, `maxLength(n)`, `lowerCase(n)`, `upperCase(n)`, `digits(n)`, `specialChars(n)`) |
| `bruteForcePolicy` | `bruteForceProtection*` | `bruteForceProtected`, `failureFactor`, `waitIncrementSeconds` |
| `mfaPolicy` | `totp2fActivation`, `webauthn2fActivation`, `mail2fActivation`, `sfRequired` | actions requises `CONFIGURE_TOTP`, `webauthn-register` ; flux avec OTP obligatoire ; pas de code par email en natif |
| `smtp` | `SMTPServer`, `SMTPPort`, `SMTPTLS`, `SMTPAuthUser`, `SMTPAuthPass`, `mailFrom` | `smtpServer.*` |
| `oidcIssuer` | `oidcServiceMetaDataIssuer` | lecture seule (dérivé du realm) |

### 4.9 Clés de signature

```java
public record SsoKey(
    String keyId,
    String algorithm,
    KeyStatus status,     // NEXT, ACTIVE, PREVIOUS, DISABLED
    String publicKey,     // PEM ; jamais de clé privée
    String certificate,   // PEM, pour SAML
    Instant createdAt) { }
```

- LemonLDAP : en attente → `NEXT`, courante → `ACTIVE`, ancienne → `PREVIOUS`.
- Keycloak : clé `ACTIVE` de plus haute priorité → `ACTIVE`, `PASSIVE` → `PREVIOUS`. La rotation ajoute un fournisseur de clés de priorité supérieure et passe l'ancien en `PASSIVE`.

## 5. Base de données d'IM

### 5.1 Conventions reprises

Les nouvelles tables suivent celles d'IM :

- clé primaire UUID préfixée de trois lettres (`sap_id`…), `DEFAULT gen_random_uuid()` ;
- clés étrangères vers `applications (app_id)` avec `ON DELETE CASCADE` ;
- valeurs énumérées en `VARCHAR` avec une contrainte `CHECK` ;
- listes en `JSONB` avec une contrainte `CHECK (jsonb_typeof(...) = 'array')` ;
- durées en secondes (`INTEGER`) ;
- `extra_parameters JSONB NOT NULL DEFAULT '{}'::JSONB` sur chaque table, relations comprises ;
- `created_by`, `updated_by`, `insert_date`, `update_date`, avec les triggers `update_timestamp()` et `f_audit()` (table `audit` commune : pas de table `_audit` par table, contrairement à ce qu'indique la note LemonLDAP) ;
- `COMMENT ON` sur chaque table, colonne, index et trigger ;
- aucune colonne de secret : un simple indicateur « défini » quand il le faut.

### 5.2 Tables

| Table | Clé | Colonnes principales |
|---|---|---|
| `sso_applications` | `sap_id` | `app_id` (unique), `protocol`, `profile`, `external_id`, `enabled`, `audience`, `revision`, `sync_status`, `sync_message`, `extra_parameters` |
| `sso_oidc_clients` | `soc_id` | `sap_id` (unique), `client_id` (unique), `auth_method`, `jwks_uri`, `jwks`, `grant_types`, `redirect_uris`, `post_logout_redirect_uris`, `web_origins`, `pkce_required`, `consent_required`, `offline_access`, `jwt_access_token`, `id_token_signature_algorithm`, `access_token_lifetime`, `id_token_lifetime`, `frontchannel_logout_uri`, `backchannel_logout_uri`, `logo_uri`, `extra_parameters` |
| `sso_saml_service_providers` | `ssp_id` | `sap_id` (unique), `entity_id` (unique), `metadata`, `name_id_format`, `name_id_attribute`, `sign_assertions`, `sign_responses`, `require_signed_requests`, `encrypt_assertions`, `signature_algorithm`, `assertion_lifetime`, `idp_initiated_login`, `attributes`, `extra_parameters` |
| `sso_cas_services` | `scs_id` | `sap_id` (unique), `service_urls`, `user_attribute`, `single_logout`, `allow_proxy`, `attributes`, `extra_parameters` |
| `sso_application_scopes` | `sas_id` | `sap_id`, `name` (unique par application), `description`, `extra_parameters` |
| `sso_portal_entries` | `spe_id` | `sap_id` (unique), `category`, `name`, `url`, `description`, `logo`, `visible`, `extra_parameters` |
| `sso_technical_accounts` | `sta_id` | `app_id` (application propriétaire), `client_id` (unique), `external_id`, `description`, `auth_method`, `jwks_uri`, `jwks`, `access_token_lifetime`, `expires_at`, `enabled`, `secret_rotated_at`, `revision`, `sync_status`, `sync_message`, `extra_parameters` |
| `sso_technical_account_grants` | `stg_id` | `sta_id`, `sas_id` (scope accordé, qui donne l'application cible), unique (`sta_id`, `sas_id`), `extra_parameters` |
| `sso_settings` | `sse_id` | une seule ligne : une colonne par champ typé de `SsoSettings` (`session_max_lifetime`, `password_min_length`, `brute_force_enabled`, `mfa_required`, `smtp_host`, `smtp_password_defined`…), `revision`, `extra_parameters` |
| `sso_key_rotations` | `skr_id` | `key_set`, `previous_key_id`, `active_key_id`, `next_key_id`, `revision`, `extra_parameters` |

- Une table par protocole, en relation 1-1 avec `sso_applications` : chacune n'a que les colonnes de son protocole, typées, sans colonnes vides pour les autres.
- `sync_status` (`SYNCED`, `PENDING_DELETE`, `ERROR`) et `sync_message` servent à reprendre une suppression interrompue (D14).
- Les `extra_parameters` de chaque table sont transmis au plugin dans l'objet correspondant du contrat.

## 6. Ce qui reste dans IM

- L'enchaînement : valider, appeler le plugin, enregistrer avec la référence et la révision, ou annuler par l'appel inverse si l'enregistrement échoue.
- Le verrou consultatif et la relance unique sur `CONCURRENT_MODIFICATION`.
- La compensation des capacités absentes : tâche planifiée qui désactive les comptes expirés si `nativeAccountExpiration` est faux.
- Les profils OIDC, les droits (D7, avec `application_managers` pour le gestionnaire d'une application) et l'audit.
- La sélection du plugin par `sso.provider`, avec un échec au démarrage si aucun `SsoProvider` ne correspond.

La configuration de connexion au SSO (URL, realm, mTLS, compte de service) reste dans le plugin, avec ses propres propriétés Spring (`linid.sso.<id>.*`).

## 7. Livraison proposée

| Version corelib | Contenu | Dépend de |
|---|---|---|
| 0.15.0 | `SsoProvider`, capacités, résultats, erreurs, `Secret`, applications, comptes techniques, portail | API LemonLDAP 2.23.4 |
| 0.16.0 | Configuration générale, clés de signature | Tickets LemonLDAP #100 et #101 |

## 8. Décisions

| # | Sujet | Décision |
|---|---|---|
| S1 | CAS | Gardé dans le contrat, déclaré par les capacités |
| S2 | Réglages propres au SSO (CORS, apparence, captcha…) | Dans `extraParameters`, pas dans le modèle typé |
| S3 | Durée de grâce à la rotation d'un secret | Proposée dans l'interface quand le plugin la supporte |
| S4 | Recherche des objets créés hors de LinID | Non : pas de méthode `list()` |
| S5 | Base et objets | Principe d'IM : champs typés + `extra_parameters`, audit par `f_audit()` |
