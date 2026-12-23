# Points techniques à valider par l'équipe infrastructure

## Contexte

LinID Identity Manager est une plateforme de gestion des identités et des accès (IAM) composée de :

- **LinID API** : Backend Spring Boot (JPA/Flyway, Actuator)
- **LinID UI** : Frontend Vue 3 / Quasar, Nginx
- **PostgreSQL** : 4 bases hébergées sur une seule instance (`linid`, `lemon`, `superset`, `datalake`)
- **LemonLDAP::NG** : Fournisseur d'identité OIDC / SSO
- **Open Policy Agent (OPA)** : Moteur de règles PBAC
- **Apache Superset** : Dashboards analytics embarqués

Déploiement actuel : Docker Compose, flux internes en clair (HTTP), API exposée en HTTPS (8443), UI en HTTPS (9000).

---

## 1. Spring Actuator — Healthcheck & monitoring applicatif

### Ce qui est fait

- La dépendance `spring-boot-starter-actuator` est intégrée au projet.
- L'endpoint `/actuator/health` est exposé (`management.endpoints.web.exposure.include: health`).
- Le healthcheck Docker de l'API utilise déjà cet endpoint (`wget --spider https://localhost:8443/actuator/health`).
- L'endpoint est accessible en HTTPS sans authentification supplémentaire.

### Questions ouvertes pour l'infra

- Faut-il exposer des endpoints Actuator supplémentaires pour le monitoring ? (`/actuator/metrics`, `/actuator/info`, `/actuator/prometheus`…)
- Les endpoints sensibles (`/actuator/env`, `/actuator/configprops`) doivent-ils être exposés (avec authentification) ou laissés désactivés ?
- Faut-il distinguer `liveness` et `readiness` probes (Kubernetes) ?
- Spring Actuator convient-il à la stack de supervision existante (Prometheus, Grafana, Datadog, Zabbix…) ?

### Avantages

- **Standard Spring Boot** : intégré nativement, zéro dépendance externe, maintenu par l'écosystème Spring.
- **Métriques JVM gratuites** : heap, GC, threads, CPU sans instrumentation manuelle.
- **Health checks prêts pour K8s** : liveness/readiness probes configurables en quelques lignes.
- **Faible empreinte** : endpoints légers, pas de sidecar nécessaire.

### Inconvénients

- **Endpoints sensibles à sécuriser** : `/env`, `/configprops`, `/heapdump` exposent des données sensibles et doivent être protégés ou désactivés.
- **Pas de rétention** : Actuator donne l'état instantané, pas d'historique ni d'alerting sans un outil externe (Prometheus + Grafana…).
- **Dépendance au runtime JVM** : si le process est down, plus aucune métrique ne sort.
- **Surface d'attaque supplémentaire** : chaque endpoint exposé élargit la surface de l'API.

---

## 2. Gestion des certificats SSL/TLS

### Ce qui est fait

- L'API expose de l'HTTPS sur le port 8443 avec un keystore PKCS12 (`SSL_KEY_STORE`) et une configuration Spring Boot `server.ssl.*` complète (`server.ssl.key-store`, `key-store-password`, `trust-store`, etc.).
- Un truststore JKS (`SSL_TRUSTSTORE_PATH`) est exposé pour appeler des services en HTTPS (Superset, LemonLDAP).
- Les mots de passe des certificats sont injectés en variables d'environnement `SSL_KEY_PASSWORD` et `SSL_TRUSTSTORE_PASSWORD`, et ne sont pas versionnés.
- En dev/demo, `docker/dev/resources/docker/certs` contient des KeyStores et TrustStores auto-signés pour le test.

### Points à valider

- **Auto-signés vs CA interne** : pensez-vous utiliser la PKI d'entreprise pour signer l'API en production, ou une solution de type Let's Encrypt / Vault ?
- **Rotation et renouvellement** : quel process pour renouveler les certificats (automatisé via acme client, Vault, manuellement par l'infra) ?
- **Stockage et injection** : les keystores/truststores doivent-ils être injectés via un Vault, montés en tant que volumes (ex : `docker-compose` volume read-only), ou injectés au démarrage via un init-container ?
- **Mode de rechargement** : Spring Boot peut-il recharger le keystore sans redémarrage complet (ex : `spring-boot-properties-migrator`, script de reload, actuator/refresh) ?
- **Uniformisation des formats** : PKCS12 vs JKS — faut-il uniformiser, ou Docker/infra accepte les deux ?

### Avantages de l'approche actuelle

- Chiffrement natif de l'API sans dépendre d'un composant externe pour le TLS applicatif.
- Compatible avec les modes d'injection standards (variables d'environnement, montage de volumes).
- Format standard Java (PKCS12/JKS) : interopérable avec la plupart des orchestrations.

### Inconvénients de l'approche actuelle

- Gestion manuelle du cycle de vie des certificats (renouvellement non automatisé).
- Les certificats auto-signés dev/demo ne peuvent pas être réutilisés en production.
- Le rechargement à chaud du keystore n'est pas natif dans Spring Boot MVC (nécessite un redémarrage ou des mécanismes avancés type `spring-cloud-refresh`).

---

## 8. Monitoring, métriques et alerting

### Ce qui est fait

- Endpoint Spring Actuator `/actuator/health` exposé et utilisé par le healthcheck Docker de l'API.
- Les logs applicatifs (Spring Boot) sortent sur stdout, exploitables par un driver Docker syslog/json-file.
- Le cache Caffeine (`CaffeineOpenPolicyClient`) a `recordStats` activé — des métriques de hit/miss sont disponibles en interne (mais non exposées aujourd'hui).
- Niveau de logging configurable via `LOGGING_LEVEL` (INFO par défaut).
- Healthchecks Docker Compose déclarés : DB (psql), OPA (`/opa version`), LemonLDAP (wget), API (`/actuator/health`).

### Points à valider

- **Stack cible** : l'infra utilise-t-elle Prometheus + Grafana, Datadog, le stack ELK, ou en cherche-t-elle une ? Le backend (Spring Boot) peut-il pousser nativement via Micrometer ?
- **Métriques attendues par service** :
  - *API* : JVM (heap, GC, threads), HTTP (latence, taux d'erreur 4xx/5xx), JDBC (connexions, temps de requête), cache Caffeine (hit/miss)
  - *PostgreSQL* : connexions actives, temps de requête, réplication lag
  - *OPA* : latence d'évaluation, compteurs de décisions
  - *Superset* : temps de rendu des dashboards
- **Alerting** : quels seuils critiques (erreurs 5xx > X%, latence p95 > Y ms, DB down, disque > 80%) ?
- **Dashboards Grafana prêts à l'emploi ou à construire par l'infra** ?
- Faut-il du **tracing distribué** (OpenTelemetry) pour corréler les appels UI → API → OPA → Superset ?

### Avantages de l'approche actuelle

- Déjà standardisé sur Spring Actuator (santé applicative) : un pipeline de métriques existant peut le consommer sans nouveau code.
- Logs sur stdout : compatibles avec la plupart des agrégateurs (Loki, ELK, Datadog Agent).
- Healthchecks Docker Compose : chaque service est déjà marqué healthy/unhealthy pour l'orchestrateur.

### Inconvénients de l'approche actuelle

- Pas d'exposition de métriques applicatives brutes (Prometheus, JMX, OTEL) : l'infra ne peut pas remonter les métriques internes (JVM, HTTP, JDBC) sans développement supplémentaire.
- Pas d'historisation native ni de dashboards : il faut une stack externe (Prometheus + Grafana, Datadog) pour la rétention et l'alerting.
- Pas de tracing distribué : difficile de corréler les erreurs entre UI, API, OPA et Superset aujourd'hui.

---

## 12. Stockage des avatars

### Ce qui est fait

- Les avatars sont stockés sur le filesystem local (`/app/avatars`).
- Un volume Docker partagé est monté côté API (écriture) et côté UI/Nginx (lecture via Nginx).
- Taille maximale par fichier : 10 MB (`AVATAR_MAX_SIZE`, configuré via `spring.servlet.multipart.max-file-size`).
- Extension autorisée : configurable (`AVATAR_EXTENSION`, défaut `png`).
- Validation de sécurité sur les fichiers uploadés :
  - Détection du vrai type MIME depuis les bytes (pas depuis l'extension), rejet si différent d'`AVATAR_EXTENSION`.
  - Dimensions max avant décodage (`AVATAR_MAX_PIXELS`, défaut 16 MP).
  - Ré-encodage complet depuis les pixels pour éliminer métadonnées et scripts embarqués.
- Le frontend Nginx sert les fichiers avec en-têtes de sécurité : `X-Content-Type-Options: nosniff`, `Content-Security-Policy: default-src 'none'; sandbox`.
- Compression qualité configurable (`AVATAR_JPEG_QUALITY`, défaut 0.9).

### Questions ouvertes pour l'infra

- Le stockage filesystem local avec volume partagé entre conteneurs est-il acceptable en production, ou faut-il migrer vers un stockage objet (S3, MinIO, NFS) ?
- Faut-il inclure les avatars dans la stratégie de backup globale, ou les considérer comme régénérables (l'utilisateur peut re-uploader) ?
- Quota de stockage à prévoir ? (taille max 10 MB/fichier, pas de limite de nombre aujourd'hui)
- Faut-il un CDN devant `/avatars` (cache, géo-répartition) ?

### Avantages de l'approche filesystem

- **Simplicité maximale** : pas de dépendance externe, pas de librairie S3/MinIO à intégrer, pas de latence réseau pour la lecture/écriture.
- **Sécurité intégrée au code** : validation du contenu, ré-encodage, sandboxing — tout est dans l'API, sans confiance dans le système de fichiers sous-jacent.
- **Performant** : I/O locales, pas de round-trip réseau.
- **Fonctionnel en mono-instance** : avec un seul conteneur API, c'est transparent.

### Inconvénients de l'approche filesystem

- **Non scalable horizontalement** : en multi-instances API, le filesystem local n'est pas partagé — nécessite NFS (SPOF, latence) ou migration vers S3/MinIO.
- **Pas de redondance native** : pas de réplication automatique comme S3, dépend du backup du volume.
- **Croissance non contrôlée** : pas de limite sur le nombre de fichiers, risque de saturation disque sans monitoring.
- **Volume à gérer** : backup, snapshot, migration du volume en cas de changement d'hôte Docker/K8s.

---

## 13. Java 25 — Runtime et image de base

### Ce qui est fait

- L'API est compilée et exécutée sur **Java 25** avec **Spring Boot 4.1.1** et **Eclipse Temurin** (build + runtime).
- Dockerfile multi-stage :
  - Build : `maven:3.9.16-eclipse-temurin-25`
  - Runtime : `eclipse-temurin:25-jre`
- Packaging : JAR exécutable lancé via `java -jar linid-identity-manager-api.jar`.
- Correctifs CVE déjà appliqués : version Tomcat forcée, versions Jackson forcées (via `pom.xml`).
- Plugins de qualité intégrés au build : Checkstyle, Spotless, Pitest, Javadoc.

### Questions ouvertes pour l'infra

- **Java 25 est-il validé/approuvé par l'infra ?** C'est une version très récente (non LTS) — l'infra a-t-elle une politique de version (LTS uniquement, ex. Java 21) ?
- Les images Docker de base (`eclipse-temurin`, `maven`) sont-elles disponibles dans le registry interne ?
- Politique de mise à jour des images de base : CVE scanning, renovate/dependabot en place ?
- Faut-il utiliser une image distroless ou une image certifiée par l'infra (Red Hat UBI, Amazon Corretto) pour réduire la surface d'attaque ?
- Pas de `-Xmx` explicite dans le Dockerfile — l'infra veut-elle un dimensionnement JVM explicite (heap, GC) ?

### Avantages

- **Performances JVM récentes** : optimisations des dernières versions (GC amélioré,Virtual Threads disponibles, API modernes).
- **Version alignée avec le wanted de l'équipe projet** : profite des dernières fonctionnalités du langage et de la dernière version de Spring Boot.
- **Images open-source** : Eclipse Temurin est un build de référence, TCK compliant, maintenu par la fondation Eclipse.
- **Correctifs proactifs** : les versions Tomcat/Jackson sont déjà forcées dans le `pom.xml` pour corriger des CVE connues.

### Inconvénients

- **Version non LTS (short-term support)** : le support d'Oracle est limité dans le temps — nécessite des montées de version Java régulières, ou une rétrogradation vers Java 21 LTS si l'infra l'exige.
- **Images de base exotiques** : `eclipse-temurin` peut ne pas être dans le catalogue approuvé de l'infra (certaines entreprises exigent des images certifiées).
- **Pas d'optimisation JVM explicite** : pas de `-Xmx`, choix de GC configuré dans le Dockerfile — la JVM utilise les valeurs par défaut, potentiellement sous-optimales en conteneur.
- **Surface d'attaque de l'image JRE** : `eclipse-temurin:25-jre` contient un shell et des outils système — une image distroless réduirait la surface.

---

## 15. Configuration — Internalisé vs externalisé

### Ce qui est fait

- Configuration centralisée dans `application.yaml` avec résolution par variables d'environnement (`CACHE_MAXIMUM_SIZE`, `SSL_KEY_STORE`, etc.).
- Chemins configurables : `CONFIG_DIR`, `EXTERNAL_CONFIGURATION`, `PLUGIN_LOADER_PATH`.
- Profils `dev` (H2 en mémoire) et `demo`/`e2e` (PostgreSQL, LemonLDAP, OPA) dans `application-{profile}.yaml`.

### Questions ouvertes pour l'infra

- Faut-il mutualiser toutes les variables dans un seul fichier ou laisser les fichiers par service (`db.env`, `api.env`, `lemon.env`, `superset.env`) ?
- Stratégie de rechargement à chaud : Spring Cloud Config ou `@RefreshScope` avec bus de rafraîchissement ?
- Externalisation des seuls secrets ou de toute la configuration applicative ?
- Faut-il standardiser sur Kubernetes ConfigMap + Secret, ou garder le pattern `.env` Docker ?

### Avantages

- `EXTERNAL_CONFIGURATION` : surcharge runtime possible sans toucher au code ni à l'image.
- Chemins configurables → points de montage adaptables à l'infra (NFS, EBS, ConfigMap).
- Profils Spring : isolation claire dev/demo/e2e/prod, un seul artefact déployable.

### Inconvénients

- Pas de source unique de vérité centralisée : configuration éclatée entre YAML applicatif et variables d'environnement.
- Rechargement à chaud non natif Spring Boot (reconfig nécessite redémarrage du conteneur).
- Pas de chiffrement de la configuration sensible : les secrets passent en clair via variables d'environnement (inspectables via `docker inspect`).
- Tolérance aux variables manquantes : pas de valeur par défaut sur les variables critiques (`DATABASE_HOST`, `AUTH_JWK_SET_URI`) → risque d’échec au démarrage en cas d'oubli.

---

## 16. Plugins JVM — Chargement dynamique

### Ce qui est fait

- Chargement des plugins depuis `PLUGIN_LOADER_PATH` (classpath supplémentaire scanné au démarrage).
- Chaque plugin est un JAR autonome avec ses beans Spring, découvert via annotation `@Plugin`.
- Pas de recompilation ni rebuild de l'image : le plugin est déposé dans le volume, l'API détecte.
- `plugin` : module de référence avec un `NoOpPlugin` pour l'extensibilité (cookbook de code pour la communauté).
- `plugin.listener.enabled` : désactivation sans retrait du plugin (`PluginListener` inspecte `enabled`).
- Chaque plugin embarque sa migration Flyway dédiée (`PLUGIN_MIGRATION_PATH`, défaut `classpath:db/plugin-migration`).
- Cache Caffeine par tenant : un cache dédié à chaque plugin bénéficie des mêmes TTL/maximumSize.

### Questions ouvertes pour l'infra

- Faut-il exposer un endpoint de gestion des plugins (liste, statut, activation/désactivation) ou l'admin passe-t-il par une commande `ls PLUGIN_LOADER_PATH` ?
- Sécurité du répertoire des plugins : qui peut déposer un JAR sur le volume ? Montage read-only impossible (l'API doit scanner), mais le dépôt doit être restreint.
- Multi-instance : un plugin ajouté au volume doit-il être détecté par toutes les instances (restart automatique / rollout) ?
- Faut-il fournir un dépôt de plugins validés (marketplace interne) ou chaque équipe fournit-elle son JAR ?

### Avantages

- **Extensibilité sans couplage** : l'API ne connaît pas les implémentations, juste l'interface. Un plugin peut embarquer ses contrôleurs, sécurité, migrations, i18n.
- **Déploiement découplé du cycle API** : pas de redéploiement de l'image de base pour ajouter une brique métier.
- **Isolation des migrations Flyway** : chaque plugin a son historique, pas de conflit avec les migrations cœur.
- **Tutoriel/README fourni** : la barrière d'entrée communauté est basse (module `plugin` complet avec exemples).

### Inconvénients

- **DLL hell applicatif** : conflits de dépendances entre plugins et API (versions de Spring, Jackson, etc.) si le classpath additionnel n'est pas contrôlé finement.
- **Pas de sandboxing JVM** : un plugin tourne dans la même JVM, avec le même accès DB/filesystem — un plugin malveillant ou bogué peut corrompre tout le conteneur (contrairement à un déploiement type Lambda).
- **Détection au démarrage uniquement** : ajouter un plugin en production nécessite un redémarrage du conteneur (pas de hot-reload garanti).
- **Migrations concurrentes** : deux plugins avec le même préfixe de version Flyway peuvent entrer en collision si les chemins ne sont pas nettement séparés.
- **Pas de cycle de vie formel** : arrêt propre d'un plugin (release des ressources, arrêt des threads) non standardisé.

---

## 17. Apache Superset — Intégration analytics embarquée

### Ce qui est fait

- Superset 6.1.0 (image `linid-superset`, dérivée d'`apache/superset` + plugins `linid-superset-plugins`).
- Dashboards embarqués dans l'UI via guest tokens (`GuestTokenMiddleware`) : l'API authentifie l'utilisateur (JWT OIDC), génère un guest token RLS, l'UI ouvre l'iframe Superset.
- Guest tokens générés côté API via `SupersetService` (REST login + CSRF + RLS), mis en cache Caffeine (`superset_cache_spec` : maximumSize=1, expireAfterWrite=55m).
- RLS (Row Level Security) : l'API pousse les règles Superset basées sur les rôles PBAC (OPA), pour filtrer les données analytiques par tenant.
- Communication API ↔ Superset via `HTTPS :8443`, certificat serveur auto-signé dev (truststore côté API).
- 2 bases PostgreSQL dédiées : `superset` (metadata) et `datalake` (données analytiques, SQLAlchemy `DIRECT_LAKE_DATASOURCE_URL`).
- Default roles : Admin, Alpha, Gamma — l'API provisionne un utilisateur `broker` (service account) pour la génération des guest tokens.
- Config `superset.yaml` : TLS force HTTPS, cookies secure, CSP, X-Frame-Options autorisé pour l'embedding.

### Questions ouvertes pour l'infra

- Port 8088 exposé en dev (accessible directement) — en production, faut-il le masquer derrière un reverse proxy unique ?
- Volume persistant pour les avatars/dashboards Superset ?
- Faut-il un environnement Superset dédié par tenant, ou le RLS suffit-il à isoler les données ?
- Superset est-il maintenu/patché par l'infra (suivi CVE, upgrade 6.1.x) ?
- Dashboards fournis par LinID ou par le métier ? L'API fournit-elle un squelette, ou chaque équipe dashboard build son propre ?
- Quota du `datalake` : taille/volumétrie cible, rétention des données analytiques ?
- Sauvegarde : `superset` (dashboards) inclus dans le backup applicatif, ou reconstruisable depuis un export versionné (JSON/YAML des dashboards dans le repo) ?

### Avantages

- **Analytics embarqués natifs** : pas de redirection vers un outil externe, l'utilisateur reste dans l'UI LinID (SSO LemonLDAP → OIDC → API → guest token → iframe) — expérience utilisateur transparente.
- **RLS basée sur les rôles applicatifs** : les règles de filtrage sont dérivées des mêmes politiques PBAC que le reste de la plateforme, cohérence totale entre accès applicatif et accès analytique.
- **Déferlement du cache guest token** : 55 min de cache, épargne à Superset les allers-retours d'authentification.
- **Stack de référence BI** : Apache Superset est un standard du marché (Apache, large communauté), pas de risque de ré proprietary lock-in.
- **Séparation metadata/datalake** : les dashboards (superset DB) et les données (datalake DB) sont découplés, scalable indépendamment.

### Inconvénients

- **Stack Python additionnelle** : Superset ajoute un runtime Python complet (image ~1.5 GB), ses propres dépendances (SQLAlchemy, pandas), ses propres CVE à suivre en plus de la JVM.
- **Complexité de l'intégration guest token** : le flow (login REST → CSRF → RLS → token → iframe) est fragile, tout changement de version Superset peut casser le contrat.
- **Ressources consommatrices** : rendu des dashboards en mémoire (pandas/SQLAlchemy), latence sur requêtes analytiques lourdes — dimensionnement à prévoir.
- **Pas de SSO natif Superset** : l'utilisateur voit l'iframe (transparent), mais un admin Superset doit gérer les comptes dashboards en direct (login/mot de passe local Superset).
- **Fenêtre d'expiration du guest token** : cache 55 min vs token Superset ~1h — si l'utilisateur garde un dashboard ouvert, l'iframe peut casser silencieusement (rechargement à prévoir).

---

## 18. LemonLDAP::NG — SSO et OIDC

### Ce qui est fait

- LemonLDAP::NG 2.23 (image Docker `lemonldap-ng/lemonldap-ng`), configuré en fournisseur OIDC pour LinID.
- Le portail LemonLDAP est monté en HTTPS ( certificats `docker/certs`), authentification LemonLDAP (login/mot de passe, ou delegated vers LemonLDAP lui-même en IdP proxy).
- L'API valide les tokens JWT émis par LemonLDAP via JWK Set (`AUTH_JWK_SET_URI` → `https://ui/auth/oauth2/jwks`, proxifié via Nginx UI).
- L'UI initie le flow OIDC Authorization Code + PKCE (`oidc-client-ts`), LemonLDAP est l'issuer (`AUTH_ISSUER_URI` → `https://linid.localtest.me:9000/auth`).
- Config OIDC déployée via volume `docker/resources/lemonldap-ng/conf` (JSON `lmConf-1.16.0.json`).
- Un `LemonTokenManager` instrumented — émission d'un JWT nominatif par applicatif, à partir des claims du token LemonLDAP.

### Questions ouvertes pour l'infra

- LemonLDAP est-il managé par l'infra, l'équipe IAM, ou l'équipe LinID ?
- Sauvegarde de la base `lemon` (config + sessions) incluse dans la stratégie globale ?
- Rotation des clés OIDC (`oidc.key`, `oidc.pub`, `oidc.sig`), impact sur les tokens déjà émis et le JWKS publié ?
- Multi-instances LemonLDAP derrière un load balancer : sessions partagées (Redis, DBI) ou sticky sessions ?
- Port 8080 exposé en dev (portail HTTP) — en production, faut-il tout router via le reverse proxy UI (port 9000) ?
- Quels headers proxy (∈ `X-Forwarded-For`, `X-Forwarded-Host`, `X-Forwarded-Proto`) l'infra injectera-t-elle ? LemonLDAP doit reconstruire ses URLs de redirection correctement.
- Faut-il un second IdP de secours (offline) ou LemonLDAP est-il un SPOF assumé ?

### Avantages

- **SSO transparent** : une seule authentification pour l'UI, l'API et Superset — pas de double login.
- **Standard OIDC** : si l'entreprise bascule vers un autre IdP (Keycloak, LemonLDAP, ...), l'API reste compatible (OIDC découple l'authentification).
- **Mature et éprouvé** : LemonLDAP::NG est un WebSSO open-source français, largement déployé dans les administrations publiques françaises.
- **Administration centralisée** : le portail LemonLDAP gère les utilisateurs, et les mêmes comptes servent d'entrée à l'API.

### Inconvénients

- **SPOF authentification** : si LemonLDAP est down, plus personne ne peut se connecter (ni l'UI, ni l'API — les tokens expirent après leur TTL).
- **Runtimes et dépendances Perl** : LemonLDAP::NG repose sur une stack Perl/PostgreSQL, avec ses propres contraintes de mise à jour, distincte de la JVM.
- **Latence de redirection** : chaque authentification initiale passe par des redirections HTTPS UI → LemonLDAP → UI, agent utilisateur, cookies — complexité de diagnostic en cas d'échec.
- **Clés de signature OIDC** : la rotation des clés (recommandée) oblige à republier le JWKS et à coordonner l'API (cache JWKS) pour éviter une fenêtre d'incompatibilité.
- **Configuration JSON volumineuse** : `lmConf-1.16.0.json` est un fichier monolithique, richement structuré — diff/revue de changement difficile.
