# AXIOM — Jeux

Une seule application Android (Godot 4.4) qui regroupe plusieurs jeux derrière un menu d'accueil.

## Règle commune à tous les jeux

Aucun blocage : **pas d'énergie, pas de minuteur qui empêche de jouer, pas de publicité, pas d'achat**.
Un jeu peut avoir des revenus dans le temps ou des objectifs, mais le joueur doit toujours pouvoir continuer.

## Structure

```
project.godot            scène de départ : menu/menu.tscn
shared/app.gd            autoload « App » : navigation, bouton retour Android
menu/
  menu.tscn, menu.gd     menu d'accueil
  games.gd               registre des jeux (titre, description, scène)
games/
  zoo/                   AXIOM Zoo (zoo.tscn, zoo.gd)
  lantern-manor/         Le Manoir des Lanternes
    lantern_manor.tscn   scène du jeu
    lantern_manor.gd     état, règles, interface, sauvegarde
    data.gd              contenu : 5 familles × 8 objets, 6 ailes × 5 tâches, histoire
    art.gd               objets, caisses, portraits (PNG s'il existe, sinon vectoriel)
    room_art.gd          les 6 pièces, restaurées élément par élément
    board.gd             plateau de fusion (toucher / glisser)
    room_view.gd         vue d'une pièce ; manor_scene.gd : vue du domaine
    fx.gd, sfx.gd        effets visuels ; sons et musique
    item_icon.gd         vignettes (commandes, réserve, album, visages)
    assets/              images PNG (ChatGPT ou API), facultatives
    audio/               sons et musique synthétisés (tools/make_audio.py)
    tools/               generate_images.py (API OpenAI), make_audio.py
    docs/                analyse du genre, PROMPTS_GRAPHISME.md (images ChatGPT)
    index.html           premier prototype web (v1), n'est plus à jour
shared/fonts/            Alegreya et Nunito (SIL Open Font License)
```

## Ajouter un jeu

1. Créer `games/<nom>/` avec sa scène `.tscn`.
2. Ajouter une entrée dans `menu/games.gd`.
3. Mettre un bouton « Menu » qui appelle `App.go_menu()`. Si le jeu a une méthode `save_game()`, `App` l'appelle avant de quitter la scène, y compris avec le bouton retour d'Android.
4. Sauvegarder dans un fichier `user://<nom>_save.json` propre au jeu.

## Workflows

- `android-apk.yml` construit l'APK. Sur `main`, il publie la page `mobile-latest`. Sur une autre branche, lancé à la main, il fournit l'APK en artefact sans toucher à cette page.
- `lantern-manor-images.yml` génère les images manquantes du Manoir avec le secret `OPENAI_API_KEY`, puis les enregistre sur la branche. Godot les importe en WebP avec perte, 1024 px au maximum (`[importer_defaults]` dans `project.godot`).
