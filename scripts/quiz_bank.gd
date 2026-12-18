class_name QuizBank
extends RefCounted
## Banque de questions pour les duels et les défis en équipe.
## POUR AJOUTER UNE QUESTION : ajouter une ligne ci-dessous.
##   "q" = question, "a" = réponses (la PREMIÈRE est la bonne : l'ordre est mélangé
##   automatiquement au moment du jeu), "fact" = explication affichée après la réponse.

const QUESTIONS := [
    {"q": "Pourquoi est-il utile de relire une consigne avant de répondre ?", "a": ["Pour comprendre exactement ce qui est demandé", "Pour terminer sans réfléchir", "Pour éviter toutes les erreurs automatiquement"], "fact": "Une consigne bien comprise aide à choisir une méthode et à éviter les contresens."},
    {"q": "Quand un problème semble difficile, quelle est une bonne première étape ?", "a": ["Identifier les informations utiles", "Abandonner immédiatement", "Choisir une réponse au hasard"], "fact": "Repérer les données et la question permet de construire une démarche."},
    {"q": "À quoi sert un mot de passe robuste ?", "a": ["À protéger l'accès à un compte", "À accélérer Internet", "À augmenter la mémoire du téléphone"], "fact": "Un mot de passe robuste contribue à empêcher les accès non autorisés."},
    {"q": "Quelle source est la plus fiable pour une information officielle ?", "a": ["Un document d'une institution compétente", "Une publication anonyme", "Une rumeur partagée"], "fact": "Il faut vérifier l'auteur, la date, les preuves et l'autorité de la source."},
    {"q": "Pour préparer un examen sur plusieurs semaines, quelle méthode est la plus efficace ?", "a": ["Réviser régulièrement avec des exercices", "Tout apprendre la veille", "Ne travailler que les sujets faciles"], "fact": "Des séances réparties et des exercices de rappel favorisent la mémorisation."},
    {"q": "Dans un travail de groupe, que faire quand on n'est pas d'accord ?", "a": ["Écouter et expliquer son point de vue", "Empêcher les autres de parler", "Quitter le groupe sans prévenir"], "fact": "L'écoute et l'argumentation permettent de progresser ensemble."},
    {"q": "Combien font 12 × 8 ?", "a": ["96", "86", "108"], "fact": "12 × 8 = 10 × 8 + 2 × 8 = 80 + 16 = 96."},
    {"q": "Quelle est la capitale de l'Australie ?", "a": ["Canberra", "Sydney", "Melbourne"], "fact": "Canberra a été choisie comme compromis entre les deux grandes villes rivales, Sydney et Melbourne."},
    {"q": "Quel gaz les plantes absorbent-elles pour la photosynthèse ?", "a": ["Le dioxyde de carbone", "L'oxygène", "L'azote"], "fact": "Grâce à la lumière, les plantes transforment le dioxyde de carbone et l'eau en sucres, et rejettent de l'oxygène."},
    {"q": "Combien de côtés a un hexagone ?", "a": ["6", "5", "8"], "fact": "« Hexa » signifie six en grec : un hexagone a six côtés."},
    {"q": "Combien font 3/4 + 1/4 ?", "a": ["1", "4/8", "3/16"], "fact": "Les dénominateurs sont identiques : 3/4 + 1/4 = 4/4 = 1."},
    {"q": "Un e-mail inconnu te demande ton mot de passe. Que fais-tu ?", "a": ["Je ne réponds pas et je le signale", "Je donne mon mot de passe", "Je clique sur le lien pour vérifier"], "fact": "C'est du « phishing » : aucun service sérieux ne demande ton mot de passe par e-mail."},
    {"q": "Quelle planète est la plus proche du Soleil ?", "a": ["Mercure", "Vénus", "Mars"], "fact": "Mercure est la planète la plus proche du Soleil, et la plus petite du système solaire."},
    {"q": "Quel est le pluriel de « un cheval » ?", "a": ["Des chevaux", "Des chevals", "Des chevaus"], "fact": "Beaucoup de noms en -al font leur pluriel en -aux : cheval, chevaux ; journal, journaux."},
    {"q": "Pour bien mémoriser une leçon, que vaut-il mieux faire ?", "a": ["Se tester régulièrement", "La relire une seule fois", "La copier sans réfléchir"], "fact": "Se tester (rappel actif) renforce la mémoire bien plus que la simple relecture."},
    {"q": "Quelle est l'unité de longueur du système international ?", "a": ["Le mètre", "Le kilogramme", "Le litre"], "fact": "Le mètre mesure les longueurs ; le kilogramme mesure la masse, le litre le volume."},
    {"q": "Combien de minutes y a-t-il dans 2 h 30 ?", "a": ["150", "130", "160"], "fact": "2 h = 120 min, plus 30 min : 120 + 30 = 150 minutes."},
    {"q": "Quel est le périmètre d'un carré de côté 5 cm ?", "a": ["20 cm", "25 cm", "10 cm"], "fact": "Un carré a 4 côtés égaux : 4 × 5 = 20 cm. (25 serait son aire en cm².)"},
    {"q": "Qui a écrit « Les Misérables » ?", "a": ["Victor Hugo", "Molière", "Jules Verne"], "fact": "Victor Hugo a publié « Les Misérables » en 1862."},
    {"q": "À quelle température l'eau bout-elle au niveau de la mer ?", "a": ["100 °C", "90 °C", "120 °C"], "fact": "À pression normale, l'eau pure bout à 100 °C."},
]


## Tire `count` questions au hasard, avec les réponses mélangées.
## Chaque élément : {"q", "a" (mélangées), "c" (index de la bonne réponse), "fact"}.
static func random_set(count: int) -> Array:
    var pool: Array = QUESTIONS.duplicate()
    pool.shuffle()
    var result: Array = []
    for i in mini(count, pool.size()):
        var item: Dictionary = pool[i]
        var answers: Array = (item["a"] as Array).duplicate()
        var correct_text := str(answers[0])
        answers.shuffle()
        result.append({
            "q": str(item["q"]),
            "a": answers,
            "c": answers.find(correct_text),
            "fact": str(item["fact"]),
        })
    return result
