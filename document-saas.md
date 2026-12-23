# LinID en mode SaaS : étude préliminaire

> Objectif : proposer LinID Identity Manager sous forme d'abonnement. Un client commande une offre sur une plateforme, obtient sa propre instance LinID, et peut ensuite changer d'offre (upgrade / downgrade) ou résilier.
>
> Ce document couvre trois sujets :
> 1. ce qu'il faut développer dans LinID ;
> 2. ce qui existe pour construire la plateforme d'administration SaaS (clients, abonnements, facturation) ;
> 3. ce qu'il faut côté infrastructure (Kubernetes).
>
> État des lieux établi à partir du dépôt `linid-identity-manager` (migrations `V1` → `V45`, `application.yaml`, `docker/`, `document-rls-analyse.md`, `document-infra-validation.md`).

---

## 0. Choix structurant : une instance par client ou une instance mutualisée ?

Il faut trancher ce point avant tout le reste, car il change complètement le périmètre des développements.

| | **Silo** : une instance par client (namespace + base dédiés) | **Pool** : une instance partagée, données séparées par `tenant_id` |
|---|---|---|
| Travail dans LinID | Faible : quotas, flags d'offre, provisioning | Très lourd : `tenant_id` dans toutes les tables, vues, contraintes d'unicité (`groups.code`, `accounts.email`, `(type, name)` des OU…), RLS par tenant, cache, OPA, Superset, sync-api |
| Isolation / sécurité | Forte : une fuite est cantonnée à une instance | Une erreur de filtrage expose les données de tous les clients |
| Coût d'hébergement par client | Plus élevé : JVM API + sync-api + UI + OPA + IdP par client | Faible |
| Montées de version | Par client, progressives (anneaux) | Une seule, pour tout le monde en même temps |
| Personnalisation (plugins, config YAML, OPA) | Possible client par client | Quasi impossible |
| Argument commercial | « Vos données sont dans votre base » : apprécié dans le secteur public et chez les clients sensibles | Aucun |

**Recommandation : silo**, avec mutualisation de ce qui coûte cher et ne contient pas de données client :
- un cluster PostgreSQL partagé avec **une base par client** (une offre premium peut avoir un cluster dédié) ;
- les opérateurs, l'ingress, l'observabilité et le stockage objet partagés ;
- l'IdP et Superset mutualisés si c'est faisable (voir §1.6 et §3.6).

Pourquoi : LinID n'a aujourd'hui **aucune notion de tenant** (pas une seule occurrence de `tenant` dans `api`, `sync-api` ou `ui`), toute la configuration est par déploiement (`config.yaml`, plugins, i18n, policies OPA), et le RLS en cours de conception (`document-rls-analyse.md`) sert les droits **à l'intérieur** d'une organisation. Il ne faut pas le transformer en séparation entre clients.

La suite du document part du modèle silo.

---

## 1. Fonctionnalités à développer dans LinID

### 1.1 Offres et quotas

Il faut un objet « offre » (plan) défini par nos ops pour chaque instance, puis vérifié par l'API.

| Limite | Ressource | Point de contrôle |
|---|---|---|
| Nombre de comptes (actifs, ou total) | `accounts` + `account_status` | Création / réactivation d'un compte |
| Nombre d'OU | `organizational_units` | Création d'une OU |
| Profondeur de la hiérarchie d'OU (optionnel) | `organizational_unit_closures.depth` | Création d'une relation |
| Nombre de groupes | `groups` | Création d'un groupe |
| Nombre d'applications | `applications` | Création d'une application |
| Nombre de règles par application | `application_rules` (par `app_id`) | Création d'une règle (activée ou non : une règle désactivée compte aussi, sinon on contourne la limite en désactivant et réactivant) |
| Nombre de rôles (organisationnels / applicatifs) | `roles`, `application_roles` | Création d'un rôle |
| Nombre d'administrateurs / gestionnaires | futures tables `administrators`, `*_managers` (D4) | Attribution d'un droit |
| Stockage des avatars | `AVATAR_LOCATION` | Upload |
| Requêtes API / minute | toutes | Rate limiting (BFF ou ingress) |

Comment le mettre en œuvre :
- **Où stocker l'offre : dans OpenBao, en configuration Spring.** Rien n'est stocké en base et l'API n'expose aucun endpoint d'écriture. Seuls les ops (et le compte de service du control plane) peuvent modifier l'offre.
  - LinID lit déjà OpenBao au démarrage (`spring.config.import: optional:vault://`). L'offre devient un bloc de propriétés `linid.plan.*` posé dans le secret de l'instance :

    ```yaml
    linid:
      plan:
        name: business
        status: ACTIVE            # ACTIVE | GRACE | SUSPENDED (voir §1.3)
        limits:
          accounts: 500
          organizational-units: 100
          groups: 200
          applications: 20
          rules-per-application: 10
        features:
          superset: true
          custom-opa-policies: false
          audit-retention-days: 365
    ```

  - **Droits OpenBao** : un chemin par instance (par exemple `VAULT_KV_BACKEND=tenant-acme` ou `secret/tenants/acme/linid-api`). La policy de l'instance est en **lecture seule**. L'écriture est réservée à une policy `ops` (humains) et `control-plane` (automatisation). Chaque modification est tracée dans l'audit device d'OpenBao, ce qui donne l'historique des changements d'offre sans développement.
  - **Rechargement automatique** : OpenBao ne notifie pas les changements de secrets KV, il faut donc relire régulièrement.
    - Ajouter `spring-cloud-context` et lier l'offre à un bean `@ConfigurationProperties("linid.plan")`. Ces beans sont **re-liés automatiquement** à chaque rafraîchissement du contexte, sans `@RefreshScope`.
    - Un `@Scheduled` appelle `ContextRefresher.refresh()` toutes les N minutes (`LINID_PLAN_REFRESH_INTERVAL`, par exemple 1 min). Cela relit les sources de configuration, dont OpenBao, et publie un `EnvironmentChangeEvent`.
    - Option pour appliquer un changement tout de suite : exposer `/actuator/refresh` sur un port de management **non exposé par l'ingress**, que seuls les ops peuvent appeler (NetworkPolicy).
    - Limites à prévoir :
      - certaines valeurs sont lues une seule fois au démarrage, notamment `SYNC_CRON` (`@Scheduled(cron=…)`) dans sync-api. Pour qu'elles changent à chaud, il faut un ordonnancement dynamique (`TaskScheduler` reprogrammé sur `EnvironmentChangeEvent`) ;
      - si OpenBao est indisponible pendant un rafraîchissement, il faut garder la dernière offre connue et ne pas planter. `fail-fast: true` ne s'applique qu'au démarrage, mais c'est à vérifier.
  - sync-api est aussi une application Spring qui lit OpenBao (contexte partagé `linid`). Elle peut donc lire la même offre, par exemple pour la fréquence de synchronisation.
- **Vérification** dans le service (avant création) avec un message i18n clair (« limite de l'offre atteinte »). En option, on ajoute un trigger PostgreSQL en filet de sécurité, ce qui couvre aussi les imports et la sync-api. Le trigger ne voit pas la config Spring : l'API devrait recopier les limites dans une table technique en lecture seule à chaque rafraîchissement. Ce n'est utile que si le contrôle applicatif ne suffit pas.
- **Lecture de la consommation** : un endpoint interne **en lecture seule** `GET /internal/usage` (voir §1.4), protégé par mTLS ou un token technique, comme le lien `linid-api` ↔ `sync-api`.
- **Seuils d'alerte** (80 %, 100 %) affichés à l'administrateur, et événement envoyé à la plateforme pour proposer un upgrade.
- **Downgrade au-dessus des quotas** : on ne supprime jamais rien. On bloque les **créations** tant que la consommation dépasse la nouvelle limite, et on l'affiche dans l'UI. C'est le comportement standard des SaaS et c'est le seul qui évite la perte de données.

### 1.2 Fonctionnalités activables selon l'offre (feature flags)

Ce que l'on peut différencier selon les offres :

| Fonctionnalité | Existant | À faire |
|---|---|---|
| Dashboards Superset | Superset intégré (`SUPERSET_*`) | Flag pour masquer l'onglet et ne pas déployer Superset |
| Fréquence de synchronisation des droits | `SYNC_CRON` (quotidien par défaut) | Lecture depuis l'offre ; recalcul manuel limité selon l'offre |
| Policies OPA personnalisées (PBAC) | Template `opa-policy.rego.j2` | Par fichier, écrit par nos équipes dans le cadre d'une prestation (§1.5) |
| Plugins (Kafka `kap`, HTTP `hpp`…) | Chargement depuis `PLUGIN_LOADER_PATH` | **Jamais accessibles au client.** Liste des plugins installés par instance, gérée par les ops (§1.5) |
| Thème / marque blanche | Theming UI (fichiers) | Thème par défaut fourni ; thème personnalisé par prestation (§1.5) |
| Domaine personnalisé (`iam.client.fr`) | — | Côté infra (cert-manager) + paramètre d'URL publique |
| Fédération avec l'IdP du client (Entra ID, Google, SAML) | OIDC LemonLDAP uniquement | Voir §1.6 |
| Durée de rétention de l'audit | Tables `*_audit` sans purge | Job de purge paramétrable par offre |
| Accès API pour les intégrations | API REST | Clients techniques (client credentials) + quota |
| SLA / support | — | Côté contrat, pas côté code |

Le mécanisme est le même que pour les quotas : les flags sont dans `linid.plan.features` (OpenBao), l'API expose `GET /me/features` (ou les ajoute à la config déjà servie au front), et le front masque ce qui est désactivé. Le contrôle reste **côté API**, car masquer côté front ne suffit pas (voir F7 dans l'analyse RLS).

### 1.3 Cycle de vie de l'instance

Le statut est porté par `linid.plan.status` dans OpenBao et modifié par les ops ou le control plane. Il est rechargé comme le reste de l'offre :

```text
PROVISIONING → ACTIVE ⇄ GRACE (impayé, bandeau d'avertissement)
                    ↘ SUSPENDED (lecture seule, ou accès bloqué sauf facturation)
                         ↘ TERMINATED (export proposé, puis suppression après N jours)
```

À développer :
- **Mode lecture seule** : un filtre global qui refuse les `POST/PUT/PATCH/DELETE` quand l'instance est suspendue. La **diffusion des droits calculés** (`computed_rights`) aux applications doit continuer à fonctionner, sinon on coupe l'accès des utilisateurs du client à toutes leurs applications. C'est une décision à prendre consciemment.
- **Bandeau UI** selon le statut (essai, impayé, suspendu).
- **Amorçage du premier administrateur** : déjà prévu dans la décision F2 (`LINID_SUPER_ADMIN_SUB`). Il faut s'assurer que cela fonctionne de façon non interactive depuis la plateforme (le `sub` de l'acheteur créé dans l'IdP).
- **Données initiales** : la migration `V10` insère des OU racines. Il faut décider ce qui est créé par défaut pour un nouveau client (OU racine au nom du client, application système `LINID`).

### 1.4 Mesure de la consommation (metering)

Elle sert à facturer à l'usage (si l'offre le prévoit) et à alimenter les alertes de quotas :
- `GET /internal/usage` : nombre de comptes actifs, d'OU, de groupes, d'applications, de règles par application (le maximum atteint), stockage utilisé ;
- en option, comptes **actifs sur la période** (MAU), ce qui demande de tracer la dernière connexion : colonne `last_login_date` mise à jour par `UserAuthenticationFilter` ;
- exposition Prometheus (`/actuator/prometheus`, à activer, voir le point 1 de `document-infra-validation.md`) pour la supervision. Pour la facturation, il vaut mieux que la plateforme **interroge** l'API, ce qui donne un chiffre fiable et horodaté.

### 1.5 Configuration et plugins : en fichiers, gérés par nos équipes

**Décision** : la configuration reste **en fichiers**, comme aujourd'hui : `EXTERNAL_CONFIGURATION`, `config.yaml`, `I18N_EXTERNAL_PATH`, theming, policies OPA, `CLIENT_DATABASE_MIGRATION_PATH`. Le client n'y a **pas accès**, et les **plugins** non plus. Toute personnalisation d'une instance est une **prestation payante**, réalisée par nos équipes. Il n'y a donc aucun écran d'administration de la configuration à développer.

Organisation proposée :

| Niveau | Contenu | Qui le modifie |
|---|---|---|
| **Socle commun** (dans l'image ou le chart) | Configuration standard LinID, thème et traductions par défaut, plugins standards | Équipe produit, à chaque release |
| **Surcharge par instance** (un projet par client sur notre GitLab, groupe `linid-tenants/<client>`) | `config.yaml`, i18n, thème, policies OPA, migrations SQL client, liste des plugins | Ops / intégrateurs, sur ticket de prestation |
| **Secrets et offre** (OpenBao) | URL BDD, mots de passe, issuer OIDC, `linid.plan.*` | Ops et control plane uniquement |

À mettre en place :
- **Montage des fichiers** : Argo CD lit le projet GitLab du client (`linid-tenants/<client>`) et génère une `ConfigMap` par instance (kustomize `configMapGenerator` ou values Helm). Elle est montée sur les chemins que LinID connaît déjà. Pas de changement de code.
- **Plugins** :
  - les JAR sont publiés sur notre registre, en artefacts OCI ou dans une image `linid-plugins` versionnée ;
  - un **init-container** copie dans `PLUGIN_LOADER_PATH` uniquement les plugins listés pour l'instance ;
  - il n'y a aucun moyen pour le client d'en ajouter : pas d'upload, et un volume en lecture seule après l'init.
- **Validation en GitLab CI** de chaque projet client : schéma de `config.yaml`, démarrage de l'instance personnalisée sur la version cible. Une personnalisation ne doit pas casser une montée de version.
- **Compatibilité des versions** : les instances personnalisées passent dans un anneau de déploiement à part (§3.5). La CI rejoue leur configuration sur chaque nouvelle release avant de les migrer. C'est le coût caché des personnalisations, à **intégrer au prix de la prestation** (maintenance annuelle de la personnalisation).
- **Profil Spring `saas`** : désactive ce qui ne doit jamais être activé en SaaS, quels que soient les fichiers (endpoints Actuator sensibles, chemins de plugins inscriptibles…).

### 1.6 Authentification et IdP

- La stack actuelle s'appuie sur **LemonLDAP::NG** (une base `lemon` par déploiement). Il y a deux options en SaaS :
  - un LemonLDAP par client : simple, isolé, mais un pod et une base de plus par client ;
  - un IdP mutualisé multi-realm (Keycloak a des *realms* natifs ; pour LemonLDAP, la faisabilité multi-tenant est à vérifier).
- Besoin quasi certain des clients : **fédérer leur propre IdP** (Entra ID / ADFS / Google Workspace / SAML) pour que leurs utilisateurs se connectent à LinID avec leur compte d'entreprise. Il faut une UI pour configurer cette fédération.
- **F1 de l'analyse RLS** (identification par `sub` au lieu de l'e-mail) devient **bloquant** en SaaS : avec la fédération, un même e-mail peut venir de plusieurs sources.
- **Accès support Linagora** : un compte de support activable par le client (consentement), limité dans le temps et tracé dans l'audit.

### 1.7 Réversibilité, RGPD, sauvegardes

- **Export complet** des données du client (comptes, OU, groupes, rôles, applications, droits calculés, audit) dans un format documenté (JSON/CSV). C'est une obligation contractuelle courante (réversibilité) et un droit RGPD (portabilité).
- **Import** (migration depuis un annuaire existant, CSV / LDAP) : aide à la conversion des prospects.
- **Suppression définitive** à la résiliation : base, avatars, secrets, realm IdP, sauvegardes après la durée de rétention.
- Restauration d'une instance seule depuis une sauvegarde (voir §3.4).

### 1.8 Points techniques déjà repérés qui gênent le passage à Kubernetes

| Point | Constat | À faire |
|---|---|---|
| Avatars | Fichiers locaux `AVATAR_LOCATION=/app/avatars` | Stockage objet S3 (sinon il faut un PVC RWX et on ne peut pas avoir plusieurs réplicas sans) |
| TLS applicatif | L'API sert elle-même du HTTPS (keystore PKCS12) | Terminaison TLS à l'ingress ; garder le mTLS `linid-api` ↔ `sync-api` avec des certificats émis par cert-manager (il sait produire des keystores PKCS12/JKS) |
| Probes | Seul `/actuator/health` est exposé | Activer `liveness` / `readiness` séparées |
| Migrations Flyway au démarrage | Avec plusieurs réplicas, migrations concurrentes possibles (Flyway pose un verrou, mais le démarrage est plus lent) | Job Helm `pre-upgrade` dédié aux migrations |
| sync-api | Spring Batch + verrous en base | Compatible avec plusieurs réplicas, à valider en charge |
| Bugs de droits | D2 (fermeture des OU), F1 (e-mail) | À corriger avant toute ouverture à des clients externes |

---

## 2. La plateforme SaaS (control plane)

### 2.1 Ce que la plateforme doit faire

```text
                ┌────────────────────────── Plateforme SaaS ─────────────────────────────┐
 Client ──────► │ Site / catalogue d'offres → Inscription → Paiement → Portail client    │
                │                                    │                                   │
                │                          Facturation / abonnements                     │
                │                          (Stripe, Lago, Kill Bill…)                    │
                │                                    │ webhooks                          │
                │                           Control plane (notre code)                   │
                │              tenants, offres, statuts, mesure de consommation          │
                └────────────────────────────────────┼───────────────────────────────────┘
                                                     │ crée / met à jour (GitOps ou opérateur)
                                                     ▼
                                    Cluster Kubernetes : 1 namespace par client
                              (linid-api, ui, sync-api, opa, IdP, base dans le cluster PG)
```

Fonctions attendues :
- **Catalogue d'offres** (Starter / Business / Enterprise…), avec prix mensuel/annuel et quotas associés ;
- **Souscription** : formulaire, moyen de paiement (CB, SEPA) ou devis/bon de commande pour les grands comptes et le public (qui ne paie pas par carte) ;
- **Période d'essai** ;
- **Upgrade / downgrade** à la demande du client, avec **prorata** ;
- **Facturation** : factures conformes (TVA, mentions légales, **facturation électronique obligatoire en France** avec réception dès septembre 2026, émission progressive jusqu'en 2027), relances d'impayés (dunning) ;
- **Portail client** : factures, moyen de paiement, changement d'offre, consommation, lien vers son instance ;
- **Back-office interne** : liste des clients et instances, statut, consommation, action de support (suspendre, prolonger l'essai, geste commercial) ;
- **Orchestration** : traduire chaque événement d'abonnement en action sur l'infra (créer, modifier les quotas, suspendre, supprimer).

### 2.2 Solutions existantes pour la facturation et les abonnements

Il ne faut **surtout pas** coder la facturation nous-mêmes : prorata, TVA, avoirs, relances et conformité représentent des mois de travail.

| Solution | Type | Points forts | Points faibles |
|---|---|---|---|
| **Stripe Billing** | SaaS | Référence du marché ; **Customer Portal** prêt à l'emploi (upgrade/downgrade, prorata, factures, CB/SEPA) ; Checkout hébergé ; webhooks très complets | Commission ; données de facturation hors UE possibles ; vente sur devis moins naturelle |
| **Lago** | Open source (AGPL) ou cloud, éditeur français | Facturation à l'usage et par abonnement ; auto-hébergeable ; s'interface avec Stripe/GoCardless/Adyen pour l'encaissement | Pas de portail client aussi abouti que Stripe ; à héberger et maintenir si auto-hébergé |
| **Kill Bill** | Open source (Apache 2), Java | Très complet (catalogues, prorata, dunning) ; auto-hébergeable ; stack Java cohérente avec la nôtre | Lourd à prendre en main ; UI vieillissante |
| **Chargebee / Recurly** | SaaS | Spécialistes de l'abonnement B2B, devis, gestion des revenus | Coût |
| **Paddle / Lemon Squeezy** | *Merchant of record* | Gèrent la TVA et la facturation à notre place | Plutôt orientés self-service B2C/PME ; plus de commission |
| **Odoo** (module Abonnements) | ERP open source | Si Linagora utilise déjà Odoo pour la compta / le CRM, tout est au même endroit | Intégration webhook/API à construire |

**Recommandation** : à vérifier avec la direction et la compta selon les outils déjà en place.
- Démarrage rapide : **Stripe Billing + Customer Portal**. L'upgrade/downgrade est fourni sans développement.
- Si la souveraineté et l'open source priment (cohérent avec le positionnement Linagora) : **Lago** pour la facturation, branché sur un PSP (Stripe, GoCardless pour le SEPA).
- Dans les deux cas, garder une **porte « sur devis »** (facture manuelle + activation par le back-office) pour le secteur public.

### 2.3 Solutions existantes pour le control plane et le provisioning

Il n'existe pas de produit open source « clé en main » qui fasse tout. On assemble des briques :

| Besoin | Briques possibles |
|---|---|
| Déclarer un tenant | Un **CRD Kubernetes `LinidTenant`** (nom, offre, quotas, statut, domaine) + un **opérateur** (Java Operator SDK, cohérent avec la stack, ou Kubebuilder/Go) ; ou plus simple : un fichier par tenant dans un projet de notre GitLab |
| Déployer l'instance | **Argo CD ApplicationSet** (générateur SCM Provider GitLab sur le groupe `linid-tenants` ou générateur Git : un projet ou fichier par tenant → une `Application` Helm), ou **Flux** |
| Base de données par tenant | **CloudNativePG** : CRD `Database` (base dans un cluster partagé) ou `Cluster` (cluster dédié) |
| Ressources cloud (bucket S3, DNS) | **Crossplane**, ou providers Terraform pilotés par le control plane |
| Isolation multi-tenant des namespaces | **Capsule** (quotas, policies et isolement par tenant), ou à la main (ResourceQuota + NetworkPolicy + LimitRange) ; **vCluster** pour une isolation forte (offre Enterprise) |
| Secrets | **OpenBao** (déjà supporté par LinID : `VAULT_AUTHENTICATION=KUBERNETES`) + **External Secrets Operator** |
| Mesure de consommation | Appel de `GET /internal/usage` par le control plane ; ou **OpenMeter** / la brique metering de Lago |

Le **control plane** reste du code à écrire, mais il est petit :
- API + base (tenants, offres, historique) ;
- réception des webhooks de facturation (`subscription.created/updated/deleted`, `invoice.payment_failed`…) ;
- écriture du tenant (CRD, ou commit / merge request sur notre GitLab via son API) ;
- écriture de l'offre (`linid.plan.*`) dans le chemin OpenBao de l'instance quand l'abonnement change. L'instance la recharge seule ;
- back-office interne (il peut réutiliser la stack Vue/Quasar et LinID lui-même pour l'authentification des équipes Linagora).

### 2.4 Exemple de flux

**Souscription**
1. Le client choisit une offre → Checkout (Stripe/Lago).
2. Webhook `subscription.created` → le control plane crée le tenant `acme`, statut `PROVISIONING`.
3. L'opérateur ou Argo CD crée le namespace, la base, les secrets, le realm IdP, le certificat `acme.linid.cloud`, puis déploie le chart.
4. Le job de migration Flyway passe, et le premier SUPER_ADMIN est créé (`LINID_SUPER_ADMIN_SUB`).
5. Le control plane écrit l'offre dans OpenBao (`linid.plan.*`, statut `ACTIVE`), programme les sauvegardes selon l'option choisie (§3.4) et envoie l'e-mail d'accès.

**Upgrade / downgrade**
1. Le client change d'offre dans le portail → la facturation calcule le prorata.
2. Webhook `subscription.updated` → le control plane met à jour le tenant :
   - quotas et flags → écriture dans OpenBao, rechargés par l'instance au rafraîchissement suivant ;
   - ressources Kubernetes (ResourceQuota, réplicas, Superset activé…) → mise à jour du CRD ou des values, puis réconciliation ;
   - option de sauvegarde → changement de la politique de sauvegarde (§3.4).
3. En cas de downgrade au-dessus des quotas, l'instance bloque les créations (§1.1).

**Impayé / résiliation**
- `invoice.payment_failed` → `GRACE` → après N jours `SUSPENDED`.
- `subscription.deleted` → `TERMINATED` → export mis à disposition → suppression planifiée.

---

## 3. Infrastructure

### 3.1 Kubernetes

- **Cluster managé** chez un hébergeur européen : OVHcloud MKS, Scaleway Kapsule, Outscale, Cloud Temple. Pour le secteur public et les clients sensibles, se poser tôt la question **SecNumCloud** : c'est un critère de choix de l'hébergeur et pas seulement de l'architecture.
- Au moins **2 clusters** : `staging` (recette des versions) et `prod`. Plus tard, un cluster dédié par région ou pour les clients Enterprise / SecNumCloud.
- **Un namespace par tenant** avec `ResourceQuota` et `LimitRange` dimensionnés selon l'offre, et une `NetworkPolicy` qui interdit le trafic entre namespaces par défaut.

### 3.2 Packaging de LinID

Il n'existe **aucun chart Helm ni manifest Kubernetes** dans les dépôts actuels (tout est en Docker Compose). Il faut :
- un **chart Helm `linid`** : `api`, `ui` (Nginx/Fastify BFF), `sync-api`, `opa`, avec en option `superset` et `lemonldap` ; probes, HPA, PodDisruptionBudget, job de migration Flyway ;
- les images publiées sur un registre (Harbor auto-hébergé, ou le registre de l'hébergeur), signées (cosign) et scannées (Trivy) ;
- des values par offre (`values-starter.yaml`, `values-business.yaml`…) et des values par tenant générées par le control plane.

### 3.3 Briques partagées du cluster

| Besoin | Proposition |
|---|---|
| Entrée HTTP | **Gateway API** avec Envoy Gateway, Traefik ou Cilium. Éviter ingress-nginx : le projet communautaire est en fin de vie depuis mars 2026 |
| Certificats | **cert-manager** + Let's Encrypt : wildcard `*.linid.cloud` (DNS-01) et domaines personnalisés (HTTP-01) ; certificats internes pour le mTLS api ↔ sync-api |
| DNS | **external-dns** |
| Secrets | **OpenBao** + **External Secrets Operator** |
| PostgreSQL | **CloudNativePG** : HA, une base par tenant, un cluster par niveau de sauvegarde (voir §3.4). Prévoir **PgBouncer** (intégré à CNPG) : des dizaines de pools Hikari sur un même cluster saturent vite `max_connections` |
| Stockage objet | S3 de l'hébergeur : avatars, sauvegardes, exports de réversibilité |
| GitOps | **Argo CD** (ApplicationSet) ou Flux, branché sur notre GitLab (token de déploiement en lecture seule par groupe) |
| Observabilité | Prometheus (ou VictoriaMetrics) + Grafana + Loki (logs) + Tempo (traces, OpenTelemetry) + Alertmanager ; labels `tenant=<id>` partout pour filtrer par client |
| Policies | **Kyverno** (images signées obligatoires, pas de conteneurs privilégiés, labels obligatoires) |
| Sauvegarde du cluster | **Velero** (objets Kubernetes) en plus des sauvegardes CNPG (données) |

### 3.4 Sauvegarde des bases : une option de l'offre

La sauvegarde devient un **paramètre de l'offre** (ou une option payante en plus). Exemple de niveaux :

| Option | Fréquence | Rétention | Restauration à un instant précis | Copie hors site | RPO indicatif |
|---|---|---|---|---|---|
| **Standard** (incluse) | Dump logique quotidien | 7 jours | Non | Non | 24 h |
| **Renforcée** | Dump quotidien + WAL continu | 30 jours | Oui (PITR) | Oui | ~5 min |
| **Premium** | Idem + cluster dédié | 90 jours / sur mesure | Oui | Oui, autre hébergeur | ~5 min, restauration prioritaire |

Point technique important : avec **CloudNativePG**, la sauvegarde physique (Barman : base + WAL, qui permet le PITR) porte sur un **cluster entier**, pas sur une base. Dans un cluster partagé, on ne peut donc pas donner une politique de sauvegarde différente à chaque base. Deux mécanismes se complètent :

1. **Sauvegarde logique par base** (`pg_dump`), pour toutes les offres :
   - un `CronJob` par instance (ou un job unique qui parcourt les bases), avec fréquence et rétention lues depuis l'offre ;
   - dumps sur S3, chiffrés, dans un bucket ou préfixe par client ;
   - c'est aussi ce qui permet de **restaurer un seul client** sans toucher aux autres, et de fournir l'**export de réversibilité** (§1.7).
2. **Sauvegarde physique + PITR par cluster** : on crée des **clusters PostgreSQL par niveau** (`pg-standard`, `pg-renforce`), chacun avec sa propre politique Barman (`ScheduledBackup`, rétention, copie hors site), plus des clusters dédiés pour Premium. La base d'un client est placée dans le cluster qui correspond à son option.

Conséquences :
- **Changer d'option de sauvegarde = déplacer la base** vers un autre cluster (dump/restore ou réplication logique). Il faut l'automatiser dans le control plane et prévoir une courte interruption (ou un mode lecture seule pendant la bascule).
- Le downgrade de l'option réduit la rétention : il faut décider si les sauvegardes déjà prises au-delà de la nouvelle rétention sont purgées tout de suite ou à expiration. À écrire dans les CGV.
- La configuration en fichiers (projets GitLab `linid-tenants/<client>`) et les secrets (OpenBao, avec ses propres snapshots) sont sauvegardés à part. Une restauration complète d'instance = base + config GitLab + secrets.

Dans tous les cas :
- Tester les restaurations régulièrement : un job automatisé qui restaure un dump dans un namespace temporaire, démarre LinID et vérifie `/actuator/health`.
- Superviser les échecs de sauvegarde (alerte si aucun dump réussi depuis plus de 24 h pour une instance).
- Le SLA du contrat (RPO/RTO) doit correspondre à l'option souscrite.

### 3.5 Montées de version

- **Anneaux de déploiement** : instances internes → clients volontaires → tous. Argo CD le permet avec des groupes de tenants.
- Migrations Flyway **rétrocompatibles** (expand / contract) pour pouvoir revenir à la version précédente.
- Fenêtres de maintenance annoncées dans le portail client.

### 3.6 Coût et densité

- Empreinte estimée par client (**à mesurer**) : 2 JVM Spring Boot (api + sync-api) + UI + OPA + IdP, soit probablement **1,5 à 3 Go de RAM** au repos. C'est le principal coût du modèle silo.
- Pistes pour réduire :
  - **Superset mutualisé** (multi-tenant via son RLS, la config `SUPERSET_RLS_CONFIG` existe déjà) ou réservé aux offres supérieures : c'est la brique la plus lourde ;
  - **IdP mutualisé** (realms) plutôt qu'un LemonLDAP par client ;
  - **OPA** : un seul OPA partagé, avec les policies préfixées par tenant ;
  - réglage de la JVM (`-XX:MaxRAMPercentage`, CDS / AOT de Spring Boot), ou image native GraalVM à évaluer ;
  - **mise en veille des instances d'essai** inactives (scale-to-zero via KEDA).
- Avec ces mutualisations, il reste par client `api` + `sync-api` + `ui` + une base dans le cluster partagé.

### 3.7 Sécurité et conformité

- Tests d'intrusion avant l'ouverture, puis tous les ans.
- Chiffrement au repos (volumes, S3, sauvegardes) et en transit (TLS partout, mTLS interne).
- Journalisation des accès d'administration Linagora (break-glass).
- Documents contractuels : DPA (sous-traitance RGPD), localisation des données, liste des sous-traitants (hébergeur, Stripe…).
- Visées possibles : ISO 27001, puis SecNumCloud via l'hébergeur si le secteur public est ciblé.

---

## 4. Proposition de feuille de route

| Phase | Contenu | Résultat |
|---|---|---|
| **0. Prérequis** | Corriger D2 / F1, finir le RLS interne, chart Helm, avatars sur S3, profil `saas`, montage de la config par instance + init-container des plugins | LinID déployable proprement sur Kubernetes |
| **1. Pilote géré à la main** | 1 cluster, provisioning par Argo CD + projets GitLab `linid-tenants/<client>`, facturation manuelle, offre dans OpenBao + rechargement automatique, quotas, dump quotidien | 2-3 clients pilotes |
| **2. Self-service** | Control plane + Stripe ou Lago + portail client, upgrade/downgrade automatiques, statuts (essai, impayé, suspendu), metering, options de sauvegarde | Ouverture commerciale |
| **3. Industrialisation** | Opérateur `LinidTenant`, anneaux de déploiement (dont l'anneau des instances personnalisées), bascule automatique de cluster PG au changement d'option de sauvegarde, IdP / Superset / OPA mutualisés, fédération d'IdP client | Passage à l'échelle, baisse du coût par client |

---

## 5. Questions à trancher avec le responsable

1. **Cible** : PME en self-service (carte bancaire), grands comptes et secteur public (devis, SecNumCloud), ou les deux ? Cela détermine la facturation et l'hébergeur.
2. **Modèle de prix** : par nombre de comptes (paliers) ou à l'usage (MAU) ? Le metering à développer en dépend.
3. **Contenu des offres** : quelles limites et quelles fonctionnalités par palier (§1.1, §1.2) ?
4. **Prestations de personnalisation** : catalogue (thème, attributs, policies OPA, plugins), tarification de la réalisation **et** de la maintenance à chaque montée de version.
5. **Options de sauvegarde** : niveaux proposés, inclus ou payants, et règle de purge au downgrade.
6. **IdP** : garder LemonLDAP (un par client ou mutualisé) ou passer à un IdP multi-realm ?
7. **Comportement en cas d'impayé** : coupe-t-on la diffusion des droits aux applications du client (impact fort sur ses utilisateurs) ou seulement l'administration ?
8. **Outils existants chez Linagora** (ERP, CRM, facturation) avec lesquels la plateforme doit s'intégrer.
9. **Hébergeur** et éventuelle exigence de qualification.
