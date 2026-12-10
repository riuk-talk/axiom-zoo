extends RefCounted
# Données du Ciel des Lanternes : couleurs d'humeur, rêves, esprits et leurs règles cachées.

const COLORS := {
    "ember": {"name": "Braise", "c": Color(0.98, 0.36, 0.24)},
    "honey": {"name": "Miel", "c": Color(1.0, 0.78, 0.3)},
    "moss": {"name": "Mousse", "c": Color(0.47, 0.86, 0.5)},
    "lake": {"name": "Lac", "c": Color(0.38, 0.62, 1.0)},
    "plum": {"name": "Prune", "c": Color(0.74, 0.48, 0.96)},
    "mist": {"name": "Brume", "c": Color(0.9, 0.93, 1.0)},
}
# Ordre sur la roue (sens horaire depuis le haut).
const WHEEL := ["honey", "ember", "plum", "lake", "mist", "moss"]

# Rêves endormis dans le ciel : une phrase par couleur de lanterne qui les éveille.
const DREAMS := {
    "crane": {"name": "La grue", "lines": {
        "ember": "Une grue rêve qu'elle danse autour d'un feu de camp.",
        "honey": "Une grue rêve d'un champ de riz doré au petit matin.",
        "moss": "Une grue rêve qu'elle dort sur une seule patte, pour toujours.",
        "lake": "Une grue rêve de son reflet, qui s'envole sans elle.",
        "plum": "Une grue rêve qu'elle plie des humains en papier.",
        "mist": "Une grue rêve d'un ciel tout blanc, sans haut ni bas."}},
    "koi": {"name": "La carpe", "lines": {
        "ember": "Une carpe rêve qu'elle remonte une cascade de thé brûlant.",
        "honey": "Une carpe rêve qu'on lui jette des pièces au lieu de miettes.",
        "moss": "Une carpe rêve d'un étang si calme qu'on entend les nuages.",
        "lake": "Une carpe rêve qu'elle nage dans la pluie, sans étang.",
        "plum": "Une carpe rêve qu'elle devient dragon, puis préfère rester carpe.",
        "mist": "Une carpe rêve de l'hiver, quand l'étang devient un toit."}},
    "house": {"name": "La maison", "lines": {
        "ember": "Une maison rêve qu'on rit très fort dans sa cuisine.",
        "honey": "Une maison rêve du soleil qui entre par la fenêtre du matin.",
        "moss": "Une maison rêve qu'un lierre la serre dans ses bras.",
        "lake": "Une maison rêve des enfants partis, et garde leur chambre.",
        "plum": "Une maison rêve qu'elle cache une pièce que personne n'a vue.",
        "mist": "Une maison rêve qu'elle flotte. Et c'est vrai."}},
    "whale": {"name": "La baleine", "lines": {
        "ember": "Une baleine rêve qu'elle chante pour réchauffer la mer.",
        "honey": "Une baleine rêve d'un banc de poissons-lanternes.",
        "moss": "Une baleine rêve qu'elle est une île, et qu'on y plante des arbres.",
        "lake": "Une baleine rêve de sa mère, très loin, qui l'appelle.",
        "plum": "Une baleine rêve qu'elle nage entre les étoiles.",
        "mist": "Une baleine rêve du silence, tout au fond de l'océan."}},
    "cat": {"name": "Le chat", "lines": {
        "ember": "Un chat rêve qu'il a gagné un combat contre une chaussette.",
        "honey": "Un chat rêve d'un rayon de soleil qui ne bouge jamais.",
        "moss": "Un chat rêve qu'il ronronne, et que le monde ronronne avec lui.",
        "lake": "Un chat rêve d'une fenêtre où quelqu'un l'attend.",
        "plum": "Un chat rêve qu'il connaît le secret de la lune, et le garde.",
        "mist": "Un chat rêve de rien du tout. C'est son rêve préféré."}},
    "teapot": {"name": "La théière", "lines": {
        "ember": "Une théière rêve qu'elle siffle comme un train de nuit.",
        "honey": "Une théière rêve d'un thé au miel partagé à deux.",
        "moss": "Une théière rêve des feuilles de thé, quand elles étaient arbre.",
        "lake": "Une théière rêve d'une tasse fêlée qu'elle aimait bien.",
        "plum": "Une théière rêve qu'elle verse des histoires au lieu du thé.",
        "mist": "Une théière rêve de vapeur qui monte, monte, monte."}},
    "umbrella": {"name": "L'ombrelle", "lines": {
        "ember": "Une ombrelle rêve qu'elle abrite un baiser sous l'orage.",
        "honey": "Une ombrelle rêve d'un jour de fête sans une goutte de pluie.",
        "moss": "Une ombrelle rêve qu'elle est un champignon dans la forêt.",
        "lake": "Une ombrelle rêve qu'on l'a oubliée dans un train.",
        "plum": "Une ombrelle rêve qu'elle s'ouvre et emporte quelqu'un dans le ciel.",
        "mist": "Une ombrelle rêve de neige qui tombe sans bruit sur sa toile."}},
    "boat": {"name": "La barque", "lines": {
        "ember": "Une barque rêve d'une course contre les bateaux-dragons.",
        "honey": "Une barque rêve d'un pique-nique au milieu du lac.",
        "moss": "Une barque rêve qu'elle dérive, et que tout va bien.",
        "lake": "Une barque rêve du pêcheur qui ne vient plus.",
        "plum": "Une barque rêve d'une rivière qui coule vers le ciel.",
        "mist": "Une barque rêve du brouillard où l'on ne voit plus la rive."}},
    "kite": {"name": "Le cerf-volant", "lines": {
        "ember": "Un cerf-volant rêve qu'il casse son fil et part à l'aventure.",
        "honey": "Un cerf-volant rêve d'un enfant qui court en riant.",
        "moss": "Un cerf-volant rêve d'un vent doux qui le berce.",
        "lake": "Un cerf-volant rêve d'un été passé coincé dans un arbre.",
        "plum": "Un cerf-volant rêve qu'il parle aux oiseaux de passage.",
        "mist": "Un cerf-volant rêve qu'il est un nuage, juste un peu carré."}},
    "tree": {"name": "L'arbre", "lines": {
        "ember": "Un érable rêve de l'automne où il était tout rouge.",
        "honey": "Un cerisier rêve qu'on pique-nique sous ses fleurs.",
        "moss": "Un vieux pin rêve des siècles qu'il a vus passer.",
        "lake": "Un saule rêve qu'il pleure dans la rivière, et que ça le soulage.",
        "plum": "Un arbre rêve que ses racines touchent une autre planète.",
        "mist": "Un arbre rêve de l'hiver, quand il peut enfin dormir."}},
}

# Esprits du ciel. La règle n'est jamais affichée : seul le veilleur la murmure.
# rule : type de condition vérifiée à l'arrivée de chaque lanterne (voir sky.gd: rule_met).
const SPIRITS := [
    {"id": "firefly", "name": "La Petite Luciole", "color": "honey", "rule": {"t": "count", "n": 2},
        "hint": "Une luciole descend toujours vers qui lâche une deuxième lanterne.",
        "story": "Il y a longtemps, une vieille femme fabriquait des lanternes au bord du lac. Chaque soir, elle en lâchait une pour quelqu'un qui n'arrivait pas à dormir."},
    {"id": "fox", "name": "Le Renard de braise", "color": "ember", "rule": {"t": "seq", "s": ["ember", "ember"]},
        "hint": "Le renard n'a chaud que si le ciel brûle deux fois de suite.",
        "story": "Le renard se souvient : elle lui avait donné une lanterne rouge, l'hiver où il avait eu si froid."},
    {"id": "crane", "name": "La Grue d'argent", "color": "mist", "rule": {"t": "seq", "s": ["mist", "lake"]},
        "hint": "La grue descend quand la brume se change en lac.",
        "story": "La grue se souvient : elle pliait le papier en chantant, et le papier devenait oiseau avant de devenir lanterne."},
    {"id": "tanuki", "name": "Le Tanuki rieur", "color": "honey", "rule": {"t": "seq", "s": ["honey", "honey"]},
        "hint": "Le tanuki rit quand le miel coule deux fois.",
        "story": "Le tanuki se souvient : il lui volait des gâteaux de riz, et elle faisait semblant de ne rien voir."},
    {"id": "owl", "name": "Le Hibou du silence", "color": "plum", "rule": {"t": "untouched"},
        "hint": "Le hibou vient à qui laisse sa lanterne monter toute seule, sans la toucher.",
        "story": "Le hibou sait : elle n'est jamais partie. Elle est montée, avec sa dernière lanterne."},
    {"id": "koi", "name": "La Carpe-nuage", "color": "lake", "rule": {"t": "seq", "s": ["lake", "lake", "lake"]},
        "hint": "La carpe nage dans trois lacs, l'un après l'autre.",
        "story": "La carpe se souvient : les reflets de ses lanternes dansaient sur l'eau, et les poissons venaient les regarder."},
    {"id": "turtle", "name": "La Tortue de mousse", "color": "moss", "rule": {"t": "seq", "s": ["moss", "moss", "moss"]},
        "hint": "La tortue avance de mousse en mousse, trois fois.",
        "story": "La tortue se souvient : elle disait que les lanternes ne vont pas au ciel. Elles vont là où on en a besoin."},
    {"id": "butterfly", "name": "Le Papillon prune", "color": "plum", "rule": {"t": "dreams", "c": "plum", "n": 3},
        "hint": "Le papillon aime les nuits prune où trois rêves s'éveillent.",
        "story": "Le papillon se souvient : un jour, sa maison s'est tue. Plus de papier qui froisse, plus de chanson."},
    {"id": "peacock", "name": "Le Paon pudique", "color": "moss", "rule": {"t": "paleviv"},
        "hint": "Le paon aime la même couleur deux fois : d'abord pâle, puis vive.",
        "story": "Le paon raconte : là-haut, elle range les lanternes des autres. Par couleur, par nuit, par rêve."},
    {"id": "cat", "name": "Le Chat des toits", "color": "lake", "rule": {"t": "late"},
        "hint": "Le chat ne sort que très tard, quand toute la ville dort.",
        "story": "Le chat se souvient : il a dormi devant sa porte tout un hiver, au cas où."},
    {"id": "dragon", "name": "Le Dragon de l'aube", "color": "ember", "rule": {"t": "seq", "s": ["ember", "honey", "mist"]},
        "hint": "Le dragon suit l'aube : la braise, puis le miel, puis la brume.",
        "story": "Le dragon se souvient : un matin, elle n'a pas lâché de lanterne. Ni le matin suivant."},
    {"id": "rabbit", "name": "Le Lapin de lune", "color": "mist", "rule": {"t": "fullmoon"},
        "hint": "Le lapin attend que la lune soit toute ronde. Regarde-la, en haut.",
        "story": "Le lapin a vu : sur la lune, une fenêtre reste allumée. Quelqu'un y plie du papier."},
    {"id": "whale", "name": "La Baleine des nuages", "color": "lake", "rule": {"t": "nights", "n": 5},
        "hint": "La baleine compte les nuits. Cinq nuits différentes, pas une de moins.",
        "story": "La baleine chante : chaque lanterne lâchée d'en bas lui dit que quelqu'un, ici, pense encore à elle."},
    {"id": "serpent", "name": "Le Serpent arc-en-ciel", "color": "plum", "rule": {"t": "allcolors"},
        "hint": "Le serpent veut voir toutes les couleurs du ciel, au moins une fois.",
        "story": "Le serpent comprend : ton ciel ressemble au sien. Les mêmes couleurs, les mêmes nuits difficiles et douces."},
    {"id": "maker", "name": "La Lanternière", "color": "honey", "rule": {"t": "all"},
        "hint": "La lanternière viendra quand tous les esprits seront là.",
        "story": "La lanternière descend enfin. Elle regarde ton ciel longtemps. « Tu as fait comme moi : une lumière par nuit, pour quelqu'un. Cette fois, c'était pour toi. » Elle sourit, et te confie son pinceau."},
]

const INTRO := "Chaque soir, choisis la couleur de ton humeur. Elle devient une lanterne. Laisse-la monter, ou guide-la du doigt vers les rêves endormis.\n\nTon ciel garde toutes tes lanternes. Et certaines suites de couleurs réveillent des esprits… Personne ne sait lesquelles. Le veilleur, en bas, en a entendu parler."
const AFTER_END := "Le pinceau de la lanternière est à toi. Le ciel continue : chaque lanterne lâchée y reste, et les rêves t'attendent encore."

# Saisons (mois réel) : couleur des pétales qui tombent sur le village.
const SEASONS := [
    {"id": "winter", "name": "Hiver", "petal": Color(0.95, 0.97, 1.0)},
    {"id": "spring", "name": "Printemps", "petal": Color(1.0, 0.75, 0.85)},
    {"id": "summer", "name": "Été", "petal": Color(0.75, 1.0, 0.55)},
    {"id": "autumn", "name": "Automne", "petal": Color(0.98, 0.5, 0.22)},
]
