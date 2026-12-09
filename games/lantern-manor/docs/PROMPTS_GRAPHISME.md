# Prompts graphiques pour ChatGPT (génération d'images)

Colle d'abord le **prompt de style** dans la conversation ChatGPT, puis les prompts un par un dans la même conversation pour garder un style cohérent.
Exporte chaque image en **PNG 512×512 à fond transparent** pour les objets, **1080×1350** pour les décors.
Nomme les fichiers exactement comme indiqué : le code les chargera par ce nom.

## 0. Prompt de style (à envoyer en premier)

> Tu es directeur artistique d'un jeu mobile casual de fusion d'objets, *Le Manoir des Lanternes*. Style : illustration peinte, douce et chaleureuse, contours légers, éclairage de fin de journée, palette bleu nuit, ambre de lanterne et vert lichen. Inspiration : côte bretonne, vieux manoir de pierre, phare. Objets vus de trois-quarts, centrés, avec une ombre portée douce, sur fond transparent. Aucune écriture, aucun logo. Garde exactement ce style pour toutes les images suivantes.

## 1. Objets : chaîne « Atelier » (outils), 8 niveaux

Prompt type : « Objet de jeu, niveau N sur 8 de la chaîne Atelier : DESCRIPTION. Plus le niveau est haut, plus l'objet est grand, riche et détaillé. »

| Fichier | Description |
|---|---|
| `tool_1.png` | un clou rouillé |
| `tool_2.png` | une poignée de clous dans une petite boîte |
| `tool_3.png` | un marteau en bois |
| `tool_4.png` | une scie à main |
| `tool_5.png` | une boîte à outils en métal |
| `tool_6.png` | un établi miniature |
| `tool_7.png` | un coffre d'artisan en chêne cerclé de laiton |
| `tool_8.png` | un coffre d'artisan ouvert, outils dorés, lueur ambrée |

## 2. Objets : chaîne « Jardin », 8 niveaux

| Fichier | Description |
|---|---|
| `garden_1.png` | une graine |
| `garden_2.png` | une pousse dans la terre |
| `garden_3.png` | un pot de lavande |
| `garden_4.png` | un bouquet d'hortensias bleus |
| `garden_5.png` | une jardinière de fleurs |
| `garden_6.png` | un petit rosier grimpant sur un treillage |
| `garden_7.png` | une fontaine de pierre fleurie |
| `garden_8.png` | une serre victorienne miniature illuminée |

## 3. Objets : chaîne « Lumière », 8 niveaux

| Fichier | Description |
|---|---|
| `light_1.png` | une allumette |
| `light_2.png` | une bougie courte |
| `light_3.png` | un bougeoir en étain |
| `light_4.png` | une lampe à huile |
| `light_5.png` | une lanterne de marin |
| `light_6.png` | un chandelier à trois branches |
| `light_7.png` | un grand lustre de cristal |
| `light_8.png` | la lentille de Fresnel d'un phare, rayonnante |

## 4. Générateurs (3)

| Fichier | Description |
|---|---|
| `gen_tool.png` | une caisse en bois débordant de matériel |
| `gen_garden.png` | un panier d'osier avec sachets de graines |
| `gen_light.png` | une boîte d'allumettes ancienne, grande |

## 5. Personnages (portraits buste, 768×768, fond transparent)

| Fichier | Description |
|---|---|
| `char_maelle.png` | Maëlle, 30 ans, cheveux châtains en chignon lâche, ciré jaune, regard curieux |
| `char_yann.png` | Yann, 60 ans, ancien gardien de phare, barbe blanche, pull marin, bienveillant |
| `char_lou.png` | Lou, 9 ans, nièce de Maëlle, salopette, carnet de dessin, espiègle |
| `char_odile.png` | Odile, 70 ans, voisine, châle, lunettes, sait beaucoup de choses |

Pour chaque personnage, demande aussi 3 variantes d'expression : `_happy`, `_worried`, `_surprised`.

## 6. Décors avant / après (1080×1350)

| Fichier | Description |
|---|---|
| `room_hall_before.png` / `_after.png` | Grand hall : poussière, planches cassées / parquet ciré, lanterne allumée |
| `room_garden_before.png` / `_after.png` | Jardin clos : ronces, fontaine sèche / massifs fleuris, fontaine qui coule |
| `room_tower_before.png` / `_after.png` | Salle de la lanterne du phare : verre brisé, nuit / lentille rallumée, faisceau sur la mer |

## 7. Interface

| Fichier | Description |
|---|---|
| `ui_star.png` | une étoile dorée en relief |
| `ui_coin.png` | une pièce de cuivre frappée d'un phare |
| `ui_frame.png` | cadre de carte de commande en bois et corde marine, centre transparent |

## Conseils

- Si un niveau ressemble trop au précédent, demande : « plus grand et plus détaillé que le niveau précédent, silhouette différente ».
- Vérifie la transparence du fond avant de livrer : ChatGPT met parfois un damier dessiné au lieu d'un vrai fond transparent.
- Dépose les fichiers dans `games/lantern-manor/assets/`. Je ferai l'intégration.

## Génération automatique (au lieu de ChatGPT à la main)

Avec une clé API OpenAI (`sk-proj-…`), le script fait toute la série d'un coup et met à jour `assets/manifest.json` :

```bash
OPENAI_API_KEY=sk-proj-... python3 tools/generate_images.py
```

Images déposées à la main : lance `python3 tools/generate_images.py --manifest` pour que le jeu les voie.
Le jeu remplace automatiquement chaque dessin provisoire par l'image du même nom.
