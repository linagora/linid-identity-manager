# Modèle LDAP pour LinID et LemonLDAP::NG : proposition

> Objectif : définir l'annuaire LDAP que LinID alimente et que LemonLDAP::NG lit pour :
> 1. authentifier les utilisateurs ;
> 2. afficher dans le portail les applications accessibles à chaque utilisateur ;
> 3. émettre, quand l'utilisateur ouvre une application, les claims calculés par LinID pour cette application.
>
> La configuration de LemonLDAP (globale, applications/RP, comptes techniques) est hors du LDAP : LinID la pousse par l'API de LemonLDAP (cf. document précédent).
>
> État des lieux établi à partir des migrations `V1` → `V51` de `api/`, de `sync-api/` (payloads, `computed_rights`) et de `docs/configuration/authentication/oidc.md`.
>
> **Version révisée après la revue v10** (03/12/2026) : prise en compte du prérequis « aucune suppression » (§1), annuaire interrogé par LemonLDAP seul, en LDAPv3 (§1), schéma corrigé (§7), délais de propagation (§6.4). Le détail des changements est au §13.4, les points encore ouverts au §15.

---

## 1. Principes

| Principe | Conséquence |
|---|---|
| **PostgreSQL reste la source de vérité.** Le LDAP est une *projection* en lecture pour LemonLDAP. | On ne pousse que ce dont LemonLDAP a besoin. Pas d'audit, pas de `extra_parameters` en vrac, pas de scripts OPA ni de templates Jinja. Toutes les données **LinID** de l'annuaire se reconstruisent depuis la base ; les mots de passe (`userPassword`, `pwd*`), `ou=policies` et `ou=services` n'existent que dans le LDAP et sont couverts par une sauvegarde (§7.5). |
| **Un seul consommateur : LemonLDAP.** Aucune application ne lit l'annuaire ni n'y fait de bind directement ; LemonLDAP l'interroge en **LDAPv3**. | Le contrôle d'accès (statut du compte, droits, statut de l'application) est entièrement fait par LemonLDAP. Pas de compatibilité LDAPv2, pas de compte de service pour des tiers, pas d'interopérabilité à assurer avec d'autres schémas de groupes (§11). |
| **Aucune suppression.** Les comptes, les applications, les groupes et les OU ne sont jamais supprimés dans LinID : ils sont désactivés. | Le projecteur ne fait que des `modify` sur ces entrées, jamais de `delete` puis `add` (un mot de passe ne peut donc pas être perdu). Une entrée LDAP sans équivalent en base est une anomalie : elle est signalée, jamais supprimée (§6.1). Seules les entrées de droits (`linidGrant`) sont créées et supprimées au gré des calculs. Les données des comptes inactifs sont conservées ; leur purge automatique fera l'objet d'une release ultérieure (§15). |
| **DIT plat.** Un conteneur par type d'objet, pas d'arborescence d'OU. | Voir §2 : le modèle LinID n'est pas un arbre. |
| **DN stables.** Le RDN de chaque entrée est l'UUID LinID (`linidId`), sauf pour les applications et les entrées de droits, nommées par le code applicatif (clé partagée avec LemonLDAP, figée après déploiement). | Renommer une OU, un groupe ou changer un e-mail ne déclenche jamais de `modrdn` ni de mise à jour des références. |
| **Les claims sont déjà calculés.** LemonLDAP ne fait aucune logique : il lit une valeur JSON et l'injecte dans le jeton. | Toute la logique reste dans LinID (OPA + Jinja). |
| **Absence = refus.** Une entrée de droits n'existe que pour les couples (compte, application) où `computed_rights.allow = true`. | Le portail et le contrôle d'accès reposent sur la même donnée. |

---

## 2. Pourquoi un DIT plat

Le réflexe LDAP serait de ranger les utilisateurs sous leur OU (`uid=alice,ou=Finance,ou=Siège,…`). Le modèle LinID l'interdit :

- **Une OU peut avoir plusieurs parents** : `organizational_unit_relations (parent_id, child_id)` avec une table de fermeture ; c'est un graphe orienté acyclique, pas un arbre. Un DIT est forcément un arbre.
- **Un compte peut appartenir à plusieurs OU** : `organizational_unit_accounts` est une relation N-N, avec un rôle par rattachement. Un DN n'a qu'un seul parent.
- **Les déplacements sont fréquents** (réorganisations, changement de parent d'un groupe) : dans un DIT hiérarchique, chacun est un `modrdn` de sous-arbre, qui casse toutes les références DN des autres entrées (`member`, `manager`…).

On représente donc la hiérarchie et les appartenances par des **attributs DN multivalués**, comme le fait déjà `member` pour les groupes.

---

## 3. Arborescence (DIT)

```
dc=example,dc=com                           racine : + linidDirectory (linidSchemaVersion)
├── ou=people                               comptes LinID (accounts)
│   └── linidId=<act_id>                    inetOrgPerson + linidAccount
│       ├── cn=<code appli A>               linidGrant : droits + claims de ce compte sur A
│       └── cn=<code appli B>               linidGrant
├── ou=organizations                        OU LinID (organizational_units)
│   └── linidId=<oun_id>                    organizationalUnit + linidOrg
├── ou=groups                               groupes LinID (groups)
│   └── linidId=<grp_id>                    linidGroup
├── ou=applications                         catalogue des applications (applications)
│   └── cn=<code>                           linidApp
├── ou=policies                             politiques de mots de passe (LemonLDAP / ppolicy)
│   └── cn=default                          pwdPolicy
└── ou=services                             comptes de service de l'annuaire
    ├── cn=linid                            écriture (projection LinID)
    └── cn=lemonldap                        lecture + mots de passe (LemonLDAP)
```

Branches **écrites par LinID** : `people` (sauf mots de passe), `organizations`, `groups`, `applications`. Branches **gérées hors LinID** : `policies` (par l'exploitation ou LemonLDAP), `services` (par l'exploitation).

Les comptes techniques métier (clients OIDC `client_credentials`, etc.) restent dans la configuration LemonLDAP poussée par API ; `ou=services` ne contient que les comptes qui se connectent à l'annuaire.

---

## 4. Les entrées

### 4.1 Compte : `linidId=<act_id>,ou=people`

| Attribut LDAP | Source LinID | Remarque |
|---|---|---|
| `linidId` (RDN) | `accounts.act_id` | Stable, jamais réutilisé |
| `uid` | `accounts.external_id` | Clé de recherche à l'authentification, et source du `sub` (cf. `oidc.md` : le `sub` doit valoir l'`external_id`). **Immuable** : l'API de modification d'un compte ne l'expose pas (`AccountUpdateRecord`), et le contrat l'exige (§11) |
| `mail` | `accounts.email` | Unique |
| `sn`, `givenName` | `lastname`, `firstname` | |
| `cn`, `displayName` | `firstname lastname` | `cn` est obligatoire dans `inetOrgPerson` |
| `linidStatus` | statut de `accounts_view` + suspension des OU | `active`, `suspended`, `inactive` : **statut effectif** (voir §6.3). Un compte désactivé reste dans l'annuaire avec `inactive` |
| `linidValidFrom`, `linidValidUntil` | `account_status.validity_period` | Informatifs ; le contrôle se fait sur `linidStatus` |
| `linidOrganization` | `organizational_unit_accounts` | DN des OU **directes** du compte |
| `linidAuthorizedApplication` | `computed_rights` où `allow` | Codes des applications autorisées, dénormalisés (voir §5.2) |
| `userPassword`, `pwd*` | — | **Gérés par LemonLDAP, jamais par LinID** (voir §5.1) |

**Attributs obligatoires.** `sn`, `cn` (via `inetOrgPerson`) et `mail` (contrat LinID) sont toujours renseignés : `lastname`, `firstname` et `email` sont `NOT NULL` en base et `@NotBlank` dans l'API. Le projecteur rejette quand même une valeur vide (écriture hors API, par `sync-api` par exemple) et la signale, plutôt que d'envoyer au LDAP une valeur qu'il refuserait.

**Casse et unicité.** En LDAP, `uid` et `mail` sont comparés **sans tenir compte de la casse**, alors qu'en base `accounts.external_id` et `accounts.email` sont uniques **en tenant compte de la casse** (index unique simple, aucune normalisation dans l'API). LinID accepte donc `alice@x.fr` et `Alice@x.fr` sur deux comptes ; l'overlay `unique` refuserait le second, et LemonLDAP ne saurait pas lequel authentifier. LinID doit imposer une unicité insensible à la casse (index unique sur `lower(...)`). De même, `mail` est de syntaxe IA5 (ASCII) : une adresse internationalisée (`é` dans la partie locale) serait refusée par l'annuaire.

**Identifiant de connexion.** Le filtre du §5.1 authentifie par `uid` (l'`external_id`). Si les utilisateurs doivent pouvoir saisir leur e-mail, le filtre devient `(|(uid=$user)(mail=$user))` ; le `sub` reste l'`uid` dans tous les cas.

Le rôle d'un compte dans une OU (`organizational_unit_accounts.rol_id`) n'est pas projeté : il est déjà disponible pour les applications via les claims. On l'ajoutera si LemonLDAP en a besoin.

### 4.2 Droits et claims d'un compte sur une application : `cn=<code>,linidId=<act_id>,ou=people`

C'est l'entrée centrale du modèle, projection directe d'une ligne de `computed_rights` avec `allow = true`.

| Attribut LDAP | Source LinID | Remarque |
|---|---|---|
| `cn` (RDN) | `applications.code` | Même clé que le RP dans la configuration LemonLDAP |
| `linidApplication` | `app_id` | DN de `cn=<code>,ou=applications` ; facultatif dans le schéma (voir §7.1, `refint`) mais toujours renseigné par LinID |
| `linidRole` | `computed_rights.roles` | Multivalué ; permet de chercher « qui est admin de X » sans parser le JSON |
| `linidClaims` | `computed_rights.claims` | Objet JSON sur une seule valeur, non indexé |
| `linidClaimsChecksum` | SHA-256 du JSON canonique | Évite de réécrire une valeur inchangée (bruit de réplication) |
| `linidComputedAt` | `computed_rights.update_date` | Diagnostic |

Pourquoi une **entrée fille du compte** plutôt qu'un attribut multivalué `linidClaims: <code>:<json>` sur le compte :

- **lecture ciblée** : à l'ouverture de l'application A, LemonLDAP lit une seule entrée par son DN (`cn=A,<dn de l'utilisateur>`), sans parser les claims des autres applications ;
- **écriture ciblée** : un recalcul sur l'application A ne réécrit que les entrées `cn=A`, pas un gros attribut partagé par toutes les applications ;
- **suppression naturelle** : la future suppression définitive d'un compte (§15) supprimera ses droits avec lui (sous-arbre) ;
- **cloisonnement** : on peut interdire par ACL la lecture des entrées `linidGrant`, y compris à l'utilisateur lui-même, tout en lui laissant lire sa fiche.

**Claims réservés.** Le JSON ne doit pas pouvoir écraser les claims du protocole, calculés par LemonLDAP : `iss`, `aud`, `exp`, `iat`, `nbf`, `jti`, `nonce`, `azp`, `auth_time`, `acr`, `amr`, `sid`, `at_hash`, `c_hash`, `scope`, `client_id`, `typ`, `cnf`, `act`, `may_act`. Une liste noire reste fragile face aux évolutions des spécifications : LinID refuse donc tout claim qui figure dans le registre IANA des claims JWT, sauf ceux explicitement autorisés (`email`, `name`, `given_name`, `family_name`, `roles`…). Pour `sub` : s'il est présent (c'est le cas dans le template de l'application `LINID`), il doit valoir l'`uid` ; LemonLDAP ignore la valeur du JSON et garde la sienne. LinID valide ces règles à l'enregistrement d'un template de claims, et LemonLDAP les applique quand même à l'injection.

Pourquoi sous le **compte** et pas sous l'**application** (`linidId=<act_id>,cn=<code>,ou=applications`) : LemonLDAP connaît le DN de l'utilisateur dès l'authentification. Le portail fait une recherche à un niveau sous ce DN, et l'accès à une application une lecture directe. Placées sous l'application, les entrées imposeraient une recherche filtrée par compte dans un conteneur de plusieurs dizaines de milliers d'entrées.

### 4.3 Application : `cn=<code>,ou=applications` (classe `linidApp`)

| Attribut LDAP | Source LinID | Remarque |
|---|---|---|
| `cn` (RDN) | `applications.code` | Clé commune : même valeur que la clé du RP dans LemonLDAP et que le `client_id` OIDC. Le format est déjà contraint par l'API (`^[a-zA-Z-_0-9]+$`), compatible avec un RDN et une clé LemonLDAP ; mais `cn` est insensible à la casse : `Paie` et `PAIE` doivent être refusés comme doublons par LinID |
| `linidId` | `app_id` | |
| `linidStatus` | **à créer** | `active`, `suspended` ou `inactive` (désactivée : les applications ne sont jamais supprimées) ; une application non active disparaît du portail et LemonLDAP refuse d'émettre ses jetons (voir §5.3) |
| `displayName` | `name` | Libellé du portail |
| `description` | `description` | |
| `linidApplicationType` | `type` | |
| `linidApplicationCategory` | `domain` | Regroupement dans le portail |
| `labeledURI` | **à créer** | URL ouverte depuis le portail |
| `linidApplicationLogo` | **à créer** | URL ou nom du logo |
| `linidDisplayOrder` | **à créer** | Ordre dans le portail |
| `linidPortalVisible` | **à créer** | `FALSE` pour une application accessible mais absente du portail (API, application appelée par une autre) |

Les champs « à créer » n'existent pas aujourd'hui dans `applications` : ils peuvent aller dans `extra_parameters` ou dans des colonnes dédiées. Ni `claims_template`, ni `script`, ni les règles ne sont projetés.

### 4.4 OU : `linidId=<oun_id>,ou=organizations`

| Attribut LDAP | Source LinID | Remarque |
|---|---|---|
| `linidId` (RDN) | `oun_id` | |
| `ou` | `name` | Obligatoire dans `organizationalUnit` |
| `linidOrganizationType` | `type` | |
| `linidParent` | `organizational_unit_relations` | DN des parents **directs** (plusieurs possibles) |
| `linidAncestor` | `organizational_unit_closures` (depth > 0) | Permet « toutes les sous-OU de X » en une recherche `(linidAncestor=<dn X>)` |
| `linidManager` | `organizational_unit_managers` | DN des comptes gestionnaires |
| `linidStatus` | `organizational_unit_status` | `active` ou `suspended` : statut **propre** de l'OU. Ses effets sur les comptes sont reportés dans le `linidStatus` de chaque compte (§6.3) |

### 4.5 Groupe : `linidId=<grp_id>,ou=groups`

Règle LinID : **les membres d'un groupe parent sont membres de tous ses groupes enfants** (l'héritage descend dans la hiérarchie). Un membre direct de `Direction` est donc aussi membre de `Direction/RH`, `Direction/RH/Paie`, etc.

| Attribut LDAP | Source LinID | Remarque |
|---|---|---|
| `linidId` (RDN) | `grp_id` | Le `code` est modifiable dans l'API : pas dans le RDN |
| `cn` | `code` | |
| `displayName`, `description`, `mail` | `name`, `description`, `email` | |
| `member` | `group_accounts` + `group_closures` | DN des **membres effectifs** : membres directs du groupe et membres directs de tous ses ancêtres |
| `linidParent` | `parent_id` | DN du groupe parent |
| `linidOrganization` | `oun_id` | |
| `linidApplication` | `app_id` | |
| `linidStatus` | **à créer** | `active` ou `inactive`. Un groupe désactivé reste dans l'annuaire, mais son `member` est **vidé** dans le LDAP (les appartenances restent en base) : LemonLDAP ne voit aucune appartenance à un groupe désactivé, sans avoir à filtrer sur le statut. La réactivation réécrit `member` depuis la base |

**Choix : `member` contient les membres effectifs, déjà mis à plat par LinID.**

L'alternative standard serait l'imbrication : mettre le DN du groupe **parent** dans le `member` de chaque enfant (en LDAP, « G a pour membre le groupe P » signifie « les membres de P sont membres de G », exactement la règle LinID). Mais LemonLDAP devrait alors résoudre les groupes imbriqués (`ldapGroupRecursive`), avec une recherche par niveau. Avec la mise à plat :

- une seule recherche `(member=<dn du compte>)` sous `ou=groups` donne **tous** les groupes du compte, hérités compris : c'est ce que fait LemonLDAP pour remplir `$hGroups` (§5.1) ;
- le `member` d'un groupe liste tous ses membres effectifs, sans résolution récursive ;
- le coût est à l'écriture : ajouter un membre à un groupe écrit son DN dans ce groupe et dans tous ses descendants (lus dans `group_closures`). Les hiérarchies de groupes étant peu profondes, ce coût reste faible.

La distinction direct/hérité n'est pas projetée : elle reste dans LinID.

`linidGroup` est une classe **structurelle** où `member` est facultatif : un groupe vide (ou désactivé) est valide, contrairement à `groupOfNames`. LemonLDAP cherche les groupes par `ldapGroupObjectClass linidGroup` : aucune compatibilité avec `groupOfNames` n'est nécessaire, LemonLDAP étant le seul consommateur.

**Pas d'overlay `memberof`.** LemonLDAP trouve les groupes d'un compte en cherchant `member` côté groupes ; `memberOf` sur le compte ne sert à personne. Ne pas activer l'overlay évite l'amplification d'écriture (un groupe de 5 000 membres = 5 000 écritures de `memberOf`, répliquées) et la dépendance à un overlay déprécié dans OpenLDAP.

---

## 5. Ce que fait LemonLDAP

### 5.1 Authentification

```
base   : ou=people,dc=example,dc=com
filtre : (&(objectClass=linidAccount)(uid=$user)(linidStatus=active))
```

- Un compte suspendu (directement ou par une de ses OU) ou inactif n'est pas trouvé : il ne peut pas se connecter, quels que soient ses droits.
- LemonLDAP vérifie le mot de passe par un bind LDAP sur le DN trouvé.
- LemonLDAP étant le seul à interroger l'annuaire, ce filtre suffit à refuser les comptes non actifs : aucun bind direct sur un compte ne passe par un autre chemin. Une ACL sur `userPassword` reste en défense en profondeur (§7.4).
- `oidcRPMetaDataOptionsUserIDAttr` = `uid` : le `sub` vaut l'`external_id`, comme LinID l'exige déjà.
- Variables de session minimales : `dn`, `uid`, `mail`, `cn`, `linidAuthorizedApplication`.

**Les mots de passe appartiennent à LemonLDAP.** LinID crée le compte sans `userPassword`. LemonLDAP le définit (premier accès, réinitialisation par e-mail, changement par l'utilisateur) et OpenLDAP applique la politique (`ppolicy`). En conséquence :

- le projecteur LinID ne modifie que **ses** attributs (`modify`/`replace` attribut par attribut) et ne remplace jamais une entrée entière, pour ne jamais écraser `userPassword` ni les attributs `pwd*` ;
- les ACL interdisent à `cn=linid` d'écrire ces attributs (§7.4) ;
- **premier mot de passe** : un compte créé par LinID n'a pas de mot de passe et ne peut pas se connecter. L'utilisateur l'initialise par le parcours « mot de passe oublié » de LemonLDAP (recherche par `mail`, jeton envoyé par e-mail). Reste à décider qui envoie l'e-mail de bienvenue : LinID à la création, avec un lien vers ce parcours, ou LemonLDAP.

**Configuration LemonLDAP (module LDAP)** — noms de paramètres à confirmer par le collègue :

| Paramètre | Valeur | Rôle |
|---|---|---|
| `ldapBase` | `ou=people,dc=example,dc=com` | Base des comptes |
| `managerDn` | `cn=lemonldap,ou=services,dc=example,dc=com` | Compte de service |
| `AuthLDAPFilter` | `(&(objectClass=linidAccount)(uid=$user)(linidStatus=active))` | Connexion |
| `LDAPFilter` | idem | Recherches de l'utilisateur hors connexion (rafraîchissement de session…) |
| `mailLDAPFilter` | `(&(objectClass=linidAccount)(mail=$mail)(linidStatus=active))` | « Mot de passe oublié » : refusé pour un compte non actif |
| `whatToTrace` | `uid` | Identifiant de session et `sub` |
| `ldapExportedVars` | `uid`, `mail`, `cn`, `linidAuthorizedApplication` | Variables de session (`_dn` est stocké automatiquement) |
| `ldapPpolicyControl` | activé | Remonte à l'utilisateur les messages de la politique (expiration, verrouillage, période de grâce) |
| `ldapUsePasswordResetAttribute` | activé | Changement de mot de passe forcé quand `pwdReset` est positionné |
| `ldapChangePasswordAsUser` | activé | Le changement par l'utilisateur est fait avec **son** bind : OpenLDAP applique l'historique et la durée minimale ; la réinitialisation (mot de passe oublié) utilise `cn=lemonldap` |
| `ldapSetPassword` | selon le choix de hachage | Mot de passe envoyé en clair et haché par OpenLDAP (`ppolicy_hash_cleartext`) |
| `ldapGroupBase` | `ou=groups,dc=example,dc=com` | Groupes en session (`$hGroups`), utiles aux règles d'accès LemonLDAP |
| `ldapGroupObjectClass` | `linidGroup` | |
| `ldapGroupAttributeName` / `…NameUser` / `…NameSearch` | `member` / `dn` / `cn` | |
| `ldapGroupRecursive` | désactivé | Inutile : `member` est déjà à plat (§4.5) |

**Verrouillage après échecs** : il faut **un seul** mécanisme, soit `pwdLockout` de `ppolicy` (valable pour tous les binds), soit la protection contre la force brute de LemonLDAP. Recommandation : `ppolicy`, appliqué par OpenLDAP au bind lui-même. Ce verrouillage (sécurité, `pwdAccountLockedTime`) est indépendant de `linidStatus` (décision métier) : LinID ne l'écrit jamais.

**Révocation poussée par LinID** : quand un compte devient `suspended` ou `inactive`, sa session SSO LemonLDAP et ses refresh tokens restent valides. La forge des jetons les bloque (§5.3), mais LinID n'attend pas le prochain jeton : après l'écriture du statut, le projecteur demande à LemonLDAP, par son API :

1. la suppression des **sessions SSO** de cet `uid` (le portail se ferme) ;
2. la suppression de ses **sessions hors ligne** (`offline_access`), ce qui invalide ses refresh tokens ;
3. si les applications le supportent, l'envoi d'un **back-channel logout** OIDC pour qu'elles ferment leur session locale.

Un access token JWT déjà émis reste valide jusqu'à son expiration : sa durée de vie est courte (5 à 15 min). La disponibilité de ces trois opérations est à confirmer avec l'équipe LemonLDAP (§13.5).

### 5.2 Portail

Deux possibilités, à choisir avec le collègue LemonLDAP :

| | **A. Recherche à l'affichage** | **B. Attribut chargé à la connexion** |
|---|---|---|
| Requête | `base=<dn utilisateur>`, `scope=one`, `(objectClass=linidGrant)`, attribut `cn` | Aucune : `linidAuthorizedApplication` est déjà dans la session |
| Fraîcheur | Immédiate | Figée jusqu'à la prochaine connexion |
| Évolution LemonLDAP | Oui (nouvelle source de menu) | Faible : règle `display` native, p. ex. `grep { $_ eq 'appA' } split /;/, $linidAuthorizedApplication` |

Dans les deux cas, le catalogue `ou=applications` (quelques dizaines d'entrées) est lu et mis en cache par LemonLDAP, puis croisé avec la liste des codes autorisés. Les applications dont `linidStatus` ne vaut pas `active` ou dont `linidPortalVisible` vaut `FALSE` ne sont pas affichées. Le cache doit être court (une minute, par exemple), sinon la suspension d'une application tarde à apparaître dans le portail.

**Recommandation** : projeter les deux (l'attribut dénormalisé ne coûte rien) ; démarrer avec B, qui fonctionne sans développement, et passer à A si la latence jusqu'à la reconnexion gêne. Le retard de B est sans risque : le portail n'est qu'un affichage, le contrôle d'accès réel est fait à la forge du jeton (§5.3) sur des données à jour.

### 5.3 Ouverture d'une application : forge du JWT

Les claims sont lus **au moment où LemonLDAP forge le jeton** (ID token, access token JWT, réponse userinfo), pas à la connexion. Un recalcul de droits par LinID est donc pris en compte dès le jeton suivant, y compris lors d'un refresh.

À chaque forge, pour le RP `<code>` :

```
1. lecture : cn=<code>,ou=applications            attribut : linidStatus     (cache court, §6.4)
2. lecture : <dn utilisateur>                     attribut : linidStatus
3. lecture : cn=<code>,<dn utilisateur>           attributs : linidClaims, linidRole
```

- **Application non active** (suspendue ou désactivée) → refus, même si l'utilisateur a des droits.
- **Compte plus actif** (suspendu entre-temps, ou une de ses OU) → refus. Sans ce contrôle, un compte suspendu garderait l'accès tant que sa session et ses refresh tokens sont valides.
- **Entrée de droits absente** → refus. Ce contrôle doit être fait à l'endpoint d'autorisation et au refresh, pas seulement dans le portail : masquer une tuile n'empêche pas d'ouvrir l'URL.
- **Sinon** → `linidClaims` est parsé et ses clés injectées dans le jeton.

Les lectures 2 et 3 peuvent être faites en une seule recherche : `base=<dn utilisateur>`, `scope=sub`, filtre `(|(objectClass=linidAccount)(&(objectClass=linidGrant)(cn=<code>)))`.

LemonLDAP::NG 2.x expose des hooks à ces endroits (`oidcGenerateIDToken`, `oidcGenerateAccessToken`, `oidcGenerateUserInfoResponse`, et pour le refresh `oidcGotOnlineRefresh` / `oidcGotOfflineRefresh`, noms à confirmer sur la version retenue) : c'est là que le collègue LemonLDAP peut brancher la lecture.

**Besoin de LinID** — c'est une question de capacité de LemonLDAP, à confirmer avec son équipe (§13.5) :

- **Refresh** : le contrôle est fait aussi lors d'un `grant_type=refresh_token`, y compris pour une session hors ligne (`offline_access`). Sinon, un compte suspendu continue d'obtenir des jetons par refresh.
- **Refus** : le hook fait échouer la requête (erreur OIDC `access_denied`), et ne se contente pas de modifier le contenu du jeton.
- **Repli** si l'un de ces deux points n'est pas possible : règle d'accès native par RP, `oidcRPMetaDataOptionsRule` (par exemple `$linidAuthorizedApplication =~ /(^|;)CODE(;|$)/`), évaluée à l'endpoint d'autorisation sur les attributs de session ; refresh tokens de courte durée ; révocation poussée (§5.1).

Autres points de mise en œuvre :
- **Jetons concernés** : les claims LinID vont-ils dans l'ID token, la réponse userinfo, l'access token JWT, ou une combinaison choisie par application ? Si c'est par application, l'option fait partie de la configuration du RP que LinID pousse par API.
- **Scopes** : les claims LinID sont injectés quel que soit le scope demandé (le template est le contrat de l'application) ; seul `openid` est requis.
- **Comptes techniques** (`client_credentials`) : il n'y a pas d'utilisateur ; le hook ne fait que la vérification du statut de l'application.
- **Application `LINID`** : l'IHM de LinID passe elle aussi par cette vérification. Un administrateur ne peut se connecter à LinID que s'il a une entrée `cn=LINID` sous son compte, donc des droits calculés par `sync-api` sur l'application `LINID`. Sur une installation neuve, il faut s'assurer que la règle OPA de `LINID` autorise au moins les comptes ayant un rôle global, et que leurs droits sont calculés avant la première connexion.

Les entrées de droits d'une application suspendue ou désactivée sont **conservées** dans le LDAP : la réactivation est immédiate, sans attendre de recalcul. C'est le statut de l'application qui bloque l'accès.

---

## 6. Alimentation par LinID

### 6.1 Composant de projection

Un composant (module de `sync-api` ou service dédié) écrit dans le LDAP avec `cn=linid`. Il fonctionne par **état**, pas par événement : pour une entité modifiée, il relit son état courant en base, calcule l'entrée LDAP attendue et applique le diff. Rejouer une projection est donc sans effet de bord.

Déclenchement :

1. **Outbox transactionnelle** : des triggers (comme les triggers d'audit existants) insèrent `(type d'entité, id)` dans une table `ldap_outbox` à chaque modification de `accounts`, `account_status`, `organizational_units`, `organizational_unit_relations`, `organizational_unit_accounts`, `organizational_unit_managers`, `organizational_unit_status`, `groups`, `group_accounts`, `applications`, `application_status` (à créer) et `computed_rights`. Le projecteur consomme la table. Aucune modification n'est perdue si le LDAP est indisponible, et rien n'est poussé pour une transaction annulée.
   - Sur `computed_rights`, le trigger ne se déclenche que si `allow`, `roles` ou `claims` changent (`WHEN (OLD.allow, OLD.roles, OLD.claims) IS DISTINCT FROM (NEW.allow, NEW.roles, NEW.claims)`). `sync-api` ne recalcule que les couples dont un checksum a changé, mais un recalcul donne souvent les mêmes claims : inutile de les projeter.
2. **Réconciliation complète** après le cycle quotidien de `sync-api` : compare tout le LDAP à la base (recherche paginée) et recrée ou corrige ce qui diffère. Garde-fous :
   - un compte, une OU, un groupe ou une application présent dans le LDAP mais absent de la base n'est **jamais supprimé** : c'est une anomalie (base vide, restaurée ou mauvais environnement), qui est signalée ;
   - seules les entrées de droits orphelines sont supprimées, avec un **seuil d'arrêt** (au-delà de X % de suppressions, rien n'est appliqué et une alerte est levée), un mode **dry-run** et un rapport avant application.
3. **Échéances temporelles** : les périodes de validité et de suspension des comptes, des OU et des applications changent un statut sans qu'aucune ligne ne change. Chaque entité porte sa prochaine échéance, `next_change_at` (plus petite borne future de `validity_period` et `suspension_period`, colonne indexée). Un job léger (toutes les 10 à 30 s) remet dans l'outbox les entités dont `next_change_at <= now()`, puis recalcule leur échéance. Le retard tombe à quelques secondes, contre 5 min pour un balayage périodique.

Le projecteur retrouve toujours l'entrée LDAP **par `linidId`** : le DN d'un compte, d'une OU ou d'un groupe se déduit de l'UUID, et une application se retrouve par `(linidId=<app_id>)` sous `ou=applications`. Comme aucune de ces entités n'est supprimée, il ne fait sur elles que des **`add` à la création puis des `modify`**, jamais de `delete` ni de remplacement d'entrée : `userPassword` et les `pwd*` ne peuvent pas être perdus.

**Robustesse de l'outbox** :

- plusieurs instances du projecteur se partagent la file avec `SELECT … FOR UPDATE SKIP LOCKED`, en gardant l'ordre par entité ;
- les événements d'une même entité sont dédoublonnés (le projecteur relit l'état, un seul passage suffit) ;
- `LISTEN/NOTIFY` réveille le projecteur à chaque insertion, avec un polling court (1 à 2 s) en secours ;
- les changements de statut passent **avant** les recalculs de claims ;
- un échec est retenté avec un délai croissant, puis placé dans une file de rejets surveillée ; une indisponibilité prolongée du LDAP ne perd rien, la file grossit et l'alerte sur son âge se déclenche (§6.4).

Quand deux comptes échangent leur e-mail dans une même transaction, l'ordre des écritures LDAP peut violer temporairement l'unicité de `mail` : le projecteur doit traiter ce cas (valeur temporaire ou nouvelle tentative après les autres écritures du lot). Les échanges d'`uid` sont impossibles, `external_id` étant immuable.

### 6.2 Correspondance avec les tables

| Modification LinID | Écriture LDAP |
|---|---|
| Ligne `computed_rights` avec `allow = true` (nouvelle ou modifiée) | Création ou modification de `cn=<code>,<dn compte>` (ignorée si `linidClaimsChecksum` est identique) + `linidAuthorizedApplication` du compte |
| `allow` passe à `false`, ou ligne supprimée | Suppression de l'entrée de droits + mise à jour de `linidAuthorizedApplication` |
| Compte suspendu, désactivé ou réactivé | `linidStatus` du compte ; s'il n'est plus actif, révocation des sessions (§5.1). L'entrée et ses données sont conservées |
| Application suspendue, désactivée ou réactivée | `linidStatus` de l'application uniquement ; les entrées de droits sont conservées |
| Groupe désactivé ou réactivé | `linidStatus` du groupe ; `member` vidé, ou réécrit depuis la base à la réactivation (§4.5) |
| Relation d'OU ajoutée ou supprimée | `linidParent` de l'enfant ; `linidAncestor` de l'enfant et de tous ses descendants (lus dans `organizational_unit_closures`) ; `linidStatus` des comptes de ces OU, si une suspension est héritée ou perdue |
| OU suspendue ou réactivée | `linidStatus` de l'OU ; `linidStatus` de tous les comptes rattachés à l'OU **et à ses descendantes** |
| Compte ajouté à un groupe ou retiré | `member` du groupe **et de tous ses descendants** (`group_closures`) |
| Groupe déplacé (`parent_id` modifié) | `linidParent` ; `member` du groupe et de ses descendants, recalculés depuis leurs nouveaux ancêtres |

Le cas « retirer un compte d'un groupe parent alors qu'il est aussi membre direct d'un enfant » doit conserver l'appartenance à l'enfant : le projecteur recalcule `member` depuis l'état (membres directs du groupe et de ses ancêtres), il ne retire pas un DN aveuglément. Ce cas a son test dédié.

**Administrateur de secours** : la suspension d'une OU suspend aussi les administrateurs de LinID qui y sont rattachés. Chaque installation garde au moins un compte administrateur hors de toute OU.

### 6.3 Statut effectif d'un compte

LinID calcule `linidStatus` en deux temps :

1. **Statut propre**, celui que calcule déjà `accounts_view.status` : `ACTIVE`, `SUSPENDED` (maintenant ∈ `suspension_period`) ou `INACTIVE` (pas encore activé, hors `validity_period`).
2. **Suspension héritée des OU** : un compte `ACTIVE` devient `suspended` si **au moins une** de ses OU, ou un de leurs ancêtres, est suspendue (`organizational_unit_status.suspension_period` contenant maintenant, ancêtres lus dans `organizational_unit_closures`).

| Statut propre | Une OU (ou un ancêtre) suspendue | `linidStatus` |
|---|---|---|
| `ACTIVE` | non | `active` |
| `ACTIVE` | oui | `suspended` |
| `SUSPENDED` | — | `suspended` |
| `INACTIVE` | — | `inactive` |

Le calcul doit exister à un seul endroit, idéalement une vue `account_effective_status_view` réutilisée par l'IHM, OPA et le projecteur, pour que LinID et LemonLDAP ne divergent pas.

Les bornes de `suspension_period` des OU sont surveillées par le job d'échéances (§6.1), comme celles des comptes. Toutes les bornes sont évaluées avec l'heure de PostgreSQL (`now()`), jamais avec celle du projecteur ou de LemonLDAP ; les serveurs sont synchronisés par NTP.

### 6.4 Délais de propagation

Délai entre « le statut change dans LinID » et « l'accès est refusé » : chaque maillon ajoute un retard, le pire cas est leur somme.

| Maillon | Retard | Mécanisme retenu |
|---|---|---|
| Détection | Immédiate (trigger) ; quelques secondes pour une échéance | Outbox ; `next_change_at` (§6.1) |
| Consommation de l'outbox | Quelques secondes | `LISTEN/NOTIFY`, statuts prioritaires |
| Écriture LDAP | Quelques ms par compte ; de l'ordre de la minute pour une grande OU (20 000 comptes) | Écritures en pipeline |
| Réplication `syncprov` | Habituellement sous la seconde | Retard des réplicas surveillé |
| Lecture par LemonLDAP | Statut du compte lu à chaque forge ; statut de l'application en cache | Cache court, à fixer sous le budget de suspension d'application |
| Sessions et jetons existants | Jusqu'à leur expiration | Révocation poussée (§5.1), access tokens courts |

Le portail n'est qu'un affichage : son cache d'une minute est sans risque. Le cache du statut d'application à la forge, lui, laisse émettre des jetons pour une application suspendue pendant toute sa durée.

Les **budgets** par type de changement restent à valider avec le métier (§15). Propositions :

- suspension manuelle d'un compte ou d'une application : ≤ 30 s jusqu'au refus à la forge, ≤ 1 min jusqu'à la suppression de la session SSO ;
- borne temporelle (début de suspension, fin de validité) : ≤ 1 min ;
- suspension d'une grande OU : ≤ 5 min.

**Surveillance** : âge du plus ancien événement non traité de l'outbox, écart de `contextCSN` entre le maître et les réplicas, durée des écritures massives ; alerte en cas de dépassement du budget. LemonLDAP lit le statut sur des serveurs dont le retard est surveillé.

**Test d'acceptation chronométré** : pour chaque type de changement, mesurer le temps entre l'action dans LinID et (a) la visibilité de `linidStatus` sur chaque réplica, (b) le refus d'un nouveau jeton, (c) le refus d'un refresh, (d) la fin de la session SSO.

---

## 7. Schéma

OID à prendre sous l'arc PEN de Linagora (`<PEN>` ci-dessous) : `<PEN>.x.1` pour les attributs, `<PEN>.x.2` pour les classes. Version cible : **OpenLDAP 2.6** (LTS).

### 7.1 Attributs et classes

```
attributetype ( <PEN>.x.1.1 NAME 'linidId'
  DESC 'Identifiant LinID (UUID)'
  EQUALITY UUIDMatch ORDERING UUIDOrderingMatch
  SYNTAX 1.3.6.1.1.16.1 SINGLE-VALUE )
attributetype ( <PEN>.x.1.2 NAME 'linidStatus'
  DESC 'Statut effectif : active, suspended ou inactive'
  EQUALITY caseIgnoreMatch
  SYNTAX 1.3.6.1.4.1.1466.115.121.1.15{16} SINGLE-VALUE )
attributetype ( <PEN>.x.1.3 NAME 'linidValidFrom'
  EQUALITY generalizedTimeMatch ORDERING generalizedTimeOrderingMatch
  SYNTAX 1.3.6.1.4.1.1466.115.121.1.24 SINGLE-VALUE )
attributetype ( <PEN>.x.1.4 NAME 'linidValidUntil'
  EQUALITY generalizedTimeMatch ORDERING generalizedTimeOrderingMatch
  SYNTAX 1.3.6.1.4.1.1466.115.121.1.24 SINGLE-VALUE )
attributetype ( <PEN>.x.1.5 NAME 'linidComputedAt'
  DESC 'Date du dernier calcul des droits (diagnostic)'
  EQUALITY generalizedTimeMatch ORDERING generalizedTimeOrderingMatch
  SYNTAX 1.3.6.1.4.1.1466.115.121.1.24 SINGLE-VALUE )

attributetype ( <PEN>.x.1.10 NAME 'linidOrganization'
  EQUALITY distinguishedNameMatch SYNTAX 1.3.6.1.4.1.1466.115.121.1.12 )
attributetype ( <PEN>.x.1.11 NAME 'linidParent'
  EQUALITY distinguishedNameMatch SYNTAX 1.3.6.1.4.1.1466.115.121.1.12 )
attributetype ( <PEN>.x.1.12 NAME 'linidAncestor'
  EQUALITY distinguishedNameMatch SYNTAX 1.3.6.1.4.1.1466.115.121.1.12 )
attributetype ( <PEN>.x.1.13 NAME 'linidManager'
  EQUALITY distinguishedNameMatch SYNTAX 1.3.6.1.4.1.1466.115.121.1.12 )
attributetype ( <PEN>.x.1.14 NAME 'linidApplication'
  EQUALITY distinguishedNameMatch SYNTAX 1.3.6.1.4.1.1466.115.121.1.12 )

attributetype ( <PEN>.x.1.20 NAME 'linidAuthorizedApplication'
  EQUALITY caseExactMatch SYNTAX 1.3.6.1.4.1.1466.115.121.1.15 )
attributetype ( <PEN>.x.1.21 NAME 'linidRole'
  EQUALITY caseExactMatch SYNTAX 1.3.6.1.4.1.1466.115.121.1.15 )
attributetype ( <PEN>.x.1.22 NAME 'linidClaims'
  DESC 'Objet JSON des claims calculés par LinID'
  SYNTAX 1.3.6.1.4.1.1466.115.121.1.15 SINGLE-VALUE )
attributetype ( <PEN>.x.1.23 NAME 'linidClaimsChecksum'
  EQUALITY caseExactMatch SYNTAX 1.3.6.1.4.1.1466.115.121.1.15 SINGLE-VALUE )

attributetype ( <PEN>.x.1.30 NAME 'linidOrganizationType'
  EQUALITY caseIgnoreMatch SYNTAX 1.3.6.1.4.1.1466.115.121.1.15 SINGLE-VALUE )
attributetype ( <PEN>.x.1.31 NAME 'linidApplicationType'
  EQUALITY caseIgnoreMatch SYNTAX 1.3.6.1.4.1.1466.115.121.1.15 SINGLE-VALUE )
attributetype ( <PEN>.x.1.32 NAME 'linidApplicationCategory'
  EQUALITY caseIgnoreMatch SYNTAX 1.3.6.1.4.1.1466.115.121.1.15 SINGLE-VALUE )
attributetype ( <PEN>.x.1.33 NAME 'linidApplicationLogo'
  SYNTAX 1.3.6.1.4.1.1466.115.121.1.15 SINGLE-VALUE )
attributetype ( <PEN>.x.1.34 NAME 'linidDisplayOrder'
  EQUALITY integerMatch ORDERING integerOrderingMatch
  SYNTAX 1.3.6.1.4.1.1466.115.121.1.27 SINGLE-VALUE )
attributetype ( <PEN>.x.1.35 NAME 'linidPortalVisible'
  EQUALITY booleanMatch SYNTAX 1.3.6.1.4.1.1466.115.121.1.7 SINGLE-VALUE )

attributetype ( <PEN>.x.1.40 NAME 'linidSchemaVersion'
  DESC 'Version du schéma linid (entier, croissant)'
  EQUALITY integerMatch SYNTAX 1.3.6.1.4.1.1466.115.121.1.27 SINGLE-VALUE )

objectclass ( <PEN>.x.2.1 NAME 'linidAccount' SUP top AUXILIARY
  MUST ( linidId $ linidStatus )
  MAY ( linidValidFrom $ linidValidUntil $ linidOrganization $
        linidAuthorizedApplication ) )
objectclass ( <PEN>.x.2.2 NAME 'linidGrant' SUP top STRUCTURAL
  MUST ( cn $ linidClaims )
  MAY ( linidApplication $ linidRole $ linidClaimsChecksum $ linidComputedAt ) )
objectclass ( <PEN>.x.2.3 NAME 'linidApp' SUP top STRUCTURAL
  MUST ( cn $ linidId )
  MAY ( displayName $ description $ labeledURI $ linidApplicationType $
        linidApplicationCategory $ linidApplicationLogo $ linidDisplayOrder $
        linidPortalVisible $ linidStatus ) )
objectclass ( <PEN>.x.2.4 NAME 'linidOrg' SUP top AUXILIARY
  MUST linidId
  MAY ( linidOrganizationType $ linidParent $ linidAncestor $ linidManager $
        linidStatus ) )
objectclass ( <PEN>.x.2.5 NAME 'linidGroup' SUP top STRUCTURAL
  MUST ( cn $ linidId )
  MAY ( member $ displayName $ description $ mail $ linidParent $
        linidOrganization $ linidApplication $ linidStatus ) )
objectclass ( <PEN>.x.2.6 NAME 'linidDirectory' SUP top AUXILIARY
  MAY linidSchemaVersion )
```

`linidDirectory` se pose sur l'entrée racine (`dc=example,dc=com`) avec `linidSchemaVersion: 1` : c'est là que LemonLDAP et le projecteur lisent la version du schéma (§11).

Remarques :

- **Aucun `SUP` entre attributs de sens différent** : un filtre sur un type parent ramène aussi ses sous-types (`(linidValidFrom>=…)` aurait ramené des fins de validité et des dates de calcul). Chaque attribut a sa propre syntaxe et ses règles ; les attributs DN utilisent `distinguishedNameMatch`.
- **Aucune classe ne porte le nom d'un attribut** : `linidApp` (et non `linidApplication`), `linidOrg` (et non `linidOrganization`).
- **`linidApplication` est facultatif dans `linidGrant`** : si une entrée référencée disparaît un jour (suppression définitive, §15), `refint` retire la valeur sans violer le schéma.
- **`linidStatus`** est borné à 16 caractères ; ses valeurs sont imposées par l'overlay `constraint` (§7.2). `inactive` n'a de sens que pour un compte, une application ou un groupe : ce contrôle plus fin reste dans le projecteur.
- **`memberOf`** n'est ni défini dans le schéma ni fourni par un overlay : LemonLDAP n'en a pas besoin (§4.5).
- **`UUIDMatch`** est la règle d'`entryUUID` dans OpenLDAP ; à vérifier sur la version cible qu'elle est utilisable par un attribut du schéma utilisateur, sinon prendre `caseIgnoreMatch` sur une Directory String.
- **Casse** : `linidAuthorizedApplication` et `linidRole` sont en `caseExactMatch`, alors que `cn` est insensible à la casse. C'est cohérent parce que LinID impose l'unicité insensible à la casse du code applicatif (§10.8) et écrit toujours le code tel quel.

### 7.2 Overlay `constraint`

```
olcOverlay: constraint
olcConstraintAttribute: linidStatus regex "^(active|suspended|inactive)$"
```

Le schéma ne sait pas exprimer une énumération ; une valeur inattendue casserait les filtres de connexion. Syntaxe exacte à valider sur la version cible.

### 7.3 Overlays, index et configuration (OpenLDAP 2.6)

| Élément | Configuration |
|---|---|
| `memberof` | **Non activé** : LemonLDAP cherche les groupes par `member` (§4.5) |
| `refint` | `member`, `linidOrganization`, `linidParent`, `linidAncestor`, `linidManager`, `linidApplication`. Seul responsable de l'intégrité des références. Aucune entité n'étant supprimée, c'est un filet de sécurité, utile à la future suppression définitive |
| `unique` | `uid`, `mail`, `linidId` (sur `ou=people` pour `uid` et `mail`) |
| `constraint` | §7.2 |
| `syncprov` | réplication vers les annuaires en lecture de LemonLDAP ; `ou=policies` et `ou=services` hors réplication si possible |
| `ppolicy` | `olcPPolicyDefault: cn=default,ou=policies,…`, `olcPPolicyHashCleartext: TRUE`, `olcPPolicyUseLockout: TRUE` ; sur des réplicas en lecture, `olcPPolicyForwardUpdates` + overlay `chain` pour que les échecs de bind et le verrouillage remontent au maître (ou LemonLDAP fait ses binds sur le maître). Politique `cn=default` avec `pwdSafeModify: TRUE` |
| `lastbind` (facultatif) | `authTimestamp` : date de dernière connexion, consultable par LinID |
| `olcSortVals` | `member` : indispensable pour les groupes de plusieurs milliers de membres (modifications et comparaisons en temps logarithmique) |
| Limites | `olcSizeLimit` par défaut (500) insuffisant : `olcLimits` illimité, résultats paginés compris, pour `cn=linid` (réconciliation) et `cn=lemonldap` (groupes) |
| Sécurité | LDAPv3 uniquement (`bind_v2` non autorisé, valeur par défaut) ; TLS obligatoire (`olcSecurity: ssf=128 simple_bind=128`) ; `olcDisallows: bind_anon` |
| Hachage | `olcPasswordHash: {ARGON2}` (module `argon2`) ou `{SSHA512}` |
| Index `eq` | `objectClass`, `uid`, `mail`, `linidId`, `linidStatus`, `member`, `linidOrganization`, `linidParent`, `linidAncestor`, `linidManager`, `linidApplication`, `linidAuthorizedApplication`, `linidRole`, `cn`, `entryCSN`, `entryUUID` |

### 7.4 ACL (principe)

| Qui | Droits |
|---|---|
| `cn=linid,ou=services` | Écriture sur `people`, `organizations`, `groups`, `applications` ; création d'entrées ; **suppression limitée aux entrées `linidGrant`** (aucune autre entité n'est supprimée). **Aucun accès** à `userPassword` ni écriture des `pwd*` ; lecture seule facultative de `pwdAccountLockedTime` et `authTimestamp` pour les afficher dans LinID |
| `cn=lemonldap,ou=services` | Lecture de tout **sauf `userPassword`** (`=w` seulement : bind et réinitialisation n'ont pas besoin de lire les hachages) ; `manage` sur `pwdAccountLockedTime` et `pwdReset` si LemonLDAP doit déverrouiller un compte ou forcer un changement |
| Utilisateur (`self`) | Bind ; écriture de son `userPassword` (`=w`, nécessaire à `ldapChangePasswordAsUser`, OpenLDAP appliquant la politique) ; lecture de sa fiche sans `linidAuthorizedApplication` ; **aucun accès** aux entrées `linidGrant` |
| Anonyme | `auth` sur `userPassword` uniquement (bind), et seulement pour les comptes actifs (règle ci-dessous) |
| Compte de réplication | Lecture de tout |

**Défense en profondeur : bind refusé aux comptes non actifs.** Les comptes `suspended` et `inactive` restent dans l'annuaire avec leur mot de passe. LemonLDAP, seul consommateur, ne les trouve pas (filtre du §5.1) et ne fait donc jamais de bind dessus. Une ACL placée **avant** la règle générale sur `userPassword` garantit en plus qu'OpenLDAP refuse ce bind si le filtre venait à être mal configuré, sans écrire d'attribut `pwd*`. Son coût est nul :

```
access to dn.subtree="ou=people,dc=example,dc=com"
    filter=(!(linidStatus=active)) attrs=userPassword
  by dn.exact="<DN du compte de réplication>" read
  by * none
```

La règle ne ferme ni les sessions ni les jetons déjà émis (c'est le rôle de la révocation, §5.1). Elle refuse aussi les comptes sans `linidStatus`, ce qui n'arrive pas : l'attribut est obligatoire dans `linidAccount`.

Tests :

- bind d'un compte actif en `ldaps` : accepté ; même bind en clair (`ldap://`) : refusé ;
- bind d'un compte suspendu ou inactif : refusé ;
- bind en LDAPv2 : refusé ;
- passage `suspended` puis `active` : le bind est refusé puis de nouveau accepté ;
- compte suspendu : sa réplication fonctionne toujours, et la réinitialisation de son mot de passe par `cn=lemonldap` est refusée par `mailLDAPFilter` (§5.1).

### 7.5 Sauvegarde et reprise

Les données LinID se reconstruisent depuis la base, mais pas les mots de passe (`userPassword`, `pwd*`), ni `ou=policies`, ni `ou=services`. L'annuaire est donc sauvegardé régulièrement par `slapcat` sur le maître, configuration (`cn=config`) comprise, et la restauration est testée. La reconstruction depuis la base n'est qu'un secours : les comptes reviennent sans mot de passe.

### 7.6 Validation du schéma avant adoption

1. Charger le schéma dans un `slapd` 2.6 (`slaptest`, puis chargement en `cn=config`).
2. Vérifier que `UUIDMatch` et `UUIDOrderingMatch` sont utilisables sur un attribut utilisateur.
3. Créer les entrées d'exemple du §8, une OU avec `linidOrg` et un groupe vide ; vérifier qu'elles sont acceptées.
4. Vérifier les refus : `linidStatus: foo` (`constraint`), `linidId` non UUID, deuxième valeur sur un attribut `SINGLE-VALUE`.
5. Vérifier qu'un filtre `(linidValidFrom>=…)` ne ramène plus que `linidValidFrom`.
6. Passer les tests d'ACL du §7.4.

---

## 8. Exemple

```ldif
dn: dc=example,dc=com
objectClass: dcObject
objectClass: organization
objectClass: linidDirectory
dc: example
o: Example
linidSchemaVersion: 1

dn: linidId=6f1c2a9e-0b4d-4c7e-9a51-3d2f8e7b1c00,ou=people,dc=example,dc=com
objectClass: inetOrgPerson
objectClass: linidAccount
linidId: 6f1c2a9e-0b4d-4c7e-9a51-3d2f8e7b1c00
uid: alice.martin
mail: alice.martin@example.com
sn: Martin
givenName: Alice
cn: Alice Martin
displayName: Alice Martin
linidStatus: active
linidOrganization: linidId=0a7e…,ou=organizations,dc=example,dc=com
linidAuthorizedApplication: LINID
linidAuthorizedApplication: PAYROLL

dn: cn=PAYROLL,linidId=6f1c2a9e-0b4d-4c7e-9a51-3d2f8e7b1c00,ou=people,dc=example,dc=com
objectClass: linidGrant
cn: PAYROLL
linidApplication: cn=PAYROLL,ou=applications,dc=example,dc=com
linidRole: manager
linidClaims: {"sub":"alice.martin","email":"alice.martin@example.com","department":"Finance","roles":["manager"]}
linidClaimsChecksum: 9b2f…
linidComputedAt: 20261127020512Z

dn: cn=PAYROLL,ou=applications,dc=example,dc=com
objectClass: linidApp
cn: PAYROLL
linidId: 3c9d…
linidStatus: active
displayName: Paie
description: Gestion de la paie
linidApplicationType: Business
linidApplicationCategory: RH
labeledURI: https://paie.example.com
linidDisplayOrder: 10
linidPortalVisible: TRUE
```

---

## 9. Volumétrie

Le nombre d'entrées est dominé par les droits : `comptes × applications autorisées par compte`. Pour 50 000 comptes et 10 applications en moyenne, environ 550 000 entrées, sans difficulté pour OpenLDAP (back-mdb). Le recalcul complet d'une application (changement de template de claims) réécrit au pire autant d'entrées que de comptes autorisés ; le checksum évite d'écrire celles dont les claims n'ont pas changé.

Les comptes n'étant jamais supprimés, les comptes `inactive` s'accumulent jusqu'à la mise en place de la purge automatique (§15) ; ils ne pèsent que leur entrée et leurs éventuelles entrées de droits.

---

## 10. Travail à prévoir dans LinID

1. **Champs portail** des applications : URL, logo, ordre, visibilité (§4.3).
2. **Code d'application figé** une fois l'application déployée dans LemonLDAP : c'est le RDN des entrées de droits, la clé du RP et le `client_id` OIDC. Le modifier casserait l'application cliente. Aujourd'hui `ApplicationServiceImpl` permet de le modifier.
3. **Table `ldap_outbox`** et triggers associés ; consommation par `LISTEN/NOTIFY`, `FOR UPDATE SKIP LOCKED`, file de rejets (§6.1).
4. **Projecteur LDAP** (relecture d'état, diff, application), réconciliation quotidienne avec garde-fous (alerte sur les orphelins, seuil, dry-run) et job d'échéances sur `next_change_at` (§6.1).
5. **Statut effectif** d'un compte, suspension des OU comprise, dans une vue unique (§6.3). Aujourd'hui `accounts_view.status` ignore la suspension des OU.
6. **Statut des applications** : il n'existe ni table ni colonne de statut pour les applications (contrairement à `account_status` et `organizational_unit_status`). À créer sur le même modèle (`application_status` avec `suspension_period`, désactivation, motif, commentaire, audit).
7. **Groupes hérités dans le payload** : `account_payload_view.groups` (utilisé par le template de payload de `sync-api`) ne contient que les groupes **directs** (`account_groups_view` lit `group_accounts` sans `group_closures`). Les claims et les règles OPA qui s'appuient sur les groupes ignorent donc aujourd'hui l'héritage parent → enfants : à corriger pour que les claims et les groupes du LDAP (`member`) donnent la même réponse.
8. **Unicité insensible à la casse** de `accounts.email`, `accounts.external_id` et `applications.code` (index uniques sur `lower(...)`), sans quoi l'annuaire refuse des comptes que LinID a acceptés (§4.1).
9. **Validation des templates de claims** : refuser les claims réservés du protocole, et un `sub` différent de l'`external_id` (§4.2).
10. **Amorçage de l'application `LINID`** : règle OPA et calcul des droits garantissant qu'un administrateur peut se connecter à une installation neuve (§5.3), et un administrateur de secours hors de toute OU (§6.2).
11. **Révocation poussée** vers LemonLDAP quand un compte devient non actif : sessions SSO, sessions hors ligne, back-channel logout (§5.1).
12. **Environnements Docker** : un OpenLDAP 2.6 avec le schéma, les overlays et les ACL, et LemonLDAP branché dessus (aujourd'hui les comptes de test sont dans une table PostgreSQL).
13. **Statut des groupes** : il n'existe pas de statut pour les groupes ; à créer pour la désactivation (§4.5).
14. **`DELETE /accounts/{id}`** : utilisé aujourd'hui par les tests e2e uniquement. À réserver aux super-administrateurs ; il pourra devenir la suppression définitive du compte, qui supprimera alors aussi son entrée LDAP et ses droits.
15. **Exploitation** : sauvegarde `slapcat` et restauration testée (§7.5) ; surveillance des délais de propagation (§6.4).

---

## 11. Un modèle imposé par LinID

La structure de l'annuaire est un **contrat de LinID** : c'est LinID qui l'impose, pas chaque client. **Seul LemonLDAP interroge l'annuaire**, en LDAPv3 : les applications passent toutes par LemonLDAP (OIDC, en-têtes, etc.) et ne lisent jamais le LDAP. D'où ces règles :

- **Le DIT, les classes et les attributs `linid*` sont fixes** et identiques chez tous les clients. LemonLDAP et le projecteur s'appuient dessus.
- **Le schéma est versionné** : `linidSchemaVersion` sur l'entrée racine (1, 2…). Une évolution ne fait qu'ajouter des attributs facultatifs ; supprimer ou changer le sens d'un attribut est une rupture annoncée.
- **Identifiants stables** : `linidId` et `uid` (`external_id`) ne changent jamais ; le `sub` OIDC non plus.
- **Les entrées ne disparaissent pas** : un compte, une OU, un groupe ou une application désactivé reste présent avec `linidStatus` ; LemonLDAP filtre sur `(linidStatus=active)`.
- **Les besoins d'un client s'ajoutent sans toucher au contrat** : projection d'attributs standard supplémentaires (`telephoneNumber`, `title`, `employeeNumber`…) depuis `extra_parameters`, par un mapping configurable sur le modèle du template de payload de `sync-api`. Le mapping ne peut ni créer de branche ni modifier un attribut `linid*`.
- **Comptes de service** : `ou=services` ne contient que `cn=linid` (écriture), `cn=lemonldap` (lecture) et le compte de réplication. Ouvrir un jour l'annuaire à un autre lecteur serait une évolution du contrat : compte de service dédié en lecture seule, sans accès aux entrées `linidGrant` ni à `userPassword`.
- **Données personnelles** : les claims dupliquent des données personnelles sur toutes les entrées de droits ; elles sont inscrites dans l'analyse RGPD, et la purge des comptes inactifs les supprimera avec le compte (§15).

## 12. Décisions prises

| Sujet | Décision |
|---|---|
| Suppressions | Aucune : comptes, applications, groupes et OU sont désactivés, jamais supprimés. Le projecteur ne fait que des `modify` ; un orphelin est signalé, jamais supprimé |
| Comptes inactifs | Toutes leurs données sont conservées, dans la base comme dans le LDAP, jusqu'à la purge automatique d'une release future |
| Mots de passe | Gérés par LemonLDAP (`userPassword`, `pwd*`, `ppolicy`) ; LinID n'écrit jamais ces attributs et ne lit jamais `userPassword` |
| Consommateurs de l'annuaire | LemonLDAP seul, en LDAPv3 ; aucune application n'accède directement au LDAP |
| Comptes non actifs | Refusés par LemonLDAP (filtre de connexion) ; ACL sur `userPassword` en défense en profondeur, sans écrire de `pwd*` |
| `external_id` | Immuable ; `uid` = `sub` |
| Suspension d'une OU | Suspend les comptes rattachés à l'OU et à ses descendantes ; un compte rattaché à plusieurs OU est suspendu dès qu'**une** d'elles l'est |
| Suspension ou désactivation d'une application | Masque l'application du portail et bloque la forge des jetons ; **ne touche pas** à `computed_rights` (ni aux entrées de droits LDAP), la réactivation est donc immédiate |
| Désactivation d'un groupe | `member` vidé dans le LDAP, appartenances conservées en base |
| Lecture des claims | Au moment où LemonLDAP forge le JWT |
| Révocation | Poussée par LinID vers LemonLDAP (sessions SSO et hors ligne) ; access tokens courts |
| Héritage des groupes | Les membres d'un groupe parent sont membres de ses enfants ; `member` contient les membres effectifs |
| Groupes d'un compte | Retrouvés par une recherche `(member=<dn du compte>)` sous `ou=groups` (index `eq` sur `member`) ; pas d'attribut `memberOf`, pas d'overlay `memberof` |
| Clé d'une application | `code` LinID = `cn` LDAP = clé du RP LemonLDAP = `client_id` OIDC ; figé après déploiement |
| Structure de l'annuaire | Imposée par LinID, identique chez tous les clients ; extensions par client limitées à des attributs supplémentaires (§11) |
| Version d'OpenLDAP | 2.6 (LTS) ; overlay `memberof` non activé |
| LDAPv2 | Non autorisé : LemonLDAP parle LDAPv3 |
| Écriture | LDAP direct (§6), derrière une interface « écrivain d'annuaire » (§14) |
| Sauvegarde | `slapcat` régulier du maître, restauration testée |

---

## 13. Vérification : le modèle couvre-t-il les besoins des deux côtés ?

### 13.1 Ce que LinID doit pouvoir pousser

| Besoin LinID | Où dans le LDAP | Source en base | Couvert |
|---|---|---|---|
| Identité du compte | `ou=people` : `uid`, `mail`, `sn`, `givenName`, `cn` | `accounts` | Oui, sous réserve de l'unicité insensible à la casse (§10.8) |
| Suspension / désactivation d'un compte | `linidStatus` du compte | `account_status` (`accounts_view.status`) | Oui |
| Suspension d'une OU, héritée par ses comptes et ses sous-OU | `linidStatus` de l'OU et de chaque compte concerné | `organizational_unit_status` + `organizational_unit_closures` | Oui ; vue de statut effectif à créer (§10.5) |
| Suspension / désactivation d'une application | `linidStatus` de `cn=<code>,ou=applications` | `application_status` | **Table à créer** (§10.6) |
| Désactivation d'un groupe | `linidStatus` et `member` du groupe | statut de groupe | **À créer** (§10.13) |
| Échéances (début/fin de validité, de suspension) | même attributs | périodes `TSTZRANGE` | Oui, par le job d'échéances sur `next_change_at` (§6.1) |
| Droits et claims par application | `linidGrant` sous le compte | `computed_rights` | Oui |
| Rôles applicatifs | `linidRole` | `computed_rights.roles` | Oui |
| Catalogue des applications (portail) | `ou=applications` | `applications` | Oui ; URL, logo, ordre, visibilité à créer (§10.1) |
| OU, hiérarchie multi-parents, gestionnaires | `ou=organizations` : `linidParent`, `linidAncestor`, `linidManager` | `organizational_unit_*` | Oui |
| Rattachements compte ↔ OU | `linidOrganization` du compte | `organizational_unit_accounts` | Oui (sans le rôle dans l'OU, non nécessaire à LemonLDAP) |
| Groupes et héritage parent → enfants | `ou=groups` : `member` effectif, `linidParent` | `groups`, `group_accounts`, `group_closures` | Oui ; mettre le payload en cohérence (§10.7) |
| Suppressions | — | — | Sans objet : aucune entité n'est supprimée (§1) ; seules les entrées de droits le sont |
| Reconstruction | données LinID | tout | Oui pour les données LinID ; mots de passe, `ou=policies` et `ou=services` par sauvegarde (§7.5) |
| Ne jamais écraser ce que gère LemonLDAP | `userPassword`, `pwd*` | — | Oui : `modify` attribut par attribut, jamais de `delete` + `add`, ACL (§7.4) |

### 13.2 Ce que LemonLDAP doit pouvoir lire ou écrire

| Besoin LemonLDAP | Où dans le LDAP | Couvert |
|---|---|---|
| Trouver l'utilisateur à la connexion, refuser un compte non actif | `ou=people`, `AuthLDAPFilter` sur `uid` et `linidStatus` | Oui |
| Vérifier le mot de passe | bind sur le DN du compte | Oui |
| Politique de mots de passe (complexité, expiration, historique, verrouillage, changement forcé) | `ou=policies` + overlay `ppolicy`, contrôle `ldapPpolicyControl` | Oui |
| Changer le mot de passe (utilisateur) | bind de l'utilisateur, `self =w` sur `userPassword` | Oui |
| Réinitialiser le mot de passe oublié / premier mot de passe | recherche par `mail` actif, écriture par `cn=lemonldap` (`=w`, sans lecture des hachages) | Oui ; e-mail de bienvenue à attribuer (§5.1) |
| `sub` stable | `uid` = `external_id`, immuable | Oui |
| Variables de session, groupes pour les règles d'accès | `ldapExportedVars`, `ldapGroup*` sur `ou=groups` | Oui, sans résolution récursive |
| Liste des applications du portail | `linidAuthorizedApplication` (B) ou entrées `linidGrant` (A), croisées avec `ou=applications` | Oui |
| Masquer une application non active ou hors portail | `linidStatus`, `linidPortalVisible` | Oui |
| Claims à la forge du JWT | lecture de `cn=<code>,<dn utilisateur>` | Oui ; hooks à confirmer (§5.3) |
| Refuser à la forge : application non active, compte non actif, pas de droits | `linidStatus` (application, compte), absence de `linidGrant` | Oui ; au refresh, à confirmer (§13.5) |
| Comptes techniques `client_credentials` | statut de l'application seulement | Oui |
| Répartition de charge | réplicas `syncprov`, `ppolicy` avec retransmission au maître | Oui |

### 13.3 Corrections apportées par la première vérification

1. **Branche `ou=policies`** ajoutée : `ppolicy` a besoin d'une entrée de politique par défaut.
2. **ACL des mots de passe** : l'utilisateur doit pouvoir écrire son `userPassword` (sinon l'historique et la durée minimale ne s'appliquent pas au changement), et `cn=lemonldap` a besoin de `manage` pour déverrouiller.
3. **`mailLDAPFilter`** filtre sur `linidStatus=active` : un compte suspendu ne peut pas réinitialiser son mot de passe.
4. **`linidApplication` facultatif dans `linidGrant`**, sinon `refint` échoue si l'entrée référencée disparaît.
5. **Classe `linidApp`** au lieu de `linidApplication` (même nom que l'attribut).
6. **Filtre de lecture combinée** de la forge corrigé (il pouvait remonter d'autres entrées).
7. **Claims réservés** : `sub` et les claims du protocole ne peuvent pas être écrasés par le JSON.
8. **Casse** : unicité insensible à la casse côté LinID pour `email`, `external_id`, `code`.
9. **Outbox** : déclenchement sur `computed_rights` limité aux vrais changements ; échange d'e-mails entre deux comptes.
10. **Amorçage** : un administrateur doit avoir une entrée `cn=LINID` pour se connecter à LinID.
11. **`olcSortVals member`** pour les gros groupes.

### 13.4 Corrections apportées après la revue v10

| Point de la revue | Prise en compte |
|---|---|
| Reconstruction et mots de passe (1.1) | Principe corrigé (§1) ; jamais de `delete` + `add` (§6.1) ; sauvegarde `slapcat` (§7.5) |
| Réconciliation sans garde-fou (1.2) | Sans objet pour les entités, jamais supprimées : un orphelin est signalé. Seuil, dry-run et rapport pour les entrées de droits (§6.1) |
| Suspension non appliquée au niveau LDAP (1.3) | Sans objet : LemonLDAP est le seul consommateur et filtre sur `linidStatus` ; ACL sur `userPassword` conservée en défense en profondeur (§7.4) |
| Hooks non validés (1.4) | Besoin exprimé, repli par `oidcRPMetaDataOptionsRule` et refresh tokens courts (§5.3) ; questions à LemonLDAP (§13.5) |
| Fenêtres de latence (1.5) | `next_change_at`, `LISTEN/NOTIFY`, priorité aux statuts, surveillance, test chronométré (§6.1, §6.4) ; budgets à valider (§15) |
| ACL de `cn=lemonldap` (1.6) | Plus de lecture de `userPassword` (§7.4) |
| Sous-types `SUP` | Supprimés (§7.1) |
| Classe `linidOrganization` | Renommée `linidOrg` (§3, §7.1) |
| Groupes et `groupOfNames` | Sans objet : seul LemonLDAP lit les groupes, par `linidGroup` (§4.5) |
| `sn`, `cn`, `mail` obligatoires | Toujours renseignés côté LinID ; valeur vide rejetée par le projecteur (§4.1) |
| Immuabilité d'`external_id` | Confirmée (§4.1, §11) |
| Claims réservés incomplets | Liste complétée, validation par liste blanche (§4.2) |
| Claims et RGPD | Inscrits au contrat ; purge avec le compte (§11, §15) |
| Suppression d'une application, ordre des écritures | Sans objet : aucune suppression, `external_id` immuable (§6.1, §6.2) |
| Outbox : concurrence, doublons, rejets, retard | §6.1 |
| Administrateur verrouillé par une OU | Compte de secours hors OU (§6.2) |
| Retrait d'un groupe parent | Recalcul depuis l'état, test dédié (§6.2) |
| `memberof` / `refint` redondants | `memberof` non activé, `refint` seul responsable (§7.3) |
| `olcSizeLimit`, TLS, `bind_anon`, `pwdSafeModify` | §7.3 |
| OpenLDAP 2.6 et `memberof` | Version cible 2.6 ; overlay inutile, donc non activé (§4.5, §7.3) |
| Énumération de `linidStatus`, version du schéma | Overlay `constraint` (§7.2), `linidSchemaVersion` (§7.1) |
| LDAPv2 | Sans objet : seul LemonLDAP interroge l'annuaire, en LDAPv3 (§1, §11) |
| Points mineurs du §14 | Corrigés (§14.2) |

### 13.5 Reste à valider avec l'équipe LemonLDAP

- Sur la version retenue, des hooks sont-ils appelés au refresh, en ligne et en `offline_access` ? Peuvent-ils faire échouer la requête (§5.3) ?
- L'API permet-elle de supprimer toutes les sessions d'un `uid`, SSO et hors ligne ? Cela invalide-t-il ses refresh tokens (§5.1) ?
- Le back-channel logout est-il disponible et configurable par RP ?
- Quelle durée d'access token recommander ?
- Dans quels jetons vont les claims LinID : ID token, userinfo, access token, ou choix par application ?
- Portail : option A ou B (§5.2), et durée du cache du catalogue et du statut d'application.
- Qui envoie l'e-mail de bienvenue (premier mot de passe) ?
- Verrouillage par `ppolicy` (recommandé) ou par LemonLDAP, pas les deux.
- Le module LDAP accepte une liste de serveurs en bascule : peut-on lire le statut sur le maître ou sur un réplica dont le retard est borné (§6.4) ?

---

## 14. Synchronisation par LDAP-Rest : étude

> Question : le projecteur LinID (§6) peut-il écrire dans l'annuaire **à travers l'API REST de LDAP-Rest**, au lieu de parler LDAP directement ?
>
> Étude faite sur le code et la documentation de `linagora/ldap-rest` **v2.6.0** (25/11/2026). Les références `fichier:ligne` renvoient à ce dépôt.

### 14.1 Ce qu'est LDAP-Rest

| | |
|---|---|
| Rôle | API REST devant un annuaire LDAP, extensible par plugins et par hooks (« light directory manager ») |
| Techno | TypeScript, Node ≥ 22, Express 5, client LDAP `ldapts` ; image Docker et chart Helm publiés |
| Licence | AGPL-3.0 |
| Usage actuel | Brique d'administration d'annuaire de l'écosystème Twake (plugins James, Calendar, Drive…) ; plugin `authz-linid1` pour LinID 1.x |
| Connexion au LDAP | **Un seul compte de service** par instance (`--ldap-dn`) : c'est son ACL OpenLDAP qui fixe ce que l'instance peut écrire |
| Maturité | Très actif : 101 versions depuis octobre 2025, v1.0 le 24/10/2026, v2.0 le 01/11/2026 (changements cassants) ; ~260 fichiers de tests ; un développeur principal |

Les entités se déclarent par **schémas JSON** (plugin `flat-generic`) : classe(s) d'objet, attribut de RDN, branche, attributs typés (`string`, `array`, `pointer` = DN vérifié, `integer`, `boolean`, `date`), contraintes (`required`, `fixed`, `test` regex, `maxLength`), mode `strict` qui refuse tout attribut non déclaré. Chaque type reçoit une API CRUD.

### 14.2 Exemple : un compte LinID par LDAP-Rest

**Instance dédiée à LinID**, connectée en `cn=linid,ou=services` (les ACL du §7 s'appliquent donc à tout ce qui passe par l'API) :

```shell
ldap-rest --ldap-url ldaps://ldap-master.example.com \
  --ldap-base 'dc=example,dc=com' \
  --ldap-dn 'cn=linid,ou=services,dc=example,dc=com' --ldap-pwd "$LDAP_LINID_PWD" \
  --plugin core/auth/hmac --plugin core/ldap/flatGeneric \
  --ldap-flat-schema /etc/ldap-rest/linid-accounts.json \
  --ldap-flat-schema /etc/ldap-rest/linid-organizations.json \
  --ldap-flat-schema /etc/ldap-rest/linid-groups.json \
  --ldap-flat-schema /etc/ldap-rest/linid-applications.json
```

Les plugins `organizations`, `groups`, `trash`, `tombstone`, `onChange` et `password-policy` ne sont **pas** chargés (voir §14.3).

**Schéma JSON des comptes** (`linid-accounts.json`, extrait) :

```json
{
  "entity": {
    "name": "linidAccount", "mainAttribute": "linidId",
    "objectClass": ["top", "inetOrgPerson", "linidAccount"],
    "singularName": "account", "pluralName": "accounts",
    "base": "ou=people,{ldap_base}"
  },
  "strict": true,
  "attributes": {
    "linidId":     { "type": "string", "required": true, "fixed": true,
                     "test": "^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$" },
    "uid":         { "type": "string", "required": true },
    "mail":        { "type": "string", "required": true },
    "cn":          { "type": "string", "required": true },
    "sn":          { "type": "string", "required": true },
    "givenName":   { "type": "string" },
    "linidStatus": { "type": "string", "required": true, "test": "^(active|suspended|inactive)$" },
    "linidValidUntil": { "type": "date" },
    "linidOrganization": { "type": "array",
                           "items": { "type": "pointer", "branch": ["ou=organizations,{ldap_base}"] } },
    "linidAuthorizedApplication": { "type": "array", "items": { "type": "string" } }
  }
}
```

`userPassword` et `pwd*` ne sont pas déclarés : en mode `strict`, l'API refuse de les écrire (400), en plus de l'ACL.

**Création** (authentification HMAC : signature de `méthode|chemin|horodatage|sha256(corps)`, une implémentation Java existe dans `lsc-plugin/…/HmacAuth.java`) :

```http
POST /api/v1/ldap/accounts
Authorization: HMAC-SHA256 linid:1764233000000:<signature>
Content-Type: application/json

{"linidId": "6f1c2a9e-…", "uid": "alice.martin", "mail": "alice.martin@example.com",
 "cn": "Alice Martin", "sn": "Martin", "givenName": "Alice", "linidStatus": "active",
 "linidOrganization": ["linidId=0a7e…,ou=organizations,dc=example,dc=com"]}

→ 200 {"success": true, "dn": "linidId=6f1c2a9e-…,ou=people,dc=example,dc=com"}
```

**Diff attribut par attribut** : le `PUT` est traduit en `modify` LDAP (`replace` / `add` / `delete`), ce qui correspond exactement au projecteur (§6.1) :

```http
PUT /api/v1/ldap/accounts/6f1c2a9e-…
{"replace": {"linidStatus": "suspended"},
 "add":     {"linidAuthorizedApplication": ["PAYROLL"]},
 "delete":  {"linidAuthorizedApplication": ["CRM"]}}

→ 200 {"success": true}
```

**Suppression** : `DELETE /api/v1/ldap/accounts/6f1c2a9e-…`. **Erreurs** : 409 sur doublon (`{"code":"unique","attribute":"mail",…}`), 400 sur validation de schéma.

### 14.3 Confrontation avec les besoins de la synchronisation

| Besoin du projecteur (§6) | LDAP-Rest v2.6 | Verdict |
|---|---|---|
| Comptes, OU, groupes, applications avec nos classes et attributs `linid*` | Schémas JSON `flat-generic`, un par type | ✅ |
| RDN `linidId` (UUID), `cn` pour les applications | `mainAttribute` configurable | ✅ |
| Modification attribut par attribut, sans toucher aux mots de passe | `PUT` → `replace` / `add` / `delete` ; `strict` + ACL | ✅ |
| Attributs DN, multivalués, booléens, entiers, dates | `pointer`, `array`, `boolean`, `integer`, `date` | ✅ (`pointer` coûte une recherche par valeur : préférer `string` + `refint` pour `member`) |
| `linidClaims` (JSON, parfois quelques Ko) | `maxLength` 4096 par défaut, réglable par attribut | ✅ en relevant `maxLength` |
| **Entrées de droits sous le compte** (`cn=<code>,linidId=…,ou=people`) | Une entrée `flat-generic` doit être **enfant direct** de sa branche (`src/abstract/ldapFlat.ts:1418-1445`) ; l'accès brut (`raw`) est en lecture seule (`docs/usage/plugins/ldap/raw.md:223`) | ❌ **bloquant** |
| Suppression d'un compte qui a des droits | Pas de suppression récursive ; les filles ne sont pas accessibles par l'API | ⚠️ sans objet aujourd'hui (aucune suppression, §1) ; bloquant pour la future suppression définitive |
| Groupes `linidGroup`, `member` à plat, groupe vide | Plugin `groups` : membre fictif toujours écrit à la création (`src/plugins/ldap/groups.ts:951`), remplacement de `member` interdit | ⚠️ ne pas utiliser le plugin ; déclarer les groupes en `flat-generic` |
| OU à plat, plusieurs parents | Plugin `organizations` : hiérarchie **par le DIT** (`ou=…,<parent>`), un seul parent | ⚠️ ne pas utiliser le plugin ; déclarer les OU en `flat-generic` |
| Désactivation plutôt que suppression | Plugins `trash` (déplacement vers `ou=trash`) et `tombstone` (marquage) | ⚠️ ne pas les charger : la désactivation passe par `linidStatus` |
| Recalcul massif (une application = 50 000 entrées) | Un appel HTTP par entrée ; pas d'endpoint de lot hors SCIM (100 opérations max) ; débit annoncé 50 à 200 mises à jour/s ; corps JSON limité à 100 kB | ⚠️ 5 à 15 minutes par recalcul complet, parallélisable |
| Grands groupes (milliers de membres) | Corps 100 kB : découper les `add`/`delete` de `member` par lots d'environ 1 000 DN | ⚠️ |
| **Réconciliation quotidienne** (lister ~550 000 entrées) | « The API has no pagination » (`docs/client-development/api/rest-api.md:1449`) : listes renvoyées d'un bloc ou tronquées ; recherche brute plafonnée à 200 résultats ; SCIM borné à 10 000 | ❌ **bloquant** |
| Idempotence, concurrence | Pas d'upsert (hors import CSV), pas d'`ETag`/`If-Match`, pas de transaction | ⚠️ à gérer par le projecteur (GET puis POST/PUT, 409 traité), comme en LDAP direct |
| Ordre des opérations (filles avant parent, échange d'e-mails) | Maîtrisé par l'appelant, une opération par appel | ✅ |
| Authentification d'un backend Java | `hmac` (implémentation Java disponible), `jwt` (`client_credentials`), `token` | ✅ |
| Cloisonnement des droits d'écriture | `authz-per-branch` (par branche, pas par attribut) + ACL du compte de service | ✅ avec une instance dédiée à LinID |
| SCIM comme protocole de synchro | `/Users`, `/Groups`, `/Bulk` seulement ; `active` lié au verrouillage `ppolicy` | ❌ ne couvre ni OU, ni applications, ni droits, et empiète sur LemonLDAP |

### 14.4 Peut-on faire passer **toute** la synchro par LDAP-Rest ?

**En l'état : non.** Deux points bloquent, et ils touchent le cœur du modèle :

1. **Les entrées de droits** (90 % du volume) ne peuvent être ni créées, ni modifiées, ni supprimées, car elles sont rangées sous le compte et LDAP-Rest ne gère que des entrées directement sous une branche. Par voie de conséquence, un compte qui a des droits ne pourrait pas non plus être supprimé (sans objet tant qu'aucune suppression n'existe, §1).
2. **La réconciliation** ne peut pas lister l'annuaire : aucune pagination par curseur.

**Ce qui le rendrait possible**, par ordre de coût croissant :

| Option | Principe | Conséquences |
|---|---|---|
| **A. Adapter le modèle** | Sortir les droits du compte vers une branche plate `ou=grants`, RDN `cn=<act_id>.<code>`, avec un attribut `linidAccount` (DN du compte, indexé). Ils deviennent un type `flat-generic` comme les autres. La réconciliation **lit** l'annuaire en LDAP direct (paged results, compte en lecture seule) et corrige par l'API. | LemonLDAP lit toujours par DN (`cn=<linidId>.<code>,ou=grants`, avec `linidId` exporté en session) ; le portail (option A du §5.2) cherche `(linidAccount=<dn>)` sous `ou=grants`. On perd la suppression naturelle par sous-arbre et l'ACL « l'utilisateur ne voit pas ses droits » devient une ACL de branche. Deux accès à l'annuaire subsistent (API en écriture, LDAP en lecture). |
| **B. Évolutions en amont** | Demander à LDAP-Rest (projet Linagora) : entrées filles génériques (type « enfant de » avec base dynamique), suppression récursive, pagination par curseur, endpoint de lot et corps plus gros pour ce lot. | Modèle conservé tel quel. Dépend du calendrier du mainteneur ; même logique que les évolutions demandées à LemonLDAP. |
| **C. Plugin `linid` dans LDAP-Rest** | Plugin TypeScript exposant `PUT /api/v1/linid/accounts/{id}` (état complet : compte + droits, diff fait côté serveur), suppression récursive, lots, export paginé. | Toute la logique du projecteur passe en TypeScript, dans un projet tiers dont l'API interne a cassé deux fois en un mois. LDAP-Rest ne sert plus que d'enveloppe HTTP. |

### 14.5 Bilan

| | Écriture LDAP directe (§6) | Par LDAP-Rest (option A ou B) |
|---|---|---|
| Couverture du modèle | Totale | Totale seulement après adaptation (A) ou évolutions (B) |
| Performances | Connexions LDAP persistantes, opérations en pipeline | Un saut HTTP + JSON par entrée ; ~50-200 mises à jour/s annoncées |
| Validation | Schéma OpenLDAP + code du projecteur | Schéma OpenLDAP + schémas JSON (à maintenir en double) |
| Cloisonnement | ACL de `cn=linid` | Identique (ACL de `cn=linid`) + `strict` + `authz-per-branch` |
| Dépendances | Une bibliothèque Java (UnboundID / Spring LDAP) | Un service supplémentaire à déployer, superviser et monter de version ; projet jeune, AGPL, un mainteneur principal |
| Intérêt stratégique | — | Une seule porte d'écriture pour tous les produits Linagora sur l'annuaire (Twake, LinID), règles de cohérence communes, audit centralisé |

**Recommandation.**

- **Pour la synchronisation, garder l'écriture LDAP directe** décrite au §6 : elle couvre tout le modèle sans compromis, avec les paged results pour la réconciliation, la maîtrise de l'ordre des opérations et les meilleures performances sur les recalculs massifs.
- **Si l'alignement sur LDAP-Rest est un objectif** (même annuaire partagé avec Twake, par exemple), retenir l'**option B** : demander en amont les entrées filles et la pagination, en s'appuyant sur cette étude, plutôt que de déformer le modèle (A) ou de maintenir un plugin (C). Le projecteur peut être écrit derrière une interface « écrivain d'annuaire » pour basculer d'une implémentation à l'autre quand LDAP-Rest le permettra.
- **LDAP-Rest a sa place à côté**, sur une instance distincte : consoles d'administration derrière LemonLDAP (`llng`), gestion des politiques de mots de passe et déverrouillage pour l'exploitation (`password-policy`), exploration de l'annuaire (`raw`).

---

## 15. Points ouverts

Peu de points restent ouverts ; aucun ne remet en cause le modèle.

| # | Sujet | Avec qui | Détail |
|---|---|---|---|
| 1 | Capacités de LemonLDAP : hooks au refresh (en ligne et `offline_access`) capables de refuser ; révocation des sessions SSO et hors ligne d'un `uid` par API ; back-channel logout | Équipe LemonLDAP | Questions au §13.5. En attendant : `oidcRPMetaDataOptionsRule`, refresh tokens et access tokens courts (§5.3) |
| 2 | Budgets de latence par type de changement, et durée du cache du statut d'application | Métier, équipe LemonLDAP | Propositions au §6.4 |
| 3 | Purge automatique des comptes inactifs : délai, mécanisme, analyse RGPD | Produit, DPO | Release future. Elle supprimera le compte en base et dans le LDAP (entrée et droits) ; le `DELETE /accounts/{id}` réservé aux super-administrateurs pourra en être la base (§10.14) |
| 4 | Fréquence de recalcul de `sync-api` | Équipe LinID | Si le recalcul est quotidien, une modification métier peut mettre jusqu'à 24 h à atteindre les jetons |
