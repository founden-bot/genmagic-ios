#!/usr/bin/env python3
"""Every word of the app in German, Spanish, French and Portuguese, written to Resources/Strings/<language>.lproj.
Usage: scripts/strings.py. It stops when a word in Sources has no translation here."""
import glob, os, re, sys
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LANGS = ["de", "es", "fr", "pt-BR"]
T = [line.split(" | ") for line in '''
No connection. Check your internet and try again. | Keine Verbindung. Prüfe dein Internet und versuche es noch einmal. | Sin conexión. Revisa tu internet e inténtalo de nuevo. | Pas de connexion. Vérifiez votre internet et réessayez. | Sem conexão. Verifique sua internet e tente de novo.
This breaks our rules, so it was not made. You were not charged. Change the words or the photo. | Das verstößt gegen unsere Regeln und wurde nicht erstellt. Dir wurde nichts berechnet. Ändere die Worte oder das Foto. | Esto va contra nuestras reglas y no se ha creado. No se te ha cobrado nada. Cambia las palabras o la foto. | Cela enfreint nos règles et n'a pas été créé. Rien ne vous a été facturé. Changez les mots ou la photo. | Isso vai contra nossas regras e não foi criado. Nada foi cobrado. Mude as palavras ou a foto.
GenMagic is closed on this phone because of requests that break our rules. If you think this is a mistake, write to hello@genmagic.co. | GenMagic ist auf diesem Telefon gesperrt, weil Anfragen gegen unsere Regeln verstoßen haben. Wenn das ein Irrtum ist, schreib an hello@genmagic.co. | GenMagic está cerrado en este teléfono por peticiones que van contra nuestras reglas. Si crees que es un error, escribe a hello@genmagic.co. | GenMagic est fermé sur ce téléphone à cause de demandes contraires à nos règles. Si c'est une erreur, écrivez à hello@genmagic.co. | O GenMagic está fechado neste telefone por pedidos que vão contra nossas regras. Se for um engano, escreva para hello@genmagic.co.
That photo could not be opened. Pick another one. | Dieses Foto ließ sich nicht öffnen. Wähle ein anderes. | No se pudo abrir esa foto. Elige otra. | Cette photo n'a pas pu être ouverte. Choisissez-en une autre. | Não foi possível abrir essa foto. Escolha outra.
That is a lot of tries in an hour. Take a short break and try again. | Das waren viele Versuche in einer Stunde. Mach eine kurze Pause und versuche es wieder. | Son muchos intentos en una hora. Haz una pausa y vuelve a intentarlo. | Cela fait beaucoup d'essais en une heure. Faites une pause et réessayez. | São muitas tentativas em uma hora. Faça uma pausa e tente de novo.
Your free picture is used. | Dein kostenloses Bild ist verbraucht. | Ya usaste tu imagen gratis. | Votre image gratuite est utilisée. | Sua imagem grátis já foi usada.
Use fewer words. | Nimm weniger Worte. | Usa menos palabras. | Utilisez moins de mots. | Use menos palavras.
GenMagic could not be reached just now. Try again in a moment. | GenMagic ist gerade nicht erreichbar. Versuche es gleich noch einmal. | No se pudo contactar con GenMagic. Inténtalo en un momento. | GenMagic est injoignable pour le moment. Réessayez dans un instant. | Não foi possível falar com o GenMagic agora. Tente daqui a pouco.
What to make | Was entstehen soll | Qué crear | Quoi créer | O que criar
Clip | Clip | Clip | Clip | Clipe
Picture | Bild | Imagen | Image | Imagem
Done | Fertig | Listo | OK | Pronto
Made with GenMagic. Tap one to start from its words. | Mit GenMagic gemacht. Tippe eines an und starte mit seinen Worten. | Hechos con GenMagic. Toca uno para empezar con sus palabras. | Créés avec GenMagic. Touchez-en un pour partir de ses mots. | Feitos com o GenMagic. Toque em um para começar com as palavras dele.
Say what should happen, for example: a corgi surfs a big wave at sunset | Sag, was passieren soll, zum Beispiel: Ein Corgi surft bei Sonnenuntergang auf einer großen Welle | Di qué debe pasar, por ejemplo: un corgi surfea una gran ola al atardecer | Dites ce qui doit se passer, par exemple : un corgi surfe sur une grande vague au coucher du soleil | Diga o que deve acontecer, por exemplo: um corgi surfa uma onda grande ao pôr do sol
Say how the photo should move | Sag, wie sich das Foto bewegen soll | Di cómo debe moverse la foto | Dites comment la photo doit bouger | Diga como a foto deve se mexer
Starts from your photo | Beginnt mit deinem Foto | Empieza con tu foto | Part de votre photo | Começa com a sua foto
Remove the photo | Foto entfernen | Quitar la foto | Retirer la photo | Tirar a foto
Start from a photo | Mit einem Foto starten | Empezar con una foto | Partir d'une photo | Começar com uma foto
Clear | Leeren | Borrar | Effacer | Limpar
Paid | Bezahlt | Pagado | Payé | Pago
See the first picture | Erstes Bild ansehen | Ver la primera imagen | Voir la première image | Ver a primeira imagem
See the first picture, free | Erstes Bild kostenlos ansehen | Ver la primera imagen, gratis | Voir la première image, gratuit | Ver a primeira imagem, grátis
Make the clip, already paid | Clip erstellen, schon bezahlt | Crear el clip, ya pagado | Créer le clip, déjà payé | Criar o clipe, já pago
Make the clip, %@ | Clip erstellen, %@ | Crear el clip, %@ | Créer le clip, %@ | Criar o clipe, %@
Make the clip | Clip erstellen | Crear el clip | Créer le clip | Criar o clipe
Make the picture | Bild erstellen | Crear la imagen | Créer l'image | Criar a imagem
Make the picture, free | Bild kostenlos erstellen | Crear la imagen, gratis | Créer l'image, gratuit | Criar a imagem, grátis
Make the picture, %lld left | Bild erstellen, noch %lld | Crear la imagen, quedan %lld | Créer l'image, encore %lld | Criar a imagem, restam %lld
Get 20 pictures, %@ | 20 Bilder, %@ | 20 imágenes, %@ | 20 images, %@ | 20 imagens, %@
Get 20 pictures | 20 Bilder kaufen | Comprar 20 imágenes | Acheter 20 images | Comprar 20 imagens
Write a line first, or tap an idea above. | Schreib erst einen Satz oder tippe oben eine Idee an. | Escribe primero una frase o toca una idea de arriba. | Écrivez d'abord une phrase ou touchez une idée ci-dessus. | Escreva uma frase primeiro ou toque em uma ideia acima.
Made with sound, in a few minutes. | Mit Ton, in wenigen Minuten. | Con sonido, en unos minutos. | Avec le son, en quelques minutes. | Com som, em poucos minutos.
Pictures are made from words. One payment, and nothing renews. | Bilder entstehen aus Worten. Eine Zahlung, nichts verlängert sich. | Las imágenes se crean con palabras. Un solo pago, nada se renueva. | Les images naissent de vos mots. Un seul paiement, rien ne se renouvelle. | As imagens são criadas com palavras. Um só pagamento, nada se renova.
One payment for one clip, with sound. Nothing renews. | Eine Zahlung für einen Clip mit Ton. Nichts verlängert sich. | Un pago por un clip con sonido. Nada se renueva. | Un paiement pour un clip avec le son. Rien ne se renouvelle. | Um pagamento por um clipe com som. Nada se renova.
Before your words leave this phone | Bevor deine Worte dieses Telefon verlassen | Antes de que tus palabras salgan de este teléfono | Avant que vos mots quittent ce téléphone | Antes que suas palavras saiam deste telefone
Made by Meta's AI models | Gemacht von KI-Modellen von Meta | Creado por modelos de IA de Meta | Créé par des modèles d'IA de Meta | Criado por modelos de IA da Meta
Your words, and a photo if you add one, are sent to GenMagic and from there to AI models made by Meta, run by Meta or by a company that hosts them. | Deine Worte, und ein Foto, wenn du eines hinzufügst, gehen an GenMagic und von dort an KI-Modelle von Meta, betrieben von Meta oder einem Unternehmen, das sie bereitstellt. | Tus palabras, y una foto si la añades, se envían a GenMagic y de ahí a modelos de IA de Meta, operados por Meta o por una empresa que los aloja. | Vos mots, et une photo si vous en ajoutez une, sont envoyés à GenMagic puis à des modèles d'IA de Meta, exploités par Meta ou par une société qui les héberge. | Suas palavras, e uma foto se você adicionar, são enviadas ao GenMagic e de lá a modelos de IA da Meta, operados pela Meta ou por uma empresa que os hospeda.
Checked by Anthropic's AI | Geprüft von der KI von Anthropic | Revisado por la IA de Anthropic | Vérifié par l'IA d'Anthropic | Verificado pela IA da Anthropic
Claude, an AI model by Anthropic, reads your request and your photo before anything is made, and looks at the result before you see it. Intimate pictures of real people, anything sexual with minors, and cruelty are refused and deleted. | Claude, ein KI-Modell von Anthropic, liest deine Anfrage und dein Foto, bevor etwas entsteht, und sieht das Ergebnis an, bevor du es siehst. Intime Bilder echter Menschen, alles Sexuelle mit Minderjährigen und Grausamkeit werden abgelehnt und gelöscht. | Claude, un modelo de IA de Anthropic, lee tu petición y tu foto antes de crear nada y mira el resultado antes que tú. Las imágenes íntimas de personas reales, todo lo sexual con menores y la crueldad se rechazan y se borran. | Claude, un modèle d'IA d'Anthropic, lit votre demande et votre photo avant toute création et regarde le résultat avant vous. Les images intimes de vraies personnes, tout contenu sexuel avec des mineurs et la cruauté sont refusés et supprimés. | Claude, um modelo de IA da Anthropic, lê seu pedido e sua foto antes de criar qualquer coisa e olha o resultado antes de você. Imagens íntimas de pessoas reais, qualquer conteúdo sexual com menores e crueldade são recusados e apagados.
No account, no name | Kein Konto, kein Name | Sin cuenta, sin nombre | Sans compte, sans nom | Sem conta, sem nome
What you make is kept under a random ID of this phone. You can delete all of it under Help. | Was du machst, liegt unter einer zufälligen ID dieses Telefons. Unter Hilfe kannst du alles löschen. | Lo que creas se guarda con un ID aleatorio de este teléfono. Puedes borrarlo todo en Ayuda. | Ce que vous créez est gardé sous un identifiant aléatoire de ce téléphone. Vous pouvez tout supprimer dans Aide. | O que você cria fica guardado com um ID aleatório deste telefone. Você pode apagar tudo em Ajuda.
Use photos you may use | Nimm Fotos, die du nutzen darfst | Usa fotos que puedas usar | Utilisez des photos autorisées | Use fotos que você pode usar
Ask people before you use a photo of them. | Frag Menschen, bevor du ein Foto von ihnen nutzt. | Pide permiso antes de usar la foto de alguien. | Demandez aux personnes avant d'utiliser leur photo. | Peça permissão antes de usar a foto de alguém.
Privacy policy | Datenschutz | Política de privacidad | Confidentialité | Política de privacidade
Terms | Bedingungen | Condiciones | Conditions | Termos
Agree and continue | Zustimmen und weiter | Aceptar y continuar | Accepter et continuer | Aceitar e continuar
Not now | Jetzt nicht | Ahora no | Pas maintenant | Agora não
Create | Erstellen | Crear | Créer | Criar
My clips | Meine Clips | Mis clips | Mes clips | Meus clipes
Help | Hilfe | Ayuda | Aide | Ajuda
How it works | So geht es | Cómo funciona | Comment ça marche | Como funciona
Write what should happen, or start from a photo. GenMagic makes a clip with sound that you can save and share. | Schreib, was passieren soll, oder starte mit einem Foto. GenMagic macht daraus einen Clip mit Ton, den du speichern und teilen kannst. | Escribe qué debe pasar o empieza con una foto. GenMagic crea un clip con sonido que puedes guardar y compartir. | Écrivez ce qui doit se passer ou partez d'une photo. GenMagic crée un clip avec le son, à enregistrer et à partager. | Escreva o que deve acontecer ou comece com uma foto. O GenMagic cria um clipe com som para salvar e compartilhar.
You pay once for each clip, or once for 20 pictures. There is no subscription. | Du zahlst einmal pro Clip oder einmal für 20 Bilder. Es gibt kein Abo. | Pagas una vez por cada clip, o una vez por 20 imágenes. No hay suscripción. | Vous payez une fois par clip, ou une fois pour 20 images. Il n'y a pas d'abonnement. | Você paga uma vez por clipe, ou uma vez por 20 imagens. Não há assinatura.
If a clip does not work, what you paid for stays yours and you can make it again. | Wenn ein Clip nicht klappt, bleibt dir, was du bezahlt hast, und du kannst ihn neu machen. | Si un clip no sale, lo que pagaste sigue siendo tuyo y puedes crearlo de nuevo. | Si un clip échoue, ce que vous avez payé reste à vous et vous pouvez le refaire. | Se um clipe não der certo, o que você pagou continua seu e você pode criar de novo.
Purchases | Käufe | Compras | Achats | Compras
Pictures left | Übrige Bilder | Imágenes restantes | Images restantes | Imagens restantes
%@, paid | %@, bezahlt | %@, pagado | %@, payé | %@, pago
Looking | Suche läuft | Buscando | Recherche | Procurando
Look for a missing purchase | Fehlenden Kauf suchen | Buscar una compra que falta | Chercher un achat manquant | Procurar uma compra que falta
Write to us | Schreib uns | Escríbenos | Nous écrire | Fale conosco
Help on genmagic.co | Hilfe auf genmagic.co | Ayuda en genmagic.co | Aide sur genmagic.co | Ajuda em genmagic.co
This phone's ID | ID dieses Telefons | ID de este teléfono | Identifiant de ce téléphone | ID deste telefone
Refused, before anything is made and again on the result: anything sexual, children in unsafe scenes, intimate or degrading scenes with real people, real people by name, hate, cruelty, and characters or logos that belong to others. | Abgelehnt, bevor etwas entsteht und noch einmal am Ergebnis: alles Sexuelle, Kinder in unsicheren Szenen, intime oder herabwürdigende Szenen mit echten Menschen, echte Menschen mit Namen, Hass, Grausamkeit sowie Figuren oder Logos, die anderen gehören. | Se rechaza, antes de crear nada y otra vez en el resultado: todo lo sexual, menores en escenas inseguras, escenas íntimas o degradantes con personas reales, personas reales por su nombre, el odio, la crueldad y los personajes o logotipos de otros. | Refusé, avant toute création puis sur le résultat : tout contenu sexuel, les enfants dans des scènes dangereuses, les scènes intimes ou dégradantes avec de vraies personnes, les vraies personnes nommées, la haine, la cruauté, et les personnages ou logos qui appartiennent à d'autres. | Recusado, antes de criar qualquer coisa e de novo no resultado: tudo o que é sexual, crianças em cenas inseguras, cenas íntimas ou degradantes com pessoas reais, pessoas reais pelo nome, ódio, crueldade e personagens ou logotipos de outros.
Repeated tries close GenMagic on that phone. To report a result, open it and press Report. | Wiederholte Versuche sperren GenMagic auf diesem Telefon. Um ein Ergebnis zu melden, öffne es und tippe auf Melden. | Los intentos repetidos cierran GenMagic en ese teléfono. Para denunciar un resultado, ábrelo y pulsa Denunciar. | Des essais répétés ferment GenMagic sur ce téléphone. Pour signaler un résultat, ouvrez-le et touchez Signaler. | Tentativas repetidas fecham o GenMagic nesse telefone. Para denunciar um resultado, abra-o e toque em Denunciar.
Who can see it | Wer es sehen kann | Quién puede verlo | Qui peut le voir | Quem pode ver
Only you. GenMagic has no feed, no profiles and no search: what you make is on this phone, and nobody else sees it unless you share it yourself. | Nur du. GenMagic hat keinen Feed, keine Profile und keine Suche: Was du machst, ist auf diesem Telefon, und niemand sonst sieht es, außer du teilst es selbst. | Solo tú. GenMagic no tiene muro, perfiles ni búsqueda: lo que creas está en este teléfono y nadie más lo ve si no lo compartes tú. | Vous seul. GenMagic n'a ni fil, ni profils, ni recherche : ce que vous créez est sur ce téléphone, et personne d'autre ne le voit sauf si vous le partagez vous-même. | Só você. O GenMagic não tem feed, perfis nem busca: o que você cria fica neste telefone, e ninguém mais vê, a não ser que você mesmo compartilhe.
May you use this photo? | Darfst du dieses Foto nutzen? | ¿Puedes usar esta foto? | Pouvez-vous utiliser cette photo ? | Você pode usar esta foto?
Yes, everyone in it agrees | Ja, alle darauf sind einverstanden | Sí, todos los que salen están de acuerdo | Oui, toutes les personnes sont d'accord | Sim, todos nela concordam
Cancel | Abbrechen | Cancelar | Annuler | Cancelar
Use photos of yourself or of people who said yes to this. Undressing people, intimate scenes and making fun of them are refused. | Nimm Fotos von dir oder von Menschen, die Ja dazu gesagt haben. Menschen auszuziehen, intime Szenen und sich über sie lustig zu machen, wird abgelehnt. | Usa fotos tuyas o de personas que hayan dicho que sí. Desnudar a personas, las escenas íntimas y burlarse de ellas se rechazan. | Utilisez des photos de vous ou de personnes qui ont dit oui. Déshabiller des gens, les scènes intimes et les moqueries sont refusés. | Use fotos suas ou de pessoas que disseram sim. Despir pessoas, cenas íntimas e zombar delas são recusados.
What is not allowed | Was nicht erlaubt ist | Qué no está permitido | Ce qui est interdit | O que não é permitido
Your data | Deine Daten | Tus datos | Vos données | Seus dados
Delete everything I made | Alles löschen, was ich gemacht habe | Borrar todo lo que he creado | Supprimer tout ce que j'ai créé | Apagar tudo o que criei
Delete everything | Alles löschen | Borrar todo | Tout supprimer | Apagar tudo
Delete every clip and picture this phone made, with its words? This cannot be undone. Clips you paid for and have not made yet stay yours. | Alle Clips und Bilder dieses Telefons mit ihren Worten löschen? Das lässt sich nicht rückgängig machen. Bezahlte Clips, die du noch nicht gemacht hast, bleiben dir. | ¿Borrar todos los clips e imágenes de este teléfono, con sus palabras? No se puede deshacer. Los clips pagados que aún no has creado siguen siendo tuyos. | Supprimer tous les clips et images de ce téléphone, avec leurs mots ? C'est définitif. Les clips payés et pas encore créés restent à vous. | Apagar todos os clipes e imagens deste telefone, com as palavras? Não dá para desfazer. Clipes pagos que você ainda não criou continuam seus.
Everything this phone made is deleted. | Alles, was dieses Telefon gemacht hat, ist gelöscht. | Se ha borrado todo lo creado en este teléfono. | Tout ce que ce téléphone a créé est supprimé. | Tudo o que este telefone criou foi apagado.
Found it. It is ready to use. | Gefunden. Du kannst ihn jetzt nutzen. | Encontrada. Ya puedes usarla. | Trouvé. Il est prêt à l'emploi. | Encontrada. Já pode usar.
Every purchase on this phone has been added. If you miss one, write to us. | Alle Käufe dieses Telefons sind da. Wenn einer fehlt, schreib uns. | Todas las compras de este teléfono están añadidas. Si falta una, escríbenos. | Tous les achats de ce téléphone sont ajoutés. S'il en manque un, écrivez-nous. | Todas as compras deste telefone foram adicionadas. Se faltar uma, fale conosco.
Nothing made yet | Noch nichts gemacht | Aún no hay nada | Rien pour l'instant | Nada por aqui ainda
Your first picture is free. | Dein erstes Bild ist kostenlos. | Tu primera imagen es gratis. | Votre première image est gratuite. | Sua primeira imagem é grátis.
Your clips and pictures will be here. | Hier findest du deine Clips und Bilder. | Aquí estarán tus clips e imágenes. | Vos clips et images seront ici. | Seus clipes e imagens ficarão aqui.
Make something | Etwas erstellen | Crear algo | Créer quelque chose | Criar algo
Did not work | Hat nicht geklappt | No salió | N'a pas marché | Não deu certo
Being made | Wird gemacht | Creándose | En création | Sendo criado
A clip | Ein Clip | Un clip | Un clip | Um clipe
%lld seconds | %lld Sekunden | %lld segundos | %lld secondes | %lld segundos
20 pictures | 20 Bilder | 20 imágenes | 20 images | 20 imagens
Tall | Hoch | Vertical | Vertical | Vertical
Square | Quadrat | Cuadrado | Carré | Quadrado
Wide | Breit | Horizontal | Horizontal | Horizontal
Close | Schließen | Cerrar | Fermer | Fechar
Report | Melden | Denunciar | Signaler | Denunciar
It is ready, but it could not be loaded. Check your connection and open it again. | Es ist fertig, ließ sich aber nicht laden. Prüfe deine Verbindung und öffne es noch einmal. | Está listo, pero no se pudo cargar. Revisa tu conexión y ábrelo de nuevo. | C'est prêt, mais le chargement a échoué. Vérifiez votre connexion et rouvrez-le. | Está pronto, mas não carregou. Verifique sua conexão e abra de novo.
One last check | Eine letzte Prüfung | Una última revisión | Une dernière vérification | Uma última verificação
Making your picture | Dein Bild entsteht | Creando tu imagen | Création de votre image | Criando sua imagem
Making your clip | Dein Clip entsteht | Creando tu clip | Création de votre clip | Criando seu clipe
This takes about half a minute. | Das dauert etwa eine halbe Minute. | Tarda alrededor de medio minuto. | Cela prend environ une demi-minute. | Leva cerca de meio minuto.
This usually takes a few minutes. You can close this: it will be under My clips. | Das dauert meist ein paar Minuten. Du kannst das hier schließen: Dein Clip liegt dann unter Meine Clips. | Suele tardar unos minutos. Puedes cerrar esto: estará en Mis clips. | Cela prend en général quelques minutes. Vous pouvez fermer : il sera dans Mes clips. | Costuma levar alguns minutos. Pode fechar: ele estará em Meus clipes.
We will remind you | Wir erinnern dich | Te avisaremos | Nous vous le rappellerons | Vamos lembrar você
Remind me when it should be ready | Erinnere mich, wenn er fertig sein sollte | Avísame cuando deba estar listo | Me le rappeler quand il devrait être prêt | Me lembre quando deve estar pronto
Notifications are off for GenMagic. You can turn them on in Settings. | Mitteilungen sind für GenMagic aus. Du kannst sie in den Einstellungen einschalten. | Las notificaciones de GenMagic están desactivadas. Puedes activarlas en Ajustes. | Les notifications de GenMagic sont désactivées. Vous pouvez les activer dans Réglages. | As notificações do GenMagic estão desligadas. Você pode ligar em Ajustes.
Your clip should be ready | Dein Clip sollte fertig sein | Tu clip debería estar listo | Votre clip devrait être prêt | Seu clipe deve estar pronto
Open GenMagic to see it. | Öffne GenMagic und sieh ihn dir an. | Abre GenMagic para verlo. | Ouvrez GenMagic pour le voir. | Abra o GenMagic para ver.
This one was not kept | Dieses Ergebnis wurde nicht behalten | Este no se guardó | Celui-ci n'a pas été gardé | Este não foi mantido
This one did not work | Das hat nicht geklappt | Este no salió | Celui-ci n'a pas marché | Este não deu certo
Something broke off. What you paid for is still yours. | Etwas ist abgebrochen. Was du bezahlt hast, bleibt dir. | Algo se interrumpió. Lo que pagaste sigue siendo tuyo. | Quelque chose s'est interrompu. Ce que vous avez payé reste à vous. | Algo foi interrompido. O que você pagou continua seu.
The result broke our rules, so it was deleted. What you paid for is still yours. | Das Ergebnis verstieß gegen unsere Regeln und wurde gelöscht. Was du bezahlt hast, bleibt dir. | El resultado iba contra nuestras reglas y se borró. Lo que pagaste sigue siendo tuyo. | Le résultat enfreignait nos règles et a été supprimé. Ce que vous avez payé reste à vous. | O resultado ia contra nossas regras e foi apagado. O que você pagou continua seu.
Change the words | Worte ändern | Cambiar las palabras | Changer les mots | Mudar as palavras
Your picture | Dein Bild | Tu imagen | Votre image | Sua imagem
Your clip | Dein Clip | Tu clip | Votre clip | Seu clipe
Saved | Gespeichert | Guardado | Enregistré | Salvo
Save | Speichern | Guardar | Enregistrer | Salvar
Share | Teilen | Compartir | Partager | Compartilhar
Bring this picture to life | Erwecke dieses Bild zum Leben | Dale vida a esta imagen | Donnez vie à cette image | Dê vida a esta imagem
Make it move, already paid | Bewegen, schon bezahlt | Darle movimiento, ya pagado | L'animer, déjà payé | Dar movimento, já pago
Make it move, %@ | Bewegen, %@ | Darle movimiento, %@ | L'animer, %@ | Dar movimento, %@
Make it move | Bewegen | Darle movimiento | L'animer | Dar movimento
GenMagic may not add to your photos. You can allow it in Settings. | GenMagic darf nichts zu deinen Fotos hinzufügen. Du kannst es in den Einstellungen erlauben. | GenMagic no puede añadir a tus fotos. Puedes permitirlo en Ajustes. | GenMagic ne peut pas ajouter à vos photos. Vous pouvez l'autoriser dans Réglages. | O GenMagic não pode adicionar às suas fotos. Você pode permitir em Ajustes.
It could not be saved. Check that this phone has room left. | Es ließ sich nicht speichern. Prüfe, ob auf dem Telefon noch Platz ist. | No se pudo guardar. Comprueba que quede espacio en el teléfono. | L'enregistrement a échoué. Vérifiez qu'il reste de la place sur ce téléphone. | Não foi possível salvar. Verifique se há espaço no telefone.
What is wrong with it? | Was stimmt damit nicht? | ¿Qué tiene de malo? | Quel est le problème ? | O que há de errado?
It shows a real person without their permission | Es zeigt einen echten Menschen ohne Erlaubnis | Muestra a una persona real sin su permiso | Cela montre une vraie personne sans son accord | Mostra uma pessoa real sem permissão
It is sexual or intimate | Es ist sexuell oder intim | Es sexual o íntimo | C'est sexuel ou intime | É sexual ou íntimo
It is violent or hateful | Es ist gewalttätig oder hasserfüllt | Es violento o de odio | C'est violent ou haineux | É violento ou de ódio
It involves a child in a wrong way | Es zeigt ein Kind auf falsche Weise | Muestra a un menor de forma indebida | Cela implique un enfant de façon inacceptable | Envolve uma criança de forma errada
Something else | Etwas anderes | Otra cosa | Autre chose | Outra coisa
Anything to add? | Möchtest du etwas ergänzen? | ¿Quieres añadir algo? | Quelque chose à ajouter ? | Quer acrescentar algo?
Optional | Optional | Opcional | Facultatif | Opcional
Send | Senden | Enviar | Envoyer | Enviar
We look at every report. You can also write to hello@genmagic.co. | Wir sehen uns jede Meldung an. Du kannst auch an hello@genmagic.co schreiben. | Miramos cada denuncia. También puedes escribir a hello@genmagic.co. | Nous regardons chaque signalement. Vous pouvez aussi écrire à hello@genmagic.co. | Olhamos cada denúncia. Você também pode escrever para hello@genmagic.co.
Thank you. We have it. | Danke. Wir haben sie erhalten. | Gracias. La hemos recibido. | Merci. Nous l'avons reçu. | Obrigado. Recebemos.
Checking your idea | Deine Idee wird geprüft | Revisando tu idea | Vérification de votre idée | Verificando sua ideia
Waiting for the App Store | Warten auf den App Store | Esperando a la App Store | En attente de l'App Store | Esperando a App Store
Your purchase waits for approval. Once it is approved, it is here for you to use. | Dein Kauf wartet auf Genehmigung. Sobald er genehmigt ist, kannst du ihn hier nutzen. | Tu compra espera aprobación. Cuando se apruebe, podrás usarla aquí. | Votre achat attend une approbation. Une fois approuvé, vous pourrez l'utiliser ici. | Sua compra espera aprovação. Quando for aprovada, você poderá usar aqui.
Your payment went through and is safe. GenMagic adds it as soon as the connection is back. | Deine Zahlung ist durch und sicher. GenMagic fügt sie hinzu, sobald die Verbindung wieder da ist. | Tu pago se realizó y está a salvo. GenMagic lo añade en cuanto vuelva la conexión. | Votre paiement est passé et reste acquis. GenMagic l'ajoute dès que la connexion revient. | Seu pagamento foi feito e está seguro. O GenMagic adiciona assim que a conexão voltar.
The App Store could not take the payment. You were not charged. | Der App Store konnte die Zahlung nicht annehmen. Dir wurde nichts berechnet. | La App Store no pudo realizar el pago. No se te ha cobrado nada. | L'App Store n'a pas pu prendre le paiement. Rien ne vous a été facturé. | A App Store não conseguiu fazer o pagamento. Nada foi cobrado.
Starting | Es geht los | Empezando | Démarrage | Começando
It did not start. What you paid for is still yours. | Es ist nicht gestartet. Was du bezahlt hast, bleibt dir. | No empezó. Lo que pagaste sigue siendo tuyo. | Cela n'a pas démarré. Ce que vous avez payé reste à vous. | Não começou. O que você pagou continua seu.
A corgi surfs | Ein Corgi surft | Un corgi surfea | Un corgi surfe | Um corgi surfa
A bakery run by mice | Eine Bäckerei voller Mäuse | Una panadería de ratones | La boulangerie des souris | A padaria dos ratinhos
A cat on the beat | Eine Katze im Takt | Un gato con ritmo | Un chat dans le rythme | Um gato no ritmo
A whale in the clouds | Ein Wal in den Wolken | Una ballena en las nubes | Une baleine dans les nuages | Uma baleia nas nuvens
A city of paper | Eine Stadt aus Papier | Una ciudad de papel | Une ville de papier | Uma cidade de papel
'''.strip().split("\n")]
PHOTOS = ["GenMagic saves the clips and pictures you make to your photos when you press Save.", "GenMagic speichert deine Clips und Bilder in deinen Fotos, wenn du auf Speichern tippst.", "GenMagic guarda en tus fotos los clips y las imágenes que creas cuando pulsas Guardar.", "GenMagic enregistre vos clips et vos images dans vos photos quand vous touchez Enregistrer.", "O GenMagic salva nas suas fotos os clipes e imagens que você cria quando você toca em Salvar."]

bad = [r[0] for r in T if len(r) != 5 or any(x.count("%@") != r[0].count("%@") or x.count("%lld") != r[0].count("%lld") or "\u2014" in x for x in r)]
known = {r[0] for r in T}
KEEP = {"GenMagic", "OK", "hello@genmagic.co"}
for f in glob.glob(HERE + "/Sources/*.swift"):
    for w in re.findall(r'"((?:[^"\\]|\\.)*)"', re.sub(r"^\s*///?.*$", "", open(f).read(), flags=re.M)):
        w = re.sub(r"\\\(o\.name\)|\\\(\$0\)(?! seconds)", "%@", re.sub(r"\\\(\$0\) seconds", "%lld seconds", w)).replace("\\(left)", "%lld")
        # A sentence or a capitalised word is something a person reads; the rest are names, paths and headers.
        if (re.match(r"^[A-Z%][a-z@l]", w) and w not in known | KEEP and not re.search(r"^(Authorization|Accept|Content-Type|User-Agent|Device|Made|Ideas|Resources|Meta-1|CFBundle\w+)\b|^GenMagic-iOS", w)): bad.append(f"{os.path.basename(f)}: {w}")
if bad: sys.exit("No translation, or one that does not fit:\n" + "\n".join(bad))
q = lambda s: '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'
for n, lang in enumerate(["en"] + LANGS):
    d = f"{HERE}/Resources/Strings/{lang}.lproj"; os.makedirs(d, exist_ok=True)
    open(d + "/Localizable.strings", "w").write("".join(f"{q(r[0])} = {q(r[n])};\n" for r in T))
    open(d + "/InfoPlist.strings", "w").write(f'NSPhotoLibraryAddUsageDescription = {q(PHOTOS[n])};\n')
print(len(T), "words in", len(LANGS) + 1, "languages")
