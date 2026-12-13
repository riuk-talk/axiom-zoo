# Contenu du Manoir des Lanternes : familles d'objets, personnages, ailes et histoire.
# Une ligne de dialogue : [personnage, texte] ou [personnage, texte, humeur].
# Humeurs : "j" joie, "s" surprise, "t" tristesse (sinon neutre).

const COLS := 7
const ROWS := 8
const N := COLS * ROWS
const MAX := 8
const GEN_MAX := 4
const GEN_COST := [0, 60, 180, 400]   # coût pour passer au niveau suivant (index = niveau actuel)

const CHAINS := ["tool", "garden", "light", "textile", "sea", "food"]
const START_CHAINS := ["tool", "garden", "light"]
const CH := {
    "tool": {"name": "Atelier", "hue": "#d08f4e", "ink": "#4a2a12", "hi": "#f3c48f", "gen": "Caisse de charpentier"},
    "garden": {"name": "Jardin", "hue": "#78b884", "ink": "#1f4a2b", "hi": "#c9f0cf", "gen": "Panier de graines"},
    "light": {"name": "Lumière", "hue": "#f2c14e", "ink": "#5a3a00", "hi": "#fff1b8", "gen": "Boîte d'allumettes"},
    "textile": {"name": "Soieries", "hue": "#d98aa6", "ink": "#5a2338", "hi": "#f7d3df", "gen": "Panier à couture"},
    "sea": {"name": "Port", "hue": "#5fa8c9", "ink": "#123a4c", "hi": "#cdeefa", "gen": "Panier de pêcheur"},
    "food": {"name": "Cuisine", "hue": "#e0644a", "ink": "#5a1a10", "hi": "#ffd2c2", "gen": "Panier vapeur"},
}
const NAMES := {
    "tool": ["Clou rouillé", "Boîte de clous", "Maillet de bois", "Scie japonaise", "Boîte à outils", "Établi", "Coffre laqué", "Coffre doré"],
    "garden": ["Graine", "Pousse de bambou", "Bonsaï", "Pivoines", "Jardinière de pierre", "Cerisier en fleurs", "Bassin aux lotus", "Pavillon de thé"],
    "light": ["Allumette", "Bougie", "Lampion de papier", "Lampe à huile", "Lanterne rouge", "Lanterne de pierre", "Grande lanterne de fête", "Lentille du phare"],
    "textile": ["Cocon de soie", "Écheveau de soie", "Ruban de soie", "Éventail peint", "Coussin brodé", "Rideau de soie", "Kimono de fête", "Paravent brodé"],
    "sea": ["Coquillage", "Étoile de mer", "Bouteille à la mer", "Filet de pêche", "Boussole", "Longue-vue", "Maquette de jonque", "Ancre dorée"],
    "food": ["Onigiri", "Makis", "Sushis", "Dango", "Bol de matcha", "Taiyaki", "Bol de ramen", "Bento laqué"],
}
const PEOPLE := {
    "maelle": {"n": "Hana", "c": "#b8901c"},
    "yann": {"n": "Kenji", "c": "#3d7ea6"},
    "lou": {"n": "Momo", "c": "#d9734e"},
    "odile": {"n": "Sumiko", "c": "#8a6fb0"},
    "gwen": {"n": "Journal de Sayo", "c": "#6b8f71"},
    "ewen": {"n": "Lettre de Ren", "c": "#4f6d8f"},
}
const CUSTOMERS := ["yann", "lou", "odile", "maelle"]

const INTRO := [
    ["maelle", "Le notaire n’a pas menti : la maison aux lanternes tient encore debout. À peine."],
    ["yann", "Vous êtes la petite-nièce de Sayo ? Je suis Kenji. Je gardais le phare, avant qu’il s’éteigne."],
    ["lou", "Tata Hana, il y a des lanternes en papier partout ! Elles sont toutes éteintes.", "s"],
    ["yann", "Elles se sont éteintes la même nuit que le phare, la nuit de la fête des lanternes. Personne n’a jamais su pourquoi.", "t"],
    ["maelle", "Alors on va les rallumer. Une par une.", "j"],
]

# Chaque aile : 5 tâches, la dernière rallume sa lanterne. "unlock" : famille d'objets offerte à l'ouverture de l'aile.
const WINGS := [
    {"id": "hall", "name": "Le grand hall", "tasks": [
        {"id": "h1", "name": "Dégager l’entrée", "cost": 1, "story": [
            ["lou", "Sous les planches, il y a des traces de pas. Toutes petites.", "s"],
            ["maelle", "Des pas d’enfant… et ils mènent vers l’escalier."]]},
        {"id": "h2", "name": "Réparer l’escalier", "cost": 2, "story": [
            ["yann", "Sayo montait cet escalier chaque soir à minuit. Réglée comme la cloche du temple."],
            ["maelle", "Pour aller où ? Il ne mène qu’au grenier."]]},
        {"id": "h3", "name": "Cirer les rampes", "cost": 3, "story": [
            ["odile", "Bonjour ! Sumiko, la voisine. Ça sent la cire jusque chez moi.", "j"],
            ["odile", "La dernière fois que ces rampes ont brillé, c’était la fête des lanternes. Et un garçon n’est jamais reparti."]]},
        {"id": "h5", "name": "Raccrocher le grand portrait", "cost": 3, "story": [
            ["maelle", "Une jeune femme en kimono de fête… et à côté, la marque d’un autre cadre. Arraché.", "s"],
            ["yann", "Sayo, à vingt ans. L’autre portrait, personne ne l’a jamais vu."],
            ["lou", "Il y a un caractère gravé sur le clou : « R ».", "s"]]},
        {"id": "h4", "name": "Rallumer la lanterne du hall", "cost": 4, "story": [
            ["lou", "Regarde ! La lumière dessine quelque chose sur le papier des cloisons.", "s"],
            ["maelle", "Une carte. Le jardin… avec une croix sur la lanterne de pierre."],
            ["yann", "Le jardin de mousse. Sayo en avait fermé la porte après cette nuit-là."]]},
    ]},
    {"id": "garden", "name": "Le jardin de mousse", "tasks": [
        {"id": "g1", "name": "Arracher les ronces", "cost": 3, "story": [
            ["lou", "Une clé ! Accrochée aux ronces, toute rouillée.", "j"],
            ["odile", "Elle ouvre le pavillon de thé. J’en suis presque sûre."]]},
        {"id": "g2", "name": "Replanter l’osmanthus", "cost": 4, "story": [
            ["odile", "Sayo plantait de l’osmanthus pour quelqu’un qui partait en mer. Pour qu’il reconnaisse le parfum en rentrant."],
            ["maelle", "Qui partait en mer ?"]]},
        {"id": "g3", "name": "Redresser la lanterne de pierre", "cost": 4, "story": [
            ["maelle", "Il y a une boîte laquée cachée sous le socle.", "s"],
            ["yann", "…Des lettres. Signées « Ren ». Le garçon de la fête."]]},
        {"id": "g5", "name": "Restaurer le pavillon de thé", "cost": 5, "story": [
            ["odile", "Le pavillon de Sayo ! Elle y faisait sécher les fleurs d’osmanthus pour le thé.", "j"],
            ["lou", "Il y a un carnet sous les bols. L’écriture est toute penchée.", "s"],
            ["maelle", "Le journal de Sayo. Les pages sont collées par l’humidité. Il faudra le sécher à la bibliothèque."]]},
        {"id": "g4", "name": "Rallumer la lanterne du jardin", "cost": 6, "story": [
            ["lou", "Une lettre de Ren dit : « Si le phare s’éteint, c’est que je suis rentré. »"],
            ["yann", "Il n’est jamais rentré. Mais le phare s’est éteint quand même.", "t"],
            ["maelle", "Alors quelqu’un l’a éteint exprès. Le journal nous dira peut-être qui."]]},
    ]},
    {"id": "library", "name": "La bibliothèque", "unlock": "textile", "tasks": [
        {"id": "b1", "name": "Ouvrir les panneaux de papier", "cost": 4, "story": [
            ["maelle", "Des milliers de livres et de rouleaux… et une odeur de mer, même ici."],
            ["yann", "Sayo notait tout : les marées, les jonques, les vents. Elle disait que la mer rend toujours ce qu’elle prend."]]},
        {"id": "b2", "name": "Recoudre les coussins", "cost": 5, "story": [
            ["odile", "Ces coussins de soie… c’est ma mère adoptive qui les a brodés pour Sayo.", "j"],
            ["lou", "Ta mère adoptive ? Et ta vraie maman, Sumiko ?", "s"],
            ["odile", "On ne me l’a jamais vraiment présentée, ma petite.", "t"]]},
        {"id": "b3", "name": "Dépoussiérer les étagères", "cost": 5, "story": [
            ["lou", "Un livre creux ! Il y a un dessin d’enfant dedans.", "s"],
            ["maelle", "Un phare, une maison, et trois bonshommes. Signé « S. », quatre ans."]]},
        {"id": "b4", "name": "Sécher le journal de Sayo", "cost": 6, "story": [
            ["gwen", "« Ren est parti pêcher au large. Je laisse le phare allumé pour qu’il voie la côte. »"],
            ["gwen", "« Le médecin dit que l’enfant arrivera au printemps, avec les cerisiers. Ren ne le sait pas encore. »"],
            ["maelle", "Un enfant… Sayo a eu un enfant ?", "s"]]},
        {"id": "b5", "name": "Rallumer la lanterne de la bibliothèque", "cost": 7, "story": [
            ["lou", "La lumière passe à travers le paravent ! On dirait une flèche vers la tour.", "s"],
            ["yann", "Il est temps que je vous dise ce que je sais. Montons."]]},
    ]},
    {"id": "tower", "name": "La tour du phare", "unlock": "food", "tasks": [
        {"id": "t1", "name": "Remplacer les vitres", "cost": 5, "story": [
            ["yann", "Je n’étais pas de garde cette nuit-là. Sayo m’avait demandé de lui laisser la tour."],
            ["maelle", "Vous ne me l’aviez pas dit."],
            ["yann", "Personne ne me l’avait demandé."]]},
        {"id": "t2", "name": "Huiler le mécanisme", "cost": 6, "story": [
            ["lou", "Il y a des noms gravés dans le cuivre : « Sayo & Ren ».", "j"]]},
        {"id": "t3", "name": "Polir la lentille", "cost": 7, "story": [
            ["odile", "La nuit où le phare s’est éteint, une barque est entrée au port sans lumière. Il n’y avait personne dedans."],
            ["maelle", "Seulement des fleurs d’osmanthus séchées.", "t"]]},
        {"id": "t5", "name": "Ranger la table du gardien", "cost": 7, "story": [
            ["maelle", "Le carnet de garde s’arrête à minuit pile."],
            ["yann", "La nuit où le phare s’est éteint. Sayo a posé le pinceau elle-même. Je l’ai vue faire."],
            ["maelle", "Pourquoi ne jamais l’avoir dit ?", "s"],
            ["yann", "Elle m’a fait promettre. Et je tiens mes promesses, même aux disparus.", "t"]]},
        {"id": "t4", "name": "Rallumer le phare", "cost": 8, "story": [
            ["maelle", "Elle l’a éteint pour qu’il puisse rentrer. Comme dans la lettre."],
            ["yann", "Et elle a attendu, chaque nuit, à minuit, en haut de l’escalier.", "t"],
            ["lou", "Regarde en bas ! Le faisceau éclaire le vieil abri à bateaux.", "s"],
            ["maelle", "Personne n’y est entré depuis soixante ans. On y va."]]},
    ]},
    {"id": "boathouse", "name": "L’abri de la barque", "unlock": "sea", "tasks": [
        {"id": "c1", "name": "Dégager la porte coulissante", "cost": 6, "story": [
            ["yann", "L’abri de Ren. Il y réparait ses filets en chantant faux.", "j"],
            ["odile", "Je m’en souviens. Je devais avoir trois ans."],
            ["maelle", "Vous vous souvenez de Ren ?", "s"]]},
        {"id": "c2", "name": "Calfater la barque", "cost": 7, "story": [
            ["lou", "C’est LA barque ! Celle qui est rentrée vide !", "s"],
            ["yann", "Je l’ai tirée ici moi-même, le lendemain. Je n’ai jamais pu la brûler.", "t"]]},
        {"id": "c3", "name": "Réparer les filets", "cost": 8, "story": [
            ["maelle", "Il y a quelque chose de gravé sous le banc : une date, et « Pour S. »"],
            ["odile", "…", "t"]]},
        {"id": "c4", "name": "Ouvrir la vieille boîte aux lettres", "cost": 8, "story": [
            ["lou", "Elle est pleine ! Des dizaines de lettres, jamais ouvertes !", "s"],
            ["ewen", "« Sayo, le typhon m’a jeté sur une île lointaine. Je reviendrai dès que je pourrai marcher. »"],
            ["ewen", "« Sayo, je vois le phare éteint chaque nuit dans mes rêves. Laisse-moi une lumière. »"],
            ["maelle", "Le facteur les déposait ici, à l’abri. Et plus personne n’y venait.", "t"]]},
        {"id": "c5", "name": "Rallumer la lanterne de l’abri", "cost": 9, "story": [
            ["odile", "Hana. Les petits pas dans le hall, le dessin signé S… c’était moi.", "t"],
            ["odile", "Sayo était ma mère. Elle m’a confiée aux voisins quand Ren n’est pas revenu. Trop de chagrin pour m’élever ici."],
            ["maelle", "Alors vous êtes… ma cousine.", "s"],
            ["lou", "La dernière lettre parle du grenier ! Vite !", "s"]]},
    ]},
    {"id": "attic", "name": "Le grenier", "tasks": [
        {"id": "a1", "name": "Réparer la lucarne", "cost": 7, "story": [
            ["yann", "C’est d’ici qu’elle guettait. Pas de la tour : d’ici, à minuit, avec un simple lampion."]]},
        {"id": "a2", "name": "Ouvrir le coffre de Sayo", "cost": 8, "story": [
            ["maelle", "Le portrait arraché ! C’est lui, Ren. Il a votre sourire, Sumiko.", "j"],
            ["odile", "On me l’avait toujours dit. Je ne l’avais jamais vu.", "t"]]},
        {"id": "a3", "name": "Recoudre le kimono de fête", "cost": 9, "story": [
            ["odile", "Elle le portait le soir de la fête des lanternes. Le soir où il est resté."],
            ["lou", "Il sent encore l’osmanthus.", "j"]]},
        {"id": "a4", "name": "Lire la dernière lettre", "cost": 10, "story": [
            ["ewen", "« Sayo, je rentre au printemps, par le bateau du courrier. Si tu vois une lumière sur la mer à minuit, réponds-moi. »"],
            ["yann", "Le bateau du courrier a sombré cet hiver-là. Avec tout son équipage.", "t"],
            ["maelle", "Elle n’a jamais su qu’il revenait vraiment.", "t"]]},
        {"id": "a5", "name": "Rallumer toutes les lanternes", "cost": 12, "story": [
            ["maelle", "Toutes les lanternes de la maison brillent. Pour Sayo, et pour Ren.", "j"],
            ["odile", "Merci, Hana. Je rentre enfin à la maison.", "j"],
            ["lou", "Là-bas, sur la mer ! Une petite lumière qui clignote !", "s"],
            ["yann", "Un pêcheur qui rentre au port. Comme chaque nuit… ou presque.", "j"],
            ["maelle", "Fin de l’histoire. La maison est à toi : continue à fusionner et à compléter l’album autant que tu veux.", "j"]]},
    ]},
]

# Après l'histoire : rallumer les lanternes du village, une maison à la fois.
const VILLAGE := [
    ["odile", "La pâtisserie d’abord. Madame Tanaka apportait des mochis à Sayo tous les dimanches.", "j"],
    ["yann", "La capitainerie. J’y ai passé plus de nuits que dans mon lit."],
    ["lou", "L’école ! Ma maîtresse va être trop contente.", "j"],
    ["odile", "La maison du facteur. Celui qui déposait les lettres de Ren à l’abri. Il s’en est voulu toute sa vie.", "t"],
    ["maelle", "Le petit sanctuaire du port. Il y a une stèle pour l’équipage du bateau du courrier."],
    ["yann", "La maison de thé de la jetée. On y racontait l’histoire du phare éteint en baissant la voix."],
    ["lou", "La maison aux rideaux bleus. Une dame m’a donné un bonbon au gingembre !", "j"],
    ["odile", "La maison où j’ai grandi. Mes parents adoptifs auraient aimé voir ça.", "t"],
    ["maelle", "Le marché aux poissons. Les pêcheurs rentrent plus tard, maintenant qu’ils voient la côte."],
    ["yann", "Le vieux torii sur la falaise. Sayo y montait pour guetter la mer, avant le grenier."],
    ["lou", "La bibliothèque du village : j’y ai rapporté le livre creux de Sayo.", "j"],
    ["maelle", "Toutes les maisons brillent. Le village entier répond au phare, comme Sayo l’aurait voulu.", "j"],
]

static func item_name(it: Dictionary) -> String:
    return NAMES[it["c"]][int(it["lv"]) - 1]


static func task_count() -> int:
    var n := 0
    for w in WINGS:
        n += w["tasks"].size()
    return n
