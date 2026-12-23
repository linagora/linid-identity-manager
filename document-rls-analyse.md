# LinID : analyse du modèle de droits (RLS) et de la base de données

> Analyse de `document-rls-droits.md` confrontée au schéma actuel (`api/src/main/resources/db/migration/V1` → `V44`) et au code d'authentification de l'API.
> Gravité : 🔴 bloquant / faille · 🟠 à traiter pour l'implémentation · 🟡 mineur ou existant

---

## 1. État des lieux

| Élément | Constat |
|---|---|
| Autorisation API | Aucune : `SecurityConfig` exige seulement un utilisateur authentifié (`anyRequest().authenticated()`), aucune authority n'est posée sur le `UserPrincipal`. |
| Identification | `UserAuthenticationFilter` retrouve le compte **par e-mail** (claim `email` du JWT). |
| Connexion BDD | API : un seul utilisateur `DATABASE_USER` via pool Hikari. Flyway : `DATABASE_ADMIN_USER` (propriétaire des objets). sync-api : `LINID_DATABASE_USER`. |
| RLS | Aucune policy, aucun `ENABLE ROW LEVEL SECURITY`, aucune variable de session. |
| Lecture des données | L'API lit quasi exclusivement des **vues** (`*_view`). |
| Hiérarchie OU | Graphe (plusieurs parents possibles) + table de fermeture `organizational_unit_closures` maintenue par triggers. |
| Hiérarchie groupes | Simple `parent_id` + vue récursive `group_ancestors_view`. |
| Administrateurs / gestionnaires | **Aucune table** pour les stocker. Seule trace : l'application système `LINID` avec un rôle applicatif `Administrator` (`V23`). |

---

## 2. Problèmes de base de données

### 🔴 D1. Les vues contournent le RLS
Une vue PostgreSQL s'exécute par défaut avec les droits de son **propriétaire** (ici l'utilisateur Flyway, propriétaire des tables, donc exempté de RLS). Comme l'API lit tout via les `*_view`, des policies posées sur les tables **ne s'appliqueraient pas**.
→ Passer toutes les vues en `security_invoker = true` (PostgreSQL ≥ 15, la stack utilise 18.4) et vérifier que `DATABASE_USER` n'est ni propriétaire des tables ni `BYPASSRLS`.

### 🔴 D2. Le trigger de suppression de la fermeture des OU ne fait rien
`V6__create_table_organizational_units.sql` : `organizational_unit_closures_delete()` utilise `NEW.parent_id` / `NEW.child_id` dans un trigger `AFTER DELETE`. Pour un `DELETE`, `NEW` vaut `NULL` : aucune ligne n'est supprimée.
→ Détacher une OU de son parent laisse les liens ancêtre → descendant en place. Avec le RLS, **un gestionnaire garderait ses droits sur une OU qui n'est plus sous la sienne**.
→ Utiliser `OLD`, et en plus (graphe à plusieurs parents) ne supprimer un chemin que s'il n'existe plus d'autre chemin : le plus sûr est de recalculer la fermeture des descendants concernés.

### 🔴 D3. Aucun contexte utilisateur côté base
Le RLS a besoin de savoir « qui » exécute la requête. Avec un pool de connexions partagé, il faut poser l'identité **par transaction** (`set_config('linid.account_id', …, true)`) au début de chaque transaction, sinon une connexion réutilisée pourrait porter l'identité d'un autre utilisateur.

### 🟠 D4. Tables manquantes pour les administrateurs et gestionnaires
À créer (avec tables d'audit, comme le reste du schéma) :
- `administrators (act_id, domain)` : domaine ∈ `SUPER_ADMIN`, `ACCOUNTS`, `ORGANIZATIONAL_UNITS`, `GROUPS`, `ROLES`, `APPLICATIONS`, unique `(act_id, domain)` ;
- `organizational_unit_managers (oun_id, act_id)`, `group_managers (grp_id, act_id)`, `application_managers (app_id, act_id)`, toutes en `ON DELETE CASCADE`.

Ne pas réutiliser `organizational_unit_accounts.rol_id` pour le rôle « gestionnaire » : la contrainte unique `(oun_id, act_id)` n'autorise qu'**un rôle par compte et par OU**, un gestionnaire ne pourrait plus avoir de rôle métier dans son OU.

Décider aussi du sort de l'application `LINID` / rôle `Administrator` (`V23`) : doublon avec le nouveau modèle ou support de celui-ci ?

### 🟠 D5. Hiérarchie des groupes peu adaptée au RLS
- Pas de prévention des cycles (seulement `parent_id <> grp_id`) ; la vue `group_ancestors_view` se contente de ne pas boucler.
- Chaque policy « gestionnaire du groupe ou d'un ancêtre » devra lancer une requête récursive **par ligne** → coût élevé.
→ Ajouter une table de fermeture `group_closures` comme pour les OU (en corrigeant D2 au passage), ou un trigger anti-cycle a minima.

### 🟠 D6. Cohérence groupes / OU non garantie
- `groups.oun_id` est nullable et passe à `NULL` à la suppression de l'OU (`ON DELETE SET NULL`) : les groupes d'une OU supprimée n'ont plus de gestionnaire d'OU.
- `groups.parent_id` passe à `NULL` à la suppression du parent : les groupes enfants deviennent des racines et sortent du périmètre du gestionnaire du parent.
- Rien n'impose qu'un groupe enfant soit dans la même OU que son parent : un gestionnaire de groupe pourrait créer un enfant hors de l'OU (le gestionnaire de l'OU ne le verrait pas).

### 🟠 D7. Triggers et fonctions exécutés sous RLS
- Triggers en droits de l'appelant : `organizational_unit_self_closures`, `organizational_unit_closures_insert`, `f_init_organizational_unit_status`. Sous RLS, leurs `INSERT` dans `organizational_unit_closures` / `organizational_unit_status` seront filtrés. → Les passer en `SECURITY DEFINER`.
- Fonctions d'audit `SECURITY DEFINER` appartenant à `audit_trigger_role` : elles lisent `accounts` pour l'auteur de la modification. → Donner à ce rôle une policy de lecture ou `BYPASSRLS`, sinon `changed_by` sera vide.

### 🟠 D8. Le calcul `deletable` des rôles devient faux, avec perte de données
`roles_view.deletable` = « aucune ligne `organizational_unit_accounts` ne référence le rôle ». Sous RLS, un utilisateur qui ne voit pas certaines lignes verra le rôle comme supprimable. Or `organizational_unit_accounts.rol_id` est en `ON DELETE SET NULL` : la suppression **effacerait silencieusement** le rôle de comptes invisibles.
→ Calculer `deletable` via une fonction `SECURITY DEFINER`, et/ou passer la FK en `ON DELETE RESTRICT`.

### 🟠 D9. sync-api et lookup d'authentification
- sync-api lit tous les comptes / payloads et écrit `computed_rights` pour tout le monde : son utilisateur doit être `BYPASSRLS` (ou avoir des policies dédiées).
- `UserAuthenticationFilter` cherche le compte par e-mail **avant** de connaître l'utilisateur : cette lecture doit passer par une fonction `SECURITY DEFINER` (ou se faire sans RLS).

### 🟠 D10. Le RLS filtre des lignes, pas des colonnes
Les gestionnaires doivent pouvoir chercher parmi **tous les comptes** (pour rattacher / nommer). Une policy de lecture sur `accounts` leur donnerait aussi le statut, les motifs de suspension, `extra_parameters`, etc.
→ Prévoir une vue ou fonction de recherche restreinte (`act_id`, nom, prénom, e-mail) distincte de `accounts_view`.

### 🟠 D11. Policies d'écriture (`WITH CHECK`)
Il faut empêcher de sortir un objet de son périmètre par une mise à jour : un gestionnaire d'OU qui change le `oun_id` d'un groupe vers une OU qu'il ne gère pas, un gestionnaire de groupe qui rattache un enfant à un parent extérieur, un gestionnaire d'OU qui ajoute une relation parent/enfant.

### 🟡 D12. Données agrégées et lignes dupliquées dans les vues
- `accounts_view` et `roles_view` joignent `organizational_unit_accounts` sans agréger : **une ligne par OU**, donc des doublons (pagination, comptages).
- `organizational_units_view` joint `organizational_unit_relations` : une OU avec deux parents apparaît deux fois.
- Les colonnes agrégées (`organizational_units`, `role_names`, `parent_names`) seront filtrées par le RLS une fois les vues en `security_invoker` : le résultat dépendra de l'utilisateur, ce qui est voulu, mais doit être testé.

### 🟡 D13. Tables d'audit et performance
- Les tables `*_audit` contiennent les lignes complètes (y compris l'auteur) : qui peut les lire n'est pas défini.
- Les policies appelleront des fonctions d'appartenance (« OU gérées par l'utilisateur », etc.) : les écrire en `STABLE SECURITY DEFINER` et indexer les nouvelles tables de gestionnaires sur `act_id`.
- `account_computed_rights_view` fait un `CROSS JOIN accounts × applications` : à exclure du périmètre RLS (usage sync-api).

---

## 3. Problèmes fonctionnels

### 🔴 F1. Élévation de privilèges via l'e-mail
L'authentification associe le JWT au compte **par e-mail**. Un administrateur des comptes peut modifier l'e-mail d'un compte SUPER_ADMIN pour y mettre le sien : à la connexion suivante, il est identifié comme SUPER_ADMIN.
→ Identifier par `external_id` (claim `sub`), et interdire à l'administrateur des comptes de modifier / suspendre / supprimer un compte administrateur ou SUPER_ADMIN.

### 🟠 F2. Premier SUPER_ADMIN
Rien ne prévoit comment le premier SUPER_ADMIN est créé (migration, variable d'environnement, commande d'initialisation ?). Il faut aussi empêcher de retirer le **dernier** SUPER_ADMIN.

### 🟠 F3. Groupes des OU enfants
Le gestionnaire d'une OU est gestionnaire des OU enfants et des groupes de son OU. Est-il aussi gestionnaire des **groupes des OU enfants** ? (logiquement oui, à confirmer et écrire.)

### 🟠 F4. Groupes rattachés à une application
`groups.app_id` existe, mais le modèle de droits n'en parle pas : le gestionnaire d'application voit-il / gère-t-il les groupes de son application ?

### 🟠 F5. Attribution des rôles métier par le gestionnaire d'OU
Rattacher un utilisateur à une OU crée une ligne `organizational_unit_accounts` qui peut porter un `rol_id`. Le gestionnaire d'OU peut-il choisir le rôle ? Si oui, n'importe lequel ? (il « voit tous les rôles »)

### 🟠 F6. Suppression d'une application
L'administrateur des applications gère le cycle de vie, donc la suppression, qui supprime en cascade les règles, rôles applicatifs et droits calculés gérés par les gestionnaires. Comportement voulu ?

### 🟡 F7. Accès aux onglets ≠ RLS
Le RLS filtre les données, mais n'empêche pas d'appeler un endpoint (ex. : un administrateur des rôles qui appelle `/accounts` verrait son propre compte). Il faut aussi des contrôles côté API (authorities sur le `UserPrincipal`) et côté front pour masquer les onglets.

### 🟡 F8. Lecture de l'audit et des droits calculés
Qui voit l'historique (`*_audit`) et les `computed_rights` d'une application (gestionnaire de l'application ?) n'est pas défini.

### 🟠 F9. Modification des comptes par le gestionnaire d'OU
Le gestionnaire d'OU modifie les comptes rattachés à ses OU et gère leur cycle de vie. Points d'attention :
- un compte rattaché à plusieurs OU peut être modifié par les gestionnaires de **chacune** de ces OU ;
- la policy d'écriture sur `accounts` et `account_status` dépend de `organizational_unit_accounts` : détacher un compte retire immédiatement le droit ;
- le risque de F1 s'étend au gestionnaire d'OU : il ne doit pas pouvoir modifier, suspendre ou désactiver un compte administrateur.

---

## 4. Ordre de mise en œuvre proposé

1. Corriger D2 (trigger de fermeture) et F1 (identification par `external_id`) : indépendants du RLS, ce sont déjà des bugs.
2. Créer les tables administrateurs / gestionnaires (D4) + amorçage du SUPER_ADMIN (F2).
3. Poser l'identité par transaction (D3), passer les vues en `security_invoker` (D1), configurer les rôles BDD (API, sync-api, audit) (D7, D9).
4. Écrire les fonctions d'appartenance et les policies `USING` / `WITH CHECK` table par table (D5, D10, D11).
5. Ajouter les contrôles d'endpoints et d'onglets (F7), puis des tests d'intégration par rôle.

---

## 5. Décisions (suivi)

| Point | Décision |
|---|---|
| D1 | Vues en `security_invoker` lors de la mise en place du RLS. |
| D2 | Ticket dédié à créer pour corriger le trigger de fermeture des OU. |
| D3 | Identifiant de l'utilisateur connecté transmis via `set_config` à chaque transaction. |
| D4 | Tables dédiées administrateurs / gestionnaires ; le rôle applicatif `Administrator` de l'application `LINID` sera supprimé. |
| D5, D6, D7 | À sécuriser (fermeture ou anti-cycle sur les groupes, endpoints de gestion des groupes, triggers en `SECURITY DEFINER`). |
| D8 | Concerne le **rôle fonctionnel** (`roles`). FK `organizational_unit_accounts.rol_id` passée en `ON DELETE RESTRICT`. |
| D9 | Utilisateur sync-api et lookup d'authentification hors RLS. |
| D10 | Noté : recherche de comptes restreinte. |
| D11 | Seul l'administrateur des OU modifie la hiérarchie des OU. |
| D12 | Pas un problème : la déduplication et la pagination sont gérées par l'API (spring-query-filter). |
| F1 | Identification par `sub` (`external_id`) au lieu de l'e-mail. |
| F2 | Amorçage au démarrage de l'API via `LINID_SUPER_ADMIN_SUB` ; trigger empêchant de retirer le dernier SUPER_ADMIN. |
| F3 | Oui : le gestionnaire d'OU gère aussi les groupes des OU enfants. |
| F4 | Non : le gestionnaire d'application ne gère pas les groupes de son application. |
| F5 | Oui, n'importe quel rôle. |
| F6 | Oui, suppression en cascade voulue. |
| F7 | Oui, contrôles API et front en plus du RLS. |
| F8 | Audit lisible par tous pour l'instant ; droits calculés visibles uniquement par leur titulaire. |
| F9 | Oui : le gestionnaire d'OU modifie les comptes de ses OU et de ses OU enfants, et gère leur cycle de vie, sans création ni suppression. Comptes administrateurs exclus. |
