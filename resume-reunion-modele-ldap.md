# Modèle LDAP LinID : résumé pour la réunion

Document complet : `document-modele-ldap.pdf` (version révisée après la revue v10).

## Principe : LinID calcule, l'annuaire stocke, LemonLDAP lit

- **PostgreSQL reste la source de vérité.** LinID calcule les droits (règles OPA, calcul par sync-api) et les claims (templates Jinja). Le LDAP n'est qu'une **projection en lecture** de ce résultat, et on peut le reconstruire depuis la base, à l'exception des mots de passe.
- **LemonLDAP est le seul à lire l'annuaire**, en LDAPv3. Il ne fait aucune logique : il authentifie, filtre sur le statut, affiche le portail et injecte dans le jeton le JSON de claims déjà calculé.
- **Les mots de passe appartiennent à LemonLDAP** (`userPassword`, `pwd*`, `ppolicy`). LinID ne les lit ni ne les écrit jamais.
- **Rien n'est supprimé.** Les comptes, applications, groupes et OU sont désactivés et gardent un `linidStatus`. Seules les entrées de droits sont créées et supprimées au fil des calculs.

## Annuaire

- **DIT plat** : `ou=people`, `ou=organizations`, `ou=groups`, `ou=applications`, `ou=policies`, `ou=services`. Il n'y a pas d'arborescence d'OU, parce que dans LinID une OU peut avoir plusieurs parents et un compte plusieurs OU.
- **Les droits** sont une entrée `cn=<code appli>` sous chaque compte, avec `linidClaims` (JSON) et `linidRole`. Le compte porte aussi `linidAuthorizedApplication`, qui sert au portail et aux règles d'accès.
- **Les groupes** ont un `member` déjà « mis à plat » : un membre d'un groupe parent figure aussi dans les groupes enfants. LemonLDAP n'a donc rien de récursif à résoudre.
- **Pas d'overlay `memberof`** : LemonLDAP trouve les groupes d'un compte en cherchant sur `member`. On utilise les overlays `refint`, `unique`, `constraint`, `syncprov` et `ppolicy`.

## Schéma LDAP

- On **ajoute** un schéma `linid` dans un OpenLDAP 2.6 **dédié**. Les schémas standard ne sont pas modifiés : `linidAccount` est une classe auxiliaire posée sur `inetOrgPerson`, et `linidGrant`, `linidApp`, `linidOrg`, `linidGroup` sont des classes nouvelles.
- Ce schéma est chargé **une fois**, à l'installation. Ajouter une application, un compte, un groupe ou une OU **ne change pas le schéma** : seules des données sont écrites. Les claims propres à chaque application tiennent dans le JSON.
- Une évolution ultérieure ne ferait qu'ajouter des attributs facultatifs, avec une version suivie dans `linidSchemaVersion` sur la racine. Une piste pour la rendre encore plus rare : regrouper les données non filtrées par LemonLDAP dans un seul attribut JSON.

## Écriture par LinID

- **Écriture LDAP directe** par un projecteur : il lit les changements dans une table outbox remplie par des triggers PostgreSQL, applique les différences attribut par attribut et ne remplace jamais une entrée entière.
- Le projecteur gère aussi les **échéances programmées** (suspension, fin de validité) et une **réconciliation quotidienne**. Celle-ci signale les entrées orphelines sans jamais les supprimer, sauf les entrées de droits.

## SCIM et ldap-rest

- On a étudié une écriture via **ldap-rest** (§14 du document) et ajouté un ticket pour pousser les comptes et les groupes en **SCIM**, signé en HMAC.
- La conclusion du §14 reste valable : ldap-rest et SCIM ne couvrent **ni les droits, ni les OU, ni les applications**. ldap-rest ne sait pas créer d'entrées sous un compte et sa liste d'entrées n'est pas paginée. Côté SCIM, l'attribut `active` est lié au verrouillage `ppolicy`, ce qui empiète sur LemonLDAP.
- **Recommandation : écriture LDAP directe.** Le ticket SCIM est à trancher en réunion : l'abandonner, ou ne le garder que pour les comptes et les groupes.
- L'issue ldap-rest #969 (gouvernance des accès, graphe NGAC) part de la logique inverse : c'est ldap-rest qui calcule les droits et ils sont lus via `memberOf`. On ne la reprend pas. Seuls ses constats sur LemonLDAP nous servent (voir ci-dessous).

## Questions pour l'expert LemonLDAP (§13.5 du document)

1. **Refresh token** : en 2.24, la règle d'accès d'une RP n'est pas réévaluée au refresh. Le plugin `oidc-refresh-rule` (`oidcRPMetaDataOptionsRefreshRule`) suffit-il, y compris pour les sessions `offline_access` ?
2. **Lecture des claims à la forge du jeton** : quels hooks utiliser (ID token, access token, userinfo, refresh) ? Peuvent-ils refuser la requête ?
3. **Révocation** : suffit-il de supprimer les sessions SSO et offline d'un `uid` par l'API ? Que vaut `POST /refreshsessions`, et comment protéger cette route ? Le back-channel logout est-il configurable par RP ?
4. **Configuration poussée par LinID** via l'API REST du Manager (RP, menu) : peut-on écrire plusieurs éléments en une fois, et marquer une RP comme « gérée par LinID » ?
5. **Portail** : faut-il un attribut chargé à la connexion ou une recherche à l'affichage ? Quelle durée de cache ?
6. **Verrouillage** après échecs : par `ppolicy`, qu'on recommande, ou par LemonLDAP ? Et qui envoie l'e-mail de premier mot de passe ?
7. **Réplicas** : peut-on lire le statut sur le maître, ou sur un réplica dont le retard est borné ?

## Si l'objection est « pas de modification LDAP »

- **Si elle vise le schéma** : on ne modifie aucun schéma existant ; on ajoute un schéma propre, une fois, dans un annuaire dédié à LinID ; les opérations courantes n'y touchent jamais.
- **Si elle vise le fait que LinID écrive dans l'annuaire** : c'est le vrai point à débattre en réunion.
