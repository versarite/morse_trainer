unit uLocale;

{ UI text translations for the Morse Code Trainer. This unit only covers
  the interface language (button captions, labels, status messages) -- it
  has no effect on the Morse alphabet itself or on which characters the
  Copy/Koch/Random practice modes use, since Morse code and the practice
  character sets are the same regardless of the user's language.

  CurrentLang is auto-detected from the Windows UI language the first time
  this unit is loaded, and can be changed at any time from the dropdown on
  the Settings tab (see TForm1.LanguageChanged in uMain.pas); the form
  re-applies every translated caption immediately via ApplyLocale. }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  SysUtils;

type
  TAppLanguage = (
    langEnglish,
    langGerman,
    langSpanish,
    langFrench,
    langItalian,
    langPortuguese,
    langChinese,
    langRussian
  );

  TStrID = (
    sAppTitle,
    sTabCopy, sTabKoch, sTabSend, sTabRandom, sTabSettings,

    // Copy Practice tab
    sCopyInstructions, sStart, sStop, sYourAnswer, sScoreFmt,
    sCopySessionStopped, sCopyCorrectFmt, sCopyWrongFmt,

    // Koch Trainer tab
    sKochInstructions, sKochCharactersFmt, sStartRound,
    sKochRoundStoppedEarly, sKochCorrectFmt, sKochWrongFmt,
    sKochRoundCompleteFmt, sKochLevelUpFmt, sKochFullUnlocked,
    sKochKeepPracticingFmt,

    // Send / Playback tab
    sSendInstructions, sPlay, sMorsePattern,

    // Random Text tab
    sRandomInstructions, sRandomLetters, sRandomNumbers, sRandomFileText,
    sBrowse, sNoFileLoaded, sFileLoadedFmt, sCouldNotReadFile,
    sSelectTextFile, sFilterTextFiles, sFilterAllFiles, sPlayingFmt,
    sNothingToPlay, sStopped, sDone, sPleaseChooseFile,
    sCouldNotOpenAudio, sCouldNotReadFileFmt,

    // Settings tab
    sCharSpeedLabel, sUseFarnsworth, sEffectiveSpeedLabel, sToneFreqLabel,
    sFarnsworthExplain, sLanguageLabel,

    // Random Text tab: actual-throughput readout and target-speed control
    sRandomActualRateFmt, sUseTargetRate, sCpmUnit,
    sContextButton, sContextInfo
  );

const
  LanguageCount = Ord(High(TAppLanguage)) - Ord(Low(TAppLanguage)) + 1;

var
  CurrentLang: TAppLanguage;

// Returns the translation of ID in the current language (CurrentLang).
function T(ID: TStrID): String;

// Returns the language's own name, for the Settings-tab dropdown.
function LanguageName(Lang: TAppLanguage): String;

// Guesses a starting language from the Windows UI language. Falls back to
// English for anything not in the list above.
function DetectSystemLanguage: TAppLanguage;

implementation

// Declared directly from kernel32.dll rather than relying on the Windows
// unit to export it -- some FPC/Lazarus versions' Windows unit don't
// declare GetUserDefaultUILanguage, which otherwise fails the build with
// "Identifier not found". It's been part of kernel32 since Windows 2000,
// so this is safe on any Windows target this project cares about.
function GetUserDefaultUILanguage: Word; stdcall;
  external 'kernel32' name 'GetUserDefaultUILanguage';

const
  EN: array[TStrID] of String = (
    'Morse Code Trainer',
    'Copy Practice', 'Koch Trainer', 'Send / Playback', 'Random Text', 'Settings',

    'Click Start, then type the character you hear and press Enter.',
    'Start', 'Stop', 'Your answer:', 'Score: %d/%d (%.1f%%)',
    'Session stopped.', '%s -> correct', '%s -> wrong (was %s)',

    'Adaptive trainer: clear a 20-character round at >=90% to unlock the next character.',
    'Characters: %s', 'Start Round',
    'Round stopped early.', '[%d/%d] %s -> correct', '[%d/%d] %s -> wrong (was %s)',
    'Round complete: %d/%d correct (%.1f%%)', 'Level up! Now practicing %d characters: %s',
    'Full character set unlocked -- keep practicing for speed!',
    'Keep practicing at this level: %s',

    'Type text below and click Play to hear it in Morse.', 'Play', 'Morse pattern:',

    'Choose a source, then click Play. Each run uses 250 characters.',
    '250 random letters, in groups of 5', '250 random numbers, in groups of 5',
    'Load a text file and play 250 characters from a random position',
    'Browse...', 'No file loaded.', 'Loaded "%s" (%d characters).', 'Could not read file.',
    'Select a text file', 'Text files', 'All files', 'Playing %d of %d...',
    'Nothing to play.', 'Stopped.', 'Done.', 'Please choose a text file first.',
    'Could not open an audio output device.', 'Could not read file: %s',

    'Character speed (WPM):',
    'Use slower spacing between letters/words (Farnsworth method)',
    'Effective spacing speed (WPM):', 'Tone frequency (Hz):',
    'With Farnsworth spacing off (the default), every gap -- between ' +
    'letters, between groups/words, everywhere -- runs at the same speed ' +
    'as the letters themselves: true character speed, e.g. real 40 WPM ' +
    'throughout. Turn it on only if you want slower, beginner-friendly ' +
    'gaps while keeping each letter''s own sound realistic.',
    'Language:',

    'Actual rate for this text: %.0f characters/min (%.1f WPM)',
    'Set an exact speed for this run (characters/min)', 'characters/min',

    'Context',
    'Classic High-Speed Telegraphy (HST) competitions measure speed in ' +
    'characters per minute (cpm) on a standard 250-character text, with ' +
    'letters and figures tested separately -- usually in steps of 10 cpm ' +
    '(100, 110, 120, and so on). Figures are harder: every digit''s Morse ' +
    'code is five elements long, so a figures run feels slower than a ' +
    'letters run at the same cpm. Copying gets noticeably harder well ' +
    'before the extreme end: already around 130 cpm it starts to demand ' +
    'shortcuts, and roughly 200 cpm is about where human copying tops ' +
    'out. At these speeds, people write using their own personal ' +
    'shorthand rather than full characters, since there is no time to ' +
    'write letter-for-letter.' + LineEnding + LineEnding +
    'This is why this tab measures and shows the actual characters/min ' +
    'achieved, and lets you dial in an exact cpm target: the WPM setting ' +
    'alone does not translate evenly between a pure-letters run, a ' +
    'pure-figures run, and ordinary mixed text.'
  );

  DE: array[TStrID] of String = (
    'Morsetrainer',
    'Mitschreib-Übung', 'Koch-Trainer', 'Senden / Wiedergabe', 'Zufallstext', 'Einstellungen',

    'Klicke auf Start und tippe dann das gehörte Zeichen, dann Enter drücken.',
    'Start', 'Stopp', 'Deine Antwort:', 'Punkte: %d/%d (%.1f%%)',
    'Sitzung beendet.', '%s -> richtig', '%s -> falsch (war %s)',

    'Adaptiver Trainer: Erreiche in einer 20-Zeichen-Runde >=90%, um das nächste Zeichen freizuschalten.',
    'Zeichen: %s', 'Runde starten',
    'Runde vorzeitig beendet.', '[%d/%d] %s -> richtig', '[%d/%d] %s -> falsch (war %s)',
    'Runde abgeschlossen: %d/%d richtig (%.1f%%)', 'Stufe aufgestiegen! Jetzt werden %d Zeichen geübt: %s',
    'Vollständiger Zeichensatz freigeschaltet -- weiter üben für mehr Tempo!',
    'Auf diesem Niveau weiter üben: %s',

    'Text unten eingeben und auf Abspielen klicken, um ihn als Morsezeichen zu hören.',
    'Abspielen', 'Morsemuster:',

    'Quelle wählen und dann auf Abspielen klicken. Jeder Durchlauf verwendet 250 Zeichen.',
    '250 zufällige Buchstaben, in Gruppen zu 5', '250 zufällige Zahlen, in Gruppen zu 5',
    'Textdatei laden und 250 Zeichen ab einer zufälligen Stelle abspielen',
    'Durchsuchen...', 'Keine Datei geladen.', '"%s" geladen (%d Zeichen).', 'Datei konnte nicht gelesen werden.',
    'Textdatei auswählen', 'Textdateien', 'Alle Dateien', 'Spiele %d von %d...',
    'Nichts zum Abspielen.', 'Gestoppt.', 'Fertig.', 'Bitte zuerst eine Textdatei auswählen.',
    'Audiogerät konnte nicht geöffnet werden.', 'Datei konnte nicht gelesen werden: %s',

    'Zeichengeschwindigkeit (WPM):',
    'Langsamere Abstände zwischen Buchstaben/Wörtern verwenden (Farnsworth-Methode)',
    'Effektive Pausengeschwindigkeit (WPM):', 'Tonfrequenz (Hz):',
    'Wenn der Farnsworth-Abstand ausgeschaltet ist (Standard), laufen alle ' +
    'Pausen -- zwischen Buchstaben, zwischen Gruppen/Wörtern, überall -- ' +
    'mit derselben Geschwindigkeit wie die Buchstaben selbst: echte ' +
    'Zeichengeschwindigkeit, also z. B. tatsächlich 40 WPM durchgehend. ' +
    'Schalte ihn nur ein, wenn du langsamere, einsteigerfreundliche Pausen ' +
    'möchtest, während der Klang jedes Buchstabens realistisch bleibt.',
    'Sprache:',

    'Tatsächliche Rate für diesen Text: %.0f Zeichen/Min (%.1f WPM)',
    'Für diesen Durchlauf eine feste Geschwindigkeit vorgeben (Zeichen/Min)', 'Zeichen/Min',

    'Hintergrund',
    'Klassische Schnelltelegrafie-Wettbewerbe (High-Speed Telegraphy, HST) ' +
    'messen die Geschwindigkeit in Zeichen pro Minute (Zeichen/Min) anhand ' +
    'eines einheitlichen 250-Zeichen-Textes, wobei Buchstaben und Ziffern ' +
    'getrennt geprüft werden -- meist in Schritten von 10 Zeichen/Min ' +
    '(100, 110, 120 usw.). Ziffern sind schwieriger: Jedes Morsezeichen ' +
    'einer Ziffer besteht aus fünf Elementen, daher wirkt ein ' +
    'Ziffern-Durchlauf bei derselben Zeichen/Min-Rate langsamer als ein ' +
    'Buchstaben-Durchlauf. Das Mitschreiben wird schon lange vor dem ' +
    'Spitzenwert spürbar schwieriger: Bereits bei etwa 130 Zeichen/Min ' +
    'braucht man Abkürzungen, und bei etwa 200 Zeichen/Min liegt ' +
    'ungefähr die Grenze des menschlichen Mitschreibens. Bei diesem ' +
    'Tempo schreibt man mit eigenen Abkürzungen statt vollständiger ' +
    'Zeichen, da keine Zeit bleibt, Buchstabe für Buchstabe ' +
    'mitzuschreiben.' + LineEnding + LineEnding +
    'Deshalb misst und zeigt dieser Tab die tatsächlich erreichte ' +
    'Zeichen/Min-Rate an und lässt dich ein genaues Zeichen/Min-Ziel ' +
    'einstellen: Die WPM-Einstellung allein überträgt sich nicht ' +
    'gleichmäßig zwischen einem reinen Buchstaben-Durchlauf, einem reinen ' +
    'Ziffern-Durchlauf und gewöhnlichem gemischtem Text.'
  );

  ES: array[TStrID] of String = (
    'Entrenador de Morse',
    'Práctica de copia', 'Entrenador Koch', 'Enviar / Reproducir', 'Texto aleatorio', 'Configuración',

    'Haz clic en Iniciar y luego escribe el carácter que oigas y pulsa Intro.',
    'Iniciar', 'Detener', 'Tu respuesta:', 'Puntuación: %d/%d (%.1f%%)',
    'Sesión detenida.', '%s -> correcto', '%s -> incorrecto (era %s)',

    'Entrenador adaptativo: supera una ronda de 20 caracteres con >=90% para desbloquear el siguiente carácter.',
    'Caracteres: %s', 'Iniciar ronda',
    'Ronda detenida antes de tiempo.', '[%d/%d] %s -> correcto', '[%d/%d] %s -> incorrecto (era %s)',
    'Ronda completada: %d/%d correctos (%.1f%%)', '¡Subiste de nivel! Ahora practicando %d caracteres: %s',
    '¡Conjunto completo de caracteres desbloqueado -- sigue practicando para ganar velocidad!',
    'Sigue practicando en este nivel: %s',

    'Escribe un texto abajo y pulsa Reproducir para oírlo en Morse.',
    'Reproducir', 'Patrón Morse:',

    'Elige una fuente y pulsa Reproducir. Cada ejecución usa 250 caracteres.',
    '250 letras aleatorias, en grupos de 5', '250 números aleatorios, en grupos de 5',
    'Cargar un archivo de texto y reproducir 250 caracteres desde una posición aleatoria',
    'Examinar...', 'Ningún archivo cargado.', '"%s" cargado (%d caracteres).', 'No se pudo leer el archivo.',
    'Selecciona un archivo de texto', 'Archivos de texto', 'Todos los archivos', 'Reproduciendo %d de %d...',
    'Nada que reproducir.', 'Detenido.', 'Listo.', 'Primero elige un archivo de texto.',
    'No se pudo abrir un dispositivo de salida de audio.', 'No se pudo leer el archivo: %s',

    'Velocidad de caracteres (WPM):',
    'Usar espaciado más lento entre letras/palabras (método Farnsworth)',
    'Velocidad de espaciado efectiva (WPM):', 'Frecuencia de tono (Hz):',
    'Con el espaciado Farnsworth desactivado (opción predeterminada), cada ' +
    'pausa -- entre letras, entre grupos/palabras, en todas partes -- va a ' +
    'la misma velocidad que las propias letras: velocidad de carácter ' +
    'real, por ejemplo 40 WPM reales en todo momento. Actívalo solo si ' +
    'quieres pausas más lentas y amigables para principiantes, manteniendo ' +
    'el sonido real de cada letra.',
    'Idioma:',

    'Velocidad real para este texto: %.0f caracteres/min (%.1f WPM)',
    'Fijar una velocidad exacta para esta ejecución (caracteres/min)', 'caracteres/min',

    'Contexto',
    'Las competiciones clásicas de telegrafía de alta velocidad (HST) ' +
    'miden la velocidad en caracteres por minuto (cpm) sobre un texto ' +
    'estándar de 250 caracteres, probando letras y números por separado ' +
    '-- normalmente en pasos de 10 cpm (100, 110, 120, etc.). Los números ' +
    'son más difíciles: el código Morse de cada dígito tiene cinco ' +
    'elementos, por lo que una prueba de números resulta más lenta que ' +
    'una de letras a la misma velocidad en cpm. Copiar se vuelve ' +
    'notablemente más difícil mucho antes del límite extremo: ya ' +
    'alrededor de 130 cpm empiezan a hacer falta atajos, y unos 200 cpm ' +
    'es aproximadamente el límite de la copia humana. A esas ' +
    'velocidades, se escribe con abreviaturas personales en lugar de ' +
    'caracteres completos, porque no hay tiempo de escribir letra por ' +
    'letra.' + LineEnding + LineEnding +
    'Por eso esta pestaña mide y muestra la velocidad real en ' +
    'caracteres/min alcanzada, y te permite fijar un objetivo exacto de ' +
    'cpm: el ajuste de WPM por sí solo no se traduce de forma uniforme ' +
    'entre una prueba solo de letras, una solo de números y un texto ' +
    'mixto normal.'
  );

  FR: array[TStrID] of String = (
    'Entraîneur Morse',
    'Entraînement à la copie', 'Entraîneur Koch', 'Émission / Lecture', 'Texte aléatoire', 'Paramètres',

    'Cliquez sur Démarrer, puis tapez le caractère entendu et appuyez sur Entrée.',
    'Démarrer', 'Arrêter', 'Votre réponse :', 'Score : %d/%d (%.1f%%)',
    'Session arrêtée.', '%s -> correct', '%s -> incorrect (c''était %s)',

    'Entraîneur adaptatif : réussissez une série de 20 caractères à >=90% pour débloquer le caractère suivant.',
    'Caractères : %s', 'Démarrer la série',
    'Série arrêtée avant la fin.', '[%d/%d] %s -> correct', '[%d/%d] %s -> incorrect (c''était %s)',
    'Série terminée : %d/%d corrects (%.1f%%)', 'Niveau supérieur ! Vous pratiquez maintenant %d caractères : %s',
    'Jeu de caractères complet débloqué -- continuez à vous entraîner pour la vitesse !',
    'Continuez à vous entraîner à ce niveau : %s',

    'Tapez un texte ci-dessous et cliquez sur Lire pour l''entendre en Morse.',
    'Lire', 'Motif Morse :',

    'Choisissez une source puis cliquez sur Lire. Chaque session utilise 250 caractères.',
    '250 lettres aléatoires, par groupes de 5', '250 chiffres aléatoires, par groupes de 5',
    'Charger un fichier texte et lire 250 caractères à partir d''une position aléatoire',
    'Parcourir...', 'Aucun fichier chargé.', '« %s » chargé (%d caractères).', 'Impossible de lire le fichier.',
    'Sélectionner un fichier texte', 'Fichiers texte', 'Tous les fichiers', 'Lecture de %d sur %d...',
    'Rien à lire.', 'Arrêté.', 'Terminé.', 'Veuillez d''abord choisir un fichier texte.',
    'Impossible d''ouvrir un périphérique de sortie audio.', 'Impossible de lire le fichier : %s',

    'Vitesse des caractères (WPM) :',
    'Utiliser un espacement plus lent entre les lettres/mots (méthode Farnsworth)',
    'Vitesse d''espacement effective (WPM) :', 'Fréquence de la tonalité (Hz) :',
    'Lorsque l''espacement Farnsworth est désactivé (par défaut), chaque ' +
    'pause -- entre les lettres, entre les groupes/mots, partout -- se ' +
    'déroule à la même vitesse que les lettres elles-mêmes : vraie vitesse ' +
    'de caractère, par exemple réellement 40 WPM partout. Activez-le ' +
    'seulement si vous voulez des pauses plus lentes, adaptées aux ' +
    'débutants, tout en gardant le son réel de chaque lettre.',
    'Langue :',

    'Débit réel pour ce texte : %.0f caractères/min (%.1f WPM)',
    'Définir une vitesse exacte pour cette session (caractères/min)', 'caractères/min',

    'Contexte',
    'Les compétitions classiques de télégraphie à grande vitesse (HST) ' +
    'mesurent la vitesse en caractères par minute (cpm) sur un texte ' +
    'standard de 250 caractères, en testant séparément les lettres et les ' +
    'chiffres -- généralement par paliers de 10 cpm (100, 110, 120, etc.). ' +
    'Les chiffres sont plus difficiles : le code Morse de chaque chiffre ' +
    'comporte cinq éléments, donc une série de chiffres paraît plus lente ' +
    'qu''une série de lettres à la même vitesse en cpm. La copie devient ' +
    'nettement plus difficile bien avant l''extrême : dès environ 130 ' +
    'cpm, des raccourcis deviennent nécessaires, et environ 200 cpm est ' +
    'à peu près la limite de la copie humaine. À ces vitesses, on écrit ' +
    'avec ses propres abréviations plutôt qu''en toutes lettres, faute ' +
    'de temps pour écrire caractère par caractère.' + LineEnding + LineEnding +
    'C''est pourquoi cet onglet mesure et affiche le débit réel en ' +
    'caractères/min obtenu, et vous permet de fixer un objectif précis en ' +
    'cpm : le réglage WPM seul ne se traduit pas de façon uniforme entre ' +
    'une série de lettres pures, une série de chiffres purs et un texte ' +
    'mixte ordinaire.'
  );

  IT: array[TStrID] of String = (
    'Allenatore Morse',
    'Esercizio di copia', 'Allenatore Koch', 'Invio / Riproduzione', 'Testo casuale', 'Impostazioni',

    'Fai clic su Avvia, poi digita il carattere che senti e premi Invio.',
    'Avvia', 'Interrompi', 'La tua risposta:', 'Punteggio: %d/%d (%.1f%%)',
    'Sessione interrotta.', '%s -> corretto', '%s -> sbagliato (era %s)',

    'Allenatore adattivo: supera un turno di 20 caratteri con >=90% per sbloccare il carattere successivo.',
    'Caratteri: %s', 'Avvia turno',
    'Turno interrotto in anticipo.', '[%d/%d] %s -> corretto', '[%d/%d] %s -> sbagliato (era %s)',
    'Turno completato: %d/%d corretti (%.1f%%)', 'Livello superato! Ora ti eserciti su %d caratteri: %s',
    'Set completo di caratteri sbloccato -- continua ad esercitarti per la velocità!',
    'Continua ad esercitarti a questo livello: %s',

    'Digita un testo qui sotto e fai clic su Riproduci per ascoltarlo in Morse.',
    'Riproduci', 'Schema Morse:',

    'Scegli una fonte, poi fai clic su Riproduci. Ogni sessione usa 250 caratteri.',
    '250 lettere casuali, in gruppi di 5', '250 numeri casuali, in gruppi di 5',
    'Carica un file di testo e riproduci 250 caratteri da una posizione casuale',
    'Sfoglia...', 'Nessun file caricato.', '"%s" caricato (%d caratteri).', 'Impossibile leggere il file.',
    'Seleziona un file di testo', 'File di testo', 'Tutti i file', 'Riproduzione %d di %d...',
    'Niente da riprodurre.', 'Interrotto.', 'Fatto.', 'Scegli prima un file di testo.',
    'Impossibile aprire un dispositivo di uscita audio.', 'Impossibile leggere il file: %s',

    'Velocità dei caratteri (WPM):',
    'Usa una spaziatura più lenta tra lettere/parole (metodo Farnsworth)',
    'Velocità di spaziatura effettiva (WPM):', 'Frequenza del tono (Hz):',
    'Con la spaziatura Farnsworth disattivata (predefinita), ogni pausa -- ' +
    'tra lettere, tra gruppi/parole, ovunque -- scorre alla stessa velocità ' +
    'delle lettere stesse: vera velocità dei caratteri, ad esempio ' +
    'realmente 40 WPM ovunque. Attivala solo se vuoi pause più lente e ' +
    'adatte ai principianti, mantenendo comunque il suono reale di ogni lettera.',
    'Lingua:',

    'Velocità reale per questo testo: %.0f caratteri/min (%.1f WPM)',
    'Imposta una velocità esatta per questa sessione (caratteri/min)', 'caratteri/min',

    'Contesto',
    'Le competizioni classiche di telegrafia ad alta velocità (HST) ' +
    'misurano la velocità in caratteri al minuto (cpm) su un testo ' +
    'standard di 250 caratteri, testando separatamente lettere e cifre ' +
    '-- di solito a scatti di 10 cpm (100, 110, 120, ecc.). Le cifre sono ' +
    'più difficili: il codice Morse di ogni cifra è lungo cinque elementi, ' +
    'quindi una prova di cifre risulta più lenta di una di lettere alla ' +
    'stessa velocità in cpm. La copia diventa notevolmente più difficile ' +
    'molto prima dell''estremo: già a circa 130 cpm servono delle ' +
    'scorciatoie, e circa 200 cpm è all''incirca il limite della copia ' +
    'umana. A queste velocità si scrive con abbreviazioni personali ' +
    'invece che per esteso, perché non c''è tempo di scrivere lettera ' +
    'per lettera.' + LineEnding + LineEnding +
    'Per questo questa scheda misura e mostra la velocità reale in ' +
    'caratteri/min ottenuta, e ti permette di impostare un obiettivo ' +
    'preciso in cpm: l''impostazione WPM da sola non si traduce in modo ' +
    'uniforme tra una prova di sole lettere, una di sole cifre e un testo ' +
    'misto normale.'
  );

  PT: array[TStrID] of String = (
    'Treinador de Morse',
    'Prática de cópia', 'Treinador Koch', 'Enviar / Reprodução', 'Texto aleatório', 'Configurações',

    'Clique em Iniciar e depois digite o caractere ouvido e pressione Enter.',
    'Iniciar', 'Parar', 'Sua resposta:', 'Pontuação: %d/%d (%.1f%%)',
    'Sessão interrompida.', '%s -> correto', '%s -> errado (era %s)',

    'Treinador adaptativo: conclua uma rodada de 20 caracteres com >=90% para desbloquear o próximo caractere.',
    'Caracteres: %s', 'Iniciar rodada',
    'Rodada interrompida antes do fim.', '[%d/%d] %s -> correto', '[%d/%d] %s -> errado (era %s)',
    'Rodada concluída: %d/%d corretos (%.1f%%)', 'Subiu de nível! Agora praticando %d caracteres: %s',
    'Conjunto completo de caracteres desbloqueado -- continue praticando para ganhar velocidade!',
    'Continue praticando neste nível: %s',

    'Digite um texto abaixo e clique em Reproduzir para ouvi-lo em Morse.',
    'Reproduzir', 'Padrão Morse:',

    'Escolha uma fonte e clique em Reproduzir. Cada execução usa 250 caracteres.',
    '250 letras aleatórias, em grupos de 5', '250 números aleatórios, em grupos de 5',
    'Carregar um arquivo de texto e reproduzir 250 caracteres a partir de uma posição aleatória',
    'Procurar...', 'Nenhum arquivo carregado.', '"%s" carregado (%d caracteres).', 'Não foi possível ler o arquivo.',
    'Selecione um arquivo de texto', 'Arquivos de texto', 'Todos os arquivos', 'Reproduzindo %d de %d...',
    'Nada para reproduzir.', 'Parado.', 'Concluído.', 'Escolha primeiro um arquivo de texto.',
    'Não foi possível abrir um dispositivo de saída de áudio.', 'Não foi possível ler o arquivo: %s',

    'Velocidade de caracteres (WPM):',
    'Usar espaçamento mais lento entre letras/palavras (método Farnsworth)',
    'Velocidade de espaçamento efetiva (WPM):', 'Frequência do tom (Hz):',
    'Com o espaçamento Farnsworth desativado (padrão), cada pausa -- entre ' +
    'letras, entre grupos/palavras, em todos os lugares -- ocorre na mesma ' +
    'velocidade das próprias letras: velocidade real de caractere, ou seja, ' +
    '40 WPM reais o tempo todo. Ative apenas se quiser pausas mais lentas e ' +
    'amigáveis para iniciantes, mantendo o som real de cada letra.',
    'Idioma:',

    'Velocidade real para este texto: %.0f caracteres/min (%.1f WPM)',
    'Definir uma velocidade exata para esta execução (caracteres/min)', 'caracteres/min',

    'Contexto',
    'As competições clássicas de telegrafia de alta velocidade (HST) ' +
    'medem a velocidade em caracteres por minuto (cpm) sobre um texto ' +
    'padrão de 250 caracteres, testando letras e números separadamente ' +
    '-- normalmente em passos de 10 cpm (100, 110, 120 etc.). Os números ' +
    'são mais difíceis: o código Morse de cada dígito tem cinco ' +
    'elementos, então uma prova de números parece mais lenta que uma de ' +
    'letras na mesma velocidade em cpm. Copiar fica visivelmente mais ' +
    'difícil bem antes do extremo: já por volta de 130 cpm passam a ser ' +
    'necessários atalhos, e cerca de 200 cpm é mais ou menos o limite da ' +
    'cópia humana. Nessas velocidades, escreve-se com abreviações ' +
    'pessoais em vez de caracteres completos, pois não há tempo para ' +
    'escrever letra por letra.' + LineEnding + LineEnding +
    'É por isso que esta aba mede e mostra a velocidade real em ' +
    'caracteres/min alcançada, e permite definir uma meta exata de cpm: ' +
    'a configuração de WPM sozinha não se traduz de forma uniforme entre ' +
    'uma prova só de letras, uma só de números e um texto misto comum.'
  );

  ZH: array[TStrID] of String = (
    '摩尔斯电码训练器',
    '抄收练习', 'Koch 训练器', '发送 / 回放', '随机文本', '设置',

    '点击“开始”，然后输入你听到的字符并按回车。',
    '开始', '停止', '你的答案：', '得分：%d/%d (%.1f%%)',
    '会话已停止。', '%s -> 正确', '%s -> 错误（应为 %s）',

    '自适应训练：在一轮20个字符中达到 >=90% 正确率即可解锁下一个字符。',
    '字符：%s', '开始本轮',
    '本轮提前停止。', '[%d/%d] %s -> 正确', '[%d/%d] %s -> 错误（应为 %s）',
    '本轮完成：%d/%d 正确 (%.1f%%)', '升级了！现在练习 %d 个字符：%s',
    '已解锁全部字符集 -- 继续练习以提升速度！',
    '继续在此级别练习：%s',

    '在下方输入文本，点击“播放”以摩尔斯电码收听。', '播放', '摩尔斯电码图案：',

    '选择一个来源，然后点击“播放”。每次运行使用250个字符。',
    '250个随机字母，每5个一组', '250个随机数字，每5个一组',
    '加载一个文本文件，并从随机位置播放250个字符',
    '浏览...', '未加载文件。', '已加载“%s”（%d 个字符）。', '无法读取文件。',
    '选择一个文本文件', '文本文件', '所有文件', '正在播放第 %d 个，共 %d 个...',
    '没有可播放的内容。', '已停止。', '完成。', '请先选择一个文本文件。',
    '无法打开音频输出设备。', '无法读取文件：%s',

    '字符速度 (WPM)：',
    '在字母/单词之间使用较慢的间隔（Farnsworth 方法）',
    '有效间隔速度 (WPM)：', '音调频率 (Hz)：',
    '关闭 Farnsworth 间隔（默认设置）时，所有间隔——字母之间、组/单词之间，' +
    '处处皆是——都以与字母本身相同的速度运行：真正的字符速度，例如实际贯穿' +
    '始终的 40 WPM。只有当你希望在保持每个字母真实音效的同时获得更慢、更' +
    '适合初学者的间隔时，才打开此选项。',
    '语言：',

    '此文本的实际速率：每分钟 %.0f 个字符 (%.1f WPM)',
    '为本次运行设定精确速度（字符/分钟）', '字符/分钟',

    '背景',
    '经典高速电报（HST）比赛以每分钟字符数（cpm）衡量速度，使用标准的250' +
    '字符文本，字母和数字分开测试——通常以每次10 cpm的步幅递增（100、110、' +
    '120，以此类推）。数字更难：每个数字的摩尔斯电码由五个单元组成，因此在' +
    '相同的cpm速度下，数字练习会比字母练习感觉更慢。抄收难度在达到极限之前' +
    '很久就开始明显上升：大约130 cpm时就已经需要用到简写，而大约200 cpm' +
    '左右就是人类抄收的大致极限。在这些速度下，人们会使用自己的个人简写而' +
    '不是完整字符，因为没有时间逐字母书写。' + LineEnding + LineEnding +
    '这就是为什么此标签页会测量并显示实际达到的字符/分钟速率，并让你可以' +
    '设定精确的cpm目标：仅靠WPM设置无法在纯字母练习、纯数字练习和普通混合' +
    '文本之间均匀地转换。'
  );

  RU: array[TStrID] of String = (
    'Тренажёр азбуки Морзе',
    'Приём на слух', 'Тренажёр Коха', 'Передача / Воспроизведение', 'Случайный текст', 'Настройки',

    'Нажмите «Старт», затем введите услышанный символ и нажмите Enter.',
    'Старт', 'Стоп', 'Ваш ответ:', 'Результат: %d/%d (%.1f%%)',
    'Сеанс остановлен.', '%s -> верно', '%s -> неверно (должно быть %s)',

    'Адаптивный тренажёр: наберите >=90% за раунд из 20 символов, чтобы открыть следующий символ.',
    'Символы: %s', 'Начать раунд',
    'Раунд остановлен досрочно.', '[%d/%d] %s -> верно', '[%d/%d] %s -> неверно (должно быть %s)',
    'Раунд завершён: %d/%d верно (%.1f%%)', 'Новый уровень! Теперь отрабатываются %d символов: %s',
    'Открыт полный набор символов -- продолжайте тренироваться для увеличения скорости!',
    'Продолжайте тренироваться на этом уровне: %s',

    'Введите текст ниже и нажмите «Воспроизвести», чтобы услышать его азбукой Морзе.',
    'Воспроизвести', 'Код Морзе:',

    'Выберите источник, затем нажмите «Воспроизвести». Каждый запуск использует 250 символов.',
    '250 случайных букв, группами по 5', '250 случайных цифр, группами по 5',
    'Загрузить текстовый файл и воспроизвести 250 символов со случайной позиции',
    'Обзор...', 'Файл не загружен.', 'Загружено «%s» (%d символов).', 'Не удалось прочитать файл.',
    'Выберите текстовый файл', 'Текстовые файлы', 'Все файлы', 'Воспроизведение %d из %d...',
    'Нечего воспроизводить.', 'Остановлено.', 'Готово.', 'Сначала выберите текстовый файл.',
    'Не удалось открыть устройство вывода звука.', 'Не удалось прочитать файл: %s',

    'Скорость символов (WPM):',
    'Использовать более медленные интервалы между буквами/словами (метод Фарнсворта)',
    'Эффективная скорость интервалов (WPM):', 'Частота тона (Гц):',
    'При выключенных интервалах Фарнсворта (по умолчанию) все паузы -- ' +
    'между буквами, между группами/словами, везде -- идут с той же ' +
    'скоростью, что и сами буквы: настоящая скорость символов, например ' +
    'реальные 40 WPM повсюду. Включайте этот режим, только если хотите ' +
    'более медленные, удобные для новичков паузы, сохраняя при этом ' +
    'реальное звучание каждой буквы.',
    'Язык:',

    'Фактическая скорость для этого текста: %.0f символов/мин (%.1f WPM)',
    'Задать точную скорость для этого запуска (символов/мин)', 'символов/мин',

    'Контекст',
    'Классические соревнования по скоростной радиотелеграфии (HST) ' +
    'измеряют скорость в символах в минуту (cpm) на стандартном тексте ' +
    'из 250 символов, проверяя буквы и цифры отдельно -- обычно с шагом ' +
    '10 cpm (100, 110, 120 и так далее). Цифры сложнее: код Морзе каждой ' +
    'цифры состоит из пяти элементов, поэтому забег с цифрами на той же ' +
    'скорости в cpm ощущается медленнее, чем забег с буквами. Приём на ' +
    'слух заметно усложняется задолго до предела: уже около 130 cpm ' +
    'требуются сокращения, а примерно 200 cpm -- это примерно предел ' +
    'человеческого приёма. На этих скоростях люди пишут собственными ' +
    'сокращениями, а не полными символами, потому что нет времени писать ' +
    'побуквенно.' + LineEnding + LineEnding +
    'Именно поэтому эта вкладка измеряет и показывает фактически ' +
    'достигнутую скорость в символах/мин и позволяет задать точную цель ' +
    'в cpm: одна лишь настройка WPM не переводится одинаково между ' +
    'забегом только с буквами, забегом только с цифрами и обычным ' +
    'смешанным текстом.'
  );

function T(ID: TStrID): String;
begin
  case CurrentLang of
    langEnglish:    Result := EN[ID];
    langGerman:     Result := DE[ID];
    langSpanish:    Result := ES[ID];
    langFrench:     Result := FR[ID];
    langItalian:    Result := IT[ID];
    langPortuguese: Result := PT[ID];
    langChinese:    Result := ZH[ID];
    langRussian:    Result := RU[ID];
  else
    Result := EN[ID];
  end;
end;

function LanguageName(Lang: TAppLanguage): String;
begin
  case Lang of
    langEnglish:    Result := 'English';
    langGerman:     Result := 'Deutsch';
    langSpanish:    Result := 'Español';
    langFrench:     Result := 'Français';
    langItalian:    Result := 'Italiano';
    langPortuguese: Result := 'Português';
    langChinese:    Result := '中文';
    langRussian:    Result := 'Русский';
  else
    Result := 'English';
  end;
end;

function DetectSystemLanguage: TAppLanguage;
var
  PrimaryLang: Word;
begin
  Result := langEnglish;
  try
    PrimaryLang := GetUserDefaultUILanguage and $3FF; // PRIMARYLANGID
    case PrimaryLang of
      $07: Result := langGerman;
      $0A: Result := langSpanish;
      $0C: Result := langFrench;
      $10: Result := langItalian;
      $16: Result := langPortuguese;
      $04: Result := langChinese;
      $19: Result := langRussian;
    else
      Result := langEnglish;
    end;
  except
    Result := langEnglish;
  end;
end;

initialization
  CurrentLang := DetectSystemLanguage;

end.
