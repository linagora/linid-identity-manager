# LinID : modèle de droits (RLS)

> Synthèse de la réunion sur la mise en place du contrôle d'accès par ligne (RLS) dans LinID.
> Ce document décrit **qui peut voir quoi** et **qui peut faire quoi** dans l'application.
>
> **Version 1, validée** : ce modèle est appelé à évoluer selon les besoins des clients (voir §7).

---

## 1. Principe général

Au-dessus de tous les rôles, le **SUPER_ADMIN** voit tout et peut tout faire (voir §3 et §6).

Trois niveaux de responsabilité, déclinés pour chaque domaine (comptes, OU, groupes, rôles, applications) :

| Niveau | Portée | Attribué par |
|---|---|---|
| **Administrateur** | **Globale** sur un type d'objet (tous les comptes, toutes les OU, tous les groupes…) | Le SUPER_ADMIN ou le gestionnaire des administrateurs, depuis le nouvel onglet **Administrations** |
| **Gestionnaire** | **Limitée** à des objets précis (une OU, un groupe, une application) **et à leurs enfants** | Un administrateur du domaine ou un autre gestionnaire du même objet |
| **Auditeur** | **Globale** sur un type d'objet, en **lecture seule** | Le SUPER_ADMIN ou le gestionnaire des administrateurs, depuis l'onglet **Administrations** |

Le RLS assure qu'un utilisateur **ne voit en base que les lignes auxquelles il a droit** : un objet qui n'entre pas dans son périmètre n'apparaît ni dans les listes, ni dans les recherches, ni dans les API.

### Règles transverses

- **Rôle tout-puissant limité au SUPER_ADMIN** : en dehors de lui, aucun rôle ne donne accès à tout. Dans une petite structure, une même personne cumule les rôles nécessaires.
- **Cumul de rôles** : un utilisateur qui a plusieurs rôles obtient **l'union** de leurs droits.
- **Informations liées** : ne pas avoir accès à un onglet n'empêche pas de **voir les informations liées** depuis un onglet autorisé (ex. : l'administrateur des comptes voit les OU d'un compte depuis la fiche du compte).
- **Choix d'un utilisateur** : lorsqu'un administrateur ou un gestionnaire doit rattacher un utilisateur ou nommer un gestionnaire, il peut rechercher parmi **tous les comptes**, même sans accès à l'onglet Comptes.
- **Retrait d'un gestionnaire** : un gestionnaire peut se retirer lui-même, et le dernier gestionnaire d'un objet peut être retiré.
- **Historique (audit)** : consultable par tous les utilisateurs pour l'instant.
- **Droits calculés** : chacun ne voit que ses propres droits applicatifs (le SUPER_ADMIN voit tout).
- **Comptes protégés** : un compte détient un « rôle d'administrateur » s'il est SUPER_ADMIN, gestionnaire des administrateurs ou administrateur d'un domaine. Les rôles d'auditeur et de gestionnaire d'objet (OU, groupe, application) n'en font pas partie.

---

## 2. Accès aux onglets

Légende : ✅ accès complet · 🔒 accès limité à son périmètre · 👁️ lecture seule · ❌ pas d'accès

| Rôle | Comptes | OU | Groupes | Rôles | Applications | Administrations |
|---|:-:|:-:|:-:|:-:|:-:|:-:|
| SUPER_ADMIN | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Gestionnaire des administrateurs | ❌ | ❌ | ❌ | ❌ | ❌ | ✅ |
| Utilisateur sans rôle | 🔒 son compte | ❌ | ❌ | ❌ | ❌ | ❌ |
| Administrateur des comptes | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Auditeur des comptes | 👁️ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Administrateur des OU | ❌ | ✅ | ❌ | 👁️ | ❌ | ❌ |
| Gestionnaire d'une OU | 🔒 | 🔒 | 🔒 | 👁️ | ❌ | ❌ |
| Auditeur des OU | ❌ | 👁️ | ❌ | ❌ | ❌ | ❌ |
| Administrateur des groupes | ❌ | ❌ | ✅ | ❌ | ❌ | ❌ |
| Gestionnaire d'un groupe | ❌ | ❌ | 🔒 | ❌ | ❌ | ❌ |
| Auditeur des groupes | ❌ | ❌ | 👁️ | ❌ | ❌ | ❌ |
| Administrateur des rôles | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ |
| Auditeur des rôles | ❌ | ❌ | ❌ | 👁️ | ❌ | ❌ |
| Administrateur des applications | ❌ | ❌ | ❌ | ❌ | ✅ | ❌ |
| Gestionnaire d'une application | ❌ | ❌ | ❌ | ❌ | 🔒 | ❌ |
| Auditeur des applications | ❌ | ❌ | ❌ | ❌ | 👁️ | ❌ |

---

## 3. Détail par rôle

### SUPER_ADMIN
- Voit tout et peut tout faire, sur tous les objets.
- Nomme et retire les **gestionnaires des administrateurs**, ainsi que tous les autres rôles.
- Seul à pouvoir modifier, suspendre, désactiver ou supprimer un compte détenant un rôle d'administrateur.
- Déclaré par configuration (voir §6).

### Gestionnaire des administrateurs
- Accède à l'onglet **Administrations** (voir §4) : il nomme et retire les administrateurs et les auditeurs de chaque entité, ainsi que d'autres gestionnaires des administrateurs.
- **N'a accès à aucun autre onglet.** S'il doit aussi gérer des objets (petite structure), il s'attribue les rôles correspondants.
- Nommé par le SUPER_ADMIN ou par un autre gestionnaire des administrateurs.

### Utilisateur sans rôle
- **Voit uniquement** : son compte, ses OU, ses rôles, ses groupes, ses applications et ses droits applicatifs.
- **Ne voit pas** les autres comptes rattachés à ses OU, groupes ou applications.
- Lecture seule.

### Administrateur des comptes
- Crée, modifie et supprime les comptes.
- Gère le **cycle de vie** des comptes.
- Ne peut pas modifier, suspendre, désactiver ni supprimer un compte détenant un rôle d'administrateur (réservé au SUPER_ADMIN).
- Voit, depuis un compte, les OU, rôles, groupes et applications liés à cet utilisateur.
- Accès à l'onglet **Comptes** uniquement (pas à l'onglet OU).

### Administrateur des OU
- Voit **toutes** les OU.
- Crée et supprime des OU, y compris les OU enfants.
- **Seul** à pouvoir modifier la hiérarchie des OU (rattacher / détacher un parent ou un enfant).
- Nomme les **gestionnaires d'OU** et voit les gestionnaires de chaque OU.
- Voit tous les utilisateurs rattachés à une OU.
- Peut voir tous les comptes (pour choisir un gestionnaire), **sans accès à l'onglet Comptes**.
- Accès en **lecture seule** à l'onglet Rôles.

### Gestionnaire d'une OU
- Modifie l'OU et gère son **cycle de vie**.
- Rattache / détache des utilisateurs à l'OU, et choisit leur rôle dans l'OU parmi **tous les rôles**.
- **Comptes** : modifie les comptes rattachés à ses OU (et à ses OU enfants) et gère leur **cycle de vie** (activation, suspension, désactivation, réactivation). Il y accède depuis l'onglet **Comptes**, limité à ces comptes.
  - Il **ne crée pas** et **ne supprime pas** de comptes : il rattache des comptes existants.
  - Il suffit qu'un compte soit rattaché à **une** de ses OU pour qu'il puisse le modifier, même si ce compte est aussi rattaché à d'autres OU.
  - Comme l'administrateur des comptes, il ne peut pas modifier, suspendre ou désactiver un compte qui détient un rôle d'administrateur (réservé au SUPER_ADMIN).
- Voit, ajoute et retire les gestionnaires de ses OU.
- **Héritage** : il est automatiquement gestionnaire des **OU enfants**.
- **Ne crée pas d'OU** et **ne modifie pas la hiérarchie** : il gère uniquement les OU créées et organisées par l'administrateur des OU.
- **Groupes** : peut créer des groupes, obligatoirement rattachés à son OU ; il en devient gestionnaire. Il est d'office gestionnaire de **tous les groupes rattachés à son OU et à ses OU enfants**, et peut donc les supprimer.
- Voit uniquement ses OU.
- Accès en **lecture seule** à l'onglet Rôles.

### Administrateur des groupes
- Voit **tous** les groupes.
- Crée, modifie et supprime les groupes.
- Rattache / détache des utilisateurs.
- Nomme les **gestionnaires de groupe**.

### Gestionnaire d'un groupe
- Voit les membres du groupe, rattache / détache des utilisateurs.
- Nomme d'autres gestionnaires sur son groupe.
- Crée et supprime des **groupes enfants**.
- **Héritage** : gère tous les groupes enfants.

### Administrateur des rôles
- Voit et gère tous les rôles.
- Voit les OU rattachées aux rôles.
- Accès à l'onglet **Rôles** uniquement.

### Administrateur des applications
- Voit toutes les applications, en crée et gère leur **cycle de vie**.
- La suppression d'une application supprime aussi ses règles, ses rôles applicatifs et les droits calculés associés.
- Nomme les **gestionnaires d'application**.
- **Ne gère pas** les règles ni les rôles applicatifs (réservé aux gestionnaires d'application).

### Gestionnaire d'une application
- Accès uniquement à **ses** applications.
- Modifie ses applications et gère leur cycle de vie.
- Gère les **règles et les rôles applicatifs** (droit exclusif des gestionnaires).
- Nomme d'autres gestionnaires sur ses applications.
- Ne gère pas les groupes rattachés à ses applications.

### Auditeurs (comptes, OU, groupes, rôles, applications)
- Un auditeur par domaine (ex. : un auditeur de la Cour des comptes audite les comptes, sans voir les applications ni les rôles).
- Voit **tout** ce que voit l'administrateur de son domaine, y compris les informations liées.
- L'auditeur des OU n'a pas l'onglet Rôles (voir §2), contrairement à l'administrateur des OU : il voit les rôles uniquement comme informations liées.
- **Lecture seule** : ne crée, ne modifie et ne supprime rien, ne nomme personne.

---

## 4. Nouvel onglet « Administrations »

Réservé au **SUPER_ADMIN** et au **gestionnaire des administrateurs**. Il permet d'**attribuer et retirer** les rôles globaux :

- Gestionnaire des administrateurs
- Administrateur et auditeur des comptes
- Administrateur et auditeur des OU
- Administrateur et auditeur des groupes
- Administrateur et auditeur des rôles
- Administrateur et auditeur des applications

Les **gestionnaires** (OU, groupe, application) ne sont pas gérés ici : ils sont nommés directement sur l'objet concerné.

---

## 5. Qui nomme qui

Le **SUPER_ADMIN** peut nommer et retirer **tous les rôles**.

| Rôle | Nommé par |
|---|---|
| SUPER_ADMIN | Configuration de l'application (voir §6) |
| Gestionnaire des administrateurs | SUPER_ADMIN ou un autre gestionnaire des administrateurs |
| Administrateurs (comptes, OU, groupes, rôles, applications) | SUPER_ADMIN ou gestionnaire des administrateurs |
| Auditeurs (comptes, OU, groupes, rôles, applications) | SUPER_ADMIN ou gestionnaire des administrateurs |
| Gestionnaire d'une OU | SUPER_ADMIN, administrateur des OU, ou un gestionnaire de cette OU |
| Gestionnaire d'un groupe | SUPER_ADMIN, administrateur des groupes, ou un gestionnaire de ce groupe. Les gestionnaires de l'OU de rattachement le sont d'office |
| Gestionnaire d'une application | SUPER_ADMIN, administrateur des applications, ou un gestionnaire de cette application |

---

## 6. Initialisation : SUPER_ADMIN

- Le SUPER_ADMIN est déclaré par une **variable d'environnement** de l'API.
- Au démarrage, l'API émet un **log de warning** indiquant qu'un SUPER_ADMIN est déclaré et qui il est. Le client peut tracer ces démarrages et y brancher ses alertes.
- Le client peut le retirer de la configuration une fois le gestionnaire des administrateurs nommé. Cela évite qu'un intervenant (ex. : prestataire d'installation) garde ce rôle après son départ.
- Les rôles LinID restent **internes à l'application** : ils ne figurent pas dans le token JWT.

---

## 7. Évolutions et points ouverts

- **Rôle RSSI** : prévu, hors périmètre de cette version.
- **Délégation temporaire** et **contrôle manuel temporaire des accès** (ex. : absence d'un gestionnaire) : fonctionnalité à venir.
- **Gestionnaire principal / gestionnaires adjoints** : décision produit à prendre, pour éviter la dilution des responsabilités entre plusieurs gestionnaires d'un même objet.
- **Gestionnaire des rôles** : à créer si des groupes de rôles ou des sous-rôles sont introduits.
- **Export des comptes par l'auditeur** : à envisager.
- **Gestion des OU** : à confirmer si la création et la hiérarchie des OU relèvent de LinID ou du référentiel (LinID ne gérant alors que leur cycle de vie).
- **Amorçage d'une base vide** : procédure d'import initial à définir (référentiels, fichier Excel…).
- **Initialisation sécurisée** : un token ou certificat temporaire pourra remplacer la variable d'environnement si un client l'exige.

### Note technique

Les règles sont des **policies RLS** posées sur les tables par les migrations Flyway, exécutées avec le compte administrateur de la base (non soumis au RLS). L'API utilise un compte distinct, **soumis au RLS**. Faire évoluer les droits revient à modifier des données ou des policies, sans toucher au contenu des tables.
