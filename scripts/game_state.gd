extends Node
## État global du jeu (Autoload « GameState »).
##
## Mémorise le profil du joueur : avatar, pseudo, expérience (XP), niveau,
## étoiles, lieux validés, statistiques de duels. Tout est sauvegardé sur
## l'appareil. Les anciennes sauvegardes V5/V6 sont reprises automatiquement.

signal avatar_changed(index: int)
signal profile_changed

const SAVE_PATH := "user://via_profile.cfg"
const LEGACY_PROGRESS_PATH := "user://via_world_progress.cfg"
const SECTION := "profile"
const WORLD_SCENE := "res://scenes/main.tscn"
const LOCATION_XP := 40

var avatar_index := 0
var has_entered_world := false
var player_name := "Explorateur"
var xp := 0
var stars := 0
var completed := {}
var target_id := ""
var duel_wins := 0
var duel_losses := 0
var duel_draws := 0
var coop_played := 0

## Match en préparation : {"opponent": int, "mode": "duel" | "coop"}
var pending_match := {}
## Écran où revenir en quittant la rubrique Joueurs.
var return_scene := WORLD_SCENE


func _ready() -> void:
    _load()


# --- Profil -------------------------------------------------------------------------

func set_avatar(index: int) -> void:
    avatar_index = clampi(index, 0, AvatarCatalog.count() - 1)
    save_all()
    avatar_changed.emit(avatar_index)
    profile_changed.emit()


func set_player_name(value: String) -> void:
    var cleaned := value.strip_edges()
    player_name = cleaned if cleaned != "" else "Explorateur"
    save_all()
    profile_changed.emit()


func set_target(location_id: String) -> void:
    target_id = location_id
    save_all()


# --- Niveau et expérience ----------------------------------------------------------------
# Niveau 2 à 25 XP, niveau 3 à 100 XP, niveau 4 à 225 XP… (de plus en plus long).

func level() -> int:
    return 1 + int(sqrt(float(xp) / 25.0))


func level_floor_xp(lv: int) -> int:
    return 25 * (lv - 1) * (lv - 1)


func level_progress() -> float:
    var lv := level()
    var low := level_floor_xp(lv)
    var high := level_floor_xp(lv + 1)
    return clampf(float(xp - low) / float(high - low), 0.0, 1.0)


func xp_to_next_level() -> int:
    return level_floor_xp(level() + 1) - xp


## Ajoute de l'XP. Renvoie true si le joueur vient de monter de niveau.
func add_xp(amount: int) -> bool:
    var before := level()
    xp += maxi(amount, 0)
    var leveled := level() > before
    save_all()
    profile_changed.emit()
    return leveled


## Valide un lieu. La première validation donne une étoile et de l'XP.
func award_location(location_id: String) -> Dictionary:
    var first := not completed.has(location_id)
    var leveled := false
    if first:
        completed[location_id] = true
        stars += 1
        leveled = add_xp(LOCATION_XP)
    return {"first": first, "leveled": leveled}


## Enregistre la fin d'un match. `result` : "win", "lose", "draw" ou "coop".
func record_match(mode: String, result: String, xp_gain: int) -> Dictionary:
    match result:
        "win":
            duel_wins += 1
        "lose":
            duel_losses += 1
        "draw":
            duel_draws += 1
    if mode == "coop":
        coop_played += 1
    var before := level()
    var leveled := add_xp(xp_gain)
    return {"leveled": leveled, "level": level(), "before": before}


# --- Sauvegarde ----------------------------------------------------------------------------

func save_all() -> void:
    var config := ConfigFile.new()
    config.set_value(SECTION, "avatar_index", avatar_index)
    config.set_value(SECTION, "player_name", player_name)
    config.set_value(SECTION, "xp", xp)
    config.set_value(SECTION, "stars", stars)
    config.set_value(SECTION, "completed", completed.keys())
    config.set_value(SECTION, "target_id", target_id)
    config.set_value(SECTION, "duel_wins", duel_wins)
    config.set_value(SECTION, "duel_losses", duel_losses)
    config.set_value(SECTION, "duel_draws", duel_draws)
    config.set_value(SECTION, "coop_played", coop_played)
    config.save(SAVE_PATH)


func _load() -> void:
    var config := ConfigFile.new()
    var has_profile := config.load(SAVE_PATH) == OK
    if has_profile:
        avatar_index = clampi(int(config.get_value(SECTION, "avatar_index", 0)), 0, AvatarCatalog.count() - 1)
        player_name = str(config.get_value(SECTION, "player_name", "Explorateur"))
        xp = int(config.get_value(SECTION, "xp", 0))
        stars = int(config.get_value(SECTION, "stars", 0))
        var saved: Array = config.get_value(SECTION, "completed", [])
        for item in saved:
            completed[str(item)] = true
        target_id = str(config.get_value(SECTION, "target_id", ""))
        duel_wins = int(config.get_value(SECTION, "duel_wins", 0))
        duel_losses = int(config.get_value(SECTION, "duel_losses", 0))
        duel_draws = int(config.get_value(SECTION, "duel_draws", 0))
        coop_played = int(config.get_value(SECTION, "coop_played", 0))
    # Reprise de la progression des versions V5 / V6
    if completed.is_empty():
        var legacy := ConfigFile.new()
        if legacy.load(LEGACY_PROGRESS_PATH) == OK:
            var old: Array = legacy.get_value("progress", "completed", [])
            for item in old:
                completed[str(item)] = true
            stars = maxi(stars, int(legacy.get_value("progress", "stars", completed.size())))
            if target_id == "":
                target_id = str(legacy.get_value("progress", "target_id", ""))
            xp = maxi(xp, completed.size() * LOCATION_XP)
