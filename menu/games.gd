# Registre des jeux. Pour ajouter un jeu : créer games/<dossier>/ avec sa scène,
# puis ajouter une entrée ici. Règle commune : pas d'énergie, pas de minuteur
# bloquant, pas de publicité, pas d'achat.
const GAMES := [
    {
        "title": "La Procession des Moines",
        "pitch": "De petits moines marchent droit devant eux. Donne-leur un rôle (gong, bambou, cerf-volant, tailleur…) pour les mener à la pagode.",
        "scene": "res://games/procession/procession.tscn",
        "thumb": "res://games/procession/assets/monk_gong.png",
        "color": Color(0.95, 0.55, 0.12),
    },
    {
        "title": "La Bataille des Petits Dragons",
        "pitch": "Artillerie au tour par tour : des dragons serpentins rampent, creusent et tirent avec le vent sur une île qui part en miettes.",
        "scene": "res://games/dragons/dragons.tscn",
        "thumb": "res://games/dragons/assets/head_phoenix.png",
        "color": Color(0.85, 0.3, 0.12),
    },
    {
        "title": "Le Ciel des Lanternes",
        "pitch": "Chaque soir, la couleur de ton humeur devient une lanterne. Ton ciel garde tes nuits, et des esprits attendent la bonne suite de couleurs.",
        "scene": "res://games/sky-lanterns/sky_lanterns.tscn",
        "thumb": "res://games/sky-lanterns/assets/lantern.png",
        "color": Color(0.3, 0.22, 0.6),
    },
    {
        "title": "Le Jardin des Vœux",
        "pitch": "Lâche des pièces d'or dans un jardin de temple. Le jardin s'adapte à ton humeur et change chaque jour.",
        "scene": "res://games/wish-garden/wish_garden.tscn",
        "thumb": "res://games/wish-garden/assets/sym_cat.png",
        "color": Color(0.78, 0.2, 0.15),
    },
    {
        "title": "AXIOM Zoo",
        "pitch": "Rouvre un jardin zoologique d’Asie : pandas, tigres, grues, cerisiers et pagodes.",
        "scene": "res://games/zoo/zoo.tscn",
        "thumb": "res://games/zoo/assets/animal_panda.png",
        "color": Color(0.24, 0.50, 0.27),
    },
    {
        "title": "Le Manoir des Lanternes",
        "pitch": "Fusionne des objets, restaure une maison-phare d’un village de pêcheurs d’Asie et perce le secret de ses lanternes éteintes.",
        "scene": "res://games/lantern-manor/lantern_manor.tscn",
        "thumb": "res://games/lantern-manor/assets/fete_lion.png",
        "color": Color(0.95, 0.72, 0.29),
    },
]
