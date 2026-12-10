# Évaluation des jeux AXIOM — décembre 2026

Notes sur 100, par critère, avant et après corrections. Elles sont attribuées par l'IA qui a développé
les jeux : elles restent subjectives. Les durées viennent de robots joueurs qui jouent tout le jeu
en accéléré (`zbot.gd`, `mbot.gd`) : un robot joue sans hésiter, un humain mettra environ deux fois plus de temps.

Ce qui n'a **pas** pu être mesuré : la fluidité sur un vrai téléphone (images par seconde) et le ressenti
d'un vrai joueur. Les captures et les robots tournent sur un ordinateur.

## AXIOM Zoo (constructeur libre)

| Critère | Avant | Après | Ce qui a changé | Ce qui manque pour aller plus haut |
|---|---|---|---|---|
| Gameplay | 62 | 74 | Quête « nourrir » sans attente (les animaux arrivent affamés) ; conseil pour l'étoile suivante, avec un pourcentage ; album cliquable | Annuler une action, besoins des visiteurs (soif, bancs, toilettes), test du toucher sur téléphone |
| Technique et visuel | 60 | 80 | Sols texturés (herbe, allées, 4 sols d'enclos), vraie forêt, 8 visiteurs dessinés, boutons et icônes peints, portail « AXIOM Zoo », route d'accès, nuage d'étincelles à chaque pose | Animaux qui marchent vraiment (cycle de pas), clôtures peintes, mesure des images par seconde sur téléphone |
| Son | 50 | 50 | — | Cris d'animaux, ambiance de foule, voix de Nina |
| Scénario et narration | 30 | 60 | Histoire en 6 moments : le vieux zoo du grand-père, la lettre de la mairie, le rêve du carnet ; prénom pour chaque animal ; une anecdote vraie par espèce | D'autres personnages, des événements (naissance rare, visite d'une école, tempête) |
| Durée de vie | 60 | 72 | Défis sans fin après l'histoire ; recettes gagnées pendant l'absence, avec un message de bienvenue | Plus d'espèces et de décors, saisons, objectifs de collection |

Mesures du robot : les 24 quêtes en environ 4 h 15 de jeu (à doubler pour un humain). Il n'y a aucun blocage
dans le jeu lui-même. La quête « nourrir » prenait 3 minutes d'attente ; elle prend maintenant 1,6 minute.

Défaut connu, non corrigé : les bébés prennent de la place dans l'enclos. Un enclos plein refuse
de nouvelles espèces, et le message « Enclos plein : construis-en un autre » est le seul guide.

## Le Manoir des Lanternes (fusion et histoire)

| Critère | Avant | Après | Ce qui a changé | Ce qui manque pour aller plus haut |
|---|---|---|---|---|
| Gameplay | 75 | 80 | Difficulté des commandes par paliers de 5 tâches, plafonnée au niveau 7 (plus de mur dans la tour) ; commandes un peu plus généreuses en étoiles ; « Malle de la brocante » à 150 pièces, qui donne un objet surprise de niveau 3 à 5 | Indices visuels des fusions possibles, objets spéciaux (bulles, ciseaux) |
| Technique et visuel | 82 | 82 | — (tes décors, bustes et interface peinte étaient déjà en place) | Animations des personnages, test des images par seconde sur téléphone |
| Son | 55 | 55 | — | Voix des personnages, ambiance mer et vent par pièce |
| Scénario et narration | 85 | 88 | Épilogue : 12 lanternes du village, chacune avec une réplique | Une deuxième histoire, des choix qui changent la fin |
| Durée de vie | 55 | 65 | Après l'histoire : les lanternes du village (coût croissant), puis la suite sans fin ; les pièces servent désormais à quelque chose | Plus d'ailes, événements saisonniers, fins multiples |

Mesures du robot : l'histoire complète prenait 127 minutes, avec un creux de 35 minutes dans la tour. Elle prend
maintenant 91 minutes, avec une montée régulière (environ 3 h pour un humain). En fin de partie, les pièces
dormaient (5 953 pièces sans usage) ; la malle leur en donne un.

## Pourquoi on ne peut pas atteindre 100 ici

- **Doublages et sons d'animaux** : il faut de vrais enregistrements (comédiens, banques de sons libres) ou un service
  de synthèse vocale. Le code ne peut pas les inventer avec une qualité suffisante.
- **Multijoueur** : il faut un serveur et des comptes, ce qui va contre la règle « rien d'en ligne ».
- **Fluidité** : elle ne se mesure que sur ton téléphone.
- **Durée de vie de très longue durée** (des dizaines d'heures) : il faut beaucoup plus de contenu dessiné et écrit.

Prochaine étape la plus rentable : jouer 15 minutes à chaque jeu sur le téléphone et noter ce qui gêne.
Rien ne remplace un vrai joueur.
