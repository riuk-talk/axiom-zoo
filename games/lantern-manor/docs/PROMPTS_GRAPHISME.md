# Images du Manoir des Lanternes avec ChatGPT

Le jeu est complet et jouable **sans aucune image** : tout est dessiné en vectoriel.
Chaque image que tu ajoutes remplace automatiquement le dessin correspondant. Tu peux donc avancer petit à petit, au rythme de ton offre ChatGPT.

## Comment faire

1. Ouvre une **nouvelle conversation** ChatGPT et colle le **prompt de style** ci-dessous.
2. Demande ensuite les images **une par une**, dans la même conversation, avec le prompt type.
3. Télécharge chaque image en PNG et **renomme-la exactement** comme indiqué (`tool_1.png`, etc.).
4. Sur GitHub, va dans `games/lantern-manor/assets/` (branche du projet), clique **Add file → Upload files**, dépose les PNG, valide.
5. L'APK suivante les affiche. Rien d'autre à faire.

Règles pour que ça marche :
- **Fond transparent** pour les objets, caisses et personnages. Si ChatGPT met un fond, redemande « même image, fond transparent ».
- Format **carré** pour les objets et personnages, **vertical 2:3** pour les pièces.
- Pas de texte dans l'image.
- Si une image ne colle pas au style des autres, refais-la : la cohérence compte plus que la qualité d'une image isolée.

## Méthode rapide : une planche par prompt (recommandée)

Une planche = plusieurs objets dans **une seule image**. 7 planches suffisent pour tout le jeu (au lieu de 51 images).

1. Envoie d'abord le prompt de style (plus bas).
2. Envoie un prompt de planche (tableau ci-dessous). Format **paysage 3:2**.
3. Télécharge l'image, **renomme-la** comme indiqué, et dépose-la sur GitHub dans `games/lantern-manor/assets/planches/` (Add file → Upload files).
4. Le workflow « découpe des planches » range automatiquement chaque objet dans `assets/` sous le bon nom, en quelques minutes.

Pour que le découpage marche :
- les objets doivent être **bien séparés** les uns des autres, sans se toucher ;
- un fond **transparent** ou **uni** (crème, par exemple) ;
- **aucun chiffre, aucune étiquette** sous les objets ;
- l'ordre de lecture compte : de gauche à droite, puis ligne suivante.

Si le workflow dit qu'il manque des objets, redemande à ChatGPT « même planche, objets plus espacés ».

Prompt type de planche :

> Planche de 8 icônes d'objets pour le jeu, disposées en grille de 4 colonnes et 2 lignes, bien espacées, sans se toucher, sur fond uni crème, sans texte ni numéro. De gauche à droite puis ligne du bas, la progression de la famille FAMILLE, du plus simple au plus précieux : 1) … 2) … 8) …. Chaque objet est un peu plus grand et plus riche que le précédent. Même style que convenu.

| Nom du fichier | Contenu (dans l'ordre) |
|---|---|
| `tool.png` | les 8 objets de la famille Atelier (tableau 2 plus bas) |
| `garden.png` | les 8 objets de la famille Jardin |
| `light.png` | les 8 objets de la famille Lumière |
| `textile.png` | les 8 objets de la famille Lingerie |
| `sea.png` | les 8 objets de la famille Grève |
| `caisses.png` | les 5 caisses, dans l'ordre : Atelier, Jardin, Lumière, Lingerie, Grève (grille 3 + 2) |
| `personnages.png` | 6 portraits en buste, dans l'ordre : Maëlle, Yann, Lou, Odile, page de journal, enveloppe (grille 3 × 2) |

La méthode image par image (ci-dessous) reste utile pour refaire un seul objet raté.

## Prompt de style (à envoyer en premier)

> Tu es directeur artistique d'un jeu mobile de fusion d'objets, « Le Manoir des Lanternes ». Style unique pour toutes les images : illustration peinte douce et chaleureuse, contours bruns foncés fins, lumière de fin de soirée, palette bleu nuit, ambre de lanterne et vert lichen. Univers : vieux manoir de pierre et phare sur une falaise bretonne. Objets vus de trois-quarts, un seul objet centré qui occupe environ 75 % du cadre, ombre douce, **fond transparent**. Aucun texte, aucun logo, aucun cadre. Garde exactement ce style pour toutes les images que je vais te demander.

## Ordre conseillé

1. Les **5 caisses** (toujours visibles sur le plateau).
2. Les **40 objets**, en commençant par les niveaux 1 à 4 (ceux qu'on voit le plus).
3. Les **6 personnages** (dialogues et commandes).
4. Les **pièces** en dernier, et seulement si tu le veux : une pièce peinte **remplace** la pièce vectorielle, qui se restaure élément par élément. Tu perds cette restauration progressive (il n'y aura plus que « avant » et « après »).

## 1. Caisses (5 images)

Prompt type : « Icône de caisse pour le jeu : DESCRIPTION, avec un petit badge rond ambré marqué d'un "+" en haut à droite. Fond transparent. »

| Fichier | Description |
|---|---|
| `gen_tool.png` | une caisse de chantier en bois |
| `gen_garden.png` | un panier en osier avec des sachets de graines colorés |
| `gen_light.png` | une grande boîte d'allumettes ancienne aux bouts rouges |
| `gen_textile.png` | un panier à couture rond en osier avec des pelotes |
| `gen_sea.png` | un casier de pêcheur bleu avec des coquillages |

## 2. Objets (40 images)

Prompt type : « Objet de jeu, niveau N sur 8 de la famille FAMILLE : DESCRIPTION. Plus le niveau est haut, plus l'objet est grand, riche et détaillé. Fond transparent. »

### Famille « Atelier »

| Fichier | Niveau | Description |
|---|---|---|
| `tool_1.png` | 1 | un clou rouillé |
| `tool_2.png` | 2 | une petite boîte en fer ouverte pleine de clous |
| `tool_3.png` | 3 | un marteau à manche en bois |
| `tool_4.png` | 4 | une scie à main |
| `tool_5.png` | 5 | une boîte à outils rouge en métal |
| `tool_6.png` | 6 | un établi de menuisier miniature |
| `tool_7.png` | 7 | un coffre d'artisan en chêne cerclé de laiton |
| `tool_8.png` | 8 | un coffre d'artisan doré ouvert, outils brillants, lueur ambrée |

### Famille « Jardin »

| Fichier | Niveau | Description |
|---|---|---|
| `garden_1.png` | 1 | une graine |
| `garden_2.png` | 2 | une pousse verte dans un petit tas de terre |
| `garden_3.png` | 3 | un pot en terre cuite de lavande |
| `garden_4.png` | 4 | un bouquet d'hortensias bleus |
| `garden_5.png` | 5 | une jardinière verte pleine de fleurs |
| `garden_6.png` | 6 | une petite arche de roses sur un treillage |
| `garden_7.png` | 7 | une fontaine de pierre fleurie |
| `garden_8.png` | 8 | une serre victorienne miniature illuminée |

### Famille « Lumière »

| Fichier | Niveau | Description |
|---|---|---|
| `light_1.png` | 1 | une allumette allumée |
| `light_2.png` | 2 | une petite bougie blanche |
| `light_3.png` | 3 | un bougeoir en étain |
| `light_4.png` | 4 | une lampe à huile en laiton |
| `light_5.png` | 5 | une lanterne de marin en laiton |
| `light_6.png` | 6 | un chandelier doré à trois branches |
| `light_7.png` | 7 | un lustre de cristal |
| `light_8.png` | 8 | une lentille de phare (Fresnel) rayonnante |

### Famille « Lingerie »

| Fichier | Niveau | Description |
|---|---|---|
| `textile_1.png` | 1 | une bobine de fil rose |
| `textile_2.png` | 2 | une pelote de laine rose avec aiguilles à tricoter |
| `textile_3.png` | 3 | un nœud de ruban de soie rouge |
| `textile_4.png` | 4 | un coussin rose brodé |
| `textile_5.png` | 5 | un napperon rond en dentelle blanche |
| `textile_6.png` | 6 | un rideau de velours violet sur une tringle en laiton |
| `textile_7.png` | 7 | une courtepointe en patchwork pliée |
| `textile_8.png` | 8 | une tapisserie tissée représentant un phare la nuit |

### Famille « Grève »

| Fichier | Niveau | Description |
|---|---|---|
| `sea_1.png` | 1 | une coquille Saint-Jacques |
| `sea_2.png` | 2 | une étoile de mer orange |
| `sea_3.png` | 3 | une bouteille à la mer en verre vert avec un message |
| `sea_4.png` | 4 | un filet de pêche avec des flotteurs rouges et blancs |
| `sea_5.png` | 5 | une boussole en laiton |
| `sea_6.png` | 6 | une longue-vue en laiton sur un petit pied |
| `sea_7.png` | 7 | une maquette de voilier sur un socle en bois |
| `sea_8.png` | 8 | une ancre de bateau dorée et lumineuse |

## 3. Personnages (6 images)

Prompt type : « Portrait en buste d'un personnage du jeu : DESCRIPTION. Légèrement de trois-quarts, expression neutre et aimable. Fond transparent. »

Le jeu affiche ces portraits dans un cercle coloré : cadre serré sur la tête et les épaules.
En option, tu peux faire des variantes d'expression : ajoute `_j` (joie), `_s` (surprise) ou `_t` (tristesse) au nom, par exemple `char_lou_s.png`.

| Fichier | Description |
|---|---|
| `char_maelle.png` | Maëlle, 30 ans, cheveux châtains en chignon lâche, ciré jaune, air curieux et chaleureux |
| `char_yann.png` | Yann, 65 ans, ancien gardien de phare, barbe blanche, casquette de marin et pull marin rayé, bienveillant |
| `char_lou.png` | Lou, 9 ans, fille, deux petits chignons bruns, salopette bleue, sourire espiègle |
| `char_odile.png` | Odile, 70 ans, la voisine, chignon gris, lunettes rondes, châle violet, sourire entendu |
| `char_gwen.png` | une page de journal intime ancienne avec un brin de lavande séchée (texte illisible) |
| `char_ewen.png` | une vieille enveloppe cachetée de cire rouge avec un timbre (texte illisible) |

## 4. Pièces (optionnel, 12 images)

Prompt type : « Décor vertical de jeu, sans personnage : DESCRIPTION. » Pour la version « après », ajoute « même cadrage que la version abîmée ».

| Fichiers | Pièce |
|---|---|
| `room_hall_before.png`, `room_hall_after.png` | Le grand hall |
| `room_garden_before.png`, `room_garden_after.png` | Le jardin clos |
| `room_library_before.png`, `room_library_after.png` | La bibliothèque |
| `room_tower_before.png`, `room_tower_after.png` | La tour du phare |
| `room_boathouse_before.png`, `room_boathouse_after.png` | L'abri du canot |
| `room_attic_before.png`, `room_attic_after.png` | Le grenier |

## Avec l'API OpenAI (si un jour il y a du crédit)

Le workflow `lantern-manor-images.yml` génère toutes les images manquantes avec `tools/generate_images.py` et le secret `OPENAI_API_KEY`. Il saute les fichiers déjà présents.
