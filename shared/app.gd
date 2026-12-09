extends Node
# Autoload "App" : navigation commune à tous les jeux.
# Le bouton retour d'Android ramène au menu ; depuis le menu, il ferme l'application.
# Chaque jeu peut exposer save_game() : il est appelé avant de quitter sa scène.

const MENU := "res://menu/menu.tscn"

func _ready() -> void:
    get_tree().set_auto_accept_quit(false)
    get_tree().set_quit_on_go_back(false)

func go_menu() -> void:
    get_tree().change_scene_to_file(MENU)

func open_game(scene_path: String) -> void:
    get_tree().change_scene_to_file(scene_path)

func _notification(what: int) -> void:
    if what != NOTIFICATION_WM_GO_BACK_REQUEST and what != NOTIFICATION_WM_CLOSE_REQUEST:
        return
    var scene := get_tree().current_scene
    if scene != null and scene.has_method("save_game"):
        scene.save_game()
    if what == NOTIFICATION_WM_GO_BACK_REQUEST and scene != null and scene.scene_file_path != MENU:
        go_menu.call_deferred()  # la notification parcourt l'arbre : on ne change pas de scène pendant ce temps
    else:
        get_tree().quit()
