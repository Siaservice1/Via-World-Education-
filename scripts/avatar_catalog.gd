class_name AvatarCatalog
extends RefCounted
## Catalogue des avatars disponibles.
##
## POUR AJOUTER OU RENOMMER UN AVATAR : il suffit de modifier la liste AVATARS
## ci-dessous (et de déposer l'image PNG dans assets/avatars/). Rien d'autre à toucher.

const FOLDER := "res://assets/avatars/"

const AVATARS := [
    {"file": "avatar_01.png", "name": "Le Positif",     "tagline": "Toujours partant, pouce en l'air"},
    {"file": "avatar_02.png", "name": "Le Stratège",    "tagline": "Il réfléchit avant d'agir"},
    {"file": "avatar_03.png", "name": "La Studieuse",   "tagline": "Son dossier VIA sous le bras"},
    {"file": "avatar_04.png", "name": "Le Guide",       "tagline": "Il te montre le chemin"},
    {"file": "avatar_05.png", "name": "La Leader",      "tagline": "Confiante et déterminée"},
    {"file": "avatar_06.png", "name": "L'Explorateur",  "tagline": "Sac au dos, prêt pour l'aventure"},
    {"file": "avatar_07.png", "name": "Le Sociable",    "tagline": "Un sourire qui met à l'aise"},
    {"file": "avatar_08.png", "name": "La Connectée",   "tagline": "Tablette en main, toujours à jour"},
    {"file": "avatar_09.png", "name": "Le Concentré",   "tagline": "Calme et sûr de lui"},
    {"file": "avatar_10.png", "name": "La Branchée",    "tagline": "Casquette VIA vissée sur la tête"},
    {"file": "avatar_11.png", "name": "Le Cool",        "tagline": "Lunettes de soleil et bonne humeur"},
    {"file": "avatar_12.png", "name": "La Rayonnante",  "tagline": "Un grand sourire et son dossier VIA"},
]


static func count() -> int:
    return AVATARS.size()


static func display_name(index: int) -> String:
    return str(_entry(index)["name"])


static func tagline(index: int) -> String:
    return str(_entry(index)["tagline"])


static func load_texture(index: int) -> Texture2D:
    var path := FOLDER + str(_entry(index)["file"])
    var texture := load(path) as Texture2D
    if texture == null:
        push_error("Avatar introuvable : " + path)
    return texture


static func _entry(index: int) -> Dictionary:
    return AVATARS[clampi(index, 0, AVATARS.size() - 1)]
