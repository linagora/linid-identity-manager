# Configuration de LemonLDAP::NG depuis LinID

> Note de conception — LinID Identity Manager
> Date : 26/11/2026 · Statut : brouillon, à valider
> LemonLDAP::NG de référence : 2.23.4, plus les évolutions de l'API Manager demandées dans les tickets #100, #101, #102 et #103. Les noms d'options et d'endpoints existants cités ont été vérifiés dans le code de l'image 2.23.4.

## 1. Objectif et périmètre

Toute la configuration de LemonLDAP::NG passe par LinID, et LinID ne passe que par l'API Manager de LemonLDAP. Un fichier d'initialisation minimal sert uniquement à installer LemonLDAP et à le relier à LinID. Ensuite, LinID envoie la configuration par l'API, et elle est conservée à la fois dans la base de LinID et dans celle de LemonLDAP.

Le document couvre trois parties :

1. **Les comptes techniques d'une application** : comptes non liés à un utilisateur, qui permettent à une application d'en appeler une autre.
2. **La configuration SSO d'une application** : protocole, profil, URL de redirection, menu du portail, etc.
3. **La configuration générale de LemonLDAP**, dans un onglet dédié de LinID.

Hors périmètre :

- La synchronisation des utilisateurs de la base LinID vers le LDAP : faite par l'équipe d'infrastructure.
- La synchronisation des claims et des droits vers LemonLDAP : faite par des scripts de l'équipe d'infrastructure.
- La décision d'accès d'un utilisateur à une application : les règles OPA alimentent un plugin LemonLDAP interne, non public.
- La configuration des sources d'authentification et d'utilisateurs de LemonLDAP (LDAP) : gérée par l'infrastructure.

## 2. Récapitulatif des décisions

| #   | Sujet | Décision |
|-----|-------|----------|
| D1  | Source de vérité | LinID. Le Manager LemonLDAP n'est pas accessible, sauf éventuellement pour les équipes Linagora qui exploitent l'instance du client |
| D2  | Stockage de la configuration LemonLDAP | Base PostgreSQL (backend RDBI) au lieu du fichier actuel |
| D3  | Canal de configuration | Uniquement l'API Manager LemonLDAP, pour tout : applications, comptes techniques, menu, configuration générale, clés de signature. LinID n'écrit jamais dans la base de LemonLDAP |
| D4  | Évolutions de LemonLDAP | Les endpoints manquants sont demandés en amont (tickets #100 à #103, voir section 3.2) |
| D5  | Mode d'envoi | Synchrone : la modification est envoyée à LemonLDAP pendant la requête de l'utilisateur |
| D6  | Historique | Tables d'audit dans LinID, reliées aux versions de configuration LemonLDAP. Pas de retour arrière pour l'instant |
| D7  | Droits | Configuration SSO d'une application et comptes techniques : gestionnaire de l'application. Onglet général : nouveau rôle administrateur SSO |
| D8  | Déploiement | Un LinID pilote un seul LemonLDAP |
| D9  | Secrets | Jamais stockés dans LinID : générés ou saisis, envoyés à LemonLDAP, affichés une seule fois si besoin, puis oubliés. Champs en écriture seule |
| D10 | Droits des comptes techniques | Scopes attribués par le gestionnaire de l'application |
| D11 | Durée de vie et expiration des comptes techniques | Envoyées à LemonLDAP, qui les applique. Pas de notification avant expiration |
| D12 | Protocoles des applications | OIDC, SAML et CAS |
| D13 | Profils OIDC | 4 profils, dans un nouveau champ (pas `applications.type`, qui a un autre sens) |
| D14 | Suppression d'une application | Supprime aussi sa configuration et ses comptes techniques chez LemonLDAP, après une boîte de confirmation |
| D15 | Délai d'application | Un délai avant prise en compte par les portails est acceptable |
| D16 | Configuration générale v1 | Tout sauf le LDAP : portail, sessions, services OIDC / SAML / CAS, 2FA, politique de mots de passe, apparence, force brute, CORS, captcha |
| D17 | Clés de signature OIDC et SAML | Générées et tournées par LemonLDAP, à la demande de LinID via l'API (#101). LinID ne voit jamais les clés privées |

## 3. Architecture commune

### 3.1 Principe : tout passe par l'API

```
┌──────────────┐  API Manager LemonLDAP           ┌──────────────────────┐
│              │  (HTTPS + mTLS, réseau interne)  │ LemonLDAP::NG        │
│  API LinID   │ ───────────────────────────────▶ │ site "manager-api"   │
│              │  applications, comptes           └──────────┬───────────┘
│              │  techniques, menu, config                   │ écrit une nouvelle
│              │  générale, clés                             ▼ version
└──────┬───────┘                                  ┌──────────────────────┐
       │                                          │ Base LemonLDAP       │
       ▼                                          │ table lmconfig       │
┌──────────────┐                                  └──────────┬───────────┘
│ Base LinID   │ modèle LinID + audit                        │ relue toutes
│ (sans secret)│ (+ cfgNum de chaque modification)           ▼ les checkTime s
└──────────────┘                                  ┌──────────────────────┐
                                                  │ Portails LemonLDAP   │
                                                  └──────────────────────┘
```

- LinID garde son propre modèle (sans secret) et l'audit.
- LemonLDAP garde la configuration effective, versionnée, dans sa base. Il est le seul à y écrire.
- Chaque appel d'écriture à l'API crée une nouvelle version de la configuration LemonLDAP.
- L'API valide chaque modification avec le contrôle de configuration de LemonLDAP (`Conf::Parser`) avant de l'enregistrer : LinID n'a pas à connaître le format de stockage.

### 3.2 Évolutions demandées à l'API Manager

L'API Manager 2.23.4 couvre déjà les applications (OIDC, SAML, CAS) et le menu du portail. Pour que tout le reste passe aussi par l'API, quatre évolutions ont été demandées :

| Ticket | Objet | Ce que LinID en attend | Fonctionnalités LinID qui en dépendent |
|--------|-------|------------------------|----------------------------------------|
| #100 | Lire et modifier la configuration générale | `GET /api/v1/config`, `GET /api/v1/config/{clé}`, `PATCH /api/v1/config`, sur une liste de clés autorisées configurable dans `lemonldap-ng.ini` | Toute la partie 3 (onglet général) |
| #101 | Générer et faire tourner les clés de signature | `GET /api/v1/keys/oidc/sig`, `POST /api/v1/keys/oidc/sig/rotate`, `GET /api/v1/keys/saml/sig`, `POST /api/v1/keys/saml/sig/renew`, qui ne renvoient que les clés publiques | Rotation des clés depuis l'onglet général |
| #102 | Masquer les secrets en lecture | `clientSecret` et tous les attributs de type `password` masqués dans les réponses ; un `PUT` sans secret conserve le secret existant | Lecture sans risque des clients OIDC (parties 1 et 2) et de la configuration générale |
| #103 | Signaler les échecs d'enregistrement | `409` si la configuration a changé entre-temps, `503` si elle est verrouillée, `500` sinon ; le `cfgNum` créé dans chaque réponse | Fiabilité de toutes les écritures ; lien entre l'audit LinID et l'historique LemonLDAP |

Conséquences sur la livraison :

- Les parties 1 et 2 peuvent être développées avec l'API actuelle. Les tickets #102 et #103 les rendent plus sûres : tant qu'ils ne sont pas livrés, voir les précautions en 3.4 et 3.5.
- La partie 3 ne peut être livrée qu'avec #100, et la rotation des clés qu'avec #101.
- La version de LemonLDAP qui contiendra ces évolutions devient la version minimale requise par LinID.

### 3.3 Stockage de la configuration LemonLDAP (D2)

Aujourd'hui, la configuration est un fichier (`docker/*/resources/llng/conf/lmConf-1.json`, backend `File`). On passe au backend RDBI sur PostgreSQL, dans la base `lemonldap` déjà créée par `init_lemon.sql`, pour que toutes les instances de LemonLDAP partagent la même configuration versionnée.

- Une version de configuration = toutes les lignes d'un même `cfgnum` dans la table `lmconfig`.
- La configuration active est celle du plus grand `cfgnum`.
- La migration du fichier actuel vers la base se fait avec l'outil fourni `convertConfig`.
- Le fichier `lemonldap-ng.ini` de l'image doit déclarer ce stockage (section `[configuration]`, `type = RDBI`).

Ce choix ne concerne que LemonLDAP : LinID n'accède pas à cette base.

### 3.4 Concurrence

- L'API relit la dernière configuration, applique la modification, puis enregistre une nouvelle version. Si une autre écriture a eu lieu entre-temps, l'enregistrement échoue.
- **Avec #103**, cet échec revient à LinID en `409`. Les appels de LinID étant des modifications ciblées (`POST`, `PATCH`, `DELETE`), LinID peut les renvoyer une fois, puis remonter l'erreur à l'utilisateur.
- **Sans #103**, l'API répond `201` ou `204` même si rien n'a été enregistré. Pour limiter ce risque, LinID fait passer ses appels d'écriture un par un (verrou consultatif PostgreSQL côté LinID) et relit l'objet après écriture pour vérifier qu'il a bien été modifié.
- Si une équipe Linagora modifie la configuration depuis le Manager, LinID ne l'écrase pas : chaque appel part de la dernière version. En revanche, LinID ne voit pas cette modification dans son propre modèle (voir questions ouvertes).

### 3.5 Envoi synchrone et gestion d'erreur (D5)

Ordre des opérations dans l'API LinID :

1. Valider la requête.
2. Appeler l'API Manager LemonLDAP.
3. Si l'appel réussit, enregistrer le modèle LinID et l'audit, avec le `cfgNum` renvoyé (#103).
4. Répondre à l'utilisateur, avec le secret s'il y en a un.

Si l'étape 3 échoue après l'appel à LemonLDAP, LinID annule par un nouvel appel : `DELETE` pour une création, renvoi de l'ancienne valeur pour une modification.

Les erreurs de validation renvoyées par LemonLDAP (`400`, messages du contrôle de configuration) sont affichées dans le formulaire concerné.

### 3.6 Délai de prise en compte (D15)

- Chaque écriture par l'API demande le rechargement de la configuration. Les composants LemonLDAP qui ne le reçoivent pas la relisent toutes les `checkTime` secondes (600 par défaut ; l'image Docker met 1 dans `lemonldap-ng.ini`).
- Ce délai est accepté.

### 3.7 Sécurité

- **API Manager** : site web à part (`/etc/lemonldap-ng/api-nginx.conf`), activé dans l'image et sans aucune authentification par défaut. Il est protégé dans nginx (adresse IP de LinID et certificat client de LinID en mTLS, comme pour sync-api) et exposé uniquement sur le réseau interne. C'est le seul accès de LinID à LemonLDAP.
- **Liste des clés modifiables (#100)** : elle est fixée dans `lemonldap-ng.ini`, côté LemonLDAP. Même avec un accès à l'API, on ne peut pas changer la clé de chiffrement, le stockage de la configuration ou la protection du Manager.
- **Secrets (D9)** : ni stockés ni journalisés dans LinID ; les réponses qui en contiennent ont `Cache-Control: no-store`. Dans l'interface, un champ secret s'affiche « •••• défini » et ne peut qu'être remplacé.
  - Avec #102, l'API ne renvoie plus les secrets en lecture.
  - Sans #102, les lectures de clients OIDC contiennent `clientSecret` en clair : LinID ne doit ni journaliser ni conserver ces réponses, et retire le secret avant tout traitement.
- **Clés de signature (#101)** : générées par LemonLDAP ; LinID ne reçoit que les clés publiques.
- **Manager LemonLDAP** : non exposé. Seules les équipes Linagora qui exploitent l'instance y ont éventuellement accès.

### 3.8 Droits (D7)

| Rôle | Peut modifier |
|------|---------------|
| Gestionnaire de l'application | La configuration SSO de son application, ses comptes techniques, ses scopes exposés, son entrée dans le menu |
| Administrateur SSO (nouveau) | L'onglet de configuration générale de LemonLDAP, dont la rotation des clés |

### 3.9 Audit (D6)

- Une table `_audit` pour chaque nouvelle table LinID, sur le modèle des tables existantes.
- Le `cfgNum` renvoyé par l'API (#103) est enregistré pour chaque modification, pour relier l'audit LinID à l'historique de LemonLDAP.
- Pas de retour arrière en v1.

### 3.10 Fichier d'initialisation

Il ne sert qu'à installer LemonLDAP et à le relier à LinID. Il contient :

- la clé de chiffrement LemonLDAP (`key`) ;
- le domaine et l'URL du portail ;
- les sources d'authentification et d'utilisateurs (LDAP, fournies par l'infrastructure) ;
- l'émetteur OIDC et la première paire de clés de signature, générée par le script d'installation ;
- le client OIDC de LinID (`linid-im`) ;
- l'activation et la protection du site de l'API Manager, et la liste des clés modifiables par l'API (#100) ;
- le stockage RDBI.

Il est chargé une fois dans la base (version 1). Tout le reste se fait ensuite depuis LinID, par l'API.

## 4. Partie 1 : comptes techniques d'une application

### 4.1 Principe

Un compte technique est un client OIDC confidentiel chez LemonLDAP, qui utilise le grant `client_credentials` : pas d'utilisateur, pas de redirection. Il appartient à l'application qui fait les appels. Il n'existe qu'en OIDC.

Endpoints déjà disponibles dans l'API 2.23.4 : `/api/v1/providers/oidc/rp`.

### 4.2 Secret ou clé publique

- **Clé publique (`private_key_jwt`), recommandée** : l'application cliente génère sa paire de clés ; LinID ne reçoit que la clé publique (JWKS) ou l'URL du JWKS. Rien de sensible ne passe par LinID, et la rotation se fait sans coupure.
- **Secret (`client_secret_basic` / `client_secret_post`)** : LinID génère le secret (32 octets `SecureRandom`, base64url), l'envoie à LemonLDAP par l'API, l'affiche une seule fois, puis l'oublie.

Constats sur LemonLDAP 2.23.4 :

- l'API ne génère pas de secret : c'est LinID qui le génère ;
- le secret est stocké en clair chez LemonLDAP, et l'API le renvoie en lecture (corrigé par #102) ;
- un seul secret par client : la rotation d'un secret entraîne une courte coupure ;
- l'enregistrement dynamique (`/oauth2/register`), qui génère des secrets, n'est pas authentifié : écarté.

### 4.3 Droits (D10)

Le gestionnaire de l'application choisit les applications cibles et, pour chacune, les scopes autorisés parmi ceux qu'elle expose (voir 5.5).

### 4.4 Durée de vie et expiration (D11)

- **Durée du jeton** : `accessTokenExpiration` (secondes), propre à chaque client. Si vide, LemonLDAP prend `oidcServiceAccessTokenExpiration` (3600 s), réglable dans l'onglet général. Bornes et valeur par défaut configurables dans LinID ; proposition : 5 min – 1 h, 15 min par défaut. Pas de refresh token en `client_credentials`.
- **Expiration du compte** : LemonLDAP évalue la règle d'accès du client (`rule`) à chaque demande de jeton. LinID y écrit `checkDate('', '<YYYYMMDDHHMMSS>')` (GMT). Passé cette date, LemonLDAP refuse tout nouveau jeton ; un jeton déjà délivré reste valable jusqu'à sa propre expiration.
- **Désactivation** : `rule: "0"`.
- Pas de notification avant expiration.

### 4.5 Formulaire

```
┌─ Nouveau compte technique ─────────────────────────────── CRM ─┐
│                                                                │
│ IDENTIFICATION                                                 │
│ Libellé *              [ Synchro factures vers ERP           ] │
│ Description            [ Batch nocturne d'export des factures] │
│ Client ID *            [ crm-sync-factures                   ] │
│                        ↳ proposé : <code-app>-<libellé>, non   │
│                          modifiable après création             │
│                                                                │
│ AUTHENTIFICATION                                               │
│ Méthode *              (•) Clé publique (private_key_jwt)      │
│                        ( ) Secret (client_secret_basic)        │
│                        ( ) Secret (client_secret_post)         │
│ ── si clé publique ──                                          │
│ Source de la clé *     (•) URL JWKS   ( ) JWKS collé           │
│ URL JWKS *             [ https://crm.example.com/jwks.json   ] │
│ ── si secret ──                                                │
│ (i) Le secret sera généré et affiché une seule fois            │
│     après la création. LinID ne le conserve pas.               │
│                                                                │
│ ACCÈS                                                          │
│ Applications cibles *  [ ERP ×] [ GED ×] [+ ajouter]           │
│ Scopes autorisés *                                             │
│   ERP : [✓] erp:invoices.read   [✓] erp:invoices.write         │
│   GED : [✓] ged:documents.read  [ ] ged:documents.write        │
│                                                                │
│ DURÉE DE VIE                                                   │
│ Durée du jeton d'accès [ 15 ] [ minutes ▾]  (défaut : 15 min)  │
│ Expiration du compte   [ 31/12/2027 23:59 ] [ ] Sans expiration│
│                                                                │
│ STATUT                                                         │
│ [✓] Actif                                                      │
│                                                                │
│                              [ Annuler ]  [ Créer le compte ]  │
└────────────────────────────────────────────────────────────────┘
```

Fenêtre affichée après la création, si la méthode est un secret :

```
┌─ Secret du compte crm-sync-factures ───────────────────────────┐
│ (!) Copiez ce secret maintenant : il ne sera plus affiché.     │
│ [ q7Xk…9fZ2                                         ] [Copier] │
│ Token endpoint : https://auth.example.com/oauth2/token         │
│                                       [ J'ai copié le secret ] │
└────────────────────────────────────────────────────────────────┘
```

### 4.6 Correspondance avec LemonLDAP

L'API retire le préfixe `oidcRPMetaDataOptions` des noms d'options.

| Champ du formulaire | Option LemonLDAP (nom dans l'API) | Stocké dans LinID |
|---------------------|-----------------------------------|-------------------|
| Client ID | `confKey` + `clientId` | oui |
| Méthode d'authentification | `authMethod` | oui |
| URL JWKS / JWKS | `jwksUri` / `jwks` | oui (données publiques) |
| Secret | `clientSecret` | non |
| Applications cibles | `additionalAudiences` | oui |
| Scopes | `scopeRules` | oui |
| Durée du jeton | `accessTokenExpiration` | oui |
| Expiration du compte | `rule` = `checkDate(...)` | oui |
| Actif | `rule` = `"0"` si inactif | oui |
| Libellé, description | `comment` | oui |
| (fixe) | `public: 0`, `allowClientCredentialsGrant: 1`, `accessTokenJWT: 1`, `redirectUris: []` | — |

Exemple :

```json
{
  "confKey": "crm-sync-factures",
  "clientId": "crm-sync-factures",
  "redirectUris": [],
  "options": {
    "public": 0,
    "allowClientCredentialsGrant": 1,
    "authMethod": "private_key_jwt",
    "jwksUri": "https://crm.example.com/jwks.json",
    "accessTokenJWT": 1,
    "additionalAudiences": "erp-client ged-client",
    "accessTokenExpiration": 900,
    "rule": "checkDate('', '20271231235959')"
  },
  "scopeRules": {
    "erp:invoices.read": "1",
    "erp:invoices.write": "1",
    "ged:documents.read": "1"
  }
}
```

### 4.7 Endpoints utilisés

| Action | Méthode et route | Disponible |
|--------|------------------|------------|
| Créer | `POST /api/v1/providers/oidc/rp` | 2.23.4 |
| Lire | `GET /api/v1/providers/oidc/rp/{confKey}` | 2.23.4 (secret masqué avec #102) |
| Vérifier qu'un Client ID est libre | `GET /api/v1/providers/oidc/rp/findByClientId/{clientId}` | 2.23.4 |
| Modifier (TTL, scopes, statut, rotation du secret) | `PATCH /api/v1/providers/oidc/rp/{confKey}` | 2.23.4 |
| Remplacer | `PUT /api/v1/providers/oidc/rp/{confKey}` | 2.23.4 (secret conservé avec #102) |
| Supprimer | `DELETE /api/v1/providers/oidc/rp/{confKey}` | 2.23.4 |

## 5. Partie 2 : configuration SSO d'une application

Une nouvelle section de la page de détails de l'application, réservée à son gestionnaire. Tous les endpoints de cette partie existent déjà dans l'API 2.23.4.

### 5.1 Protocole (D12)

Le gestionnaire choisit OIDC, SAML ou CAS. Le formulaire s'adapte au protocole. Changer de protocole supprime la configuration précédente chez LemonLDAP (avec confirmation).

### 5.2 OIDC

Profils (D13), stockés dans un nouveau champ (par exemple `sso_profile`), qui préremplissent les options :

| Profil | Client | Flux | Préréglages |
|--------|--------|------|-------------|
| Web confidentielle | Confidentiel | Authorization code + PKCE | Secret ou clé publique |
| SPA publique | Public | Authorization code + PKCE | Pas de secret, PKCE obligatoire |
| Mobile / natif | Public | Authorization code + PKCE | Pas de secret, PKCE obligatoire, URI de redirection personnalisées |
| Machine uniquement | — | Aucun flux utilisateur | Seulement des comptes techniques |

Champs (endpoint `/api/v1/providers/oidc/rp`) :

| Champ | Option LemonLDAP (nom dans l'API) |
|-------|-----------------------------------|
| Client ID | `confKey` + `clientId` |
| Secret ou clé publique | `clientSecret` (jamais stocké) / `authMethod`, `jwks`, `jwksUri` |
| Client public | `public` |
| URI de redirection | `redirectUris` |
| URI de redirection après déconnexion | `postLogoutRedirectUris` |
| PKCE obligatoire | `requirePKCE` |
| Refresh token / accès hors ligne | `refreshToken` / `allowOffline` |
| Durée de vie de l'ID token et de l'access token | `IDTokenExpiration` / `accessTokenExpiration` |
| Algorithme de signature | `IDTokenSignAlg` / `accessTokenSignAlg` |
| Access token au format JWT | `accessTokenJWT` |
| Consentement ignoré | `bypassConsent` |
| Déconnexion front-channel / back-channel | `logoutUrl`, `logoutType`, `logoutSessionRequired` |
| Icône | `icon` |

Les options avancées sont regroupées dans une section repliée.

### 5.3 SAML

Endpoint `/api/v1/providers/saml/sp`. Les métadonnées XML du fournisseur de service sont obligatoires ; l'entityID est lu dedans.

| Champ | Option LemonLDAP |
|-------|------------------|
| Métadonnées XML | `metadata` |
| Format du NameID | `nameIDFormat`, `forceNameIDFormat` |
| Attribut utilisé comme NameID | `nameIDSessionKey` |
| Signature des messages SSO / SLO | `signSSOMessage`, `signSLOMessage`, `checkSSOMessageSignature`, `checkSLOMessageSignature` |
| Méthode de signature | `signatureMethod` |
| Chiffrement | `encryptionMode` |
| Durées de validité des assertions | `notOnOrAfterTimeout`, `sessionNotOnOrAfterTimeout` |
| Connexion initiée par LemonLDAP | `enableIDPInitiatedURL` |
| Attributs exportés | `exportedAttributes` |

### 5.4 CAS

Endpoint `/api/v1/providers/cas/app`. L'URL du service est obligatoire.

| Champ | Option LemonLDAP |
|-------|------------------|
| URL(s) du service | `service` |
| Nom affiché | `displayName` |
| Attribut identifiant l'utilisateur | `userAttribute` |
| Déconnexion | `logout` |
| Autoriser le proxy CAS | `allowProxy` |
| Attributs exportés | `exportedVars` |

### 5.5 Scopes exposés et audience

Pour les applications OIDC appelées par des comptes techniques :

- Scopes exposés, par exemple `erp:invoices.read`. C'est la liste proposée dans le formulaire des comptes techniques des autres applications.
- Identifiant d'audience de l'application.
- Comptes techniques autorisés à l'appeler, en lecture seule, avec un lien vers l'application propriétaire.

### 5.6 Menu du portail

Option de l'application : « Afficher dans le menu du portail ». Endpoints `/api/v1/menu/cat` (catégories) et `/api/v1/menu/app/{catégorie}` (applications).

| Champ | Option LemonLDAP |
|-------|------------------|
| Catégorie | catégorie du menu (`catname`) |
| Nom affiché | `name` (obligatoire) |
| URL | `uri` |
| Description | `description` |
| Logo | `logo` (le logo LinID de l'application par défaut) |
| Visible | `display` |

### 5.7 Suppression d'une application (D14)

Une boîte de confirmation, puis LinID supprime chez LemonLDAP, par l'API :

- le client OIDC, le fournisseur de service SAML ou l'application CAS ;
- les comptes techniques de l'application ;
- son entrée dans le menu du portail.

Chaque suppression est un appel distinct. En cas d'échec en cours de route, LinID indique ce qui reste à supprimer et permet de relancer l'opération.

## 6. Partie 3 : configuration générale de LemonLDAP

Un nouvel onglet de LinID, réservé à l'administrateur SSO. Il repose entièrement sur les évolutions #100 (configuration générale) et #101 (clés de signature).

### 6.1 Lecture et modification

| Action | Méthode et route |
|--------|------------------|
| Afficher l'onglet | `GET /api/v1/config` : valeurs des clés autorisées, secrets masqués, plus `cfgNum`, `cfgDate`, `cfgAuthor`, `cfgLog` |
| Enregistrer une section | `PATCH /api/v1/config` avec les seules clés modifiées ; `null` rétablit la valeur par défaut |
| Erreur de validation | `400` avec le message du contrôle de configuration de LemonLDAP, affiché sous le champ concerné |

À l'ouverture, LinID compare les valeurs lues avec son propre modèle et signale les écarts, par exemple une modification faite depuis le Manager.

### 6.2 Réglages

Les champs marqués 🔒 sont des secrets : en écriture seule, jamais stockés dans LinID, masqués par l'API (#102).

| Section | Réglages | Options LemonLDAP |
|---------|----------|-------------------|
| Portail et cookie | URL du portail, domaine, nom du cookie, cookie sécurisé, HttpOnly, SameSite, durée du cookie | `portal`, `domain`, `cookieName`, `securedCookie`, `httpOnly`, `sameSite`, `cookieExpiration` |
| Sessions | Durée, inactivité, session unique, IP unique, prévenir des autres sessions | `timeout`, `timeoutActivity`, `timeoutActivityInterval`, `singleSession`, `singleIP`, `singleUserByIP`, `notifyOther` |
| Service OIDC | Activation, émetteur, durées de vie par défaut (code, ID token, access token, hors ligne) | `issuerDBOpenIDConnectActivation`, `oidcServiceMetaDataIssuer`, `oidcServiceAuthorizationCodeExpiration`, `oidcServiceIDTokenExpiration`, `oidcServiceAccessTokenExpiration`, `oidcServiceOfflineSessionExpiration` |
| Service SAML | Activation, entityID | `issuerDBSAMLActivation`, `samlEntityID` |
| Service CAS | Activation, politique de contrôle d'accès | `issuerDBCASActivation`, `casAccessControlPolicy` |
| Double authentification | TOTP, WebAuthn, code par email ; enrôlement par l'utilisateur ; 2FA obligatoire | `totp2fActivation`, `totp2fIssuer`, `totp2fInterval`, `totp2fRange`, `totp2fSelfRegistration`, `totp2fUserCanRemoveKey`, `webauthn2fActivation`, `webauthn2fSelfRegistration`, `webauthn2fUserCanRemoveKey`, `mail2fActivation`, `sfRequired`, `sfOnlyUpgrade` |
| Politique de mots de passe | Activation, longueur min/max, minuscules, majuscules, chiffres, caractères spéciaux | `passwordPolicyActivation`, `passwordPolicyMinSize`, `passwordPolicyMaxSize`, `passwordPolicyMinLower`, `passwordPolicyMinUpper`, `passwordPolicyMinDigit`, `passwordPolicyMinSpeChar`, `passwordPolicySpecialChar` |
| Apparence | Thème, image de fond, logo, favicon, choix de la langue, bouton de déconnexion | `portalSkin`, `portalSkinBackground`, `portalMainLogo`, `portalFavicon`, `showLanguages`, `portalDisplayLogout` |
| Protection contre la force brute | Activation, nombre d'échecs, durées de blocage | `bruteForceProtection`, `bruteForceProtectionMaxFailed`, `bruteForceProtectionMaxAge`, `bruteForceProtectionTempo`, `bruteForceProtectionIncrementalTempo`, `bruteForceProtectionLockTimes`, `bruteForceProtectionMaxLockTime` |
| CORS | Activation, origines, méthodes, en-têtes, identifiants, durée de cache | `corsEnabled`, `corsAllow_Origin`, `corsAllow_Methods`, `corsAllow_Headers`, `corsAllow_Credentials`, `corsExpose_Headers`, `corsMax_Age` |
| Captcha | Type, options 🔒 (clés du fournisseur), sur la connexion / le mot de passe oublié / l'inscription | `captcha`, `captchaOptions` 🔒, `captcha_login_enabled`, `captcha_mail_enabled`, `captcha_register_enabled` |
| Envoi d'emails | Serveur, port, TLS, identifiant, mot de passe 🔒, expéditeur (nécessaire au code par email) | `SMTPServer`, `SMTPPort`, `SMTPTLS`, `SMTPAuthUser`, `SMTPAuthPass` 🔒, `mailFrom` |

Hors de l'onglet : sources d'authentification et d'utilisateurs (LDAP), gérées par l'infrastructure.

Les images de l'apparence (`portalMainLogo`, `portalSkinBackground`, `portalFavicon`) sont des chemins de fichiers sur le serveur LemonLDAP : l'onglet ne permet que de choisir parmi les fichiers déployés (voir questions ouvertes).

### 6.3 Clés de signature

LinID n'affiche et ne manipule que les clés publiques. La génération est faite par LemonLDAP (#101).

| Action | Méthode et route |
|--------|------------------|
| Afficher les clés OIDC (ancienne, courante, en attente) : type, identifiant, clé publique | `GET /api/v1/keys/oidc/sig` |
| Rotation des clés OIDC | `POST /api/v1/keys/oidc/sig/rotate` |
| Afficher le certificat SAML | `GET /api/v1/keys/saml/sig` |
| Renouveler la clé SAML | `POST /api/v1/keys/saml/sig/renew` |

**Rotation OIDC** : LemonLDAP garde trois emplacements, comme son outil `rotateOidcKeys`. À chaque rotation, la clé courante devient l'ancienne, la clé en attente devient la courante, et une nouvelle clé en attente est créée. Les applications ont donc le temps de récupérer la nouvelle clé publique avant qu'elle serve à signer.

**Renouvellement SAML** : le nouveau certificat doit être transmis aux fournisseurs de service SAML. L'onglet affiche une confirmation qui le rappelle, et le certificat à télécharger.

## 7. Modèle de données LinID

Toutes les tables ont les champs d'audit habituels et une table `_audit`. Aucune colonne de secret.

| Table | Contenu |
|-------|---------|
| `application_sso_configurations` | Une ligne par application : protocole, profil OIDC, `confKey` LemonLDAP, options non secrètes (JSONB), dernier `cfgNum`, état et message de la dernière synchro |
| `application_scopes` | Scopes exposés par une application |
| `application_menu_entries` | Entrée de menu du portail d'une application |
| `application_technical_accounts` | Comptes techniques : `client_id`, `conf_key`, méthode, JWKS, durée du jeton, expiration, statut, date de dernière rotation du secret, état de synchro |
| `technical_account_scopes` | Association compte technique ↔ application cible ↔ scope |
| `sso_general_settings` | Configuration générale : une ligne par clé LemonLDAP gérée (valeur non secrète, ou simple indicateur « défini » pour un secret), dernier `cfgNum` |
| `sso_key_rotations` | Historique des rotations de clés : date, auteur, identifiants des clés publiques, `cfgNum` |

## 8. Questions ouvertes

1. **Version de LemonLDAP** : dans quelle version les tickets #100 à #103 seront-ils livrés ? Elle devient la version minimale requise par LinID.
2. **Accès des comptes techniques à l'API LinID** : pas encore décidé. Si oui, `UserAuthenticationFilter` doit accepter les jetons sans email.
3. **Définition du gestionnaire d'une application** : comment un compte LinID devient-il gestionnaire d'une application précise (rôle par application, table d'association) ? Le rôle d'administrateur SSO s'ajoute-t-il aux rôles de l'application système LINID ?
4. **Règle d'accès des applications** : le plugin interne qui applique les décisions OPA s'appuie-t-il sur la règle d'accès LemonLDAP du client (`rule`) ? LinID utilise cette règle pour l'expiration et la désactivation des comptes techniques ; il faut vérifier qu'il n'y a pas de conflit.
5. **Fréquence de rotation des clés** : rotation uniquement à la demande de l'administrateur SSO, ou aussi planifiée par LinID (par exemple tous les 90 jours) ?
6. **Modifications faites par les équipes Linagora dans le Manager** : LinID les détecte à la lecture (6.1) mais ne les reprend pas dans son modèle. Faut-il une procédure (interdiction, ou ressaisie dans LinID) ?
7. **Images de l'apparence** : faut-il demander en plus un endpoint d'envoi de fichiers à LemonLDAP, pour personnaliser le logo, le fond et le favicon depuis LinID ?
8. **Bornes de la durée de vie des jetons** : où sont-elles configurées dans LinID (variables d'environnement, configuration générale) ?
