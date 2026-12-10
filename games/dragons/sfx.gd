extends Node
# Sons et musique de la Bataille des Petits Dragons (fichiers synthétisés par tools/make_audio.py).

const DIR := "res://games/dragons/audio/"
const NAMES := ["turn", "step", "jump", "squeak", "puff", "splash", "launch", "whoosh", "kite", "gong", "boom", "bigboom", "fire", "bounce", "click", "win", "lose"]

var sounds := {}
var pool: Array = []
var music: AudioStreamPlayer
var sound_on := true
var music_on := true


func _ready() -> void:
    for n in NAMES:
        var path: String = DIR + n + ".ogg"
        if ResourceLoader.exists(path):
            sounds[n] = load(path)
    for i in range(14):
        var p := AudioStreamPlayer.new()
        add_child(p)
        pool.append(p)
    music = AudioStreamPlayer.new()
    music.volume_db = -10.0
    add_child(music)
    if ResourceLoader.exists(DIR + "music.ogg"):
        var s: AudioStream = load(DIR + "music.ogg")
        if s is AudioStreamOggVorbis:
            s.loop = true
        music.stream = s


func play(n: String, pitch := 1.0, db := 0.0) -> void:
    if not sound_on or not sounds.has(n):
        return
    for p in pool:
        if not p.playing:
            p.stream = sounds[n]
            p.pitch_scale = pitch
            p.volume_db = db
            p.play()
            return


func set_music(on: bool) -> void:
    music_on = on
    if music.stream == null:
        return
    if on and not music.playing:
        music.play()
    elif not on:
        music.stop()
