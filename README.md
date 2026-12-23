<p align="center"><img src="assets/icons/icon.png" width="120" alt="arcaDeMX"></p>
<h1 align="center">arcaDeMX</h1>
<p align="center">
Monta il palco, programma le luci, vai in scena.<br>
<em>Build the stage, program the lights, run the show.</em>
</p>
<p align="center"><b><a href="#italiano">Italiano</a></b> · <b><a href="#english">English</a></b></p>

---

# Italiano

**arcaDeMX** è un simulatore 3D di luci da palco per Windows. Posizioni teste mobili, wash, strobo e laser, crei effetti a onda e li metti a tempo sulla musica. È fatto per creare e divertirsi: non serve nessuna attrezzatura.

![Menu principale](docs/it/menu.jpg)

> **⚠️ Luci lampeggianti.** Il programma mostra strobo e lampi. Se sei sensibile alla luce, attiva *Impostazioni → Limita i lampeggi a 3 al secondo*.

**Indice:** [Scaricare](#scaricare) · [Il primo show](#il-primo-show-in-cinque-passi) · [Le sezioni](#le-sezioni) · [Le luci](#le-luci) · [Gli effetti](#gli-effetti) · [Scorciatoie](#scorciatoie) · [Grafica e prestazioni](#grafica-e-prestazioni) · [File](#i-tuoi-file) · [Compilare](#compilare) · [Limiti](#limiti-di-questa-versione)

## Scaricare

1. Dalla pagina **Releases** scarica `arcaDeMX-0.2.0-windows-x64.zip`.
2. Estrai lo zip e avvia `arcaDeMX.exe`. Non c'è nulla da installare.

Serve Windows 10 o 11 a 64 bit e una scheda video con Vulkan. L'exe non è firmato, quindi Windows può mostrare un avviso: *Ulteriori informazioni → Esegui comunque*. Il programma segue la lingua di Windows (italiano o inglese); puoi cambiarla dalle impostazioni.

## Il primo show in cinque passi

1. **Nuovo show.** Scegli un punto di partenza (palco vuoto, 20 luci o 40 luci), le misure e se il palco è al chiuso o all'aperto.
2. **Costruisci.** Clicca una luce nell'elenco, poi clicca su un'americana o sul palco per metterla lì.
3. **Effetti.** Apri *Pronti*, scegli un effetto e guardalo subito in scena. In *Luci* decidi chi lo esegue: tutte, un tipo o un tuo gruppo.
4. **Brano e timeline.** Importa una canzone, premi *Trova BPM* e trascina gli effetti sulle tracce.
5. **Play.** Premi `Spazio`, oppure vai in *Live* e improvvisa con i pad.

Per vedere subito dove si può arrivare, dal menu scegli **Guarda la demo**: 120 luci, 3 universi e un brano originale.

## Le sezioni

### Postazione

Il banco del light director, davanti al palco. Le zone cliccabili sul banco portano alle altre sezioni.

![Postazione](docs/it/booth.jpg)

### Costruisci

Dimensioni del palco, strutture e luci. Le strutture sono americane dritte, angoli, portali, torri, cerchi e **forme libere** che disegni punto per punto. Le luci si agganciano alle strutture e le seguono quando le sposti.

Puoi selezionare più luci insieme, distribuirle in modo uniforme e puntarle con un clic.

| Vista di montaggio | Luci selezionate |
|---|---|
| ![Costruisci](docs/it/build.jpg) | ![Selezione](docs/it/selected.jpg) |

### Gruppi

Un gruppo è un insieme di luci da comandare insieme. Nella scheda *Gruppi* di Costruisci:

1. scegli le luci: cliccandole, con un riquadro o partendo da un tipo;
2. dai un nome e premi *Crea*, oppure usa *Dividi in più gruppi*: sinistra e destra, pari e dispari, centro ed esterno, fondo e fronte, per struttura;
3. premi *Usa in un effetto*.

`Maiusc` + clic aggiunge o toglie luci da un gruppo esistente. L'ordine del gruppo decide come viaggiano le onde e si cambia con *Riordina le luci*.

![Gruppi](docs/it/groups.jpg)

### Effetti

Ogni effetto è fatto di passi: intensità, colore, movimento e così via. Li componi in basso e regoli il passo scelto a destra, mentre il palco lo mostra dal vivo.

![Effetti](docs/it/effects.jpg)

### Brano e timeline

Importi un brano **WAV, MP3 o OGG**, trovi i BPM (in automatico o battendo il tempo) e trascini gli effetti sulle tracce. Ogni effetto trascinato diventa un **blocco** (nel gergo delle luci, un *cue*): dice quale effetto parte, quando, per quanto e su quali luci. Tiri i bordi per la durata e i pallini in alto per le dissolvenze.

![Timeline](docs/it/timeline.jpg)

### Live

32 pad da suonare con il mouse o la tastiera, sopra la timeline. Ogni pad può fare da interruttore o restare acceso finché lo tieni premuto.

![Live](docs/it/live.jpg)

### DMX

Fino a **16 universi**. *Indirizza tutto* assegna i canali da solo, oppure li scegli tu dalla mappa. La mappa mostra i 512 canali dal vivo e segnala i conflitti.

![DMX](docs/it/dmx.jpg)

## Le luci

| Luce | A cosa serve | Canali DMX |
|---|---|:--:|
| **Testa beam** | Fascio strettissimo, il classico raggio nell'aria | 12 |
| **Testa spot** | Bordo netto e gobo, disegna sulle superfici | 12 |
| **Testa wash** | Luce morbida e larga, colora il palco | 10 |
| **PAR LED** | Faretto fisso a colori | 5 |
| **Barra LED** | Otto pixel controllabili uno per uno | 26 |
| **Sagomatore** | Luce fissa a bordo netto per chi è sul palco | 7 |
| **Strobo** | Lampi bianchi o a colori | 5 |
| **Blinder** | Fari caldi puntati sul pubblico | 2 |
| **Laser** | Raggi sottili a ventaglio, cono o griglia | 8 |

Uno show può avere fino a 600 luci.

**Le teste si muovono come quelle vere.** Ogni motore ha velocità, accelerazione e frenata, quindi una testa non scatta mai da una posizione all'altra: se le chiedi troppo, arriva in ritardo, come succede sul palco.

## Gli effetti

**Quali luci usa.** Si decide in tre punti, dal più generale al più preciso:

| Dove | A cosa serve |
|---|---|
| *Luci* nell'effetto | La scelta normale: tutte le luci, un tipo oppure un tuo gruppo |
| *Luci* nel blocco o nel pad | Lo stesso effetto su altre luci, solo in quel punto |
| *Luci del passo* | Luci diverse che fanno cose diverse dentro lo stesso effetto |

**Cosa può cambiare un passo:** intensità, colore, pan, tilt, cerchio, otto, ventaglio, punta verso, zoom, gobo, rotazione del gobo, strobo, oppure un altro effetto intero.

**Forme d'onda:** seno, triangolo, quadra, rampa in salita e in discesa, impulso, casuale, casuale morbida, curva disegnata da te e valore fisso.

**Come si crea un wave:** la manopola *Onda* sfasa l'effetto lungo le luci. Con 0 si muovono tutte insieme, con 1 vedi un'onda intera da un capo all'altro. Verso, simmetria e ordine cambiano il modo in cui viaggia. Con la simmetria *Dal centro del palco* le due metà si muovono identiche e l'onda si apre verso l'esterno: è così che sono fatte le **Ali**.

**Concatenare:** ogni passo parte *con* quello sopra oppure *dopo*, con un ritardo e una durata a scelta, in battiti o in secondi. Un effetto può contenerne altri, quindi le sequenze lunghe si costruiscono a pezzi.

Ci sono **51 effetti pronti** da usare così o da modificare.

## Scorciatoie

| Tasto | Azione |
|---|---|
| `F1` … `F6` | Postazione, Costruisci, DMX, Effetti, Timeline, Live |
| `Spazio` | Play / pausa |
| `F11` | Schermo intero |
| `Esc` | Indietro / menu |
| `Ctrl+S` · `Ctrl+Maiusc+S` · `Ctrl+O` | Salva · Salva con nome · Apri |
| `Ctrl+Z` · `Ctrl+Y` | Annulla · Ripeti |
| Tasto destro · rotella · tasto centrale | Ruota · zoom · sposta la vista |
| `Ctrl+D` · `Canc` · `Ctrl+A` | Duplica · elimina · seleziona tutto |
| `Alt` mentre trascini | Ignora l'aggancio |
| `F` in Costruisci | Inquadra la selezione |
| `Invio` in Costruisci | Chiude la forma libera |
| `X` · `Ctrl+C` · `Ctrl+V` in Timeline | Divide · copia · incolla i blocchi |
| `Ctrl` + trascina in Timeline | Crea una copia del blocco |
| `Maiusc` + trascina sul righello | Sceglie il tratto da ripetere |
| `1`–`8`, `Q`–`I`, `A`–`K`, `Z`–`,` in Live | Suona i pad |

## Grafica e prestazioni

| Impostazioni | Nuovo show |
|---|---|
| ![Impostazioni](docs/it/settings.jpg) | ![Nuovo show](docs/it/new.jpg) |

Quattro livelli di qualità, più i controlli singoli per risoluzione 3D, ombre, fasci, gobo, bordi, fumo, riflessi e alone. La **risoluzione adattiva** abbassa per un attimo la risoluzione 3D quando la scheda video è in affanno, invece di far scattare l'immagine. Il contatore FPS in alto a sinistra si può spegnere.

Misure della versione 0.1.0 sulla demo (120 luci), qualità **Ultra**, 2880×1800, GeForce RTX 5070 Laptop:

| Vista | FPS medi | 1% peggiore | Fotogrammi sotto 60 fps |
|---|:--:|:--:|:--:|
| Frontale | 114 | 76 | 0,0% |
| Dal pubblico, la più pesante, con risoluzione adattiva | 89 | 63 | 0,1% |

Per misurare il tuo PC: `arcaDeMX.exe -- --benchmark`.

## I tuoi file

- Gli show sono file `.arcademx` e contengono anche il brano: copiarne uno basta per aprirlo su un altro PC.
- Le modifiche vengono salvate in automatico ogni 45 secondi. Se il programma si chiude male, al riavvio puoi recuperarle.
- Le impostazioni stanno in `%APPDATA%\arcaDeMX`. Per ripartire da zero basta cancellare quella cartella.
- Il programma non usa internet e non raccoglie dati.

## Compilare

Serve solo [Godot 4.8](https://godotengine.org), versione standard, con i modelli di esportazione per Windows.

```sh
godot --path .                                                            # avvia
godot --headless --path . --export-release "Windows" build/arcaDeMX.exe   # crea l'exe
powershell -ExecutionPolicy Bypass -File tools/make_release.ps1           # crea lo zip per la Release
```

La cartella `build/` è esclusa dal repository: l'exe supera i 100 MB che GitHub accetta per un file, quindi lo zip va allegato a una **Release**.

<details>
<summary><b>Test</b></summary>

```sh
godot --headless --path . -s tests/run_tests.gd   # nucleo: onde, motori, DMX, salvataggi
godot --headless --path . -s tests/ui_test.gd     # interfaccia, con mouse e tastiera simulati
godot --headless --path . -s tests/stress.gd      # casi limite, file rovinati, 600 luci
godot --headless --path . -s tests/monkey.gd      # azioni casuali in cerca di errori
godot --path . -s tests/memory.gd                 # perdite di memoria
godot --path . -s tests/hitches.gd                # scatti durante lo show
godot --path . -s tests/dialog_quit.gd            # chiusura con la finestra dei file aperta
arcaDeMX.exe -- --selftest                        # prova completa dell'exe
```

</details>

<details>
<summary><b>Struttura del progetto</b></summary>

| Cartella | Contenuto |
|---|---|
| `src/core` | Dati dello show, effetti, motori, DMX, salvataggi. Non dipende dalla grafica |
| `src/world` | Palco, luci, fasci, telecamera |
| `src/ui` | Interfaccia |
| `src/app` | Avvio, impostazioni, trasporto audio, autotest |
| `src/shaders` | Fasci, laser, lenti, cielo |
| `tools` | Script che generano modelli, brano, icone e release |
| `tests` | Test |

</details>

## Limiti di questa versione

- **Non invia DMX a luci vere.** I valori sono simulati; l'uscita reale è un'idea per una versione futura.
- Non importa file GDTF o MVR.
- Il pubblico non è animato e la telecamera non segue la timeline.

---

# English

**arcaDeMX** is a 3D stage lighting simulator for Windows. Place moving heads, washes, strobes and lasers, build wave effects and time them to music. It is made for creating and having fun: no hardware needed.

![Main menu](docs/en/menu.jpg)

> **⚠️ Flashing lights.** The program shows strobes and flashes. If you are photosensitive, turn on *Settings → Limit flashing to 3 per second*.

**Contents:** [Download](#download) · [Your first show](#your-first-show-in-five-steps) · [Sections](#sections) · [Lights](#lights) · [Effects](#effects) · [Shortcuts](#shortcuts) · [Graphics and performance](#graphics-and-performance) · [Files](#your-files) · [Building](#building) · [Limits](#limits-of-this-version)

## Download

1. Get `arcaDeMX-0.2.0-windows-x64.zip` from the **Releases** page.
2. Extract the zip and run `arcaDeMX.exe`. There is nothing to install.

You need 64-bit Windows 10 or 11 and a Vulkan graphics card. The exe is not signed, so Windows may show a warning: *More info → Run anyway*. The program follows your Windows language (Italian or English); you can change it in the settings.

## Your first show in five steps

1. **New show.** Pick a starting point (empty stage, 20 lights or 40 lights), the size, and whether the stage is indoor or outdoor.
2. **Build.** Click a light in the list, then click a truss or the stage to put it there.
3. **Effects.** Open *Ready-made*, pick an effect and see it on stage right away. In *Lights* choose who plays it: all of them, one type or a group of yours.
4. **Song & timeline.** Import a song, press *Find BPM* and drag effects onto the tracks.
5. **Play.** Press `Space`, or go to *Live* and improvise with the pads.

To see what is possible, choose **Watch the demo** in the menu: 120 lights, 3 universes and an original song.

## Sections

### Booth

The lighting director's desk, facing the stage. Clickable areas on the desk lead to the other sections.

![Booth](docs/en/booth.jpg)

### Build

Stage size, structures and lights. Structures are straight trusses, corners, goal posts, towers, circles and **free shapes** you draw point by point. Lights clip onto structures and follow them when you move them.

You can select several lights at once, spread them evenly and aim them with a click.

| Build view | Selected lights |
|---|---|
| ![Build](docs/en/build.jpg) | ![Selection](docs/en/selected.jpg) |

### Groups

A group is a set of lights you control together. In the *Groups* tab of Build:

1. pick the lights: click them, drag a box or start from a type;
2. type a name and press *Create*, or use *Split into groups*: left and right, odd and even, centre and outer, back and front, by structure;
3. press *Use in an effect*.

`Shift` + click adds lights to an existing group or removes them. The group order decides how waves travel; change it with *Reorder lights*.

![Groups](docs/en/groups.jpg)

### Effects section

Every effect is made of steps: intensity, colour, movement and so on. You arrange them at the bottom and adjust the chosen step on the right, while the stage shows it live.

![Effects](docs/en/effects.jpg)

### Song & timeline

Import a **WAV, MP3 or OGG** song, find its BPM (automatically or by tapping) and drag effects onto the tracks. Every effect you drop becomes a **block** (a *cue*, in lighting terms): it says which effect plays, when, for how long and on which lights. Pull the edges to set its length and the top dots to fade.

![Timeline](docs/en/timeline.jpg)

### Live

32 pads to play with the mouse or keyboard, on top of the timeline. Each pad can toggle or stay on while you hold it.

![Live](docs/en/live.jpg)

### DMX

Up to **16 universes**. *Address all* assigns the channels for you, or you can pick them on the map. The map shows all 512 channels live and points out conflicts.

![DMX](docs/en/dmx.jpg)

## Lights

| Light | What it is for | DMX channels |
|---|---|:--:|
| **Beam head** | Razor-thin beam, the classic mid-air ray | 12 |
| **Spot head** | Hard edge and gobos, draws on surfaces | 12 |
| **Wash head** | Soft wide light, colours the stage | 10 |
| **LED PAR** | Fixed colour light | 5 |
| **LED bar** | Eight individually controlled pixels | 26 |
| **Profile** | Fixed hard-edged key light for performers | 7 |
| **Strobe** | White or coloured flashes | 5 |
| **Blinder** | Warm lamps aimed at the crowd | 2 |
| **Laser** | Thin rays: fan, cone or grid | 8 |

A show can have up to 600 lights.

**Heads move like real ones.** Every motor has speed, acceleration and braking, so a head never snaps from one position to another: ask too much of it and it arrives late, just as it would on stage.

## Effects

**Which lights it uses.** You decide in three places, from the most general to the most specific:

| Where | What for |
|---|---|
| *Lights* in the effect | The usual choice: all lights, one type or a group of yours |
| *Lights* in the block or pad | The same effect on other lights, just there |
| *Step lights* | Different lights doing different things inside one effect |

**What a step can change:** intensity, colour, pan, tilt, circle, figure eight, fan, aim, zoom, gobo, gobo rotation, strobe, or another whole effect.

**Wave shapes:** sine, triangle, square, ramp up and down, pulse, random, smooth random, a curve you draw, and constant.

**Making a wave:** the *Wave* control offsets the effect across the lights. At 0 they all move together, at 1 you see one full wave from end to end. Direction, symmetry and order change how it travels. With the *From centre stage* symmetry both halves move identically and the wave opens outwards: that is how the **Wings** are made.

**Chaining:** each step starts *with* the one above or *after* it, with the delay and length you choose, in beats or seconds. An effect can contain other effects, so long sequences are built from smaller pieces.

There are **51 ready-made effects** to use as they are or modify.

## Shortcuts

| Key | Action |
|---|---|
| `F1` … `F6` | Booth, Build, DMX, Effects, Timeline, Live |
| `Space` | Play / pause |
| `F11` | Fullscreen |
| `Esc` | Back / menu |
| `Ctrl+S` · `Ctrl+Shift+S` · `Ctrl+O` | Save · Save as · Open |
| `Ctrl+Z` · `Ctrl+Y` | Undo · Redo |
| Right button · wheel · middle button | Rotate · zoom · pan the view |
| `Ctrl+D` · `Del` · `Ctrl+A` | Duplicate · delete · select all |
| `Alt` while dragging | Ignore snapping |
| `F` in Build | Frame the selection |
| `Enter` in Build | Finish the free shape |
| `X` · `Ctrl+C` · `Ctrl+V` in Timeline | Split · copy · paste blocks |
| `Ctrl` + drag in Timeline | Make a copy of the block |
| `Shift` + drag on the ruler | Choose the section to loop |
| `1`–`8`, `Q`–`I`, `A`–`K`, `Z`–`,` in Live | Play the pads |

## Graphics and performance

| Settings | New show |
|---|---|
| ![Settings](docs/en/settings.jpg) | ![New show](docs/en/new.jpg) |

Four quality levels, plus separate controls for 3D resolution, shadows, beams, gobos, edges, haze, reflections and glow. **Adaptive resolution** briefly lowers the 3D resolution when the graphics card struggles, instead of letting the picture stutter. The FPS counter in the top-left corner can be turned off.

Version 0.1.0 measured on the demo (120 lights), **Ultra** quality, 2880×1800, GeForce RTX 5070 Laptop:

| View | Average FPS | Worst 1% | Frames below 60 fps |
|---|:--:|:--:|:--:|
| Front | 114 | 76 | 0.0% |
| From the crowd, the heaviest, with adaptive resolution | 89 | 63 | 0.1% |

To measure your own PC: `arcaDeMX.exe -- --benchmark`.

## Your files

- Shows are `.arcademx` files that also contain the song: copy one and it opens on another PC.
- Changes are saved automatically every 45 seconds. If the program closes unexpectedly, you can recover them at the next start.
- Settings are in `%APPDATA%\arcaDeMX`. Delete that folder to start from scratch.
- The program does not use the internet and collects no data.

## Building

You only need [Godot 4.8](https://godotengine.org), standard version, with the Windows export templates.

```sh
godot --path .                                                            # run
godot --headless --path . --export-release "Windows" build/arcaDeMX.exe   # make the exe
powershell -ExecutionPolicy Bypass -File tools/make_release.ps1           # make the zip for a Release
```

The `build/` folder is not in the repository: the exe is larger than the 100 MB GitHub accepts for a file, so attach the zip to a **Release**.

<details>
<summary><b>Tests</b></summary>

```sh
godot --headless --path . -s tests/run_tests.gd   # core: waves, motors, DMX, saves
godot --headless --path . -s tests/ui_test.gd     # interface, with simulated mouse and keyboard
godot --headless --path . -s tests/stress.gd      # edge cases, damaged files, 600 lights
godot --headless --path . -s tests/monkey.gd      # random actions looking for errors
godot --path . -s tests/memory.gd                 # memory leaks
godot --path . -s tests/hitches.gd                # stutter during the show
godot --path . -s tests/dialog_quit.gd            # quitting with the file window open
arcaDeMX.exe -- --selftest                        # full test of the exe
```

</details>

<details>
<summary><b>Project layout</b></summary>

| Folder | Contents |
|---|---|
| `src/core` | Show data, effects, motors, DMX, saves. Independent of graphics |
| `src/world` | Stage, lights, beams, camera |
| `src/ui` | Interface |
| `src/app` | Startup, settings, audio transport, self test |
| `src/shaders` | Beams, lasers, lenses, sky |
| `tools` | Scripts that generate models, song, icons and releases |
| `tests` | Tests |

Code comments are in Italian.

</details>

## Limits of this version

- **It does not send DMX to real lights.** Values are simulated; real output is an idea for a future version.
- It does not import GDTF or MVR files.
- The crowd is not animated and the camera does not follow the timeline.

---

## Licenza · License

[MIT](LICENSE). Brano della demo, modelli 3D e icone sono originali di questo progetto. Il programma è fatto con [Godot Engine](https://godotengine.org); le sue licenze sono nello zip della Release.

[MIT](LICENSE). The demo song, 3D models and icons are original to this project. Built with [Godot Engine](https://godotengine.org); its licences are in the Release zip.
