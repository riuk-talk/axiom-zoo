# Données du zoo : espèces, objets à construire, niveaux, quêtes.
# Règle commune AXIOM : pas d'énergie, pas de minuteur bloquant, pas de pub, pas d'achat.

const MAP := 28            # carte de 28 × 28 cases
const PARCEL := 7          # vendue par parcelles de 7 × 7
const START_PARCELS := [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)]
const GATE := Vector2i(10, 21)   # entrée du zoo (case de chemin fixe, bord sud)

const BIOMES := {
    "savanna": {"name": "Savane", "ground": Color(0.86, 0.74, 0.42), "dark": Color(0.68, 0.55, 0.28)},
    "forest": {"name": "Forêt de bambous", "ground": Color(0.42, 0.62, 0.32), "dark": Color(0.28, 0.45, 0.22)},
    "wetland": {"name": "Marais", "ground": Color(0.45, 0.66, 0.6), "dark": Color(0.25, 0.5, 0.55)},
    "polar": {"name": "Banquise", "ground": Color(0.88, 0.94, 0.98), "dark": Color(0.62, 0.78, 0.9)},
}

# space : cases d'enclos qu'occupe un animal (un enclos 4×4 = 16 cases)
const SPECIES := {
    "zebra": {"name": "Zèbre", "biome": "savanna", "level": 1, "cost": 300, "space": 4, "body": Color(0.96, 0.96, 0.94), "mark": Color(0.12, 0.12, 0.14), "size": 1.0},
    "flamingo": {"name": "Flamant rose", "biome": "wetland", "level": 1, "cost": 250, "space": 2, "body": Color(0.98, 0.56, 0.66), "mark": Color(0.2, 0.15, 0.15), "size": 0.8},
    "red_panda": {"name": "Panda roux", "biome": "forest", "level": 2, "cost": 450, "space": 3, "body": Color(0.82, 0.36, 0.16), "mark": Color(0.25, 0.14, 0.1), "size": 0.7},
    "penguin": {"name": "Manchot", "biome": "polar", "level": 2, "cost": 400, "space": 2, "body": Color(0.14, 0.16, 0.2), "mark": Color(0.98, 0.98, 0.98), "size": 0.65},
    "giraffe": {"name": "Girafe", "biome": "savanna", "level": 3, "cost": 800, "space": 5, "body": Color(0.95, 0.75, 0.35), "mark": Color(0.55, 0.32, 0.12), "size": 1.5},
    "otter": {"name": "Loutre", "biome": "wetland", "level": 3, "cost": 600, "space": 3, "body": Color(0.5, 0.34, 0.22), "mark": Color(0.85, 0.75, 0.6), "size": 0.65},
    "monkey": {"name": "Singe", "biome": "forest", "level": 4, "cost": 900, "space": 3, "body": Color(0.55, 0.38, 0.24), "mark": Color(0.95, 0.82, 0.66), "size": 0.8},
    "seal": {"name": "Phoque", "biome": "polar", "level": 5, "cost": 1000, "space": 4, "body": Color(0.6, 0.64, 0.68), "mark": Color(0.35, 0.38, 0.42), "size": 0.9},
    "lion": {"name": "Lion", "biome": "savanna", "level": 6, "cost": 1600, "space": 6, "body": Color(0.9, 0.68, 0.32), "mark": Color(0.6, 0.32, 0.12), "size": 1.1},
    "hippo": {"name": "Hippopotame", "biome": "wetland", "level": 7, "cost": 1900, "space": 7, "body": Color(0.6, 0.52, 0.6), "mark": Color(0.85, 0.6, 0.62), "size": 1.3},
    "panda": {"name": "Panda géant", "biome": "forest", "level": 8, "cost": 2400, "space": 6, "body": Color(0.97, 0.97, 0.95), "mark": Color(0.1, 0.1, 0.12), "size": 1.1},
    "polar_bear": {"name": "Ours polaire", "biome": "polar", "level": 9, "cost": 2800, "space": 7, "body": Color(0.97, 0.96, 0.9), "mark": Color(0.2, 0.2, 0.22), "size": 1.3},
}

# kind : enclosure | shop | deco | path
# size : empreinte en cases (carré) ; appeal : attrait apporté aux cases voisines (rayon 3)
const ITEMS := {
    "path": {"name": "Allée", "kind": "path", "level": 1, "cost": 5, "size": 1, "appeal": 0},
    "enc_savanna": {"name": "Enclos savane", "kind": "enclosure", "biome": "savanna", "level": 1, "cost": 400, "size": 4, "appeal": 0},
    "enc_wetland": {"name": "Enclos marais", "kind": "enclosure", "biome": "wetland", "level": 1, "cost": 400, "size": 4, "appeal": 0},
    "enc_forest": {"name": "Enclos bambous", "kind": "enclosure", "biome": "forest", "level": 2, "cost": 550, "size": 4, "appeal": 0},
    "enc_polar": {"name": "Enclos banquise", "kind": "enclosure", "biome": "polar", "level": 2, "cost": 650, "size": 4, "appeal": 0},
    "icecream": {"name": "Glacier", "kind": "shop", "level": 1, "cost": 250, "size": 1, "appeal": 1, "earn": 3, "cap": 120},
    "snack": {"name": "Kiosque à crêpes", "kind": "shop", "level": 2, "cost": 450, "size": 1, "appeal": 1, "earn": 5, "cap": 200},
    "souvenir": {"name": "Boutique souvenirs", "kind": "shop", "level": 4, "cost": 1100, "size": 2, "appeal": 2, "earn": 9, "cap": 400},
    "cafe": {"name": "Café terrasse", "kind": "shop", "level": 6, "cost": 2200, "size": 2, "appeal": 3, "earn": 14, "cap": 650},
    "tree": {"name": "Chêne", "kind": "deco", "level": 1, "cost": 40, "size": 1, "appeal": 2},
    "flowers": {"name": "Massif de fleurs", "kind": "deco", "level": 1, "cost": 30, "size": 1, "appeal": 2},
    "bench": {"name": "Banc", "kind": "deco", "level": 1, "cost": 35, "size": 1, "appeal": 1},
    "lamp": {"name": "Lampadaire", "kind": "deco", "level": 2, "cost": 60, "size": 1, "appeal": 2},
    "bush": {"name": "Buisson taillé", "kind": "deco", "level": 2, "cost": 50, "size": 1, "appeal": 2},
    "palm": {"name": "Palmier", "kind": "deco", "level": 3, "cost": 90, "size": 1, "appeal": 3},
    "fountain": {"name": "Fontaine", "kind": "deco", "level": 4, "cost": 400, "size": 2, "appeal": 8},
    "statue": {"name": "Statue d'éléphant", "kind": "deco", "level": 5, "cost": 600, "size": 1, "appeal": 7},
    "gazebo": {"name": "Kiosque à musique", "kind": "deco", "level": 7, "cost": 1500, "size": 2, "appeal": 14},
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

# Quêtes enchaînées : type, cible, quantité, récompenses. Le texte est dit par Nina, la soigneuse.
const QUESTS := [
    {"type": "build", "target": "path", "n": 6, "coins": 100, "xp": 20, "say": "Bienvenue ! Je suis Nina. Traçons d'abord une allée depuis l'entrée : les visiteurs ne marchent que sur les allées."},
    {"type": "build", "target": "enc_savanna", "n": 1, "coins": 150, "xp": 30, "say": "Maintenant, un enclos savane au bord de l'allée."},
    {"type": "adopt", "target": "zebra", "n": 2, "coins": 200, "xp": 40, "say": "Touche l'enclos et accueille deux zèbres."},
    {"type": "feed", "target": "", "n": 1, "coins": 120, "xp": 30, "say": "Ils arrivent affamés après le voyage. Touche l'enclos et donne-leur à manger."},
    {"type": "build", "target": "icecream", "n": 1, "coins": 150, "xp": 30, "say": "Les visiteurs ont chaud : un glacier le long de l'allée, et ramasse les pièces qu'il gagne."},
    {"type": "collect", "target": "", "n": 60, "coins": 100, "xp": 30, "say": "Touche les boutiques pour récolter leurs pièces."},
    {"type": "build", "target": "deco", "n": 5, "coins": 150, "xp": 40, "say": "Un zoo, c'est aussi un jardin. Pose cinq décorations : l'attrait fait venir du monde."},
    {"type": "build", "target": "enc_wetland", "n": 1, "coins": 200, "xp": 40, "say": "Un marais pour les flamants roses !"},
    {"type": "adopt", "target": "flamingo", "n": 3, "coins": 250, "xp": 50, "say": "Trois flamants : ils aiment être en groupe."},
    {"type": "baby", "target": "", "n": 1, "coins": 300, "xp": 60, "say": "Deux animaux de la même espèce, heureux et bien nourris, finissent par avoir un petit. Essaie !"},
    {"type": "level", "target": "", "n": 3, "coins": 300, "xp": 0, "say": "Continue à construire et à soigner : atteins le niveau 3."},
    {"type": "build", "target": "enc_forest", "n": 1, "coins": 300, "xp": 60, "say": "La forêt de bambous accueillera les pandas roux."},
    {"type": "adopt", "target": "red_panda", "n": 2, "coins": 350, "xp": 60, "say": "Deux pandas roux, s'il te plaît !"},
    {"type": "expand", "target": "", "n": 1, "coins": 400, "xp": 60, "say": "On manque de place : achète une nouvelle parcelle (bouton Agrandir)."},
    {"type": "build", "target": "enc_polar", "n": 1, "coins": 400, "xp": 70, "say": "Une banquise pour les manchots."},
    {"type": "adopt", "target": "penguin", "n": 4, "coins": 450, "xp": 70, "say": "Quatre manchots, une vraie colonie !"},
    {"type": "species", "target": "", "n": 6, "coins": 600, "xp": 90, "say": "Les visiteurs adorent la variété : six espèces différentes."},
    {"type": "rating", "target": "", "n": 3, "coins": 600, "xp": 90, "say": "Vise trois étoiles de note : animaux heureux, décor soigné, boutiques."},
    {"type": "adopt", "target": "lion", "n": 2, "coins": 900, "xp": 120, "say": "Le roi de la savane : deux lions."},
    {"type": "build", "target": "fountain", "n": 1, "coins": 700, "xp": 100, "say": "Une fontaine sur la grande place !"},
    {"type": "species", "target": "", "n": 9, "coins": 1200, "xp": 150, "say": "Neuf espèces : le zoo devient célèbre."},
    {"type": "adopt", "target": "panda", "n": 2, "coins": 1500, "xp": 200, "say": "Les pandas géants arrivent de loin. Prépare la forêt !"},
    {"type": "rating", "target": "", "n": 5, "coins": 2500, "xp": 300, "say": "Le zoo parfait : cinq étoiles."},
    {"type": "species", "target": "", "n": 12, "coins": 5000, "xp": 500, "say": "Les douze espèces ! Tu as construit le plus beau zoo de la côte."},
]


# Le petit mot qui rend chaque espèce attachante (album et fiche d'enclos).
const FACTS := {
    "zebra": "Chaque zèbre a des rayures uniques, comme une empreinte digitale.",
    "flamingo": "Le flamant est rose grâce aux petites crevettes qu'il mange.",
    "red_panda": "Le panda roux s'enroule dans sa queue touffue pour dormir au chaud.",
    "penguin": "Le manchot offre un joli caillou à celle qu'il veut épouser.",
    "giraffe": "La langue de la girafe mesure presque un demi-mètre.",
    "otter": "Les loutres se tiennent par la main pour ne pas dériver en dormant.",
    "monkey": "Les singes s'épouillent pour se dire « je t'aime bien ».",
    "seal": "Le phoque peut retenir son souffle plus de vingt minutes.",
    "lion": "Le rugissement du lion s'entend à huit kilomètres.",
    "hippo": "L'hippopotame ne sait pas nager : il marche au fond de l'eau.",
    "panda": "Le panda géant mange du bambou jusqu'à quatorze heures par jour.",
    "polar_bear": "Sous sa fourrure blanche, l'ours polaire a la peau noire.",
}

const NAMES := ["Zita", "Pompon", "Caramel", "Noisette", "Biscotte", "Léon", "Mimosa", "Tic", "Tac", "Praline",
    "Gaston", "Luna", "Filou", "Perle", "Chouquette", "Ziggy", "Olga", "Pistache", "Bambou", "Câline",
    "Hector", "Nougat", "Sacha", "Myrtille", "Bonbon", "Ernest", "Plume", "Réglisse", "Igor", "Clémentine"]

# Histoire : Nina raconte la renaissance du vieux zoo de la côte, au début de certaines quêtes.
const STORY := {
    0: ["Le vieux zoo de la côte", "Ce terrain, c'était le zoo de mon grand-père. Fermé depuis vingt ans, envahi par la forêt. La mairie voulait le vendre… Je t'ai écrit parce que tu es la seule personne assez folle pour m'aider à le rouvrir."],
    7: ["Les premiers visiteurs", "Des familles reviennent ! Une dame m'a dit qu'elle venait ici enfant. Elle a pleuré devant les zèbres. On ne fait pas qu'un zoo : on rend un souvenir à toute la côte."],
    13: ["La lettre de la mairie", "La mairie a écrit : si le zoo atteint trois étoiles, elle nous cède le terrain pour de bon. Il nous faut plus de place, plus d'espèces, et des visiteurs heureux."],
    18: ["Le zoo est sauvé", "Trois étoiles ! Le terrain est à nous. Grand-père aurait adoré voir ça. Maintenant… si on faisait du zoo de la côte le plus beau du pays ?"],
    23: ["Le rêve de grand-père", "Dans son carnet, grand-père avait dessiné un zoo avec douze espèces et un kiosque à musique. On y est presque. Allons au bout."],
}

const STORY_END := ["Le plus beau zoo de la côte", "Les douze espèces, cinq étoiles, des milliers de visiteurs. Grand-père avait raison de croire en ce terrain. Merci. Le zoo est à toi : continue de l'agrandir, de l'embellir — les défis de Nina t'attendent."]

# Défis sans fin après l'histoire : types à compteur, la quantité grandit à chaque tour.
const CHALLENGES := [
    {"type": "collect", "n": 300, "say": "Défi : récolte %d pièces dans les boutiques."},
    {"type": "feed", "n": 6, "say": "Défi : nourris les enclos %d fois."},
    {"type": "baby", "n": 2, "say": "Défi : %d naissances au zoo."},
]
