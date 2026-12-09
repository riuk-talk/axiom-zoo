# Analyse critique des jeux « Merge & Story » (type Whisper Castle)

> Fiabilité : les éditeurs et mécaniques ci-dessous viennent de mes connaissances et d'une recherche rapide.
> Les chiffres de monétisation, les éditeurs exacts et les dates de mise à jour sont **à vérifier sur Google Play avant d'agir**.

## 1. Le genre en une phrase

On fusionne deux objets identiques sur une grille pour en obtenir un meilleur. On livre ces objets à des personnages pour gagner une monnaie. Cette monnaie sert à rénover un lieu, et chaque rénovation fait avancer une histoire.

Boucle commune : **générateur → fusion → commande → étoile → rénovation → dialogue**.

## 2. Les jeux de référence

| Jeu | Éditeur (à vérifier) | Point fort | Point faible principal |
|---|---|---|---|
| Whisper Castle: Merge & Story | Microfun | Histoire mère/fille, mystère, château en ruine très lisible | Pubs fréquentes, chapitre bloqué jusqu'au vendredi, grind de monnaie |
| Gossip Harbor | Microfun | Écriture soap-opera addictive, personnages forts | Énergie très rationnée, générateurs à recharge |
| Merge Mansion | Metacore | Narration mystère la mieux produite du genre, mise en scène | Énergie + cooldowns, histoire étalée artificiellement, inventaire payant |
| Travel Town | Magmatic / Moon Active | Chaînes d'objets très claires, rythme rapide | Énergie au cœur du modèle, peu d'histoire |
| Love & Pies | Trailmix | Mélange merge + café + romance, direction artistique chaleureuse | Événements à durée limitée qui créent de la pression |
| Merge Dragons! | Gram Games / Zynga | Profondeur (carte, niveaux, créatures autonomes) | Complexe à l'entrée, coffres payants, gemmes partout |
| EverMerge | Big Fish | Monde ouvert à défricher, contes de fées | Lenteur, gestion d'énergie pénible |
| Seaside Escape | Microfun (à vérifier) | Restauration côtière apaisante | Clone assumé de la formule, peu de différenciation |

## 3. Ce qui marche (à garder)

1. **Une histoire découpée en petites promesses.** Chaque rénovation déclenche quelques lignes de dialogue. Le joueur revient pour savoir la suite, pas pour l'énergie.
2. **Des chaînes d'objets lisibles.** Le niveau doit se lire au premier coup d'œil : forme et taille qui grandissent, couleur constante par famille.
3. **La commande comme objectif court.** Trois à cinq commandes visibles. Le joueur sait toujours quoi faire.
4. **Un avant/après visible.** La pièce restaurée change sous les yeux du joueur. C'est la vraie récompense.
5. **Des personnages récurrents** qui commentent ce que le joueur fait.

## 4. Ce qui est critiquable (et pourquoi)

Les mécaniques suivantes servent la monétisation, pas le joueur :

| Mécanique | Effet réel | Verdict |
|---|---|---|
| Énergie qui se recharge (1 point / 2 min) | Coupe la session au bout de 5 à 10 minutes | **Supprimée** |
| Générateurs avec temps de recharge | Même effet que l'énergie, en déguisé | **Supprimé** |
| Chapitre hebdomadaire (« nouveau chapitre chaque vendredi ») | Bloque l'histoire même si le joueur a tout fait | **Supprimé** : tout le contenu écrit est jouable d'affilée |
| Inventaire à emplacements payants | Plateau plein = jeu bloqué | **Remplacé** par une réserve illimitée |
| Pubs obligatoires / récompensées | Interrompt la lecture et le rythme | **Supprimées** |
| Grille encombrée de toiles d'araignée / caisses | Frustration au démarrage | **Réduit** : grille libre |
| Événements à durée limitée | Peur de rater (FOMO) | **Non inclus** |

Mon avis franc : retirer l'énergie supprime aussi la principale source de rythme du genre. Sans contrainte, le joueur peut tout faire en une soirée et se lasser. **Le risque est réel.** Le remplacement proposé est la profondeur : chaînes longues (8 niveaux), commandes qui demandent des objets de haut niveau, et une histoire assez longue. Il faut écrire beaucoup de contenu narratif. C'est là que se jouera la qualité, pas dans le code.

## 5. « Les réunir tous dans une même application » : ce qui est faisable

Je ne peux pas reprendre les jeux existants : leurs noms, personnages, histoires, graphismes et musiques appartiennent à leurs éditeurs. Les copier, même renommés, expose à un retrait du Play Store et à des poursuites.

**Ce qui est légal et faisable :** une application originale qui combine les meilleures **mécaniques** du genre. Les mécaniques de jeu ne sont pas protégées en tant que telles. Les éléments retenus :

- le plateau de fusion et les générateurs (Travel Town, Merge Mansion) ;
- les commandes de personnages (Gossip Harbor) ;
- la rénovation d'un lieu en ruine avec un mystère (Whisper Castle, Merge Mansion) ;
- l'album de collection (Merge Dragons) ;
- plusieurs « ailes » du lieu avec chacune son ambiance (Love & Pies : un lieu = une histoire).

## 6. Le projet : *Le Manoir des Lanternes*

Univers original : Maëlle hérite du manoir-phare de sa grand-tante, sur une falaise bretonne. Les lanternes du manoir se rallument une à une à mesure qu'elle restaure les pièces. Chacune révèle une partie de ce qui est arrivé la nuit où le phare s'est éteint.

### Règles « sans blocage »

- Générateurs : un tap = un objet, à volonté. Pas d'énergie, pas de recharge.
- Plateau plein : l'objet va dans la réserve (illimitée).
- Toutes les pièces et chapitres écrits sont accessibles dès qu'on a les étoiles.
- Aucune pub, aucun achat.
- Sauvegarde automatique après chaque action.

### Feuille de route

| Étape | Contenu | Outil |
|---|---|---|
| 1. Prototype (fait) | Plateau, 3 chaînes, commandes, 3 ailes, histoire, album, sauvegarde | Claude Code |
| 2. Graphismes | Objets, personnages, décors avant/après | ChatGPT (prompts dans `PROMPTS_GRAPHISME.md`) |
| 3. Intégration des images | Remplacer les icônes vectorielles par les PNG | Claude Code |
| 4. Contenu | 10+ ailes, 5 chaînes, 200+ lignes de dialogue | Toi + Claude |
| 5. Android | Empaquetage Capacitor (déjà utilisé dans ce dépôt) | Claude Code |
| 6. Tests | Équilibrage : temps pour finir une aile, longueur des chaînes | Toi, sur téléphone |

## Sources

- [Whisper Castle: Merge & Story, App Store](https://apps.apple.com/se/app/id6749889618)
- [Whisper Castle, avis agrégés (GameBrain)](https://gamebrain.co/game/whisper-castle-merge-story)
