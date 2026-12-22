#!/usr/bin/env python3
"""The app's page and its purchases in German, Spanish, French and Portuguese, through asc.py's door. Safe to run again.
Usage: languages.py check | set. The pictures stay the English ones: Apple shows those where a language has none."""
import sys
from concurrent.futures import ThreadPoolExecutor
from asc import META, call, info, patch, purchases, rel, version

ES = {
 "name": "GenMagic: Crear Videos con IA", "subtitle": "De foto a video, crea imágenes",
 "keywords": "animar,generador,texto,película,clip,arte,animación,hablar,reels,historia,creador,dibujo,fondo,foto",
 "promotionalText": "Nuevo: crea primero una imagen de tu idea y luego dale movimiento, con sonido. Empieza con una frase o con una de tus fotos.",
 "description": """Di qué debe pasar y GenMagic lo crea: un clip de video con sonido, a partir de tus palabras o de una de tus fotos.

CON TUS PALABRAS
Escribe una frase, como "un corgi surfea una gran ola al atardecer". Elige vertical, cuadrado u horizontal, y 8, 15 o 30 segundos. El clip vuelve con imágenes en movimiento y el sonido que les corresponde: olas, música, lluvia.

CON UNA FOTO
Elige una foto y di cómo debe moverse. Tu foto es el primer momento del clip.

MÍRALO ANTES
Crea una imagen de tu idea antes de crear el clip. Si te gusta, pulsa "Darle movimiento" y esa imagen será el comienzo de tu clip.

TAMBIÉN IMÁGENES
Crea imágenes con tus palabras, para publicaciones, invitaciones, fondos de pantalla o porque sí.

PAGA POR LO QUE CREAS
Cada clip es una compra. No hay suscripción y nada se renueva. Si un clip no sale, lo que pagaste sigue siendo tuyo y puedes crearlo de nuevo.

TUYO PARA SIEMPRE
Guarda clips e imágenes en tus fotos o compártelos con tus amigos. Todo lo que creas está en Mis clips.

PRIVADO Y SEGURO
Sin cuenta y sin nombre. La app pregunta antes de enviar nada, y puedes borrar todo lo que creaste con un botón. Cada petición se revisa antes y después: se rechazan las imágenes íntimas de personas reales, todo lo sexual con menores y la crueldad.

Los clips y las imágenes los crean modelos de IA de Meta, así que pueden tener errores. GenMagic no está afiliado a Meta."""}
ES_IAP = {"clip8": ("Clip de 8 segundos", "Un clip de video con IA, 8 segundos, con sonido"), "clip15": ("Clip de 15 segundos", "Un clip de video con IA, 15 segundos, con sonido"),
          "clip30": ("Clip de 30 segundos", "Un clip de video con IA, 30 segundos, con sonido"), "pictures20": ("20 imágenes", "Veinte imágenes con IA, para usar cuando quieras")}
PAGES = {
 "es-ES": {**ES, "keywords": "animar,generador,texto,película,clip,arte,animación,hablar,reels,historia,creador,dibujo,vídeo,fotos"}, "es-MX": ES,
 "de-DE": {
  "name": "GenMagic: KI Video Generator", "subtitle": "Foto zu Video, Bilder machen",
  "keywords": "animieren,erstellen,text,film,clip,kunst,animation,sprechen,reels,geschichte,zeichnen,wallpaper",
  "promotionalText": "Neu: Mach zuerst ein Bild deiner Idee und lass es sich dann bewegen, mit Ton. Starte mit einem Satz oder mit einem deiner Fotos.",
  "description": """Sag, was passieren soll, und GenMagic macht daraus einen Videoclip mit Ton, aus deinen Worten oder aus einem deiner Fotos.

AUS DEINEN WORTEN
Schreib einen Satz wie "Ein Corgi surft bei Sonnenuntergang auf einer großen Welle". Wähle Hoch, Quadrat oder Breit und 8, 15 oder 30 Sekunden. Der Clip kommt mit bewegten Bildern und passendem Ton: Wellen, Musik, Regen.

AUS EINEM FOTO
Wähle ein Foto und sag, wie es sich bewegen soll. Dein Foto ist der erste Moment des Clips.

ERST ANSEHEN
Mach ein Bild deiner Idee, bevor du den Clip machst. Gefällt es dir, tippe auf "Bewegen", und dieses Bild wird der Anfang deines Clips.

AUCH BILDER
Mach Bilder aus deinen Worten, für Beiträge, Einladungen, Hintergründe oder einfach so.

ZAHL NUR, WAS DU MACHST
Jeder Clip ist ein einzelner Kauf. Es gibt kein Abo, und nichts verlängert sich. Klappt ein Clip nicht, bleibt dir, was du bezahlt hast, und du kannst ihn neu machen.

DEINS
Speichere Clips und Bilder in deinen Fotos oder teile sie mit Freunden. Alles, was du gemacht hast, liegt unter Meine Clips.

PRIVAT UND SICHER
Kein Konto, kein Name. Die App fragt, bevor sie etwas sendet, und mit einem Knopf löschst du alles, was du gemacht hast. Jede Anfrage wird vorher und nachher geprüft: Intime Bilder echter Menschen, alles Sexuelle mit Minderjährigen und Grausamkeit werden abgelehnt.

Clips und Bilder entstehen mit KI-Modellen von Meta und können Fehler enthalten. GenMagic gehört nicht zu Meta."""},
 "fr-FR": {
  "name": "GenMagic : Créer Vidéo par IA", "subtitle": "Photo en vidéo, faire images",
  "keywords": "animer,générateur,texte,film,clip,art,animation,parler,reels,histoire,créateur,dessin,fond,écran",
  "promotionalText": "Nouveau : créez d'abord une image de votre idée, puis animez-la, avec le son. Partez d'une phrase ou d'une de vos photos.",
  "description": """Dites ce qui doit se passer et GenMagic le crée : un clip vidéo avec le son, à partir de vos mots ou d'une de vos photos.

AVEC VOS MOTS
Écrivez une phrase, comme « un corgi surfe sur une grande vague au coucher du soleil ». Choisissez vertical, carré ou horizontal, et 8, 15 ou 30 secondes. Le clip arrive avec ses images animées et le son qui va avec : vagues, musique, pluie.

AVEC UNE PHOTO
Choisissez une photo et dites comment elle doit bouger. Votre photo est le premier instant du clip.

VOYEZ D'ABORD
Créez une image de votre idée avant de créer le clip. Si elle vous plaît, touchez « L'animer » et cette image devient le début de votre clip.

DES IMAGES AUSSI
Créez des images avec vos mots, pour vos publications, vos invitations, vos fonds d'écran ou juste pour le plaisir.

PAYEZ CE QUE VOUS CRÉEZ
Chaque clip est un achat. Il n'y a pas d'abonnement et rien ne se renouvelle. Si un clip échoue, ce que vous avez payé reste à vous et vous pouvez le refaire.

À VOUS
Enregistrez vos clips et vos images dans vos photos, ou partagez-les avec vos proches. Tout ce que vous avez créé est dans Mes clips.

PRIVÉ ET SÛR
Sans compte et sans nom. L'app demande avant d'envoyer quoi que ce soit, et un bouton supprime tout ce que vous avez créé. Chaque demande est vérifiée avant et après : les images intimes de vraies personnes, tout contenu sexuel avec des mineurs et la cruauté sont refusés.

Les clips et les images sont créés par des modèles d'IA de Meta et peuvent contenir des erreurs. GenMagic n'est pas affilié à Meta."""},
 "pt-BR": {
  "name": "GenMagic: Criar Vídeos com IA", "subtitle": "Foto em vídeo, crie imagens",
  "keywords": "animar,gerador,texto,filme,clipe,arte,animação,falar,reels,história,criador,desenho,papel,parede",
  "promotionalText": "Novo: crie primeiro uma imagem da sua ideia e depois dê movimento a ela, com som. Comece com uma frase ou com uma das suas fotos.",
  "description": """Diga o que deve acontecer e o GenMagic cria: um clipe de vídeo com som, a partir das suas palavras ou de uma das suas fotos.

COM SUAS PALAVRAS
Escreva uma frase, como "um corgi surfa uma onda grande ao pôr do sol". Escolha vertical, quadrado ou horizontal, e 8, 15 ou 30 segundos. O clipe chega com imagens em movimento e o som que combina: ondas, música, chuva.

COM UMA FOTO
Escolha uma foto e diga como ela deve se mexer. Sua foto é o primeiro momento do clipe.

VEJA ANTES
Crie uma imagem da sua ideia antes de criar o clipe. Se gostar, toque em "Dar movimento" e essa imagem vira o começo do seu clipe.

IMAGENS TAMBÉM
Crie imagens com suas palavras, para posts, convites, papéis de parede ou só por diversão.

PAGUE PELO QUE CRIAR
Cada clipe é uma compra. Não há assinatura e nada se renova. Se um clipe não der certo, o que você pagou continua seu e você pode criar de novo.

É SEU
Salve clipes e imagens nas suas fotos ou compartilhe com os amigos. Tudo o que você criou fica em Meus clipes.

PRIVADO E SEGURO
Sem conta e sem nome. O app pergunta antes de enviar qualquer coisa, e um botão apaga tudo o que você criou. Cada pedido é verificado antes e depois: imagens íntimas de pessoas reais, qualquer conteúdo sexual com menores e crueldade são recusados.

Os clipes e as imagens são criados por modelos de IA da Meta e podem conter erros. O GenMagic não é afiliado à Meta."""}}
IAP = {"es-ES": ES_IAP, "es-MX": ES_IAP,
 "de-DE": {"clip8": ("Clip, 8 Sekunden", "Ein KI-Videoclip, 8 Sekunden, mit Ton"), "clip15": ("Clip, 15 Sekunden", "Ein KI-Videoclip, 15 Sekunden, mit Ton"),
           "clip30": ("Clip, 30 Sekunden", "Ein KI-Videoclip, 30 Sekunden, mit Ton"), "pictures20": ("20 Bilder", "Zwanzig KI-Bilder, wann immer du willst")},
 "fr-FR": {"clip8": ("Clip de 8 secondes", "Un clip vidéo par IA, 8 secondes, avec le son"), "clip15": ("Clip de 15 secondes", "Un clip vidéo par IA, 15 secondes, avec le son"),
           "clip30": ("Clip de 30 secondes", "Un clip vidéo par IA, 30 secondes, avec le son"), "pictures20": ("20 images", "Vingt images par IA, à utiliser quand vous voulez")},
 "pt-BR": {"clip8": ("Clipe de 8 segundos", "Um clipe de vídeo com IA, 8 segundos, com som"), "clip15": ("Clipe de 15 segundos", "Um clipe de vídeo com IA, 15 segundos, com som"),
           "clip30": ("Clipe de 30 segundos", "Um clipe de vídeo com IA, 30 segundos, com som"), "pictures20": ("20 imagens", "Vinte imagens com IA, para usar quando quiser")}}

def check():
    bad = []
    for lang, p in PAGES.items():
        for k, most in (("name", 30), ("subtitle", 30), ("keywords", 100), ("promotionalText", 170), ("description", 4000)):
            if len(p[k]) > most: bad.append(f"{lang} {k}: {len(p[k])} letters, Apple takes {most}")
        for k, v in p.items():
            if "\u2014" in v: bad.append(f"{lang} {k}: a long dash")
        for key, (n, d) in IAP[lang].items():
            if len(n) > 30 or len(d) > 55: bad.append(f"{lang} {key}: too long ({len(n)}, {len(d)})")
    if bad: raise SystemExit("\n".join(bad))
    print("every text fits")

def put(kind, parent, parent_kind, list_path, lang, words):
    have = next((l["id"] for l in call("GET", list_path)["data"] if l["attributes"]["locale"] == lang), None)
    if have: patch(kind, have, words)
    else: call("POST", f"v1/{kind}", {"data": {"type": kind, "attributes": {"locale": lang, **words}, "relationships": {parent_kind[0]: rel(parent_kind[1], parent)}}})

def page(lang, i, v):
    p = PAGES[lang]
    put("appInfoLocalizations", i, ("appInfo", "appInfos"), f"v1/appInfos/{i}/appInfoLocalizations?limit=50", lang, {"name": p["name"], "subtitle": p["subtitle"], "privacyPolicyUrl": META["privacyPolicyUrl"]})
    put("appStoreVersionLocalizations", v, ("appStoreVersion", "appStoreVersions"), f"v1/appStoreVersions/{v}/appStoreVersionLocalizations?limit=50", lang,
        {**{k: p[k] for k in ("description", "keywords", "promotionalText")}, "supportUrl": META["supportUrl"], "marketingUrl": META["marketingUrl"]})
    return f"{lang}: page"

def product(p):
    key = p["attributes"]["productId"].rsplit(".", 1)[1]
    for lang in PAGES:
        n, d = IAP[lang][key]
        put("inAppPurchaseLocalizations", p["id"], ("inAppPurchaseV2", "inAppPurchases"), f"v2/inAppPurchases/{p['id']}/inAppPurchaseLocalizations?limit=50", lang, {"name": n, "description": d})
    return f"{key}: {len(PAGES)} languages"

if __name__ == "__main__":
    check()
    if sys.argv[1:] == ["set"]:
        i, v = info(), version()
        for lang in PAGES: print(page(lang, i, v), flush=True)
        with ThreadPoolExecutor(4) as pool:
            for job in [pool.submit(product, p) for p in purchases()]:
                try: print(job.result(), flush=True)
                except Exception as e: print("FAILED", e, flush=True)
