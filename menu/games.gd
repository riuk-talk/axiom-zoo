# Registre des jeux. Pour ajouter un jeu : créer games/<dossier>/ avec sa scène,
# puis ajouter une entrée ici. Règle commune : pas d'énergie, pas de minuteur
# bloquant, pas de publicité, pas d'achat.
const GAMES := [
    {
        "title": "Le Jardin des Vœux",
        "pitch": "Lâche des pièces d'or dans un jardin de temple. Le jardin s'adapte à ton humeur et change chaque jour.",
        "scene": "res://games/wish-garden/wish_garden.tscn",
        "color": Color(0.78, 0.2, 0.15),
    },
    {
        "title": "AXIOM Zoo",
        "pitch": "Construis ton zoo, accueille des animaux, attire les visiteurs.",
        "scene": "res://games/zoo/zoo.tscn",
        "color": Color(0.24, 0.50, 0.27),
    },
    {
        "title": "Le Manoir des Lanternes",
        "pitch": "Fusionne des objets, restaure six ailes d’un manoir-phare et perce le secret de ses lanternes éteintes.",
        "scene": "res://games/lantern-manor/lantern_manor.tscn",
        "color": Color(0.95, 0.72, 0.29),
    },
]
