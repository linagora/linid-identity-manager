# Faire évoluer l'interface de LinId : guide pour les équipes métier

## À qui s'adresse ce document ?

Aux personnes qui utilisent LinId au quotidien ou qui expriment les besoins (gestionnaires de comptes, responsables
RH, chefs de projet, référents fonctionnels). Il répond à une question simple :

> « Je voudrais changer quelque chose à l'écran : est-ce facile, et à qui dois-je le demander ? »

Aucune connaissance technique n'est nécessaire pour le lire.

---

## L'idée principale

L'interface de LinId est construite comme une **maison préfabriquée** :

- les **pièces et les murs** (les écrans, les tableaux, les formulaires, les boutons) sont fournis par une brique
  commune, appelée *LinPulsar* ;
- la **décoration et l'agencement** (textes, couleurs, colonnes affichées, ordre des champs, listes de choix) sont
  décrits dans des **fichiers de réglages**, lisibles comme une liste de courses ;
- les **fondations** (ce que LinId sait enregistrer et vérifier : un compte a un nom, un prénom, un e-mail…) se
  trouvent dans le serveur, côté technique.

Changer la décoration demande peu d'effort. Bouger un mur porteur, si.

---

## Les trois niveaux de difficulté

| Niveau | Ce que ça veut dire | Qui fait la modification | Délai indicatif |
|--------|---------------------|--------------------------|-----------------|
| 🟢 **Simple** | On modifie un fichier de réglages, sans écrire de programme | Un administrateur de la plateforme, avec le texte fourni par le métier | De quelques minutes à une heure, plus la mise en ligne |
| 🟠 **Intermédiaire** | Un fichier de réglages suffit, mais le changement touche aussi d'autres équipes ou des données existantes | Un administrateur avec l'équipe technique | Quelques jours (vérifications, tests) |
| 🔴 **Développement** | L'écran ne sait pas encore le faire, ou LinId ne sait pas stocker l'information | L'équipe de développement | À planifier comme un projet |

---

## 🟢 Ce qui se modifie facilement

### 1. Les textes affichés

Tous les libellés de l'écran se trouvent dans des fichiers de traduction, un par langue (français, anglais) et par
sujet (comptes, unités organisationnelles, applications, rôles, groupes, éléments communs) :

- les titres des pages et le nom des entrées du menu ;
- les en-têtes de colonnes (« Prénom », « Date de création »…) ;
- le texte des boutons (« Ajouter un compte », « Voir »…) ;
- les messages de confirmation et d'erreur (« Le favori a été créé », « Impossible de charger les comptes »…) ;
- les titres et contenus des fenêtres de confirmation.

**Exemple :** remplacer « Unités organisationnelles liées » par « Services de rattachement ».

**Ce qu'il faut fournir :** l'écran concerné, le texte actuel et le texte souhaité, **dans chaque langue**.

> ⚠️ Un texte modifié en français seulement restera inchangé pour les utilisateurs en anglais.

### 2. Les couleurs et le logo

- **Couleurs de la charte** : couleur principale, secondaire, couleurs des messages de succès, d'erreur et
  d'avertissement, couleur de fond, couleur de la barre de recherche.
- **Logo** de l'application et icône de l'onglet du navigateur.
- **Apparence des composants** : un bouton plein ou seulement encadré, la couleur des pastilles de filtre, la taille
  des éléments, les coins arrondis, etc.

**Ce qu'il faut fournir :** les codes couleur de la charte (par exemple `#0A84FF`) et les fichiers du logo.

> 💡 Un changement de couleur principale se répercute sur tous les écrans. Pour une modification à un seul endroit,
> précisez lequel.

### 3. Les colonnes des tableaux de liste

Pour chaque liste (comptes, unités organisationnelles, groupes, rôles, applications), on peut :

- **retirer** une colonne ;
- **changer l'ordre** des colonnes ;
- **autoriser ou non le tri** sur une colonne ;
- **changer l'alignement** (à gauche, au centre) ;
- **changer le format d'une date** (par exemple « 28/10/2026 »).

**Condition :** on ne peut afficher que des informations que LinId **fournit déjà** pour cette liste. Pour les
comptes : prénom, nom, e-mail, statut, unités de rattachement, créateur, date de création.
Pour ajouter une colonne qui n'y figure pas, voir le niveau 🔴.

### 4. Les filtres de recherche

Sur une liste, on peut ajouter, retirer ou réordonner les filtres proposés, et choisir leur forme :

- champ de texte libre ;
- liste de valeurs (par exemple les statuts *Actif*, *Suspendu*, *Inactif*) ;
- sélection d'une date ;
- arborescence (pour choisir une unité organisationnelle).

**Condition :** le serveur doit savoir filtrer sur cette information. Il le sait pour les informations déjà
affichées et pour quelques autres (motif de suspension, date d'activation…). En cas de doute, demandez à l'équipe
technique : la réponse est rapide.

### 5. Les formulaires de création et de modification

Pour chaque formulaire (créer un compte, modifier une fiche…), on peut :

- **changer l'ordre** des champs ;
- rendre un champ **obligatoire ou facultatif** à l'écran ;
- choisir la **forme de saisie** : texte court, texte long, e-mail, date, liste déroulante ;
- imposer une **règle de date**, par exemple « la date de début ne peut pas être dans le passé ».

**Limites :**

- un champ que le serveur exige (le nom, le prénom, l'e-mail d'un compte) ne peut pas être rendu facultatif à
  l'écran : l'enregistrement serait refusé ;
- le formulaire ne peut proposer que des champs que LinId sait enregistrer.

### 6. Les listes de motifs (suspension, désactivation)

Quand on suspend ou désactive un compte ou une unité organisationnelle, l'écran propose un **motif**, un
**sous-motif** et un **commentaire**. Ces listes sont réglables :

- ajouter, renommer ou supprimer un motif ;
- associer des sous-motifs à chaque motif : le sous-motif proposé dépend alors du motif choisi ;
- rendre le commentaire obligatoire ou non ;
- régler les dates proposées (suspension programmée, date de fin de validité…).

**Exemple :** ajouter le motif « Congé longue durée » avec les sous-motifs « Maternité » et « Maladie ».

> ⚠️ Renommer un motif ne modifie pas les comptes déjà suspendus : ils gardent l'ancien libellé. Si des tableaux de
> bord ou des exports comptent les comptes par motif, prévenez leurs responsables (niveau 🟠).

### 7. Les fiches détail

Sur la fiche d'un compte ou d'une unité organisationnelle, on peut régler :

- l'**ordre** des informations affichées ;
- le **format** des dates ;
- les tableaux affichés en bas de fiche (unités de rattachement, groupes…) et leurs colonnes ;
- l'avatar : initiales générées automatiquement, possibilité d'importer une photo, taille maximale du fichier.

---

## 🟠 Ce qui dépend d'autre chose

Ces changements restent du réglage, mais leurs effets dépassent l'écran. Ils demandent une concertation.

| Demande | De quoi ça dépend | Pourquoi c'est sensible |
|---------|-------------------|-------------------------|
| Ajouter une **nouvelle langue** (espagnol, allemand…) | Il faut traduire **tous** les fichiers de textes et fournir un drapeau | Un texte oublié s'affiche sous forme de code technique (par exemple `moduleAccountsPage.seeButton`) |
| Changer la **langue par défaut** | Préférences déjà enregistrées par les utilisateurs | La préférence d'un utilisateur reste prioritaire : le changement ne concerne que les nouveaux utilisateurs |
| Modifier les **motifs de suspension ou de désactivation** | Tableaux de bord, exports, procédures internes | L'historique garde les anciens libellés, et les statistiques peuvent mélanger ancien et nouveau libellé |
| Changer le **délai des actions immédiates** | Réglage global de la plateforme | S'applique à tous les écrans et tous les utilisateurs |
| Modifier le **tableau de bord** de la page d'accueil | Outil Apache Superset™, géré à part | Les graphiques se construisent dans Superset, pas dans les fichiers de LinId |
| Masquer un écran ou une entrée du menu | Liens entre écrans | D'autres écrans peuvent renvoyer vers la page masquée et produire un lien mort |
| Modifier ce qu'un utilisateur a le **droit de voir ou de faire** | Règles de droits gérées côté serveur | Masquer un bouton ne retire pas le droit : les droits se règlent dans les règles d'accès, pas dans l'écran |

> 🔐 **À retenir :** retirer un bouton ou une colonne n'est **pas** une mesure de sécurité. La personne garde le droit
> de faire l'action par d'autres moyens. Pour restreindre un accès, il faut modifier les droits.

---

## 🔴 Ce qui demande du développement

| Demande | Pourquoi ce n'est pas un simple réglage |
|---------|-----------------------------------------|
| Ajouter une **nouvelle information** sur un compte (téléphone, matricule, date de naissance…) | LinId ne sait pas encore la stocker : il faut faire évoluer le serveur et la base de données, puis l'afficher à l'écran |
| Ajouter une **colonne** ou un **filtre** sur une information que le serveur ne fournit pas | Même raison : l'écran ne peut afficher que ce que le serveur envoie |
| Ajouter une **règle de contrôle métier** (par exemple « l'e-mail doit finir par @entreprise.fr ») | Une règle fiable doit être vérifiée par le serveur ; à l'écran seul, elle se contourne |
| Créer un **nouvel écran** ou un nouveau type de composant (calendrier, carte, graphique intégré…) | Il faut développer la brique, dans LinId ou dans LinPulsar |
| Ajouter une **nouvelle action** (archiver, dupliquer, envoyer un e-mail…) | Il faut créer l'action dans le serveur et son bouton dans l'écran |
| Modifier le **fonctionnement du cycle de vie** (nouveau statut, nouvelle transition) | Les statuts *Actif*, *Suspendu*, *Inactif* et leurs règles sont programmés dans le serveur |
| Changer le comportement **d'un composant partout** (tri, pagination, favoris) | Ces comportements viennent de la brique commune LinPulsar, partagée avec d'autres projets |

---

## Comment formuler une demande

Une demande claire se traite beaucoup plus vite. Précisez :

1. **L'écran concerné** : son nom, ou une capture d'écran annotée.
2. **La situation actuelle** : ce que vous voyez aujourd'hui.
3. **Le résultat attendu** : ce que vous voulez voir, avec les textes exacts **dans chaque langue**.
4. **La raison** : le besoin métier derrière la demande. Il existe parfois une solution plus simple.
5. **Les personnes concernées** : tous les utilisateurs, ou un profil précis.

**Exemple de bonne demande :**

> Écran *Liste des comptes* : la colonne « Créé par » ne nous sert pas. Merci de la retirer et de placer la colonne
> « Statut » juste après « Email ». Cela concerne tous les utilisateurs.
> → 🟢 Simple

**Exemple de demande qui cache un développement :**

> Sur la fiche d'un compte, ajouter le numéro de téléphone professionnel.
> → 🔴 LinId ne stocke pas encore de numéro de téléphone.

---

## Mise en ligne d'une modification

Même un changement simple suit ces étapes :

1. l'administrateur modifie le fichier de réglages ;
2. la modification est vérifiée sur un environnement de test ;
3. elle est déployée sur l'environnement réel ;
4. les utilisateurs **rechargent la page** dans leur navigateur pour voir le changement. Il peut être nécessaire de
   vider le cache du navigateur.

> 💡 Une erreur de frappe dans un fichier de réglages peut empêcher l'affichage d'un écran. C'est pourquoi chaque
> modification passe par l'environnement de test, même la plus petite.

---

## Récapitulatif

| Je veux… | Niveau |
|----------|--------|
| Changer un texte, un titre, un message | 🟢 |
| Changer les couleurs ou le logo | 🟢 |
| Retirer, réordonner ou trier des colonnes existantes | 🟢 |
| Ajouter ou retirer un filtre sur une information existante | 🟢 (à confirmer avec l'équipe technique) |
| Réordonner les champs d'un formulaire, changer leur forme de saisie | 🟢 |
| Ajouter ou modifier des motifs de suspension ou de désactivation | 🟢 à 🟠 selon l'usage des statistiques |
| Ajouter une langue | 🟠 |
| Modifier le tableau de bord d'accueil | 🟠 (Superset) |
| Restreindre l'accès d'un profil à une action | 🟠 (droits, pas écran) |
| Ajouter une nouvelle information sur un compte | 🔴 |
| Ajouter une règle de contrôle métier | 🔴 |
| Créer un nouvel écran ou une nouvelle action | 🔴 |
| Changer les statuts du cycle de vie | 🔴 |
