// Dal progetto al parser: guida passo dopo passo.
// Per ottenere il PDF:  typst compile guida-parser.typ   (Typst 0.13 o successivo)

// ------------------------------------------------------------------ Aspetto

#let accento = rgb("#1d5c7a")
#let sfondo = rgb("#eef4f7")

#set document(title: "Dal progetto al parser")
#set page(paper: "a4", margin: (x: 2.5cm, y: 2.3cm), numbering: "1")
#set text(lang: "it", size: 10.5pt)
#set par(leading: 0.68em, spacing: 1.2em)
#set list(indent: 0.4em)
#set enum(indent: 0.4em)
#set ref(supplement: none)

#set heading(numbering: (..livelli) => {
  let n = livelli.pos()
  if n.len() == 1 [Parte #n.first()] else [Passo #n.map(str).join(".")]
})
#show heading: it => {
  let titolo = {
    if it.numbering != none {
      text(fill: accento, counter(heading).display(it.numbering))
      h(0.7em)
    }
    it.body
  }
  if it.level == 1 {
    block(above: 3.2em, below: 1.2em, sticky: true, width: 100%, inset: (top: 0.8em),
      stroke: (top: 1pt + accento), text(size: 19pt, titolo))
  } else {
    block(above: 2.2em, below: 1em, sticky: true, text(size: 13pt, titolo))
  }
}

#show raw.where(block: true): it => block(
  width: 100%, fill: luma(246), inset: (x: 10pt, y: 8pt), radius: 2pt, breakable: false, it,
)
#set table(
  stroke: (_, y) => (bottom: if y == 0 { 0.8pt + accento } else { 0.4pt + luma(205) }),
  inset: (x: 5pt, y: 5.5pt),
  align: left,
)
#show table.cell.where(y: 0): strong

// Un paragrafo che resta sulla stessa pagina di ciò che lo segue.
#let segue(corpo) = block(sticky: true, corpo)

// I motivi, numerati come i commenti nel codice: (1), (2), ...
#let motivi(..voci) = {
  set enum(numbering: n => text(fill: accento)[(#n)], indent: 0.2em)
  enum(..voci.pos())
}

// Il riquadro con le istruzioni, un punto alla volta.
#let procedi(..punti) = block(
  width: 100%, fill: sfondo, stroke: (left: 2.5pt + accento), inset: (x: 11pt, y: 10pt), {
    segue[*Procedi così*]
    set enum(numbering: n => text(fill: accento, weight: "bold")[#n.], indent: 0em, spacing: 1em)
    enum(..punti.pos())
  },
)

// Una tabella di prove. Nel blocco ogni riga è una prova, con " => " tra le colonne.
// Con `punti: true` la prima colonna è il punto dopo il quale la prova deve passare.
#let prove(titoli: ([Testo], [Risultato]), punti: false, blocco) = {
  let righe = blocco.text.split("\n").map(riga => riga.split(" => "))
  let codice(t) = text(size: 11.5pt, raw(t))
  let celle = ()
  let ultimo = none
  for riga in righe {
    if punti {
      let punto = riga.remove(0)
      if punto != ultimo {
        celle.push(table.cell(rowspan: righe.filter(r => r.first() == punto).len(), punto))
        ultimo = punto
      }
    }
    celle += riga.map(codice)
  }
  if punti { titoli.insert(0, [Punto]) }
  block(breakable: false, table(
    columns: titoli.enumerate().map(((i, _)) => if punti and i == 0 { auto } else { 1fr }),
    table.header(..titoli),
    ..celle,
  ))
}

// Gli sbagli più probabili: ciò che si vede, e la causa.
#let intoppi(..celle) = {
  segue[*Se non torna.*]
  block(breakable: false, table(
    columns: (1fr, 1.2fr), table.header[Che cosa vedi][Di solito è perché], ..celle,
  ))
}

// ------------------------------------------------------------------- Titolo

#v(0.6cm)
#text(size: 27pt, weight: "bold", fill: accento)[Dal progetto al parser]

#text(size: 13pt)[Costruire un linguaggio un passo alla volta, sapendo il perché di ogni pezzo]

#v(0.4cm)

Alla fine di questa guida avrai un programma che legge un file scritto nel tuo linguaggio e stampa l'albero che ne ha ricavato, oppure dice a quale riga e colonna c'è un errore. Il codice lo scrivi tu: qui trovi i motivi, il metodo, le istruzioni un punto alla volta, qualche frammento d'esempio e le prove per sapere se il risultato è giusto.

Gli esempi sono in Zig 0.17.1 e seguono il progetto `lvm`. Il metodo vale per qualsiasi linguaggio.

#v(0.5cm)
#text(size: 15pt, weight: "bold")[Indice]
#outline(title: none, depth: 2)
#pagebreak()

// ------------------------------------------------------------- Introduzione

#heading(numbering: none)[Prima di cominciare]

#heading(level: 2, numbering: none)[Come è fatto un passo]

- *Perché*: il problema che il passo risolve.
- *Come*: il metodo, a parole o in pseudocodice. Vale in qualsiasi linguaggio.
- *In Zig*: un frammento sul punto meno ovvio. È incompleto di proposito. I numeri nei commenti rimandano ai motivi scritti sotto.
- *Attenzione*: un errore facile da fare e difficile da trovare.
- *Procedi così*: che cosa scrivere, un punto alla volta e nell'ordine giusto.
- *Verifica*: che cosa deve uscire. Vai avanti solo quando i risultati coincidono, perché ogni passo si appoggia ai precedenti.
- *Se non torna*: gli sbagli più probabili, riconoscibili da ciò che vedi. I messaggi citati sono quelli di Zig: altrove cambiano le parole, non le cause.

La parte 1 spiega codice che è già nel tuo repository. La parte 2 si fa con carta e penna. Dalla parte 3 si programma.

#heading(level: 2, numbering: none)[Il percorso completo]

#let fase(nome, qui: false) = box(
  stroke: 0.8pt + accento, fill: if qui { accento } else { white }, inset: (x: 6pt, y: 5pt), radius: 2pt,
  text(fill: if qui { white } else { black }, nome),
)
#align(center, text(size: 10pt, grid(
  columns: 9, column-gutter: 5pt, row-gutter: 8pt, align: center + horizon,
  [testo], [→], fase(qui: true)[*parser*], [→], [albero], [→], fase[tipi], [→], [codice tipato],
  grid.cell(colspan: 8)[], [↓],
  grid.cell(colspan: 9, align: right)[risultato #h(3pt) ← #h(3pt) #fase[interprete, o LLVM]],
)))

Ogni fase ha un solo compito e scopre un solo genere di errori. Il parser trova una parentesi non chiusa. Che `(+ 1 "a")` non abbia senso lo dirà il controllo dei tipi. Così ogni fase resta piccola e si prova da sola.

#heading(level: 2, numbering: none)[Se non usi Zig]

#segue[Il parser ha bisogno di poche cose, e ogni linguaggio le chiama a modo suo:]

#table(
  columns: (1.35fr, 1fr, 1.15fr, 1.15fr, 1.35fr),
  table.header[Serve][Zig][Rust][C][Go, Java, Python…],
  [Un nodo che può avere forme diverse], [`union(enum)`], [`enum`], [`struct` con un'etichetta e una `union`], [un tipo per ogni forma],
  [Un pezzo di testo senza copiarlo], [`[]const u8`], [`&str`], [puntatore e lunghezza], [una sottostringa],
  [La memoria dell'albero], [un'arena], [`Vec`: si libera da sola], [un'arena], [ci pensa il garbage collector],
  [Un errore con i suoi dettagli], [`error`, più un campo nel parser], [`Result` con una tua `struct`], [codice d'errore, più un campo], [un'eccezione; in Go un valore `error`],
  [Le prove], [`zig build test`], [`cargo test`], [un programma con `assert`], [la libreria di prove abituale],
)

// ------------------------------------------------------------------ Parte 1

= Il progetto

Questo codice c'è già. Leggine i motivi, così potrai cambiarlo sapendo che cosa rischi.

== Tenere fuori ciò che si genera

*Perché.* Un repository conserva ciò che ha scritto una persona. Ciò che produce il compilatore si può sempre rifare, e tenerlo insieme al resto crea due problemi.

- _Invecchia._ Se cambi un nome nel codice, la libreria già compilata conserva quello vecchio. Chi la scarica usa qualcosa che non corrisponde più ai sorgenti.
- _Pesa._ La libreria compilata occupa 76 MB. Ogni versione resta nella cronologia di git anche se poi la cancelli, e GitHub rifiuta i file oltre i 100 MB.

#segue[*Come.* Una cartella per ogni ruolo:]

#table(
  columns: (auto, 1fr),
  table.header[Cartella][Che cosa contiene],
  [`src/`], [il codice della libreria],
  [`include/`], [le dichiarazioni in C, cioè ciò che vedono gli altri programmi],
  [`test/`], [programmi che usano la libreria da fuori],
  [`scripts/`], [operazioni che si fanno di rado],
  [`llvm/`, `zig-out/`, `.zig-cache/`], [ciò che si genera: vanno elencate in `.gitignore`],
)

#segue[*Verifica.* Questo comando elenca i file generati finiti in git. Non deve stampare nulla:]

```sh
git ls-files llvm zig-out .zig-cache
```

#segue[Se stampa qualcosa, aggiungi la cartella a `.gitignore` e toglila da git. Sul disco i file restano:]

```sh
git rm -r --cached zig-out
```

== LLVM e LLD, compilati una volta sola

*Perché.* LLVM traduce il codice intermedio in codice macchina. LLD unisce il codice macchina in un eseguibile. Rifarli richiederebbe anni. Si potrebbero usare quelli installati nel sistema, ma:

- cambiano da un computer all'altro, e l'interfaccia di LLVM cambia da una versione all'altra;
- dovrebbe installarli anche chi usa la tua libreria;
- su Linux sono quasi sempre compilati con una libreria C++ diversa da quella di Zig, e mescolarle dà errori di collegamento.

*Come.* Uno script da lanciare a mano, `scripts/llvm.sh`. Lascia in `llvm/` gli header e un solo archivio statico. Non sta nel file di build perché dura circa mezz'ora, e si rifà solo per cambiare versione.

#table(
  columns: (1fr, 1.6fr),
  table.header[Scelta][Motivo],
  [versione fissa, `22.1.8`], [Tutti compilano con la stessa, oggi e tra un anno.],
  [`-target …-linux-gnu.2.28`], [Il risultato funziona su ogni Linux con glibc 2.28 o successiva, non solo sul computer che lo ha prodotto.],
  [`TARGETS_TO_BUILD="X86;AArch64"`], [Ogni famiglia di processori aggiunge tempo e peso: bastano quelle che servono.],
  [`ZLIB`, `ZSTD`, `LIBXML2` a `OFF`], [Ogni libreria esterna diventerebbe una dipendenza anche per chi usa `lvm`.],
  [`MinSizeRel`], [Chiede codice compatto, perché LLVM finisce dentro la tua libreria.],
  [un solo archivio, `liball.a`], [Sono 123 archivi che si richiamano a vicenda. Con uno solo, nel file di build basta un nome e l'ordine non conta.],
)

#segue[LLVM offre un'interfaccia in C, che ogni linguaggio sa chiamare. Zig la traduce da sé a partire dagli header elencati in `src/llvm.h`. LLD invece si usa solo da C++, quindi serve un piccolo file C++ che lo esponga come una funzione C:]

```cpp
static std::mutex one_at_a_time; // (1)

extern "C" int lld_link(int argc, const char **argv) { // (2)
    std::lock_guard<std::mutex> hold(one_at_a_time);
    // ... chiama LLD
}
```

#motivi[LLD tiene il proprio stato in variabili globali. Due collegamenti contemporanei possono far cadere il processo, quindi passano uno alla volta.][`extern "C"` dà alla funzione un nome semplice. Senza, il C++ lo modificherebbe e gli altri linguaggi non lo troverebbero.]

*Verifica.* Esistono `llvm/liball.a` e `llvm/include/llvm-c/`.

== Un'interfaccia in C

*Perché.* La libreria deve funzionare da qualsiasi linguaggio, e il solo accordo che tutti rispettano su come chiamare una funzione è quello del C. Dietro l'interfaccia puoi usare ciò che vuoi.

#segue[*Come.* Cinque regole, con il danno che ciascuna evita:]

#table(
  columns: (1fr, 1.15fr),
  table.header[Regola][Se non la segui],
  [Il tipo è opaco: l'header dice solo `typedef struct lvm lvm;`], [Qualcuno userebbe i campi interni, e non potresti più cambiarli.],
  [Chi crea, distrugge: a `lvm_new` corrisponde `lvm_free`], [Il programma ospite proverebbe a liberare da sé una memoria che non ha creato, e cadrebbe.],
  [Gli errori escono come valori, per esempio `NULL`], [In C non esistono eccezioni: l'ospite non avrebbe modo di accorgersi del problema.],
  [Tutto lo stato sta dentro l'oggetto], [Due interpreti nello stesso programma, o in due thread, si disturberebbero.],
  [Ogni nome comincia con `lvm_`], [In C i nomi sono condivisi da tutto il programma: `new` o `check` si scontrerebbero con altri.],
)

#segue[*In Zig*, dal tuo `src/lvm.zig`:]

```zig
export fn lvm_new() ?*Vm { // (1)
    initTargets(); // (2)
    const vm = gpa.create(Vm) catch return null; // (3)
    vm.* = .{};
    if (failed(llvm.LLVMOrcCreateLLJIT(&vm.jit, null))) {
        gpa.destroy(vm); // (4)
        return null;
    }
    return vm;
}
```

#motivi[`export` rende la funzione visibile con le regole del C. `?*Vm` è un puntatore che può mancare: visto da C è `lvm *`, eventualmente `NULL`.][LLVM tiene l'elenco dei processori in tabelle globali, da riempire una volta sola qualunque thread arrivi prima. È l'unico stato fuori dall'oggetto, ed è LLVM a imporlo.][Un errore di Zig non può uscire da qui: diventa `NULL`.][Se il secondo passaggio fallisce bisogna disfare il primo, altrimenti quella memoria resta occupata per sempre.]

== Il file di build

*Perché.* A mano dovresti ricordare molte opzioni, e dimenticarne una spesso non dà un errore: dà una libreria che funziona solo sul tuo computer.

#segue[*Come.* Con qualunque strumento, il file deve dire queste cose:]

#table(
  columns: (1fr, 1.3fr, 0.95fr),
  table.header[Che cosa dire][Se lo dimentichi][In `build.zig`],
  [Per quale computer si compila], [Zig usa tutte le istruzioni del tuo processore: su uno più vecchio il programma si ferma.], [`default_target`],
  [La libreria è dinamica], [Un programma già compilato non può caricarla mentre gira.], [`.linkage = .dynamic`],
  [Un simbolo mancante è un errore], [La libreria si crea lo stesso, e il guasto appare solo a chi la carica.], [`link_z_defs`],
  [Fuori si vedono solo i nomi `lvm_*`], [Se il programma ospite contiene un'altra copia di LLVM, i nomi uguali si confondono.], [`setVersionScript`],
  [Il codice inutilizzato si scarta], [Resta dentro anche la parte di LLVM che non usi.], [`link_gc_sections`],
  [L'header si installa con la libreria], [Chi la usa non sa quali funzioni contiene.], [`installHeader`],
)

#segue[*Verifica.* `zig build` termina senza errori e crea `zig-out/lib/liblvm.so`. I nomi visibili sono solo i tuoi, cioè `lvm_check`, `lvm_free` e `lvm_new`:]

```sh
nm -D --defined-only zig-out/lib/liblvm.so
```

== Il primo programma ospite

*Perché.* Le prove scritte dentro la libreria ne vedono l'interno. Chi la usa vede solo l'header e il file compilato, quindi serve almeno un programma che stia dalla sua parte. È in C perché, se funziona da lì, funziona da ogni linguaggio che sa chiamare il C.

*Come.* `test/check.c` crea l'oggetto, chiede alla libreria di elencare le parti che contiene e restituisce 0 solo se rispondono tutte. Il valore restituito conta più del testo stampato, perché è ciò che guardano gli strumenti automatici.

`lvm_check` è un'impalcatura. Oggi dimostra che LLVM e LLD ci sono davvero, e sparirà quando ci sarà un linguaggio da eseguire.

#segue[*Verifica.* L'ultima riga deve essere `everything is linked`:]

```sh
zig build check
```

// ------------------------------------------------------------------ Parte 2

= Il linguaggio

== La grammatica prima del codice <grammatica>

*Perché.* Un parser è la traduzione di una grammatica. Se non la scrivi, le decisioni che contiene le prendi lo stesso, ma per caso e nel mezzo di una funzione. Dalla stessa pagina ricaverai anche le prove: ogni regola suggerisce un testo da accettare e uno da rifiutare.

#segue[*Come.* Per ora tutto il linguaggio sta in cinque righe. Le graffe significano «zero o più volte», la barra verticale «oppure».]

```
programma   = { espressione }
espressione = lista | citazione | stringa | numero | nome
lista       = "(" { espressione } ")"
citazione   = "'" espressione
stringa     = '"' { carattere | "\" ( "n" | "t" | '"' | "\" ) } '"'
```

- Un _carattere_ di una stringa è qualsiasi cosa tranne `"` e `\`.
- Un numero o un nome è una _parola_, e finisce al primo separatore: uno spazio, uno tra `( ) " ' ;` oppure un carattere riservato (sono nella tabella qui sotto).
- Tra un'espressione e l'altra possono esserci spazi, a capo e commenti. Un commento va da `;` alla fine della riga.

*Perché le parentesi.* In una sintassi come quella del C, per leggere `a + b * c` bisogna sapere che `*` viene prima: serve una tabella di precedenze, e poi una regola per ogni costrutto. `(+ a (* b c))` dice già tutto. Inoltre il testo ha la stessa forma dell'albero, ed è ciò che renderà semplici le macro.

#segue[*Le decisioni.* Le cinque righe non dicono tutto. Queste sono le scelte che propongo:]

#table(
  columns: (1fr, 1.05fr, 1.5fr),
  table.header[Domanda][Scelta][Motivo],
  [Che cos'è un nome?], [Ogni parola che non è un numero: `empty?`, `->`, `+`], [Gli operatori sono nomi come gli altri, e non ci sono regole da ricordare.],
  [Quando una parola è un numero?], [Se comincia con una cifra, o con un segno e una cifra], [Basta guardare i primi due caratteri. Di conseguenza `.5` è un nome: si scrive `0.5`.],
  [E `12abc`?], [Errore], [Quasi sempre è un numero scritto male: meglio dirlo subito che cercare un nome strano più tardi.],
  [`1` e `1.0` sono uguali?], [No: intero e decimale], [Il linguaggio non converte di nascosto, quindi la differenza deve vedersi nel testo.],
  [Un intero troppo grande?], [Errore], [Trasformarlo in decimale ne cambierebbe il valore in silenzio.],
  [`\q` in una stringa?], [Errore], [Se un giorno `\q` avrà un significato, nessun programma esistente cambierà.],
  [E `[ ] { }`, la virgola e l'accento grave?], [Riservati: per ora un errore], [Potrai usarli in futuro, per esempio per gli array, senza rompere programmi già scritti.],
  [Che cosa sono `if` e `true`?], [Per il parser, nomi], [Il significato spetta alla fase successiva. Il parser riconosce solo la forma.],
)

#procedi[
  Cambia le scelte che non ti convincono: il linguaggio è tuo. Se lo fai, correggi anche le prove dei passi che seguono.
][
  Crea `src/parser.zig` e copia la grammatica in un commento all'inizio del file.
][
  Prepara `esempi/prova.lsp` con qualche espressione vera. Ti servirà nell'ultimo passo. Per esempio:

  ```lisp
  ; half of a number
  (fn half ((x f64)) f64
    "Half of x."
    (/ x 2.0))

  (half -5.0)
  ```
]

*Se la tua sintassi non è a parentesi*, restano validi quasi tutti i passi della parte 3. Al posto delle liste e dell'apostrofo ti servono una fase che divida il testo in token e un algoritmo per le precedenze: cerca «Pratt parser». Posizioni, errori, numeri, stringhe, limite di profondità e prove casuali non cambiano.

// ------------------------------------------------------------------ Parte 3

#pagebreak(weak: true)
= Il parser

Un solo file, `src/parser.zig`, che non dipende da LLVM: le sue prove si compilano in un paio di secondi. Nella mia versione sono circa 170 righe, prove escluse, e la funzione più lunga ne ha 30.

#segue[Ecco che cosa avrai dopo ogni gruppo di passi:]

#block(breakable: false, table(
  columns: (auto, 1fr),
  table.header[Passi][Che cosa ottieni],
  [da 3.1 a 3.4], [gli attrezzi: l'albero, la sua scrittura, gli errori, il cursore],
  [3.5], [il percorso completo, dal testo all'albero e di nuovo al testo, per i soli nomi],
  [da 3.6 a 3.8], [una forma in più a ogni passo: numeri, stringhe, liste],
  [3.9 e 3.10], [un limite che protegge lo stack, poi l'ultima forma: l'apostrofo],
  [3.11 e 3.12], [la prova con testi a caso e un programma che legge un file],
))

#heading(level: 2, numbering: none)[Come lavorare]

In ogni passo il riquadro «Procedi così» è diviso in punti. Dopo ogni punto il progetto compila e passano tutte le prove scritte fin lì, quindi puoi fermarti e riprendere un altro giorno.

#segue[Per ogni punto ripeti lo stesso giro:]

+ *Scrivi una prova.* Le trovi nella tabella «Verifica». Se c'è la colonna «Punto», dice quando ogni riga deve passare.
+ *Guardala fallire.* Se passa subito, chiediti perché: forse non prova ciò che credi.
+ *Scrivi il minimo che la fa passare.* Al resto penserà la prova successiva.
+ *Rilancia tutte le prove*, anche quelle dei passi precedenti.
+ *Finito il punto, fai un commit.* Se più avanti ti perdi, `git diff` mostra che cosa hai cambiato da allora. `git restore src/parser.zig` torna a quel momento e butta via le modifiche successive.

Tieni aperto un terminale con `zig build test --watch`: ripete le prove a ogni salvataggio. Il comando `test` lo creerai nel @albero. Le prove stanno in fondo a `src/parser.zig`, un blocco `test "names" { … }` per ogni tabella.

#heading(level: 2, numbering: none)[Dalla grammatica al codice]

#segue[Un parser non va inventato. Ogni regola della grammatica diventa una funzione, sempre con le stesse corrispondenze:]

#block(breakable: false, table(
  columns: (1fr, 1fr),
  table.header[Nella grammatica][Nel codice],
  [una regola, per esempio `lista = …`], [una funzione: `list`],
  [il nome di una regola dentro un'altra], [una chiamata a quella funzione],
  [`A B`], [due istruzioni, una dopo l'altra],
  [`A | B`], [una scelta, guardando il prossimo carattere],
  [`{ A }`], [un ciclo],
  [un carattere tra virgolette, per esempio `"("`], [controlla che ci sia e superalo],
))

Le cinque regole del @grammatica diventano `next`, `tree`, `list`, `quote` e `string`. Numeri e nomi sono parole, e le legge `atom`.

#segue[Per esempio, `lista = "(" { espressione } ")"` diventa:]

```
supera "("
finché il prossimo carattere non è ")"
    leggi un'espressione
supera ")"
```

Il metodo si chiama _discesa ricorsiva_. Qui funziona bene perché per scegliere basta sempre un carattere: `(` comincia una lista, `"` una stringa, `'` una citazione, e tutto il resto una parola. Per lo stesso motivo non serve dividere prima il testo in token.

#heading(level: 2, numbering: none)[Come sarà il file]

#segue[Queste sono le dichiarazioni che avrai scritto, con il passo in cui nascono. I nomi sono un suggerimento.]

```zig
pub const Tree = struct {                                  // 3.1
    pub fn format(tree: Tree, w: *std.Io.Writer) ...       // 3.2
};
pub const Problem = struct { ... };                        // 3.3
pub const Parser = struct {                                // 3.3
    fn fail(p: *Parser, at: usize, what: []const u8) Error // 3.3
    fn skipBlanks(p: *Parser) void                         // 3.4
    pub fn next(p: *Parser) Error!?Tree                    // 3.5
    fn tree(p: *Parser) Error!Tree                         // 3.5
    fn atom(p: *Parser) Error!Tree                         // 3.5 e 3.6
    fn string(p: *Parser) Error!Tree                       // 3.7
    fn list(p: *Parser) Error!Tree                         // 3.8
    fn quote(p: *Parser) Error!Tree                        // 3.10
};
pub fn place(text: []const u8, at: usize) ...              // 3.3
fn endsWord(ch: u8) bool                                   // 3.5
fn reread(p: *Parser) ![]const u8                          // 3.5, per le prove
fn expect(text: []const u8, expected: []const u8) !void    // 3.5, per le prove
```

#heading(level: 2, numbering: none)[Quando una prova fallisce]

#segue[*Leggi il messaggio.* In forma abbreviata è fatto così:]

```
error: 'parser.test.names' failed:
       ====== expected this output: =========
       uno due
       ======== instead found this: =========
       uno;commento due
       ...
       .../lib/std/testing.zig:696:9: ... in expectEqualStrings (std.zig)
       .../src/parser.zig:115:5: ... in expect (parser.zig)
       .../src/parser.zig:120:5: ... in test.names (parser.zig)
```

Prima c'è il testo che aspettavi, poi quello uscito. Seguono le chiamate, dalla più interna: salta quelle della libreria standard e guarda le righe con `src/parser.zig`. L'ultima è la riga della prova.

#segue[Se il parser cade, invece, la prima riga con `src/parser.zig` è il punto esatto:]

```
panic: index out of bounds: index 4, len 4
.../src/parser.zig:66:30: ... in skipBlanks (parser.zig)
```

#segue[*Guarda il cursore.* Se non capisci che strada ha fatto il parser, metti questa riga all'inizio di `tree`:]

```zig
std.debug.print("{d}: {s}\n", .{ p.pos, p.text[p.pos..] });
```

#segue[Mostra la posizione e il testo ancora da leggere. Per esempio, a parser finito, con `(a (b))` esce:]

```
0: (a (b))
1: a (b))
3: (b))
4: b))
```

Un numero che si ripete è una lettura che non avanza. Un numero diverso da quello atteso è un carattere superato da chi non doveva, o non superato da chi doveva.

#segue[Per eseguire una prova sola, chiamala per nome:]

```sh
zig test src/parser.zig --test-filter names
```

*Se il compilatore si lamenta di una variabile che non usi ancora*, scrivi `_ = nome;` finché non ti serve.

== L'albero <albero>

*Perché.* Il testo è una fila di caratteri, mentre un programma è fatto di cose dentro altre cose. Chi viene dopo deve poter chiedere «qual è il primo elemento?» senza rileggere il testo.

#segue[*Come.* Un nodo dice due cose: dove comincia nel testo e che cos'è. Le forme sono cinque: intero, decimale, testo, nome e lista. Per esempio, da `(* 2 (+ a 1.5))` si ricava l'albero qui sotto. I numeri a sinistra sono le posizioni.]

```
 0  lista
 1  ├─ nome      *
 3  ├─ intero    2
 5  └─ lista
 6     ├─ nome      +
 8     ├─ nome      a
10     └─ decimale  1.5
```

#segue[*In Zig:*]

```zig
pub const Tree = struct {
    at: usize, // (1)
    is: union(enum) { // (2)
        int: i64,
        float: f64,
        text: []const u8,
        name: []const u8, // (3)
        list: []const Tree, // (4)
    },
};
```

#motivi[La posizione è un numero solo: quanti byte ci sono prima. Riga e colonna si calcolano quando serve un messaggio. Ogni nodo ha la sua, perché anche le fasi successive dovranno dire _dove_ hanno trovato un errore.][Un'unione con etichetta: il nodo ha esattamente una di queste forme. Se in uno `switch` ne dimentichi una, il compilatore te lo dice.][Un nome è un pezzo del testo originale, non una copia. Non costa nulla, ma il testo deve vivere quanto l'albero.][Una fila contigua, non una catena di coppie come nei primi Lisp. Così la lunghezza è nota e si arriva subito a qualsiasi elemento.]

*La memoria.* I nodi di un testo nascono insieme e muoiono insieme. Invece di liberarli uno a uno, prendili da un'_arena_: una zona di memoria che cresce e si libera tutta in una volta. Il parser la riceve da chi lo chiama, perché solo chi lo chiama sa per quanto tempo gli servirà l'albero. Con un garbage collector questo paragrafo non ti riguarda.

#procedi[
  In `src/parser.zig`, sotto la grammatica, scrivi `const std = @import("std");` e poi il tipo `Tree`.
][
  Aggiungi a `build.zig` un comando che esegua le prove. Il loro modulo è separato dalla libreria, così non aspetta LLVM:

  ```zig
  const tests = b.addTest(.{ .root_module = b.createModule(.{
      .root_source_file = b.path("src/parser.zig"),
      .target = target,
      .optimize = optimize,
  }) });
  b.step("test", "Run the tests").dependOn(&b.addRunArtifact(tests).step);
  ```

  Lancia `zig build test`: se non stampa nulla, va tutto bene.
][
  Scrivi la prima prova. Costruisci a mano l'albero di `(a 1)` e controlla che cosa contiene:

  ```zig
  test "a small tree" {
      const tree: Tree = .{ .at = 0, .is = .{ .list = &.{
          .{ .at = 1, .is = .{ .name = "a" } },
          .{ .at = 3, .is = .{ .int = 1 } },
      } } };
      try std.testing.expectEqual(2, tree.is.list.len);
      try std.testing.expectEqualStrings("a", tree.is.list[0].is.name);
  }
  ```

  I testi si confrontano con `expectEqualStrings`: `expectEqual` guarda se stanno nello stesso punto della memoria, non se dicono la stessa cosa.
][
  Ora tocca a te con `(+ 1 2)`. Controlla che gli elementi siano tre, che il primo sia il nome `+` e che l'ultimo cominci alla posizione 5.
][
  Rompi la prova di proposito: al posto di 5 scrivi 6, e guarda com'è fatto un fallimento. Poi rimetti~5.
]

*Verifica.* Con 6 deve comparire `expected 6, found 5`. Con 5 non esce nulla.

*Attenzione.* Zig controlla i tipi solo nel codice che qualcuno usa. Una funzione che nessuna prova chiama può essere sbagliata senza che il compilatore lo dica.

#intoppi(
  [`no such step: test`], [Il comando non è nel file di build, o ha un altro nome.],
  [`does not support array initialization syntax`], [Manca `&` davanti all'elenco degli elementi. `list` è un riferimento ad altri nodi, non li contiene.],
  [`access of union field 'int' while field 'name' is active`], [La prova chiede a un nodo una forma che non è la sua.],
)

== Riscrivere l'albero <scrivere>

*Perché.* Prima di imparare a leggere, impara a scrivere. Da qui in poi ogni prova diventa un confronto tra due testi: leggi, riscrivi, confronta. È anche il primo pezzo di introspezione, perché un giorno una funzione potrà mostrare il proprio sorgente.

*Come.* Vale una regola sola: *il testo che scrivi, riletto, deve ridare lo stesso albero.* Le conseguenze sono queste.

- Un decimale deve contenere `.` oppure `e`. Molte funzioni di stampa scrivono 2.0 come `2`, che riletto diventa un intero. Succede in Zig, in Rust, in Go e in C con `%g`.
- Un decimale deve conservare tutte le cifre che contano. In C, `%g` ne scrive solo sei: usa `%.17g`.
- Un testo torna tra virgolette, e `"`, `\`, a capo e tabulazione tornano a essere `\"`, `\\`, `\n` e `\t`.
- Gli elementi di una lista sono separati da uno spazio.

#segue[Per i decimali, senza badare al segno:]

```
se vale almeno 1e15, o meno di 1e-5 ma non 0   scrivilo con l'esponente
altrimenti, se non ha cifre dopo la virgola    scrivilo e aggiungi ".0"
altrimenti                                     scrivilo com'è
```

Le due soglie sono una scelta: servono solo a non scrivere trecento zeri.

#segue[*In Zig:*]

```zig
pub fn format(tree: Tree, w: *std.Io.Writer) std.Io.Writer.Error!void { // (1)
    switch (tree.is) {
        .name => |name| try w.writeAll(name),
        .list => |items| {
            try w.writeByte('(');
            for (items, 0..) |item, i| {
                if (i > 0) try w.writeByte(' ');
                try item.format(w); // (2)
            }
            try w.writeByte(')');
        },
        // ... int, float e text
    }
}
```

#motivi[`format` è il nome che Zig cerca quando incontra `{f}`. Se sta dentro `Tree`, basta scrivere `print("{f}", .{tree})`.][Un elemento può essere a sua volta una lista, quindi la funzione chiama sé stessa. Il parser farà lo stesso.]

*Ti servono anche* `w.print` con `{d}` per i numeri e con `{e}` per la forma con l'esponente, `@abs` e `@trunc`.

#procedi[
  Dentro `Tree` scrivi `format` con il solo caso `name`. Al posto degli altri metti `else => unreachable`, poi provala con un nodo fatto a mano:

  ```zig
  const tree: Tree = .{ .at = 0, .is = .{ .name = "a" } };
  try std.testing.expectFmt("a", "{f}", .{tree});
  ```
][
  Aggiungi `int` e `list`. Per la lista vuota non serve un caso a parte: il ciclo non fa nessun giro.
][
  Aggiungi `text`: le virgolette, i caratteri uno a uno, di nuovo le virgolette. Con uno `switch` scrivi in due caratteri `"`, `\`, l'a capo e la tabulazione. Tutti gli altri vanno così come sono.
][
  Aggiungi `float` con i tre casi dello pseudocodice, nello stesso ordine. Poi togli `else`: se un giorno l'albero avrà una forma nuova, sarà il compilatore a ricordarti di scriverla.
]

#segue[*Verifica.* Costruisci questi valori a mano e controlla il testo:]

#block(breakable: false, table(
  columns: (auto, 1fr, 1fr),
  table.header[Punto][Valore][Testo],
  [1], [il nome `a`], [`a`],
  table.cell(rowspan: 3)[2], [l'intero −7], [`-7`],
  [la lista vuota], [`()`],
  [l'albero del passo precedente], [`(+ 1 2)`],
  [3], [un testo di tre caratteri: `a`, virgolette, a capo], [`"a\"\n"`],
  table.cell(rowspan: 4)[4], [il decimale 2], [`2.0`],
  [il decimale 2,5], [`2.5`],
  [10 alla 300], [`1e300`],
  [10 alla −7], [`1e-7`],
))

Altri linguaggi scrivono gli ultimi due in un'altra forma, per esempio `1e+300`. Va bene lo stesso, purché riletti diano lo stesso valore.

#intoppi(
  [Esce `.{ .at = 0, .is = …`], [Nella prova c'è `{}` al posto di `{f}`.],
  [`switch must handle all possibilities`], [Manca il caso di una forma. La riga seguente dice quale.],
  [`unreachable else prong`], [I casi ci sono tutti: `else` non serve più.],
)

== Gli errori <errori>

*Perché.* Un parser incontra testi sbagliati di continuo: mentre scrivi, il file è quasi sempre a metà. La libreria però non deve stampare nulla, perché un programma vorrà mostrare una riga di testo e un editor sottolineare il punto. Quindi un errore è un dato: _dove_ e _che cosa_.

*Come.* Il parser si ferma al primo errore. Dopo una parentesi sbagliata, quelli successivi sarebbero quasi tutti conseguenze del primo.

#segue[Per i messaggi serve anche una funzione, `place`, che trasformi una posizione in riga e colonna:]

```
riga = 1, colonna = 1
per ogni byte che viene prima della posizione:
    se è un a capo                          riga + 1, colonna = 1
    altrimenti, se comincia un carattere    colonna + 1
```

*Attenzione.* In UTF-8 una lettera come `è` occupa due byte, e solo il primo comincia un carattere. Quelli che lo continuano hanno in binario le prime due cifre uguali a `10`, e si riconoscono così: #box[`ch & 0xC0 == 0x80`]. In C servono le parentesi: #box[`(ch & 0xC0) == 0x80`].

#segue[*In Zig:*]

```zig
pub const Error = error{ Syntax, OutOfMemory }; // (1)

fn fail(p: *Parser, at: usize, what: []const u8) Error { // (2)
    p.problem = .{ .at = at, .what = what };
    return error.Syntax;
}
```

#motivi[Di solito Zig deduce da solo quali errori può dare una funzione, ma non ci riesce quando le funzioni si chiamano in cerchio. Qui succederà, quindi l'elenco va scritto. `OutOfMemory` è a parte perché non è colpa del testo.][In Zig un errore è solo un nome, senza dati, quindi i dettagli restano nel parser. Con questa funzione segnalare un errore richiede una riga: `return p.fail(at, "...")`. In Rust li metteresti direttamente nel `Result`.]

#procedi[
  Scrivi `Problem`, con la posizione (`at`) e il messaggio (`what`), e `Parser`, con quattro campi: l'arena (`arena`, un `std.mem.Allocator`), il testo (`text`), il cursore (`pos`) e l'ultimo errore (`problem`). Dai un valore iniziale agli ultimi due e ai campi di `Problem`: posizione 0, messaggio vuoto. Così per creare un parser bastano i primi:

  ```zig
  var p: Parser = .{ .arena = std.testing.allocator, .text = "abc" };
  ```
][
  Dentro `Parser` aggiungi `Error` e `fail`. In una prova chiama `p.fail(3, "x")`: deve restituire `error.Syntax` e lasciare 3 in `p.problem.at`.
][
  Fuori da `Parser` scrivi `place`, seguendo lo pseudocodice ma contando ogni byte come un carattere. Può restituire una `struct` senza nome, con `line` e `column`. Devono passare le prime quattro righe della tabella.
][
  Salta i byte che continuano un carattere, così `è` conta una volta sola e passa anche l'ultima riga.
]

#segue[*Verifica.* Prova `place`. Il segno `↵` indica un a capo.]

#prove(punti: true, titoli: ([Testo], [Posizione], [Riga e colonna]), ```
3 => abc => 0 => 1:1
3 => ab↵cd => 3 => 2:1
3 => ab↵cd => 4 => 2:2
3 => ab↵↵c => 4 => 3:1
4 => è x => 3 => 1:3
```)

Nell'ultima riga la posizione conta i byte. Se il tuo linguaggio conta i caratteri, è 2.

#intoppi(
  [`missing struct field: at`], [I campi di `Problem` non hanno un valore iniziale.],
  [`1:4` al posto di `2:1`], [L'a capo aumenta la colonna invece della riga.],
  [`2:0` al posto di `2:1`], [Dopo un a capo la colonna riparte da 0.],
  [`1:4` al posto di `1:3`], [Conti anche il secondo byte di `è`.],
)

== Il cursore <cursore>

*Perché.* Tutte le funzioni che seguono hanno bisogno di sapere a che punto sono e di saltare ciò che non conta.

#segue[*Come.* Lo stato è una posizione nel testo. Una convenzione tiene insieme tutto il parser: *quando una funzione comincia, il cursore è sul primo carattere di ciò che deve leggere; quando finisce, è subito dopo l'ultimo.* Così le funzioni si combinano senza conoscersi. Torna a questa tabella ogni volta che ne scrivi una; il rientro mostra chi chiama chi.]

#block(breakable: false, table(
  columns: (auto, 1fr, 1.25fr, 1.1fr),
  table.header[Funzione][Comincia][Finisce][Restituisce],
  [`next`], [ovunque], [dopo l'espressione], [un albero, o niente se il testo è finito],
  [#h(0.8em)`skipBlanks`], [ovunque], [sul primo carattere che conta, o alla fine del testo], [niente],
  [#h(0.8em)`tree`], [sull'inizio di un'espressione], [dopo l'espressione], [un albero],
  [#h(1.6em)`atom`], [sull'inizio della parola], [sul separatore, senza superarlo], [un nome o un numero],
  [#h(1.6em)`string`], [sulle virgolette di apertura], [dopo quelle di chiusura], [un testo],
  [#h(1.6em)`list`], [su `(`], [dopo `)`], [una lista],
  [#h(1.6em)`quote`], [sull'apostrofo], [dopo l'espressione citata], [una lista di due elementi],
))

#segue[In questo passo scrivi `skipBlanks`, che salta spazi e commenti:]

```
finché il testo non è finito:
    se il carattere è ";"        vai alla fine della riga
    altrimenti, se è uno spazio  vai avanti di uno
    altrimenti                   fermati
```

Il ciclo è necessario perché dopo un commento può esserci altro spazio, e poi un altro commento. Con il testo `;a↵·;b↵x`, dove `·` è uno spazio e `↵` un a capo, a ogni giro il cursore è a 0, 2, 3, 4, 6 e 7: lì trova `x` e si ferma.

Considera «spazio» ogni byte fino a 32: così rientrano le tabulazioni, gli a capo e il `\r` dei file scritti su Windows.

*Attenzione.* Prima di leggere un carattere controlla sempre che il testo non sia finito. In C, e in Zig compilato con `-Doptimize=fast`, leggere oltre la fine non dà un errore chiaro: può succedere qualsiasi cosa.

#procedi[
  Scrivi `skipBlanks` per i soli spazi: un ciclo che va avanti finché il testo non è finito e il carattere vale al massimo 32. Le prove hanno questa forma:

  ```zig
  var p: Parser = .{ .arena = std.testing.allocator, .text = "  x" };
  p.skipBlanks();
  try std.testing.expectEqual(2, p.pos);
  ```
][
  Aggiungi i commenti. Davanti a `;` un secondo ciclo, dentro il primo, va avanti fino all'a capo. Anche lui deve controllare che il testo non sia finito: un commento può essere l'ultima cosa del file.
]

#segue[*Verifica.* `⇥` è una tabulazione.]

#prove(punti: true, titoli: ([Testo], [Il cursore si ferma a]), ```
1 => x => 0
1 => ··x => 2
1 => ⇥·↵x => 3
2 => ;·ciao↵x => 7
2 => ;a↵·;b↵x => 7
2 => ;a => 2
```)

#intoppi(
  [`index out of bounds` con `;a`], [Il ciclo interno non controlla che il testo sia finito.],
  [`;a↵·;b↵x` si ferma a 2], [Dopo il primo commento la funzione termina, invece di ricominciare il giro.],
)

== I nomi <nomi>

*Perché.* Sono la forma più semplice. Cominciando da qui completi subito tutto il percorso, dal testo all'albero e di nuovo al testo, e i passi successivi aggiungeranno un caso alla volta.

*Come.* Una parola va avanti fino al primo separatore. Metti l'elenco dei separatori in una funzione sola: la useranno anche i numeri, che devono finire allo stesso modo.

Non serve controllare quali lettere contiene un nome. In UTF-8 le lettere accentate usano solo byte da 128 in su, e nessun separatore è in quell'intervallo.

Con `ciao mondo`, la prima chiamata a `next` dà il nome `ciao` e lascia il cursore a 4, sullo spazio. La seconda salta lo spazio, dà `mondo` e arriva a 10, la fine del testo. La terza non trova più nulla.

#segue[*In Zig:*]

```zig
pub fn next(p: *Parser) Error!?Tree { // (1)
    p.skipBlanks();
    if (p.pos == p.text.len) return null;
    return try p.tree();
}

fn tree(p: *Parser) Error!Tree {
    switch (p.text[p.pos]) {
        '(', ')', '"', '\'', '[', ']', '{', '}', '`', ',' => { // (2)
            return p.fail(p.pos, "not supported yet");
        },
        else => return p.atom(),
    }
}
```

#motivi[Tre esiti diversi: un errore, un albero, oppure `null` se il testo è finito, che non è un errore. Dare un albero alla volta permette di eseguire un'espressione prima di leggere la successiva, come serve quando si scrive una riga alla volta.][I prossimi passi toglieranno caratteri da questo elenco. Alla fine resteranno solo quelli riservati.]

*Attenzione.* Senza quell'elenco, davanti a `(` la funzione `atom` leggerebbe una parola vuota, il cursore resterebbe fermo e il programma non finirebbe mai. La regola generale è: *ogni lettura consuma almeno un carattere, oppure dà un errore.*

#segue[Per le prove conviene avere due aiutanti. Il primo legge tutto e lo riscrive:]

```zig
/// Reads everything and writes it back, with a space between two trees.
fn reread(p: *Parser) ![]const u8 {
    var out: std.Io.Writer.Allocating = .init(p.arena);
    while (try p.next()) |tree| {
        if (out.written().len > 0) try out.writer.writeByte(' ');
        try out.writer.print("{f}", .{tree});
    }
    return out.written();
}
```

#segue[Il secondo, `expect(text, expected)`, crea un'arena e un parser, chiama `reread` e confronta il risultato. Se c'è un errore di sintassi, il risultato è `riga:colonna messaggio`:]

```zig
var arena: std.heap.ArenaAllocator = .init(std.testing.allocator); // (1)
defer arena.deinit();
// ... crea il parser p, con arena.allocator() e text
const result = reread(&p) catch |err| found: { // (2)
    if (err != error.Syntax) return err;
    // ... componi message con place e std.fmt.allocPrint
    break :found message;
};
// ... confronta result con expected
```

#motivi[L'allocatore delle prove segnala la memoria che nessuno libera. Qui la libera tutta `deinit`, quando la funzione termina.][Un blocco con un nome, `found`, può dare un valore: è quello scritto dopo `break :found`, e diventa `result`.]

#procedi[
  Scrivi `endsWord`, che dice se un carattere chiude una parola: gli spazi, `( ) " ' ;` e quelli riservati. `std.mem.findScalar(u8, elenco, ch)` cerca un carattere in un elenco, e dà `null` se non c'è. Prova la tua funzione con `;`, `(` e lo spazio, poi con `a` e `-`, che non chiudono nulla.
][
  Scrivi `atom`: ricorda la posizione, vai avanti fino a un separatore o alla fine del testo, restituisci un nome. Prima di restituirlo aggiungi un controllo, che ferma subito le parole vuote:

  ```zig
  std.debug.assert(p.pos > at);
  ```

  Con il testo `ciao mondo`, `p.atom()` deve dare il nome `ciao` e lasciare il cursore a 4.
][
  Scrivi `tree` e `next`, come nel frammento.
][
  Scrivi `reread` ed `expect`. Da adesso ogni riga di una tabella è una riga di codice, come #box[`try expect("ciao mondo", "ciao mondo")`]. Copia nel file tutte quelle della verifica.
]

#segue[*Verifica.*]

#prove(```
ciao mondo => ciao mondo
- -> b.vx empty? .5 => - -> b.vx empty? .5
perché => perché
uno;commento↵due => uno due
```)

Con `ciao(` l'errore deve essere `1:5 not supported yet`. Non conservare questa prova: al @liste il messaggio cambierà.

#intoppi(
  [Le prove non finiscono mai], [Una lettura non consuma nulla, e manca il controllo del punto 2 che la fermerebbe.],
  [`reached unreachable code`, in `atom`], [La parola è vuota. O `next` non ha saltato gli spazi, o nell'elenco di `tree` manca un carattere.],
  [Esce `uno;commento due`], [In `endsWord` manca `;`.],
  [`leaked 1 allocations`], [Il parser ha ricevuto `std.testing.allocator` invece dell'arena, oppure manca `defer arena.deinit()`.],
)

== I numeri <numeri>

*Perché.* Numeri e nomi finiscono allo stesso modo e si distinguono da come cominciano. È anche il punto in cui è più facile sbagliare in silenzio, cioè leggere un valore diverso da quello scritto.

#segue[*Come.* Leggi la parola come prima, poi decidi guardandone i caratteri:]

```
resto = la parola senza l'eventuale segno davanti

se resto è vuoto o non comincia con una cifra  è un nome
se resto comincia con "0x" o "0X"              è un intero in base 16
se resto contiene ".", "e" oppure "E"          è un decimale
altrimenti                                     è un intero
```

#segue[L'ordine conta: `0x1e3` contiene una `e`, ma è un intero. Qualche caso per orientarti:]

#block(breakable: false, table(
  columns: (1fr, 1fr, 2.4fr),
  table.header[Parola][Resto][Che cos'è],
  [`-`], [vuoto], [un nome],
  [`-x`], [`x`], [un nome],
  [`-7`], [`7`], [un intero],
  [`0x1e3`], [`0x1e3`], [un intero in base 16: 483],
  [`1e3`], [`1e3`], [un decimale: 1000.0],
  [`12abc`], [`12abc`], [un intero scritto male, quindi un errore],
))

*Attenzione.* C'è una scorciatoia: provare a leggere un intero e, se non riesce, provare con un decimale. Non usarla. Trasformerebbe in silenzio `9223372036854775808`, che non sta in 64 bit, in un decimale arrotondato.

#segue[*In Zig*, per gli interi:]

```zig
const v = std.fmt.parseInt(i64, word, 0) catch |err| // (1)
    return p.fail(at, switch (err) {
        error.InvalidCharacter => "not a number", // (2)
        error.Overflow => "too large for i64",
    });
```

#motivi[Con base `0` la funzione riconosce da sola il prefisso `0x` e accetta `_` tra le cifre. In Rust devi toglierli tu. In C fai attenzione a due cose: con base 0 `strtoll` legge `010` come 8, e si ferma al primo carattere sbagliato senza dare errore.][Due errori diversi meritano due messaggi diversi. La posizione è quella dell'inizio della parola.]

*Per i decimali* usa sempre la funzione della libreria standard: arrotondare bene è molto più difficile di quanto sembri. Dopo però controlla che il risultato sia finito. Zig, Rust e Python leggono `1e999` come infinito, senza dare errore.

*Ti servono anche* `std.ascii.isDigit`, `std.ascii.startsWithIgnoreCase`, `std.fmt.parseFloat` e `std.math.isFinite`. Per cercare uno qualsiasi tra più caratteri c'è #box[`std.mem.findAny(u8, resto, ".eE")`], che dà `null` se non ne trova.

#procedi[
  Separa i numeri dai nomi. In `atom`, trovata la parola, calcola il resto. Se è vuoto o non comincia con una cifra restituisci un nome, come prima. Altrimenti, per ora, dai l'errore `not a number`.
][
  Leggi gli interi, come nel frammento. A `parseInt` va data la parola intera, con il suo segno: toglierlo serviva solo a decidere.
][
  Riconosci i decimali. Prima di leggere un intero chiediti, in quest'ordine, se il resto comincia con `0x` e se contiene `.`, `e` oppure `E`. Nel secondo caso usa `parseFloat`. Se non riesce, il messaggio è ancora `not a number`.
][
  Dopo `parseFloat` controlla che il valore sia finito. Se non lo è, dai l'errore `too large for f64`.
]

#segue[*Verifica.*]

#prove(punti: true, ```
1 => - + -x => - + -x
1 => ok 12abc => 1:4 not a number
2 => 0 -7 +7 007 => 0 -7 7 7
2 => 0xfe -0x10 0x1e3 => 254 -16 483
2 => 1_000 => 1000
2 => 9223372036854775807 => 9223372036854775807
2 => -9223372036854775808 => -9223372036854775808
2 => 9223372036854775808 => 1:1 too large for i64
3 => 2.0 -0.5 1e3 => 2.0 -0.5 1000.0
3 => 1.2.3 => 1:1 not a number
4 => 1e999 => 1:1 too large for f64
```)

Inoltre, dal punto 3, `100000000000000000000.0` deve essere accettato: è troppo grande per un intero, ma il punto dice che è un decimale.

#intoppi(
  [`index out of bounds` con `-`], [Guardi il primo carattere del resto senza sapere se c'è.],
  [`-9223372036854775808` dà `too large for i64`], [Hai letto il numero senza il segno, per poi cambiarlo. Senza segno è davvero troppo grande.],
  [`0x1e3` dà `483.0`], [Cerchi la `e` prima di `0x`.],
  [`1e999` dà `inf`], [Manca il controllo del punto 4.],
)

== Le stringhe <stringhe>

*Perché.* Sono l'unica forma che può contenere spazi, parentesi e `;`. Finché non trovi le virgolette di chiusura, quei caratteri non significano nulla.

#segue[*Come.* Si va avanti un carattere alla volta, raccogliendo il valore:]

```
ricorda dove comincia la stringa e supera le virgolette
finché il testo non è finito:
    se il carattere è "    superalo: la stringa è completa
    se è \                 guarda il carattere dopo e aggiungi ciò che rappresenta
    altrimenti             aggiungilo così com'è
errore: la stringa non è mai stata chiusa
```

L'errore finale indica le virgolette di apertura. Il parser se ne accorge alla fine del file, ma è all'inizio della stringa che bisogna guardare.

#segue[*In Zig*, per i caratteri dopo `\`:]

```zig
try value.append(p.arena, switch (p.text[p.pos]) { // (1)
    'n' => '\n',
    '"' => '"',
    // ... gli altri
    else => return p.fail(p.pos - 1, "unknown escape"), // (2)
});
```

#motivi[Qui, a differenza dei nomi, la copia è necessaria: nel testo ci sono due caratteri, `\` e `n`, dove il valore ne ha uno solo. `value` è una `std.ArrayList(u8)` che parte da `.empty`. Alla fine il testo è `value.items`.][In Zig uno `switch` può uscire dalla funzione mentre calcola un valore. L'errore indica la barra, che sta un carattere più indietro.]

*Attenzione.* Il testo può finire subito dopo la barra. Controllalo prima di guardare il carattere seguente.

#procedi[
  In `tree` togli `"` dall'elenco dei caratteri non ancora supportati e dagli il suo caso:

  ```zig
  '"' => return p.string(),
  ```

  Scrivi `string` senza occuparti della barra. Supera le virgolette di apertura, poi a ogni giro prendi un carattere e superalo: se sono le virgolette hai finito, altrimenti aggiungilo al valore. Se il ciclo termina perché il testo è finito, dai l'errore.
][
  Aggiungi la barra. Quando il carattere preso è `\`, guarda quello dopo, aggiungi al valore ciò che rappresenta e supera anche quello.
][
  Prima di guardare il carattere dopo la barra, controlla che ci sia. Se il testo è finito l'errore è lo stesso: la stringa non è mai stata chiusa.
]

#segue[*Verifica.*]

#prove(punti: true, ```
1 => "ciao" => "ciao"
1 => "" => ""
1 => "a;b (c" => "a;b (c"
1 => "due↵righe" => "due\nrighe"
1 => x "aperta => 1:3 this string is never closed
2 => "due\nrighe" => "due\nrighe"
2 => "lei: \"sì\"" => "lei: \"sì\""
2 => "a\q" => 1:3 unknown escape
3 => "a\ => 1:1 this string is never closed
```)

#intoppi(
  [`"ciao"` dà `1:6 this string is never closed`], [Non superi le virgolette di chiusura, e la lettura dopo le prende per l'inizio di un'altra stringa.],
  [`"lei: \"sì\""` dà `"lei: \"" sì\ ""`], [Dopo `\"` non superi le virgolette, che così chiudono la stringa.],
  [`index out of bounds` con `"a\`], [Manca il controllo del punto 3.],
)

== Le liste <liste>

*Perché.* Finora il risultato era una fila di elementi, uno dopo l'altro. Con le liste un elemento può contenerne altri: è qui che nasce l'albero.

#segue[*Come.* Si raccolgono elementi finché non arriva la parentesi di chiusura:]

```
ricorda dove comincia la lista e supera "("
ripeti:
    salta spazi e commenti
    se il testo è finito   errore, sulla "(" di apertura
    se il carattere è ")"  superalo: la lista è completa
    altrimenti             leggi un albero e aggiungilo agli elementi
```

«Leggi un albero» è la funzione `tree`, cioè quella che ha chiamato `list`. Le due funzioni si chiamano a vicenda perché lo fanno anche le regole della grammatica: un'espressione può essere una lista, e una lista contiene espressioni.

#segue[Ecco che cosa succede con `(a (b))`. A sinistra c'è la posizione del cursore:]

```
0  tree: vede "(" e chiama list
1    list: ha superato "(" e chiama tree
1      tree: vede "a" e chiama atom, che arriva a 2
3    list: ha saltato lo spazio e chiama tree
3      tree: vede "(" e chiama un'altra list
4        list: ha superato "(" e chiama tree
4          tree: vede "b" e chiama atom, che arriva a 5
6        list: ha superato ")" e restituisce (b)
7    list: ha superato ")" e restituisce (a (b))
```

Ogni chiamata ha le sue variabili: la `list` esterna conserva i propri elementi mentre quella interna raccoglie i suoi. Dell'annidamento si occupano le chiamate, e tu non devi contare nulla.

Le `)` che chiudono una lista le consuma `list`. Se `tree` ne incontra una, quindi, è di troppo: è un errore.

#segue[*In Zig:*]

```zig
var items: std.ArrayList(Tree) = .empty; // (1)
// ... per ogni elemento:
try items.append(p.arena, try p.tree()); // (2)
// ... dopo la parentesi di chiusura:
return .{ .at = at, .is = .{ .list = items.items } }; // (3)
```

#motivi[Quanti elementi ci sono si scopre solo alla fine, quindi serve una fila che cresce.][I due `try` riguardano guai diversi: quello interno la lettura dell'elemento, quello esterno lo spazio per aggiungerlo. Entrambi passano l'errore a chi ha chiamato.][Con un'arena la fila si consegna così com'è: lo spazio avanzato si libera insieme a tutto il resto.]

#procedi[
  In `tree` dai a `(` il suo caso, come hai fatto per le stringhe. Scrivi `list` per la sola lista vuota: supera `(`, salta gli spazi, supera `)`. Se il testo è finito dai l'errore dello pseudocodice. Se trovi altro, per ora dai l'errore #box[`not supported yet`].
][
  Aggiungi gli elementi. Prima del ciclo crea la fila, vuota. A ogni giro salta gli spazi, poi fai i due controlli nell'ordine dello pseudocodice: prima la fine del testo, poi `)`. Altrimenti leggi un albero con `tree` e aggiungilo alla fila.
][
  In `tree` dai il suo caso anche a `)`. Ci si arriva solo quando è di troppo, quindi è sempre un errore. Nell'elenco restano l'apostrofo e i caratteri riservati.
]

#segue[*Verifica.*]

#prove(punti: true, ```
1 => () => ()
1 => ( ; vuota↵) => ()
1 => ( => 1:1 this ( is never closed
2 => (+ 1 2.0 "x") => (+ 1 2.0 "x")
2 => ( a ( b ) ( ) ) => (a (b) ())
2 => (a)(b) => (a) (b)
2 => (a ; commento )↵b) => (a b)
2 => (a↵ (b c) => 1:1 this ( is never closed
2 => (a↵ "b) => 2:2 this string is never closed
3 => (a)) => 1:4 there is no ( for this )
```)

#intoppi(
  [`()` dà un errore a `1:2`], [`list` non supera la `)`, e `next` se la ritrova davanti.],
  [`reached unreachable code` con `( a )`], [Dentro il ciclo manca `skipBlanks`: `tree` è stata chiamata su uno spazio.],
  [`2:7` al posto di `1:1`], [L'errore indica il cursore, non la `(` che dovevi ricordare all'inizio.],
  [`dependency loop` e `inferred error set`], [`tree` o `list` restituiscono `!Tree`: scrivi `Error!Tree`.],
)

== Un limite alla profondità <profondita>

*Perché.* Ogni lista dentro un'altra è una chiamata in più, e le chiamate consumano lo stack. In una prova con Zig, in modalità debug e con 2 MB di stack, il parser senza limite cadeva dopo circa 2.500 parentesi aperte. In Zig, in Rust e in C uno stack esaurito non è un errore che si possa gestire: chiude l'intero programma. Per una libreria non è accettabile, perché un editor si chiuderebbe con il lavoro non salvato.

#segue[*Come.* Conta i livelli entrando e uscendo, e oltre un massimo dai un normale errore. 200 è un buon valore:]

- le fasi successive percorreranno l'albero allo stesso modo e useranno più stack per ogni livello, quindi serve margine;
- nessuno se ne accorgerà: nelle 25.000 righe di Lisp di `rsedit` la profondità massima è 18.

#segue[*In Zig*, all'inizio di `tree`:]

```zig
if (p.depth == max_depth) return p.fail(p.pos, "nested too deeply");
p.depth += 1;
defer p.depth -= 1; // (1)
```

#motivi[La funzione esce da molti punti, anche per un errore: `defer` riporta indietro il conto in tutti. Altrove si ottiene lo stesso con `finally`, oppure dividendo `tree` in due: quella esterna aumenta il conto, chiama quella interna, lo diminuisce e restituisce il risultato.]

*Attenzione.* Il conto va in `tree`, da cui passa tutto, e non in `list`. Altrimenti il prossimo passo aprirebbe un'altra strada: centomila apostrofi di fila.

#procedi[
  Scrivi la prova con 201 parentesi aperte e altrettante chiuse. In Zig 0.17 un testo ripetuto si costruisce così:

  ```zig
  const open: [201]u8 = @splat('(');
  const close: [201]u8 = @splat(')');
  try expect(&(open ++ close), "1:201 nested too deeply");
  ```

  Guardala fallire. Poi aggiungi al parser il campo `depth`, che parte da 0, e la costante `max_depth`, e metti il controllo in `tree`.
][
  Aggiungi le altre tre prove. La lista piatta serve a sapere se il conto torna indietro. Quella con 100.000 parentesi mettila in un blocco tutto suo, `test "stack"`.
]

#segue[*Verifica.*]

- Con 201 liste una dentro l'altra l'errore è `1:201 nested too deeply`.
- Con 200 vengono accettate.
- Una lista piatta di mille `a`, separati da uno spazio, viene accettata.
- Con 100.000 parentesi aperte l'errore è ancora `1:201 nested too deeply`, e il programma non cade.

#segue[Per vedere da che cosa ti protegge il limite, ferma `--watch`, togli per un momento il controllo e lancia solo l'ultima:]

```sh
zig test src/parser.zig --test-filter stack 2>&1 | head -3
```

Al posto dell'errore esce `Segmentation fault`. Senza `head` vedresti anche le trentamila righe che seguono.

#intoppi(
  [La lista piatta dà `1:400 nested too deeply`], [Il conto non torna indietro: manca la riga con `defer`.],
  [201 liste vengono accettate], [Il confronto è `>` invece di `==`.],
)

== L'apostrofo e i caratteri riservati <apostrofo>

*Perché.* `'x` è un modo breve di scrivere `(quote x)`, che significa «questo è un dato, non calcolarlo». Se il parser lo espande subito, tutte le fasi successive conoscono una forma sola.

I caratteri riservati sono la decisione presa nel @grammatica: un errore oggi ti lascia mano libera domani.

*Come.* Dopo un apostrofo salta gli spazi, leggi un albero e mettilo in una lista di due elementi. Se dopo l'apostrofo il testo finisce, o c'è `)`, l'errore è sull'apostrofo: è lui che non ha nulla da citare.

#segue[*In Zig:*]

```zig
const pair = try p.arena.alloc(Tree, 2); // (1)
pair[0] = .{ .at = at, .is = .{ .name = "quote" } }; // (2)
```

#motivi[Gli elementi sono sempre due, quindi non serve una fila che cresce.][Nel testo la parola `quote` non c'è, ma una posizione serve lo stesso: quella dell'apostrofo.]

#procedi[
  In `tree` dai all'apostrofo il suo caso. Scrivi `quote`: ricorda la posizione, supera l'apostrofo, salta gli spazi e leggi un albero con `tree`. Nella coppia va prima il nome `quote`, poi l'albero.
][
  Aggiungi l'errore, per i due casi in cui non c'è nulla da citare: il testo è finito, oppure c'è `)`. Controllali dopo aver saltato gli spazi e prima di chiamare `tree`.
][
  Nell'elenco dei caratteri non ancora supportati restano solo quelli riservati. Cambia il messaggio in `this character is reserved`.
]

#segue[*Verifica.*]

#prove(punti: true, ```
1 => 'x => (quote x)
1 => ' x => (quote x)
1 => ''x => (quote (quote x))
1 => '(a 'b) => (quote (a (quote b)))
2 => ' => 1:1 nothing to quote
2 => (a ') => 1:4 nothing to quote
3 => (a [1]) => 1:4 this character is reserved
```)

Con 100.000 apostrofi l'errore deve essere `1:201 nested too deeply`.

#intoppi(
  [`index out of bounds` con `'` da solo], [Leggi il carattere seguente senza sapere se c'è.],
  [`(a ')` dà `1:5 there is no ( for this )`], [Controlli la fine del testo, ma non la `)`.],
  [`Segmentation fault` con 100.000 apostrofi], [Il conto dei livelli è in `list` invece che in `tree`.],
)

== Testi a caso <caso>

*Perché.* Le tabelle provano i casi a cui hai pensato. I guasti stanno negli altri.

#segue[*Come.* Componi testi a caso. Il risultato giusto non lo conosci, ma tre proprietà devono valere sempre:]

+ Il parser termina, con degli alberi o con un errore. Non cade e non resta bloccato.
+ La posizione di ogni errore cade dentro il testo.
+ Se il testo è accettato, riscrivilo, rileggilo e riscrivilo ancora: i due testi scritti devono essere uguali.

Non usare byte qualsiasi: verrebbero quasi solo nomi. Scegli tra pezzi che, messi vicini, creano problemi: `( ) ' " \ ; . - 0 9 e x è`, uno spazio e un a capo.

Quando una proprietà non vale, stampa il testo che l'ha violata. Senza, non avresti nulla da studiare.

#segue[*In Zig:*]

```zig
var random: std.Random.DefaultPrng = .init(1); // (1)
// ...
for (0..100_000) |_| {
    _ = arena.reset(.retain_capacity); // (2)
    var text: std.ArrayList(u8) = .empty;
    // ... per 12 volte, scegli un pezzo e aggiungilo al testo:
    const i = random.random().uintLessThan(usize, pieces.len);
    // ... finito il testo:
    errdefer std.debug.print("text: {s}\n", .{text.items}); // (3)
    // ... controlla le tre proprietà
}
```

#motivi[Il numero di partenza è fisso, così la sequenza è sempre la stessa. Se una prova fallisce, fallirà di nuovo finché non la correggi.][L'arena si svuota a ogni giro senza restituire la memoria al sistema: è ciò che rende veloci centomila giri.][Viene eseguito solo se da qui in poi il giro termina con un errore, cioè quando una proprietà non vale.]

I pezzi sono un elenco di testi, `[_][]const u8{ "(", ")", … }`. Per aggiungerne uno a `text` c'è `appendSlice`.

#procedi[
  Componi venti testi, ciascuno di dodici pezzi, e stampali senza leggerli. Devono sembrare programmi rotti, con parentesi, virgolette e punti e virgola sparsi.
][
  Falli leggere a `reread`. `error.Syntax` è un esito normale, e si passa al testo successivo. Se il ciclo arriva in fondo vale la prima proprietà.
][
  Quando c'è un errore di sintassi, controlla che la sua posizione sia minore della lunghezza del testo. È la seconda proprietà.
][
  Quando il testo è accettato, fai rileggere quello riscritto e confronta. È la terza, e qui un errore di sintassi non è più ammesso.
][
  Passa da venti testi a centomila, e conta quelli accettati.
][
  Controlla che la prova sappia trovare un guasto. In `format`, scrivi le virgolette senza la barra davanti: la prova deve fallire e stampare un testo che contiene `\"`. Fallirà anche qualche riga delle tabelle, ed è giusto. Poi rimetti a posto.
]

*Verifica.* Centomila testi senza fallimenti, in meno di un secondo. Nella mia prova il parser ne accetta circa 18 su 100. Se da te sono quasi zero, la terza proprietà non viene provata davvero.

Quando trovi un guasto, aggiungi quel testo alla tabella del passo a cui appartiene: non tornerà di nascosto.

*Che cosa non trova.* Se in `endsWord` dimentichi `;`, questa prova passa lo stesso, perché il parser sbaglia allo stesso modo la prima e la seconda volta. I testi a caso si aggiungono alle tabelle, non le sostituiscono.

#intoppi(
  [Il parser cade e nessun testo viene stampato], [`errdefer` non viene eseguito se il programma cade. Stampa ogni testo prima di leggerlo: l'ultimo è quello che cerchi.],
  [Un testo è accettato, ma la rilettura dà un errore], [`format` ha scritto qualcosa che il parser non sa leggere. Prova quel testo da solo, con `expect`.],
)

== Un programma che legge un file <programma>

*Perché.* È il primo risultato che si vede. Ed è un esame per l'interfaccia del parser: a un programma esterno devono bastare `next`, `problem` e `place`. Se gli serve altro, manca qualcosa.

*Come.* Leggi il file indicato sulla riga di comando e stampa un albero per riga. Se c'è un errore, stampa `file:riga:colonna: messaggio`, una forma che molti editor e terminali sanno trasformare in un collegamento.

Gli alberi vanno sull'uscita normale, il messaggio su quella degli errori. Così chi salva gli alberi in un file non ci trova in mezzo altro.

#segue[*In Zig*, per leggere e per scrivere:]

```zig
pub fn main(init: std.process.Init) !u8 { // (1)
    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    // ... controlla che ci sia un argomento
    const dir = std.Io.Dir.cwd();
    const text = try dir.readFileAlloc(init.io, args[1], arena, .unlimited); // (2)

    var buffer: [4096]u8 = undefined;
    var out = std.Io.File.stdout().writerStreaming(init.io, &buffer); // (3)
    // ... scrivi con out.interface.print, e alla fine:
    try out.interface.flush(); // (4)
    return 0;
}
```

#motivi[Il valore restituito dice com'è andata: 0 se il testo è giusto, 1 se ha un errore. Così se ne accorge anche uno script.][Il testo finisce nella stessa arena degli alberi. I nomi ne sono pezzi, quindi deve vivere quanto loro.][Ogni scrittura ha un costo. Il buffer raccoglie il testo e lo consegna a blocchi.][Ciò che è rimasto nel buffer va consegnato, altrimenti si perde.]

#segue[Per scorrere gli alberi, dopo aver creato il parser `p`:]

```zig
while (p.next()) |found| { // (1)
    const tree = found orelse break; // (2)
    try out.interface.print("{f}\n", .{tree});
} else |err| { // (3)
    if (err != error.Syntax) return err;
    // ... consegna gli alberi già scritti, stampa l'errore e restituisci 1
}
```

#motivi[Il ciclo continua finché `next` non dà un errore.][`null` vuol dire che il testo è finito: si esce senza passare da `else`.][Qui si arriva solo con un errore. I dettagli sono in `p.problem`.]

#segue[Nel file di build:]

```zig
const parse = b.addExecutable(.{ .name = "parse", .root_module = b.createModule(.{
    .root_source_file = b.path("src/main.zig"),
    .target = target,
    .optimize = optimize,
}) });
const run = b.addRunArtifact(parse);
run.addPassthruArgs(); // (1)
b.step("parse", "Show the trees of a file").dependOn(&run.step);
```

#motivi[Passa al programma ciò che scrivi dopo `--` sulla riga di comando.]

#procedi[
  Scrivi un `src/main.zig` che legge il file e ne stampa il testo così com'è, e aggiungi il comando al file di build. Se il testo esce identico, lettura e scrittura funzionano.
][
  Al posto del testo stampa gli alberi. Per gli errori basta, per ora, `else |err| return err;`.
][
  Al posto di `return err` stampa l'errore. Consegna con `flush` gli alberi già scritti, ricava riga e colonna con `place`, scrivi il messaggio con `std.debug.print`, che usa l'uscita degli errori, e restituisci 1.
]

#segue[*Verifica.* Con il file del @grammatica:]

```sh
zig build parse -- esempi/prova.lsp
```

#segue[deve uscire:]

```
(fn half ((x f64)) f64 "Half of x." (/ x 2.0))
(half -5.0)
```

#segue[Ora togli l'ultima parentesi della funzione. Il messaggio deve essere questo:]

```
esempi/prova.lsp:2:1: this ( is never closed
```

Dopo, Zig aggiunge qualche riga di suo per dire che il programma è terminato con 1. È normale.

#intoppi(
  [Non esce nulla], [Alla fine manca `flush`: il testo è rimasto nel buffer.],
  [Esce l'errore, ma non gli alberi che lo precedono], [Manca `flush` prima di stampare l'errore.],
  [`error: FileNotFound`], [Il percorso parte dalla cartella in cui lanci il comando.],
)

// ------------------------------------------------------------------- Finale

#heading(numbering: none)[Prima di andare avanti]

#segue[Il parser è pronto quando:]

- `zig build test` passa, anche con `-Doptimize=fast`, che la prima volta impiega una ventina di secondi;
- ogni nodo ha la sua posizione, compresi quelli creati da un apostrofo;
- il parser non stampa nulla e non usa variabili globali;
- ogni lettura di un carattere è preceduta dal controllo che il testo non sia finito.

*Che cosa accetta, ed è giusto così:* `(if)`, `(+ 1 "a")`, `(3 x)`, il nome di una funzione che non esiste. Sono alberi ben formati. Il loro significato non è affare del parser.

#heading(level: 2, numbering: none)[Quando vorrai aggiungere una forma]

#segue[Un giorno potresti volere `[1 2 3]` per gli array, o un modo per scrivere i caratteri. L'ordine è sempre lo stesso:]

+ Scrivi la regola nella grammatica.
+ Decidi i casi dubbi: che cosa succede se non viene chiusa, e in quale punto va segnalato.
+ Scrivi le prove: almeno un testo giusto, e uno per ogni errore.
+ Scrivi la funzione che la legge, rispettando la convenzione sul cursore.
+ Dalle il suo caso in `tree`. Se comincia con un carattere nuovo, aggiungilo anche a `endsWord`.
+ Se l'albero ha una forma in più, il compilatore ti porterà da solo in `format`.
+ Aggiungi i suoi caratteri ai pezzi della prova con testi a caso.

#heading(level: 2, numbering: none)[La fase successiva]

È il controllo dei tipi: riceverà questi alberi, troverà a che cosa si riferisce ogni nome e darà un tipo a ogni espressione. Le posizioni che hai conservato le serviranno per dire dove ha trovato un errore.
