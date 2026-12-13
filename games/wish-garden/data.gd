# Données du Jardin des Vœux : éléments du jardin, coupes, esprits du jour, météo, saisons, défis.
# Règle commune AXIOM : pas d'énergie, pas de minuteur bloquant, pas de publicité, pas d'achat.

const START_COINS := 120
const GIFT := 40            # le chat porte-bonheur redonne des pièces quand la bourse est vide
const COLS := 6
const ROWS := 7

# Éléments plantables. bounce : rebond ; r : rayon ; unlock : pièces gagnées au total pour le débloquer.
const ELEMENTS := {
    "stone": {"name": "Galet de jade", "cost": 0, "unlock": 0, "r": 13.0, "bounce": 0.45,
        "say": "Un galet poli. Les pièces y rebondissent sagement."},
    "bell": {"name": "Clochette", "cost": 25, "unlock": 0, "r": 14.0, "bounce": 0.55,
        "say": "Chaque tintement ajoute un rebond au combo."},
    "lantern": {"name": "Lanterne", "cost": 40, "unlock": 150, "r": 15.0, "bounce": 0.4,
        "say": "Touchée par une pièce, elle s'allume et donne une pièce."},
    "bamboo": {"name": "Bambou", "cost": 30, "unlock": 300, "r": 9.0, "bounce": 0.35, "tall": true,
        "say": "Haut et fin : il dévie les pièces vers les côtés."},
    "lotus": {"name": "Lotus", "cost": 35, "unlock": 600, "r": 18.0, "bounce": 0.12,
        "say": "Doux comme un coussin : les pièces y ralentissent."},
    "koi": {"name": "Koï", "cost": 80, "unlock": 1000, "r": 16.0, "bounce": 0.85, "moves": true,
        "say": "Il nage de gauche à droite et renvoie les pièces avec force."},
    "gong": {"name": "Petit gong", "cost": 120, "unlock": 2000, "r": 17.0, "bounce": 0.6,
        "say": "Dix coups de gong et une pluie d'or tombe du ciel."},
}
const PLANT_ORDER := ["stone", "bell", "lantern", "bamboo", "lotus", "koi", "gong"]

# Coupes du bas, de gauche à droite. Le symbole tombe dans les rouleaux de la machine à vœux.
const CUPS := [
    {"sym": "lantern", "name": "Lanterne", "pay": 1},
    {"sym": "koi", "name": "Koï", "pay": 2},
    {"sym": "cat", "name": "Chat d'or", "pay": 6},
    {"sym": "ingot", "name": "Lingot", "pay": 2},
    {"sym": "jade", "name": "Jade", "pay": 1},
]
# Trois symboles identiques dans les rouleaux : un vœu exaucé.
const WISHES := {
    "lantern": {"text": "Vœu de lumière : toutes les lanternes donnent double", "coins": 30},
    "koi": {"text": "Vœu de l'eau : les koïs nagent plus vite", "coins": 40},
    "cat": {"text": "Le chat d'or exauce ton vœu : pluie d'or !", "coins": 0, "rain": 25},
    "ingot": {"text": "Vœu de fortune : un lingot de pièces", "coins": 80},
    "jade": {"text": "Vœu de jade : une statuette pour l'album", "coins": 30, "jade": true},
}

# Statuettes de jade à collectionner (tombent parfois dans la coupe de jade).
const JADE := ["Grue", "Tortue", "Renard", "Tigre", "Lapin", "Dragon", "Carpe", "Grenouille",
    "Panda", "Phénix", "Singe", "Chat"]

# L'esprit du jour change une règle. Tiré d'après la date : le même toute la journée.
const SPIRITS := [
    {"id": "fox", "name": "le Renard", "rule": "les clochettes rapportent une pièce"},
    {"id": "crane", "name": "la Grue", "rule": "les pièces planent : la pesanteur est plus douce"},
    {"id": "tanuki", "name": "le Tanuki", "rule": "une lanterne touchée peut dédoubler la pièce"},
    {"id": "turtle", "name": "la Tortue", "rule": "la coupe du chat paie double"},
    {"id": "dragon", "name": "le Dragon", "rule": "les rebonds sont plus vifs"},
    {"id": "rabbit", "name": "le Lapin", "rule": "chaque combo de 8 rebonds rapporte 5 pièces"},
]
const WEATHERS := [
    {"id": "clear", "name": "nuit claire"},
    {"id": "rain", "name": "pluie fine"},
    {"id": "snow", "name": "neige"},
    {"id": "fireflies", "name": "lucioles"},
    {"id": "mist", "name": "brume"},
    {"id": "wind", "name": "vent d'est"},
]
# Saison d'après la semaine de l'année.
const SEASONS := [
    {"id": "spring", "name": "Printemps des cerisiers", "sky": Color(0.16, 0.12, 0.26), "leaf": Color(1.0, 0.72, 0.82)},
    {"id": "summer", "name": "Été des lucioles", "sky": Color(0.06, 0.12, 0.22), "leaf": Color(0.6, 0.9, 0.5)},
    {"id": "autumn", "name": "Automne des érables", "sky": Color(0.18, 0.09, 0.12), "leaf": Color(0.95, 0.45, 0.2)},
    {"id": "winter", "name": "Hiver de neige", "sky": Color(0.08, 0.1, 0.18), "leaf": Color(0.92, 0.96, 1.0)},
]

# Défis proposés quand tu as l'air en forme. %d = cible.
const CHALLENGES := [
    {"type": "cup", "cup": 2, "n": 3, "drops": 25, "say": "Fais tomber %d pièces dans la coupe du chat en 25 lancers."},
    {"type": "combo", "n": 9, "drops": 15, "say": "Une seule pièce qui fait %d rebonds, en 15 lancers."},
    {"type": "bells", "n": 12, "drops": 20, "say": "Fais tinter les clochettes %d fois en 20 lancers."},
    {"type": "wish", "n": 1, "drops": 30, "say": "Exauce %d vœu (trois symboles pareils) en 30 lancers."},
    {"type": "cup", "cup": 0, "n": 4, "drops": 20, "say": "%d pièces dans la coupe de gauche en 20 lancers."},
    {"type": "cup", "cup": 4, "n": 4, "drops": 20, "say": "%d pièces dans la coupe de droite en 20 lancers."},
]

const MODES := {
    "calm": {"name": "Calme", "say": "Mode calme : touche ou laisse ton doigt posé, le jardin s'occupe du reste."},
    "normal": {"name": "Jardinier", "say": "Mode jardinier : plante et déplace les éléments pour guider les pièces."},
    "challenge": {"name": "Défi", "say": "Mode défi : un objectif court, une belle récompense."},
}
