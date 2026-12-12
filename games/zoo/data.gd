# Données du zoo : espèces, objets à construire, niveaux, quêtes.
# Règle commune AXIOM : pas d'énergie, pas de minuteur bloquant, pas de pub, pas d'achat.

const MAP := 28            # carte de 28 × 28 cases
const PARCEL := 7          # vendue par parcelles de 7 × 7
const START_PARCELS := [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)]
const GATE := Vector2i(10, 21)   # entrée du zoo (case de chemin fixe, bord sud)

# Thème : un jardin zoologique d'Asie, entre rizières, bambous et montagnes enneigées.
const BIOMES := {
    "jungle": {"name": "Jungle", "ground": Color(0.5, 0.66, 0.34), "dark": Color(0.32, 0.48, 0.22)},
    "bamboo": {"name": "Forêt de bambous", "ground": Color(0.42, 0.62, 0.32), "dark": Color(0.28, 0.45, 0.22)},
    "lotus": {"name": "Étang aux lotus", "ground": Color(0.45, 0.66, 0.6), "dark": Color(0.25, 0.5, 0.55)},
    "snow": {"name": "Montagne enneigée", "ground": Color(0.9, 0.93, 0.97), "dark": Color(0.64, 0.74, 0.86)},
}

# Ancienne sauvegarde (zoo « de la côte ») -> clés du jardin d'Asie.
const RENAME := {
    "savanna": "jungle", "forest": "bamboo", "wetland": "lotus", "polar": "snow",
    "enc_savanna": "enc_jungle", "enc_forest": "enc_bamboo", "enc_wetland": "enc_lotus", "enc_polar": "enc_snow",
    "zebra": "peacock", "flamingo": "crane", "penguin": "macaque", "giraffe": "elephant",
    "monkey": "gibbon", "seal": "yak", "lion": "tiger", "hippo": "buffalo", "polar_bear": "snow_leopard",
    "icecream": "bubble_tea", "snack": "dumplings", "souvenir": "lantern_shop", "cafe": "tea_house",
    "tree": "cherry_tree", "flowers": "chrysanthemums", "bench": "bamboo_bench", "lamp": "stone_lantern",
    "bush": "bonsai", "palm": "bamboo_grove", "fountain": "koi_pond", "statue": "lion_statue", "gazebo": "pagoda",
}

# space : cases d'enclos qu'occupe un animal (un enclos 4×4 = 16 cases)
const SPECIES := {
    "peacock": {"name": "Paon", "biome": "jungle", "level": 1, "cost": 300, "space": 3, "body": Color(0.12, 0.42, 0.78), "mark": Color(0.16, 0.62, 0.42), "size": 0.9},
    "crane": {"name": "Grue du Japon", "biome": "lotus", "level": 1, "cost": 250, "space": 2, "body": Color(0.97, 0.97, 0.95), "mark": Color(0.14, 0.14, 0.16), "size": 0.85},
    "red_panda": {"name": "Panda roux", "biome": "bamboo", "level": 2, "cost": 450, "space": 3, "body": Color(0.82, 0.36, 0.16), "mark": Color(0.25, 0.14, 0.1), "size": 0.7},
    "macaque": {"name": "Macaque du Japon", "biome": "snow", "level": 2, "cost": 400, "space": 2, "body": Color(0.66, 0.6, 0.55), "mark": Color(0.92, 0.5, 0.48), "size": 0.7},
    "elephant": {"name": "Éléphant d'Asie", "biome": "jungle", "level": 3, "cost": 800, "space": 5, "body": Color(0.6, 0.6, 0.64), "mark": Color(0.45, 0.45, 0.5), "size": 1.45},
    "otter": {"name": "Loutre", "biome": "lotus", "level": 3, "cost": 600, "space": 3, "body": Color(0.5, 0.34, 0.22), "mark": Color(0.85, 0.75, 0.6), "size": 0.65},
    "gibbon": {"name": "Gibbon", "biome": "bamboo", "level": 4, "cost": 900, "space": 3, "body": Color(0.3, 0.24, 0.2), "mark": Color(0.92, 0.86, 0.74), "size": 0.8},
    "yak": {"name": "Yack", "biome": "snow", "level": 5, "cost": 1000, "space": 4, "body": Color(0.32, 0.24, 0.2), "mark": Color(0.94, 0.9, 0.82), "size": 1.05},
    "tiger": {"name": "Tigre", "biome": "jungle", "level": 6, "cost": 1600, "space": 6, "body": Color(0.95, 0.56, 0.18), "mark": Color(0.14, 0.1, 0.08), "size": 1.15},
    "buffalo": {"name": "Buffle d'eau", "biome": "lotus", "level": 7, "cost": 1900, "space": 7, "body": Color(0.36, 0.36, 0.4), "mark": Color(0.85, 0.8, 0.7), "size": 1.25},
    "panda": {"name": "Panda géant", "biome": "bamboo", "level": 8, "cost": 2400, "space": 6, "body": Color(0.97, 0.97, 0.95), "mark": Color(0.1, 0.1, 0.12), "size": 1.1},
    "snow_leopard": {"name": "Panthère des neiges", "biome": "snow", "level": 9, "cost": 2800, "space": 7, "body": Color(0.9, 0.9, 0.86), "mark": Color(0.3, 0.3, 0.32), "size": 1.15},
}

# kind : enclosure | shop | deco | path
# size : empreinte en cases (carré) ; appeal : attrait apporté aux cases voisines (rayon 3)
const ITEMS := {
    "path": {"name": "Allée pavée", "kind": "path", "level": 1, "cost": 5, "size": 1, "appeal": 0},
    "enc_jungle": {"name": "Enclos jungle", "kind": "enclosure", "biome": "jungle", "level": 1, "cost": 400, "size": 4, "appeal": 0},
    "enc_lotus": {"name": "Enclos étang aux lotus", "kind": "enclosure", "biome": "lotus", "level": 1, "cost": 400, "size": 4, "appeal": 0},
    "enc_bamboo": {"name": "Enclos bambous", "kind": "enclosure", "biome": "bamboo", "level": 2, "cost": 550, "size": 4, "appeal": 0},
    "enc_snow": {"name": "Enclos montagne", "kind": "enclosure", "biome": "snow", "level": 2, "cost": 650, "size": 4, "appeal": 0},
    "bubble_tea": {"name": "Bar à thé aux perles", "kind": "shop", "level": 1, "cost": 250, "size": 1, "appeal": 1, "earn": 3, "cap": 120},
    "dumplings": {"name": "Stand de raviolis vapeur", "kind": "shop", "level": 2, "cost": 450, "size": 1, "appeal": 1, "earn": 5, "cap": 200},
    "lantern_shop": {"name": "Boutique de lanternes", "kind": "shop", "level": 4, "cost": 1100, "size": 2, "appeal": 2, "earn": 9, "cap": 400},
    "tea_house": {"name": "Maison de thé", "kind": "shop", "level": 6, "cost": 2200, "size": 2, "appeal": 3, "earn": 14, "cap": 650},
    "cherry_tree": {"name": "Cerisier en fleurs", "kind": "deco", "level": 1, "cost": 40, "size": 1, "appeal": 2},
    "chrysanthemums": {"name": "Chrysanthèmes", "kind": "deco", "level": 1, "cost": 30, "size": 1, "appeal": 2},
    "bamboo_bench": {"name": "Banc en bambou", "kind": "deco", "level": 1, "cost": 35, "size": 1, "appeal": 1},
    "stone_lantern": {"name": "Lanterne de pierre", "kind": "deco", "level": 2, "cost": 60, "size": 1, "appeal": 2},
    "bonsai": {"name": "Pin taillé", "kind": "deco", "level": 2, "cost": 50, "size": 1, "appeal": 2},
    "bamboo_grove": {"name": "Bosquet de bambous", "kind": "deco", "level": 3, "cost": 90, "size": 1, "appeal": 3},
    "koi_pond": {"name": "Bassin aux carpes koï", "kind": "deco", "level": 4, "cost": 400, "size": 2, "appeal": 8},
    "lion_statue": {"name": "Lion gardien", "kind": "deco", "level": 5, "cost": 600, "size": 1, "appeal": 7},
    "pagoda": {"name": "Pagode", "kind": "deco", "level": 7, "cost": 1500, "size": 2, "appeal": 14},
}

const CATEGORIES := [
    {"id": "enclosure", "name": "Enclos"},
    {"id": "animal", "name": "Animaux"},
    {"id": "shop", "name": "Boutiques"},
    {"id": "deco", "name": "Déco"},
    {"id": "path", "name": "Allées"},
]

# XP cumulée pour atteindre chaque niveau (index = niveau - 1)
const LEVELS := [0, 60, 180, 380, 700, 1150, 1750, 2550, 3600, 5000, 6800, 9000, 12000]

# Quêtes enchaînées : type, cible, quantité, récompenses. Le texte est dit par Mei, la gardienne.
const QUESTS := [
    {"type": "build", "target": "path", "n": 6, "coins": 100, "xp": 20, "say": "Bienvenue ! Je suis Mei. Traçons d'abord une allée pavée depuis le portail : les visiteurs ne marchent que sur les allées."},
    {"type": "build", "target": "enc_jungle", "n": 1, "coins": 150, "xp": 30, "say": "Maintenant, un enclos jungle au bord de l'allée."},
    {"type": "adopt", "target": "peacock", "n": 2, "coins": 200, "xp": 40, "say": "Touche l'enclos et accueille deux paons. Attends de voir leur roue !"},
    {"type": "feed", "target": "", "n": 1, "coins": 120, "xp": 30, "say": "Ils arrivent affamés après le voyage. Touche l'enclos et donne-leur à manger."},
    {"type": "build", "target": "bubble_tea", "n": 1, "coins": 150, "xp": 30, "say": "Les visiteurs ont soif : un bar à thé aux perles le long de l'allée, et ramasse les pièces qu'il gagne."},
    {"type": "collect", "target": "", "n": 60, "coins": 100, "xp": 30, "say": "Touche les boutiques pour récolter leurs pièces."},
    {"type": "build", "target": "deco", "n": 5, "coins": 150, "xp": 40, "say": "Un zoo d'ici, c'est d'abord un jardin. Pose cinq décorations : cerisiers, lanternes… l'attrait fait venir du monde."},
    {"type": "build", "target": "enc_lotus", "n": 1, "coins": 200, "xp": 40, "say": "Un étang aux lotus pour les grues du Japon !"},
    {"type": "adopt", "target": "crane", "n": 3, "coins": 250, "xp": 50, "say": "Trois grues : on dit qu'elles portent bonheur et vivent mille ans."},
    {"type": "baby", "target": "", "n": 1, "coins": 300, "xp": 60, "say": "Deux animaux de la même espèce, heureux et bien nourris, finissent par avoir un petit. Essaie !"},
    {"type": "level", "target": "", "n": 3, "coins": 300, "xp": 0, "say": "Continue à construire et à soigner : atteins le niveau 3."},
    {"type": "build", "target": "enc_bamboo", "n": 1, "coins": 300, "xp": 60, "say": "La forêt de bambous accueillera les pandas roux."},
    {"type": "adopt", "target": "red_panda", "n": 2, "coins": 350, "xp": 60, "say": "Deux pandas roux, s'il te plaît !"},
    {"type": "expand", "target": "", "n": 1, "coins": 400, "xp": 60, "say": "On manque de place : achète une nouvelle parcelle (bouton Agrandir)."},
    {"type": "build", "target": "enc_snow", "n": 1, "coins": 400, "xp": 70, "say": "Un coin de montagne enneigée, avec une source chaude pour les macaques."},
    {"type": "adopt", "target": "macaque", "n": 4, "coins": 450, "xp": 70, "say": "Quatre macaques du Japon : ils adorent se baigner dans l'eau chaude quand il neige."},
    {"type": "species", "target": "", "n": 6, "coins": 600, "xp": 90, "say": "Les visiteurs adorent la variété : six espèces différentes."},
    {"type": "rating", "target": "", "n": 3, "coins": 600, "xp": 90, "say": "Vise trois étoiles de note : animaux heureux, jardin soigné, boutiques."},
    {"type": "adopt", "target": "tiger", "n": 2, "coins": 900, "xp": 120, "say": "Le seigneur de la jungle : deux tigres."},
    {"type": "build", "target": "koi_pond", "n": 1, "coins": 700, "xp": 100, "say": "Un bassin aux carpes koï sur la grande place !"},
    {"type": "species", "target": "", "n": 9, "coins": 1200, "xp": 150, "say": "Neuf espèces : on parle du jardin jusqu'en ville."},
    {"type": "adopt", "target": "panda", "n": 2, "coins": 1500, "xp": 200, "say": "Les pandas géants arrivent des montagnes. Prépare la forêt de bambous !"},
    {"type": "rating", "target": "", "n": 5, "coins": 2500, "xp": 300, "say": "Le jardin parfait : cinq étoiles."},
    {"type": "species", "target": "", "n": 12, "coins": 5000, "xp": 500, "say": "Les douze espèces ! Tu as bâti le plus beau jardin zoologique de la vallée."},
]


# Le petit mot qui rend chaque espèce attachante (album et fiche d'enclos).
const FACTS := {
    "peacock": "Seul le paon mâle fait la roue : plus de cent plumes ornées d'un « œil ».",
    "crane": "Au Japon, la grue est le symbole d'une longue vie : on en plie mille en papier pour faire un vœu.",
    "red_panda": "Le panda roux s'enroule dans sa queue touffue pour dormir au chaud.",
    "macaque": "Les macaques du Japon se réchauffent l'hiver dans les sources chaudes.",
    "elephant": "L'éléphant d'Asie a des oreilles plus petites que son cousin d'Afrique.",
    "otter": "Les loutres se tiennent par la main pour ne pas dériver en dormant.",
    "gibbon": "Le gibbon chante en duo avec son compagnon chaque matin.",
    "yak": "Le yack vit à plus de quatre mille mètres et adore la neige.",
    "tiger": "Aucun tigre n'a les mêmes rayures : c'est sa carte d'identité.",
    "buffalo": "Le buffle d'eau aide depuis des siècles à labourer les rizières.",
    "panda": "Le panda géant mange du bambou jusqu'à quatorze heures par jour.",
    "snow_leopard": "La panthère des neiges s'enroule le nez dans sa longue queue pour dormir.",
}

const NAMES := ["Mochi", "Sakura", "Bao", "Kiku", "Hana", "Tofu", "Yuzu", "Ping", "Pong", "Momo",
    "Kumo", "Lin", "Taro", "Suki", "Daifuku", "Hoshi", "Jin", "Matcha", "Bambou", "Lotus",
    "Ryu", "Nori", "Mei-Mei", "Azuki", "Lychee", "Kenji", "Plume", "Sesame", "Tenzin", "Yuki"]

# Histoire : Mei raconte la renaissance du jardin zoologique de son grand-père, au début de certaines quêtes.
const STORY := {
    0: ["Le jardin aux lanternes", "Ce vallon, c'était le jardin zoologique de mon grand-père. Fermé depuis vingt ans, avalé par les bambous. Le village voulait le vendre… Je t'ai écrit parce que tu es la seule personne assez folle pour m'aider à le rouvrir."],
    7: ["Les premiers visiteurs", "Des familles reviennent ! Une vieille dame m'a dit qu'elle venait ici enfant, pour la fête des lanternes. Elle a pleuré devant les paons. On ne fait pas qu'un zoo : on rend un souvenir à toute la vallée."],
    13: ["La lettre du conseil", "Le conseil du village a écrit : si le jardin atteint trois étoiles, il nous cède le terrain pour de bon. Il nous faut plus de place, plus d'espèces, et des visiteurs heureux."],
    18: ["Le jardin est sauvé", "Trois étoiles ! Le terrain est à nous. Grand-père aurait allumé toutes les lanternes. Maintenant… si on faisait de ce vallon le plus beau jardin du pays ?"],
    23: ["Le rêve de grand-père", "Dans son carnet, grand-père avait dessiné un jardin avec douze espèces et une pagode au bord de l'étang. On y est presque. Allons au bout."],
}

const STORY_END := ["Le plus beau jardin de la vallée", "Les douze espèces, cinq étoiles, des milliers de visiteurs sous les cerisiers. Grand-père avait raison de croire en ce vallon. Merci. Le jardin est à toi : continue de l'agrandir, de l'embellir — les défis de Mei t'attendent."]

# Défis sans fin après l'histoire : types à compteur, la quantité grandit à chaque tour.
const CHALLENGES := [
    {"type": "collect", "n": 300, "say": "Défi : récolte %d pièces dans les boutiques."},
    {"type": "feed", "n": 6, "say": "Défi : nourris les enclos %d fois."},
    {"type": "baby", "n": 2, "say": "Défi : %d naissances au zoo."},
]
