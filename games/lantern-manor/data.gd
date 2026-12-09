# Contenu du Manoir des Lanternes : familles d'objets, personnages, histoire.
# Repris tel quel du prototype web (index.html).

const COLS := 7
const ROWS := 8
const N := COLS * ROWS
const MAX := 8

const CHAINS := ["tool", "garden", "light"]
const CH := {
    "tool": {"name": "Atelier", "hue": "#d08f4e", "ink": "#5a3415", "hi": "#f3c48f"},
    "garden": {"name": "Jardin", "hue": "#78b884", "ink": "#1f4a2b", "hi": "#c9f0cf"},
    "light": {"name": "Lumière", "hue": "#f2c14e", "ink": "#6b4300", "hi": "#fff1b8"},
}
const NAMES := {
    "tool": ["Clou rouillé", "Boîte de clous", "Marteau", "Scie", "Boîte à outils", "Établi", "Coffre d’artisan", "Coffre doré"],
    "garden": ["Graine", "Pousse", "Lavande", "Hortensias", "Jardinière", "Rosier", "Fontaine fleurie", "Serre"],
    "light": ["Allumette", "Bougie", "Bougeoir", "Lampe à huile", "Lanterne", "Chandelier", "Lustre", "Lentille du phare"],
}
const PEOPLE := {
    "yann": {"n": "Yann", "c": "#3d7ea6"},
    "lou": {"n": "Lou", "c": "#d9734e"},
    "odile": {"n": "Odile", "c": "#8a6fb0"},
    "maelle": {"n": "Maëlle", "c": "#b8901c"},
}
const INTRO := [
    ["maelle", "Le notaire n’a pas menti : le manoir tient encore debout. À peine."],
    ["yann", "Vous êtes la petite-nièce de Gwenola ? Je suis Yann. Je gardais le phare, avant qu’il s’éteigne."],
    ["lou", "Tata, il y a des lanternes partout ! Elles sont toutes éteintes."],
    ["yann", "Elles se sont éteintes la même nuit que le phare. Personne n’a jamais su pourquoi."],
    ["maelle", "Alors on va les rallumer. Une par une."],
]
const WINGS := [
    {"id": "hall", "name": "Le grand hall", "tasks": [
        {"id": "h1", "name": "Dégager l’entrée", "cost": 1, "story": [["lou", "Sous les planches, il y a des traces de pas. Toutes petites."], ["maelle", "Des pas d’enfant… et ils mènent vers l’escalier."]]},
        {"id": "h2", "name": "Réparer l’escalier", "cost": 2, "story": [["yann", "Gwenola montait cet escalier chaque soir à minuit. Réglée comme une horloge."], ["maelle", "Pour aller où ? Il ne mène qu’au grenier."]]},
        {"id": "h3", "name": "Cirer le parquet", "cost": 3, "story": [["odile", "Bonjour ! Odile, la voisine. Ça sent la cire jusque chez moi."], ["odile", "La dernière fois que ce parquet a brillé, il y avait un bal. Et un garçon qui n’est jamais reparti."]]},
        {"id": "h4", "name": "Rallumer la lanterne du hall", "cost": 4, "story": [["lou", "Regarde ! La lumière dessine quelque chose au mur."], ["maelle", "Une carte. Le jardin… avec une croix sur la fontaine."], ["yann", "Le jardin clos. Gwenola l’avait fermé à clé après cette nuit-là."]]},
    ]},
    {"id": "garden", "name": "Le jardin clos", "tasks": [
        {"id": "g1", "name": "Arracher les ronces", "cost": 3, "story": [["lou", "Une clé ! Accrochée aux ronces, toute rouillée."], ["odile", "Elle ouvre la serre. J’en suis presque sûre."]]},
        {"id": "g2", "name": "Replanter la lavande", "cost": 4, "story": [["odile", "Gwenola plantait de la lavande pour quelqu’un qui partait en mer. Pour qu’il reconnaisse l’odeur en rentrant."], ["maelle", "Qui partait en mer ?"]]},
        {"id": "g3", "name": "Réparer la fontaine", "cost": 5, "story": [["maelle", "Il y a une boîte en fer au fond du bassin."], ["yann", "…Des lettres. Signées « Ewen ». Le garçon du bal."]]},
        {"id": "g4", "name": "Rallumer la lanterne du jardin", "cost": 6, "story": [["lou", "La dernière lettre dit : « Si le phare s’éteint, c’est que je suis rentré. »"], ["yann", "Il n’est jamais rentré. Mais le phare s’est éteint quand même."], ["maelle", "Alors quelqu’un l’a éteint exprès. Il faut monter à la tour."]]},
    ]},
    {"id": "tower", "name": "La tour du phare", "tasks": [
        {"id": "t1", "name": "Remplacer les vitres", "cost": 5, "story": [["yann", "Je n’étais pas de garde cette nuit-là. Gwenola m’avait demandé de lui laisser la tour."], ["maelle", "Vous ne me l’aviez pas dit."], ["yann", "Personne ne me l’avait demandé."]]},
        {"id": "t2", "name": "Huiler le mécanisme", "cost": 6, "story": [["lou", "Il y a des noms gravés dans le cuivre : « Gwenola & Ewen »."]]},
        {"id": "t3", "name": "Polir la lentille", "cost": 7, "story": [["odile", "La nuit où le phare s’est éteint, une barque est entrée au port sans lumière. Il n’y avait personne dedans."], ["maelle", "Seulement des lavandes séchées."]]},
        {"id": "t4", "name": "Rallumer le phare", "cost": 8, "story": [["maelle", "Elle l’a éteint pour qu’il puisse rentrer. Comme dans la lettre."], ["yann", "Et elle a attendu, chaque nuit, à minuit, en haut de l’escalier."], ["lou", "Maintenant qu’il est rallumé, on verra bien ce qui revient."], ["maelle", "Fin du premier chapitre. Tu peux continuer à fusionner librement : la suite reste à écrire."]]},
    ]},
]

static func item_name(it: Dictionary) -> String:
    return NAMES[it["c"]][int(it["lv"]) - 1]
