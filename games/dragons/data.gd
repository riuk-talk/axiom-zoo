extends RefCounted
# Données de « La Bataille des Petits Dragons » : armes, clans, noms, répliques, décors.

const WEAPONS := [
    {"id": "rocket", "name": "Pétard-fusée", "desc": "Part en ligne, sensible au vent, explose au contact.",
        "ammo": -1, "aim": "drag", "speed": 950.0, "grav": 1.0, "wind": 1.0, "r": 42.0, "dmg": 45, "push": 380.0},
    {"id": "mochi", "name": "Mochi rebondissant", "desc": "Rebondit partout, explose après 3 secondes.",
        "ammo": -1, "aim": "drag", "speed": 720.0, "grav": 1.0, "wind": 0.25, "fuse": 3.0, "bounce": 0.55, "r": 46.0, "dmg": 48, "push": 360.0},
    {"id": "shuriken", "name": "Shuriken", "desc": "Très rapide, presque droit. Petits dégâts, aucune pitié.",
        "ammo": -1, "aim": "angle", "speed": 1300.0, "grav": 0.25, "wind": 0.0, "r": 16.0, "dmg": 26, "push": 240.0},
    {"id": "lantern", "name": "Lanterne incendiaire", "desc": "Flotte lentement et suit le vent. Grosse explosion.",
        "ammo": 2, "aim": "drag", "speed": 430.0, "grav": 0.22, "wind": 2.6, "r": 58.0, "dmg": 44, "push": 320.0},
    {"id": "dimsum", "name": "Panier de dim sum géant", "desc": "Lourd, rebondit peu, explose après 4 secondes. Énorme.",
        "ammo": 1, "aim": "drag", "speed": 560.0, "grav": 1.15, "wind": 0.1, "fuse": 4.0, "bounce": 0.3, "r": 92.0, "dmg": 72, "push": 520.0},
    {"id": "kites", "name": "Pluie de cerfs-volants", "desc": "Touche un endroit : quatre cerfs-volants piégés tombent du ciel.",
        "ammo": 1, "aim": "target", "r": 34.0, "dmg": 26, "push": 260.0},
    {"id": "gong", "name": "Gong du tonnerre", "desc": "Onde de choc autour de toi : tout le monde vole.",
        "ammo": 2, "aim": "none", "r": 125.0, "dmg": 14, "push": 540.0},
    {"id": "tail", "name": "Coup de queue", "desc": "Fouette le dragon juste devant toi. Idéal pour pousser à l'eau.",
        "ammo": -1, "aim": "none", "r": 48.0, "dmg": 30, "push": 470.0},
    {"id": "fire", "name": "Souffle de feu", "desc": "Creuse un tunnel dans la direction visée et t'y fait ramper.",
        "ammo": 3, "aim": "angle", "r": 15.0},
    {"id": "glider", "name": "Planeur de papier", "desc": "Plane dans la direction visée pour changer de place.",
        "ammo": 2, "aim": "angle"},
    {"id": "skip", "name": "Passer son tour", "desc": "Tu fais la sieste. Personne ne te juge.", "ammo": -1, "aim": "none"},
]

const TEAMS := [
    {"id": "phoenix", "name": "Clan du Phénix", "c": Color(0.92, 0.26, 0.2), "belly": Color(1.0, 0.78, 0.38)},
    {"id": "lotus", "name": "Clan du Lotus", "c": Color(0.22, 0.72, 0.5), "belly": Color(0.86, 1.0, 0.7)},
    {"id": "moon", "name": "Clan de la Lune", "c": Color(0.36, 0.48, 0.95), "belly": Color(0.85, 0.9, 1.0)},
    {"id": "tea", "name": "Clan du Thé", "c": Color(0.85, 0.66, 0.2), "belly": Color(1.0, 0.95, 0.7)},
]

const NAMES := ["Petit Wonton", "Général Nouille", "Maître Dim Sum", "Bao Bao", "Sergent Ramen",
    "Capitaine Gyoza", "Tante Wasabi", "Moustache Folle", "Ravioli Furieux", "Lieutenant Soja",
    "Mamie Tofu", "Docteur Litchi", "Petit Mochi", "Amiral Nem", "Baron Sésame", "Colonel Udon",
    "Nouille Molle", "Cousin Kimchi", "Grand Oncle Thé", "Princesse Pho"]

const HURT := ["Aïïïe !", "Pas les moustaches !", "Ma queue ! Ma belle queue !", "C'était mon écaille préférée !",
    "Je le dirai à ma mère !", "Ça pique !", "Hé, j'étais en pause !", "Tu vas voir !", "Oh, la vache !",
    "Ouille ouille ouille.", "Rends-moi mes cornes !", "Oups."]
const DEATH := ["Je reviendrai… en nouille.", "Dites à ma théière que je l'aimais.", "Adieu, monde cruel !",
    "Pas comme ça…", "Je m'envole !", "C'était un honneur.", "Mes ancêtres m'appellent… pour le dîner."]
const DROWN := ["Glou glou…", "Je ne sais pas nager !", "Au moins, c'est de l'eau chaude.", "Bulles !"]
const START := ["À moi !", "Regardez-moi bien.", "Je vise avec mes moustaches.", "Pour le clan !",
    "Attention les écailles !", "Sieste annulée.", "J'ai un plan. Enfin presque."]
const MISS := ["Fait exprès.", "Le vent ! C'est le vent !", "Échauffement.", "Bon…"]

const THEMES := [
    {"id": "rice", "name": "Rizières en terrasses", "grass": Color(0.42, 0.78, 0.3), "e1": Color(0.42, 0.27, 0.15), "e2": Color(0.62, 0.44, 0.26),
        "rock": Color(0.52, 0.5, 0.48), "sky1": Color(0.38, 0.62, 0.92), "sky2": Color(0.95, 0.85, 0.7), "steps": true, "water": Color(0.2, 0.5, 0.7)},
    {"id": "cherry", "name": "Cerisiers en fleurs", "grass": Color(1.0, 0.68, 0.8), "e1": Color(0.38, 0.24, 0.2), "e2": Color(0.55, 0.36, 0.3),
        "rock": Color(0.6, 0.55, 0.58), "sky1": Color(0.55, 0.6, 0.95), "sky2": Color(1.0, 0.82, 0.86), "steps": false, "water": Color(0.3, 0.45, 0.75)},
    {"id": "autumn", "name": "Falaises d'automne", "grass": Color(0.96, 0.5, 0.18), "e1": Color(0.36, 0.2, 0.14), "e2": Color(0.55, 0.3, 0.18),
        "rock": Color(0.45, 0.42, 0.4), "sky1": Color(0.45, 0.35, 0.6), "sky2": Color(1.0, 0.68, 0.42), "steps": false, "water": Color(0.22, 0.35, 0.5)},
    {"id": "snow", "name": "Monts enneigés", "grass": Color(0.95, 0.97, 1.0), "e1": Color(0.34, 0.38, 0.48), "e2": Color(0.5, 0.55, 0.65),
        "rock": Color(0.7, 0.74, 0.8), "sky1": Color(0.3, 0.42, 0.7), "sky2": Color(0.85, 0.9, 1.0), "steps": false, "water": Color(0.25, 0.45, 0.65)},
    {"id": "jade", "name": "Temple de jade", "grass": Color(0.35, 0.85, 0.65), "e1": Color(0.2, 0.34, 0.3), "e2": Color(0.32, 0.5, 0.42),
        "rock": Color(0.8, 0.72, 0.45), "sky1": Color(0.12, 0.15, 0.35), "sky2": Color(0.55, 0.4, 0.6), "steps": false, "water": Color(0.15, 0.3, 0.45)},
]

const MODES := [
    {"id": "easy", "name": "Contre l'ordinateur — Novice", "ai": 0},
    {"id": "mid", "name": "Contre l'ordinateur — Guerrier", "ai": 1},
    {"id": "hard", "name": "Contre l'ordinateur — Maître", "ai": 2},
    {"id": "duo", "name": "À deux sur ce téléphone", "ai": -1},
]
