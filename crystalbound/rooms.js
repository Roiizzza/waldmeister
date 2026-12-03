/* 100-Level-Kampagne in 10 Themen-Kapiteln (je 9 Rätsel-Level + 1 Kapitel-Boss).
   Alle 100 Level sind deterministisch definiert und werden per BFS-Solver / Boss-Simulator verifiziert.
   Legende:
   # Wand   F Wandfackel   X Riss-Wand (sprengbar)   . Boden   I Eis   ~ Wasser   = Brücke   P Druckplatte
   G Tor    D Tür (Schlüssel)   B Steinblock   k Schlüssel   M Bombe   w Schwert   c Ziel-Kristall
   j Edelstein   R Kapitel-Relikt   m Steintafel   x brüchiger Boden   r/b rote/blaue Barriere   t Schalter
   1 2 3 4 Element-Farbschalter   ^ v < > Lichtsender   / \ Spiegel   * Empfänger
   p q u Runen-Teleporter   n s a d Einbahn-Pfeile (hoch/runter/links/rechts)   e E Wächter */
(function (G) {
  const CHAPTERS = [
    { id: 1,  name: 'Vorhalle & Eis',       icon: '❄️', theme: 'ice',     color: '#67e8f9', tag: 'Blöcke & Eis',      bossName: 'Eis-Golem' },
    { id: 2,  name: 'Versunkene Kammern',   icon: '🌊', theme: 'water',   color: '#38bdf8', tag: 'Wasserbrücken',     bossName: 'Tiefenwächter' },
    { id: 3,  name: 'Hallen der Elemente',  icon: '🎨', theme: 'color',   color: '#a78bfa', tag: 'Farben & Ruinen',   bossName: 'Prisma-Hüter' },
    { id: 4,  name: 'Barrieren-Labyrinth',  icon: '⚡', theme: 'barrier', color: '#818cf8', tag: 'Rot/Blau-Schalter', bossName: 'Phasen-Ritter' },
    { id: 5,  name: 'Einbahn-Katakomben',   icon: '🧭', theme: 'wind',    color: '#34d399', tag: 'Einbahn-Pfeile',    bossName: 'Strom-Konstrukt' },
    { id: 6,  name: 'Spreng-Gewölbe',       icon: '💣', theme: 'lava',    color: '#fb923c', tag: 'Bomben & Risse',    bossName: 'Obsidian-Koloss' },
    { id: 7,  name: 'Lichtspiegel-Sanktum', icon: '✨', theme: 'shrine',  color: '#fbbf24', tag: 'Licht & Spiegel',   bossName: 'Spiegel-Archon' },
    { id: 8,  name: 'Runen-Portale',        icon: '🌀', theme: 'portal',  color: '#c084fc', tag: 'Teleporter',        bossName: 'Portal-Phantom' },
    { id: 9,  name: 'Meister-Kombikammern', icon: '🏛️', theme: 'vault',   color: '#f472b6', tag: 'Kombi-Rätsel',      bossName: 'Tempel-Souverän' },
    { id: 10, name: 'Kristall-Zitadelle',   icon: '💎', theme: 'citadel', color: '#22d3ee', tag: 'Großmeister',       bossName: 'Großer Kristallwächter' }
  ];

  // Hilfsfunktionen für deterministische Variation & Grid-Manipulation
  function rngOf(seed) {
    let a = (seed * 2654435761) >>> 0;
    return function () {
      a |= 0; a = (a + 0x6D2B79F5) | 0;
      let t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  function flipMapX(map) {
    const swap = { '<': '>', '>': '<', '/': '\\', '\\': '/', a: 'd', d: 'a' };
    return map.map(row => [...row].reverse().map(c => swap[c] || c).join(''));
  }

  function cloneGrid(map) {
    return map.map(r => [...r]);
  }
  function gridToMap(g) {
    return g.map(r => r.join(''));
  }

  // Basis-Templates (alle 11×15, präzise von Hand gebaut und kombinierbar)
  // --- Handgebaute Kern-Rätsel & Varianten-Grundlagen ---

  // 1) Block- & Druckplatten-Templates
  const TPL_BLOCKS = [
    // B0: Vorhalle Klassiker (2 Blöcke, Schwert, Wächter)
    {
      spawn: { x: 5, y: 13 }, startSword: false, par: 42,
      hints: [
        'Sammle unten links das Schwert ein, falls dir der Wächter den Weg versperrt.',
        'Schiebe beide Steinblöcke links und rechts um die Pfeiler herum auf die gelben Druckplatten.',
        'Sobald beide Platten gedrückt sind, öffnet sich oben das Gitter zum Kristall.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####G#####',
        '#.........#',
        '#.........#',
        '#.........#',
        '#.P.....P.#',
        '#.........#',
        '#..##.##..#',
        '#...B.B...#',
        '#....e....#',
        '#.#.....#.#',
        '#.........#',
        '#.w.......#',
        '##F#####F##'
      ]
    },
    // B1: Schlüssel & Pfeiler-Kammer
    {
      spawn: { x: 5, y: 13 }, par: 36,
      hints: [
        'Schiebe den Steinblock um die Mittelsäulen auf die Druckplatte oben links.',
        'Sammle dann den Schlüssel in der kleinen Kammer ein und öffne oben die Tür.',
        'Achte darauf, den Block nicht an die Außenwand zu schieben!'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####D#####',
        '#.k.#.....#',
        '#...G.....#',
        '#...#.....#',
        '#####.....#',
        '#.....P...#',
        '#..#......#',
        '#....B....#',
        '#.....#...#',
        '#.........#',
        '#.#.....#.#',
        '#.........#',
        '##F#####F##'
      ]
    },
    // B2: Steinlabyrinth (3 Blöcke auf 3 Platten)
    {
      spawn: { x: 5, y: 13 }, par: 50,
      hints: [
        'Alle drei Druckplatten müssen belegt werden, um das Gitter oben zu öffnen.',
        'Schiebe zuerst den linken Block hoch auf die linke Platte und den rechten Block auf die rechte Platte.',
        'Der mittlere Block wird durch die Mittelgasse geradeaus bis zur oberen Platte geschoben.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####G#####',
        '#.........#',
        '#..P.P.P..#',
        '#...#.#...#',
        '#.........#',
        '#.#.....#.#',
        '#..B.B.B..#',
        '#.........#',
        '#...#.#...#',
        '#.........#',
        '#.#.....#.#',
        '#.........#',
        '##F#####F##'
      ]
    },
    // B3: Kreuzgang mit Schlüssel + 2 Blöcken
    {
      spawn: { x: 2, y: 13 }, par: 46,
      hints: [
        'Schiebe den unteren Block auf die rechte Platte und den oberen auf die linke Platte.',
        'Mit geöffnetem Tor holst du dir rechts oben den Schlüssel für die Kristall-Tür.',
        'Schlage den Wächter per Tippen/Aktion aus dem Weg, wenn er stört.'
      ],
      map: [
        '##F#####F##',
        '#.c.#...k.#',
        '#.#.#####G#',
        '#D#.......#',
        '#...P.....#',
        '#...#.....#',
        '#..B......#',
        '#....e....#',
        '#......B..#',
        '#.....#...#',
        '#.....P...#',
        '#.........#',
        '#..#...#..#',
        '#.........#',
        '##F#####F##'
      ]
    }
  ];

  // 2) Eis-Rätsel Templates (alle deterministisch + per BFS prüfbar)
  const TPL_ICE = [
    // I0: Sanfter Eis-Einstieg
    {
      spawn: { x: 5, y: 13 }, par: 18,
      hints: [
        'Auf Eis rutschst du immer bis zum nächsten Hindernis.',
        'Nutze die kleinen Steinpfeiler mitten auf der Eisfläche als Stopper.',
        'Rutsche zuerst nach oben, dann links, hoch, rechts und hoch zum Kristall!'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '####.I.####',
        '#IIII#IIII#',
        '#IIIIIIIII#',
        '#I#IIIIIII#',
        '#IIIIII#II#',
        '#IIIIIIIII#',
        '#II#IIIIII#',
        '#IIIIIII#I#',
        '#IIIIIIIII#',
        '#IIII#IIII#',
        '#IIIIIIIII#',
        '#....I....#',
        '##F#####F##'
      ]
    },
    // I1: Klassische Eishalle zum Ziel
    {
      spawn: { x: 5, y: 13 }, par: 24,
      hints: [
        'Rutsche von unten gezielt über die Eisfläche und nutze die Mauervorsprünge als Bremsen.',
        'Starte nach oben, dann nach rechts, oben, links und wieder nach oben.',
        'Das kleine Steinfeld oben dient als sichere Zwischenstation vor dem Kristall.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#IIIIIIIII#',
        '##III.II#I#',
        '#I#IIIIIII#',
        '#I#IIIIIII#',
        '#IIIIIIII##',
        '#IIIIIIIII#',
        '#I#IIII#II#',
        '#IIIII#II##',
        '#III###III#',
        '#II#IIIIII#',
        '##III#IIII#',
        '#IIII.IIII#',
        '##F#####F##'
      ]
    },
    // I2: Eis + Block auf Platte (Frost-Gewölbe)
    {
      spawn: { x: 5, y: 13 }, par: 30,
      hints: [
        'Auch Steinblöcke rutschen auf Eis bis zum nächsten Hindernis!',
        'Schiebe den Block zuerst nach links an den Pfeiler, dann nach oben direkt auf die Druckplatte links oben.',
        'Sobald das Gitter offen ist, gehst du in der Mitte nach oben zum Kristall.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####G#####',
        '#..P#.....#',
        '#..IIIII..#',
        '#.#IIIII#.#',
        '#.#IIIII#.#',
        '#.#IIIII#.#',
        '#.#IIIII#.#',
        '#.#.IBI.#.#',
        '#.........#',
        '#.........#',
        '#..#...#..#',
        '#.........#',
        '##F#####F##'
      ]
    },
    // I3: Gefrorener Schrein (2 Blöcke über Eis auf 2 Platten)
    {
      spawn: { x: 1, y: 7 }, par: 44,
      hints: [
        'Beide Steinblöcke müssen auf die gelben Druckplatten oben rechts gleiten.',
        'Schiebe zuerst den rechten Block nach oben auf die obere Platte.',
        'Lenke den linken Block über die Eisbahn gegen die Steinpfeiler nach oben rechts.'
      ],
      map: [
        '##F#####F##',
        '#.#I#II#I##',
        '#.I#IIIIIP#',
        '#.####IIIP#',
        '#.IIIIII#I#',
        '#.I#IIIIII#',
        '#.#II#I#II#',
        '#..##I#I#B#',
        '#.#III#III#',
        '#.I#IIII#I#',
        '#.IBIIIIII#',
        '#.I##IIIII#',
        '#.III#IIII#',
        '#.......Gc#',
        '##F#####F##'
      ]
    },
    // I4: Eis-Schlüssel-Kammer
    {
      spawn: { x: 5, y: 13 }, par: 24,
      hints: [
        'Hole zuerst den Schlüssel links auf der Eisfläche, bevor du zur Nordtür rutschst.',
        'Nutze die kleinen Steinpfeiler, um dich gezielt zur Mitte und nach links zu lenken.',
        'Nach dem Schlüssel führt dich die obere Eisbahn direkt vor die verschlossene Tür.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####D#####',
        '#IIII.IIII#',
        '#I#IIIII#I#',
        '#IkIIIIIII#',
        '#.#II#IIII#',
        '#IIIIII#II#',
        '#IIIIIIIII#',
        '#I#II#IIII#',
        '#IIIIIIIII#',
        '#IIIIIII#I#',
        '#II#IIIIII#',
        '#....I....#',
        '##F#####F##'
      ]
    }
  ];

  // 3) Wasserbrücken-Templates (Kapitel 2)
  const TPL_WATER = [
    // W0: Klassische Wasserkammer (2 Blöcke ins Wasser -> Brücke -> Kristall)
    {
      spawn: { x: 1, y: 7 }, par: 42,
      hints: [
        'Steinblöcke versinken im Wasser und bilden begehbare Steinbrücken.',
        'Schiebe zwei Blöcke nacheinander in Spalte 6 von unten nach oben in die beiden Wasserfelder.',
        'Überquere die fertige Brücke zum Kristall im Norden.'
      ],
      map: [
        '##F#####F##',
        '#....c....#',
        '#.........#',
        '#.........#',
        '#####~#####',
        '#####~#####',
        '#.........#',
        '#.........#',
        '#.#.....#.#',
        '#.B.......#',
        '#.......B.#',
        '#...#.#...#',
        '#..B......#',
        '#.........#',
        '##F#####F##'
      ]
    },
    // W1: Doppelter Kanal mit Schlüssel
    {
      spawn: { x: 5, y: 13 }, par: 48,
      hints: [
        'Baue zuerst mit einem Block eine Brücke über den unteren Kanal in der Mitte.',
        'Nutze die beiden oberen Blöcke, um den linken oder rechten Zugang zum Schlüssel und Kristall zu öffnen.',
        'Der Schlüssel links oben öffnet die Tür zum Kristall rechts oben.'
      ],
      map: [
        '##F#####F##',
        '#.k.#.#.c.#',
        '#...#.#D#.#',
        '#.........#',
        '##~#####~##',
        '#.........#',
        '#..B...B..#',
        '#.........#',
        '#####~#####',
        '#.........#',
        '#....B....#',
        '#..#...#..#',
        '#.........#',
        '#.........#',
        '##F#####F##'
      ]
    },
    // W2: Eisbrücke (Blöcke übers Eis ins Wasser gleiten lassen!)
    {
      spawn: { x: 1, y: 13 }, par: 50,
      hints: [
        'Gehe links am Rand hoch in die Eishalle.',
        'Lasse den oberen Block nach rechts, unten, links gegen den Mittelpfeiler und dann nach Süden ins Wasser gleiten.',
        'Den zweiten Block lenkst du links herunter, nach rechts zur Mitte und über die erste Brücke ins zweite Wasserfeld.'
      ],
      map: [
        '##F#####F##',
        '#.........#',
        '#.IIIIIII.#',
        '#.IBIIIII##',
        '#.IIIIIII.#',
        '#.#IIIIBI.#',
        '#.IIIIIII.#',
        '#.II#IIII.#',
        '#.IIII#I#.#',
        '#..#II.II.#',
        '#.###~#####',
        '#.###~#####',
        '#...#.....#',
        '#...#.#.c.#',
        '##F#####F##'
      ]
    },
    // W3: Insel-Schleuse (Wasserbrücke + Druckplatte)
    {
      spawn: { x: 5, y: 13 }, par: 46,
      hints: [
        'Du hast 3 Blöcke: Zwei werden zur Brücke über den Graben, der dritte gehört auf die Druckplatte!',
        'Schiebe erst einen Block ins mittlere Wasserfeld, um auf die obere Insel zu gelangen.',
        'Bringe dann den verbleibenden Block auf die Druckplatte oben links, um das Kristall-Tor zu öffnen.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####G#####',
        '#..P......#',
        '#.........#',
        '#.....B...#',
        '#####~#####',
        '#.........#',
        '#...B.B...#',
        '#..#...#..#',
        '#.........#',
        '#.#.....#.#',
        '#.........#',
        '#.........#',
        '##F#####F##'
      ]
    }
  ];

  // 4) Farben & Brüchiger Boden (Kapitel 3)
  const TPL_COLOR_RUIN = [
    // C0: Halle der Farben (Steintafel-Rätsel!)
    {
      spawn: { x: 5, y: 13 }, par: 32,
      order: [3, 4, 2, 1],
      text: 'Steintafel: „Gras beginnt. Sonne folgt direkt vor Feuer. Himmel schließt den Kreis.“',
      hints: [
        'Lies zuerst die Steintafel (Tippen/A): 1=Blau(Himmel), 2=Rot(Feuer), 3=Grün(Gras), 4=Gelb(Sonne).',
        'Gras (Grün) startet, danach kommt Sonne (Gelb), dann Feuer (Rot) und zuletzt Himmel (Blau).',
        'Reihenfolge: Grün (3) → Gelb (4) → Rot (2) → Blau (1).'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####G#####',
        '#1.#2.#3#4#',
        '#.........#',
        '#..#...#..#',
        '#....e....#',
        '#.........#',
        '#.#.....#.#',
        '#....m....#',
        '#.........#',
        '#..#...#..#',
        '#.........#',
        '#.........#',
        '##F#####F##'
      ]
    },
    // C1: Brüchiger Boden (4 Edelsteine)
    {
      spawn: { x: 1, y: 7 }, par: 28,
      hints: [
        'Jedes rissige Feld bricht weg, sobald du es verlässt. Sammle alle 4 Edelsteine!',
        'Hole dir zuerst den Edelstein oben links, bevor du in die Mitte gehst.',
        'Plane deinen Rückweg so, dass du rechts am offenen Tor ankommst.'
      ],
      map: [
        '##F#####F##',
        '###########',
        '###########',
        '##xxxj#####',
        '##xxxx#x###',
        '##xx#######',
        '##xxx#x####',
        '#.xjxxxxxGc',
        '##x##xx#x##',
        '###x#xj#x##',
        '##xxxxx####',
        '##xx#xx####',
        '###########',
        '###########',
        '##F#####F##'
      ]
    },
    // C2: Wächter-Gewölbe (Brüchig + Edelsteine + Wächter)
    {
      spawn: { x: 9, y: 7 }, par: 38,
      hints: [
        'Sammle alle 4 Edelsteine auf dem brüchigen Boden ein, um das Gitter oben rechts zu öffnen.',
        'Schlage den Wächter in der Mitte mit deinem Schwert.',
        'Kehre über den unteren oder oberen Steg auf den rechten Steinboden zurück.'
      ],
      map: [
        '##F#####F##',
        '######..c.#',
        '##jxx#....#',
        '##x#x###G##',
        '##x#xxx#..#',
        '##xx##x#..#',
        '##j#..x#..#',
        '##x#e.x...#',
        '##x#..x#..#',
        '##xx##x#..#',
        '##x#xxx#..#',
        '##jxx#xj..#',
        '###########',
        '###########',
        '##F#####F##'
      ]
    },
    // C3: Zweite Farbenhalle (anderes Steintafel-Rätsel!)
    {
      spawn: { x: 5, y: 13 }, par: 34,
      order: [4, 1, 3, 2],
      text: 'Steintafel: „Sonne erwacht zuerst, dann Himmel. Feuer endet nach dem Gras.“',
      hints: [
        'Lies die Steintafel in der Mitte für die neue Element-Reihenfolge.',
        'Sonne (4) beginnt, Himmel (1) folgt, danach Gras (3) und zuletzt Feuer (2).',
        'Reihenfolge: Gelb (4) → Blau (1) → Grün (3) → Rot (2).'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####G#####',
        '#.........#',
        '#1..#.#..2#',
        '#.........#',
        '#...#m#...#',
        '#....e....#',
        '#.........#',
        '#3..#.#..4#',
        '#.........#',
        '#.#.....#.#',
        '#.........#',
        '#.........#',
        '##F#####F##'
      ]
    },
    // C4: Schlangenpfad aus brüchigem Boden (4 Edelsteine)
    {
      spawn: { x: 5, y: 13 }, par: 30,
      hints: [
        'Folge dem brüchigen Pfad von unten nach oben, ohne dir den Rückweg abzuschneiden.',
        'Sammle zuerst die beiden Edelsteine links und rechts, bevor du über die Mitte aufsteigst.',
        'Alle 4 Edelsteine öffnen das Gitter zum Kristall.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####G#####',
        '###xx.xx###',
        '###x#.#x###',
        '##xj#.#jx##',
        '##x##.##x##',
        '##x##.##x##',
        '##xx...xx##',
        '##j#xxx#j##',
        '##x##.##x##',
        '##xxx.xxx##',
        '####...####',
        '####...####',
        '##F#####F##'
      ]
    }
  ];

  // 5) Barrieren-Templates (Kapitel 4)
  const TPL_BARRIER = [
    // R0: Klassisches Barrieren-Labyrinth
    {
      spawn: { x: 5, y: 1 }, par: 38,
      hints: [
        'Rote und blaue Barrieren wechseln am Kristallschalter (Tippen/A).',
        'Gehe zuerst oben links durch die blauen Felder zum West-Schalter und schalte auf Rot um.',
        'Quere die Mitte nach Osten zum Ost-Schalter, schalte auf Blau und geh nach Süden zum Kristall.'
      ],
      map: [
        '##F#####F##',
        '#...b.r...#',
        '#.#######.#',
        '#.b.#.#.r.#',
        '#...#.#...#',
        '#..t###t..#',
        '#.r.#.#br.#',
        '#...r.r...#',
        '#######b###',
        '#...r.....#',
        '#..t###t..#',
        '#.r#####.##',
        '#t.bb.....#',
        '#####b#c###',
        '##F#####F##'
      ]
    },
    // R1: Kristall-Weiche (Barrieren + 2 Blöcke auf Platten!)
    {
      spawn: { x: 9, y: 7 }, par: 50,
      hints: [
        'Beide Steinblöcke müssen auf die linken Druckplatten, um das Gitter zum Kristall zu öffnen.',
        'Bei offenem Blau kommst du unten durch und schiebst den unteren Block auf die untere Platte.',
        'Wechsle dann oben rechts auf Rot, um den oberen Block durch die roten Barrieren zu schieben!'
      ],
      map: [
        '##F#####F##',
        '#....r....#',
        '#.P..r.B..#',
        '#....r..t.#',
        '###r###b###',
        '#....t....#',
        '#.........#',
        '#cG.......#',
        '#.........#',
        '#....t....#',
        '###b###r###',
        '#....b..t.#',
        '#.P..b.B..#',
        '#....b....#',
        '##F#####F##'
      ]
    },
    // R2: Schalt-Schleuse mit Schlüssel
    {
      spawn: { x: 5, y: 13 }, par: 34,
      hints: [
        'Hol dir zuerst links den Schlüssel durch die blauen Durchgänge.',
        'Betätige den Schalter in der Mitte, um die roten Barrieren rechts zu öffnen.',
        'Mit dem Schlüssel öffnest du oben die Tür zum Kristall.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####D#####',
        '#..r...r..#',
        '###r###r###',
        '#.k.#.....#',
        '#...#.#t..#',
        '##b#####r##',
        '#...t.....#',
        '#.#.....#.#',
        '###b###b###',
        '#.........#',
        '#.#.....#.#',
        '#.........#',
        '##F#####F##'
      ]
    }
  ];

  // 6) NEU: Einbahn-Pfeilfelder Templates (Kapitel 5 — n=hoch, s=runter, a=links, d=rechts)
  const TPL_ARROW = [
    // A0: Einführung Einbahn-Katakomben
    {
      spawn: { x: 5, y: 13 }, par: 24,
      hints: [
        'Pfeilfelder (▲▼◀▶) tragen dich automatisch in ihre Richtung und sperren den Gegenweg!',
        'Nimm rechts den Aufwärts-Strom, um an den Schlüssel oben rechts zu gelangen.',
        'Nutze danach den Links-Strom über die Mitte zur verschlossenen Kristall-Tür.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####D#####',
        '#...#.#...#',
        '#.aaa.aaa.#',
        '#.#.#.#.#.#',
        '#s#.#.#n#k#',
        '#s#.#.#n#.#',
        '#s#...#n#.#',
        '#.ddd.ddd.#',
        '#.#.....#.#',
        '#.........#',
        '#..#...#..#',
        '#.........#',
        '##F#####F##'
      ]
    },
    // A1: Förderband-Blöcke (Blöcke gleiten über Pfeilfelder auf Druckplatten!)
    {
      spawn: { x: 5, y: 13 }, par: 34,
      hints: [
        'Steinblöcke werden von Einbahn-Pfeilen ebenfalls weitergeschoben!',
        'Schiebe den linken Block auf den Aufwärts-Pfeil — er gleitet automatisch bis zur Druckplatte!',
        'Mache dasselbe auf der rechten Seite, um das Kristall-Tor zu öffnen.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####G#####',
        '#.P.....P.#',
        '#.n.....n.#',
        '#.n.###.n.#',
        '#.n.#.#.n.#',
        '#.n.....n.#',
        '#.B.....B.#',
        '#.........#',
        '#...ddd...#',
        '#..#...#..#',
        '#.........#',
        '#.........#',
        '##F#####F##'
      ]
    },
    // A2: Einbahn-Schleife mit 4 Edelsteinen
    {
      spawn: { x: 5, y: 13 }, par: 32,
      hints: [
        'Sammle alle 4 Edelsteine im Einbahn-Labyrinth ein, um das Gitter zu öffnen.',
        'Folge erst der äußeren Schleife im Uhrzeigersinn, um keinen Edelstein zu verpassen.',
        'Über den Aufwärts-Pfeil in der Mitte erreichst du schließlich das geöffnete Tor.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####G#####',
        '#.j.d.d.j.#',
        '#.n.#n#.s.#',
        '#.n.#n#.s.#',
        '#.n.#n#.s.#',
        '#.n.#n#.s.#',
        '#.n.#n#.s.#',
        '#.j.a.a.j.#',
        '#.#..n..#.#',
        '#.........#',
        '#..#...#..#',
        '#.........#',
        '##F#####F##'
      ]
    },
    // A3: Einbahn-Brücke über Wasser (Block per Pfeil ins Wasser!)
    {
      spawn: { x: 5, y: 13 }, par: 36,
      hints: [
        'Schiebe beide Steinblöcke von links bzw. rechts auf die Pfeile zur Mitte.',
        'Die Aufwärts-Pfeile in der Mitte tragen die Blöcke direkt ins Wasser — fertig ist die Brücke!',
        'Folge anschließend selbst den Aufwärts-Pfeilen über deine neue Brücke zum Kristall.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#.........#',
        '#####~#####',
        '#####~#####',
        '#####n#####',
        '#####n#####',
        '#..B.n.B..#',
        '#.dd.n.aa.#',
        '#.........#',
        '#.#.....#.#',
        '#.........#',
        '#..#...#..#',
        '#.........#',
        '##F#####F##'
      ]
    }
  ];

  // 7) NEU: Bomben & Riss-Wände Templates (Kapitel 6 — M=Bombe, X=Riss-Wand)
  const TPL_BOMB = [
    // M0: Spreng-Einstieg (Bombe sammeln, richtige Riss-Wand sprengen!)
    {
      spawn: { x: 5, y: 13 }, par: 26,
      hints: [
        'Sammle die funkelnde Bombe (💣) ein und stelle dich neben eine Riss-Wand.',
        'Tippe auf die Riss-Wand (oder drücke Aktion/Leertaste), um sie aufzusprengen!',
        'Sprengst du zuerst den Zugang zum Schlüssel links, erreichst du danach den Kristall oben.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####D#####',
        '#.........#',
        '#####X#####',
        '#.........#',
        '#.k.#.#.M.#',
        '#.#X#.#.#.#',
        '#.........#',
        '#..#...#..#',
        '#....M....#',
        '#.#.....#.#',
        '#.........#',
        '#.........#',
        '##F#####F##'
      ]
    },
    // M1: Spreng-Schacht mit Druckplatte
    {
      spawn: { x: 5, y: 13 }, par: 34,
      hints: [
        'Du hast 2 Bomben: Eine befreit den Steinblock links, die zweite sprengt den Weg zur Druckplatte rechts!',
        'Hebe zuerst die Bombe unten auf und sprenge die Riss-Wand vor dem Steinblock.',
        'Hol dir dann die zweite Bombe in der Blockkammer und öffne den Weg zur Druckplatte.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####G#####',
        '#.........#',
        '#..#...#P.#',
        '#..#...#X##',
        '#.B#......#',
        '#.MX......#',
        '####......#',
        '#.........#',
        '#....M....#',
        '#.#.....#.#',
        '#.........#',
        '#.........#',
        '##F#####F##'
      ]
    },
    // M2: Licht-Durchbruch (Riss-Wand blockiert den Lichtstrahl!)
    {
      spawn: { x: 5, y: 13 }, par: 28,
      hints: [
        'Der goldene Lichtstrahl links prallt an einer Riss-Wand ab!',
        'Sammle die Bombe ein und sprenge die Riss-Wand mitten im Strahlweg.',
        'Drehe anschließend den Spiegel rechts (Tippen/A), damit das Licht nach oben in den Empfänger trifft!'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####G#####',
        '#......*..#',
        '#.........#',
        '#...###...#',
        '>..X...\\..#',
        '#...###...#',
        '#.........#',
        '#..#...#..#',
        '#.M.......#',
        '#.#.....#.#',
        '#.........#',
        '#.........#',
        '##F#####F##'
      ]
    },
    // M3: Schatz-Stollen (Bombe Haushalten — 3 Bomben für 3 Edelsteine!)
    {
      spawn: { x: 5, y: 13 }, par: 36,
      hints: [
        'Sammle zuerst die Bomben ein und sprenge die Riss-Wand in der Mitte auf.',
        'Dahinter warten der erste Edelstein und weitere Bomben für die oberen beiden Schatzkammern.',
        'Alle 3 Edelsteine öffnen das Kristall-Tor oben.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####G#####',
        '#..j...j..#',
        '###X###X###',
        '#.........#',
        '#.#Mj.M.#.#',
        '#.#.###.#.#',
        '#....X....#',
        '#..#####..#',
        '#....M....#',
        '#.#.....#.#',
        '#.........#',
        '#.........#',
        '##F#####F##'
      ]
    }
  ];

  // 8) Lichtspiegel-Sanktum Templates (Kapitel 7)
  const TPL_MIRROR = [
    // L0: Vier-Spiegel-Sanktum
    {
      spawn: { x: 5, y: 13 }, par: 28,
      hints: [
        'Drehe die Kristallspiegel per Tippen/A, bis der goldene Strahl den Empfänger (*) trifft.',
        'Leite das Licht links nach oben, oben nach rechts, rechts hinunter und nach links in den Empfänger.',
        'Achte auf die Richtung jedes Spiegels (/ oder \\) — ein kurzer Tipp reicht.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####G#####',
        '#.........#',
        '#.\\...../.#',
        '#.........#',
        '#...###...#',
        '#.........#',
        '#...#.....#',
        '>.\\.#*..\\.#',
        '#.........#',
        '#.#.....#.#',
        '#.........#',
        '#.........#',
        '##F#####F##'
      ]
    },
    // L1: Doppel-Emitter & Doppel-Empfänger
    {
      spawn: { x: 5, y: 13 }, par: 34,
      hints: [
        'Beide Kristall-Empfänger (*) müssen gleichzeitig vom Licht getroffen werden!',
        'Schiebe den Steinblock aus dem rechten Lichtweg und drehe beide unteren Spiegel nach oben.',
        'Die oberen Spiegel lenken beide Strahlen nach innen in die beiden Empfänger!'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####G#####',
        '#.........#',
        '#.\\.*#*.\\.#',
        '#..#...#..#',
        '#...#.#...#',
        '>.\\B..../.<',
        '#...#.#...#',
        '#.#.....#.#',
        '#.........#',
        '#..#...#..#',
        '#.........#',
        '#.........#',
        '##F#####F##'
      ]
    },
    // L2: Spiegel & Barriere
    {
      spawn: { x: 5, y: 13 }, par: 32,
      hints: [
        'Geschlossene rote Barrieren blockieren auch Lichtstrahlen!',
        'Betätige den Kristallschalter in der Mitte, um die rote Barriere im oberen Strahlweg zu öffnen.',
        'Richte dann beide Spiegel so aus, dass der Strahl den Empfänger oben rechts trifft.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####G#####',
        '#.........#',
        '#.\\.r..*..#',
        '#.........#',
        '#....t....#',
        '#..#####..#',
        '#.........#',
        '>.\\.......#',
        '#.........#',
        '#.#.....#.#',
        '#.........#',
        '#.........#',
        '##F#####F##'
      ]
    }
  ];

  // 9) Runen-Portale Templates (Kapitel 8 — p, q, u Teleporter)
  const TPL_PORTAL = [
    // P0: Insel-Sprünge (3 Teleporter-Paare p, q, u!)
    {
      spawn: { x: 5, y: 13 }, par: 26,
      hints: [
        'Gleiche Runen-Portale (Cyan, Violett, Gold) verbinden getrennte Inseln miteinander.',
        'Springe zuerst über das linke Portal zur Schlüssel-Insel.',
        'Mit dem Schlüssel öffnet sich über das rechte Portal der Weg zum Kristall!'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####D#####',
        '#..u...q..#',
        '###########',
        '#.p..k..q.#',
        '###########',
        '#..u...#..#',
        '#......#..#',
        '###########',
        '#.........#',
        '#.p.....u.#',
        '#.........#',
        '#.........#',
        '##F#####F##'
      ]
    },
    // P1: Portal-Edelstein-Kammern
    {
      spawn: { x: 5, y: 13 }, par: 28,
      hints: [
        'Sammle alle 4 Edelsteine auf den isolierten Runen-Inseln ein.',
        'Jedes Portal bringt dich sicher wieder zurück — probiere beide unteren Runen aus.',
        'Sobald alle Edelsteine glänzen, öffnet sich oben das Gitter über Portal u.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####G#####',
        '#.j..u..j.#',
        '###########',
        '#.p.j#j.q.#',
        '#.u..#..u.#',
        '###########',
        '#.........#',
        '#.#.....#.#',
        '#.p.....q.#',
        '#.........#',
        '#..#...#..#',
        '#.........#',
        '##F#####F##'
      ]
    },
    // P2: Portal-Spiegel-Sanktum
    {
      spawn: { x: 5, y: 13 }, par: 34,
      hints: [
        'Die oberen Spiegel liegen auf Inseln hinter dem Wasser — nutze die Runen-Teleporter unten!',
        'Richte erst den unteren linken Spiegel nach oben aus, springe dann hoch und drehe die oberen Spiegel.',
        'Wenn das Licht alle 4 Ecken passiert, leuchtet der Empfänger unten in der Mitte auf.'
      ],
      map: [
        '##F#####F##',
        '#...~~~...#',
        '#.\\.~~~./.#',
        '#.p.~~~.q.#',
        '##~##~##~##',
        '#...#c#...#',
        '#...#G#...#',
        '#.........#',
        '#...#.....#',
        '>.\\.#*..\\.#',
        '#.........#',
        '#.p.....q.#',
        '#.........#',
        '#.........#',
        '##F#####F##'
      ]
    }
  ];

  // 10) Kombikammern Templates (Kapitel 9 & 10)
  const TPL_COMBO = [
    // K0: Kammer des Lichts (Spiegel + Teleporter + Block + Druckplatte + Wasser!)
    {
      spawn: { x: 5, y: 13 }, par: 46,
      hints: [
        'Nutze die beiden Runen-Teleporter unten, um die oberen Spiegel-Inseln über dem Wasser zu erreichen.',
        'Richte alle vier Spiegel so aus, dass der Strahl im Bogen den Empfänger (*) trifft.',
        'Schiebe den Steinblock aus dem unteren Lichtweg auf die gelbe Druckplatte!'
      ],
      map: [
        '##F#####F##',
        '#...~~~...#',
        '#.\\.~~~./.#',
        '#.p.~~~.q.#',
        '##~##~##~##',
        '#...#c#...#',
        '#...#G#...#',
        '#.........#',
        '>.\\.......#',
        '#...*.B.\\.#',
        '#.........#',
        '#.....P...#',
        '#.p.....q.#',
        '#.........#',
        '##F#####F##'
      ]
    },
    // K1: Bombe + Spiegel + Teleporter
    {
      spawn: { x: 5, y: 13 }, par: 38,
      hints: [
        'Sammle die Bombe unten links ein und sprenge die Riss-Wand im unteren Lichtweg.',
        'Nutze dann die beiden Runen-Teleporter, um die oberen Spiegel auszurichten.',
        'Sobald alle vier Spiegel das Licht zum Empfänger lenken, öffnet sich das Tor!'
      ],
      map: [
        '##F#####F##',
        '#...~~~...#',
        '#.\\.~~~./.#',
        '#.p.~~~.q.#',
        '##~##~##~##',
        '#...#c#...#',
        '#...#G#...#',
        '#.X.#.....#',
        '#...#.....#',
        '>.\\.#*..\\.#',
        '#.M.......#',
        '#.p.....q.#',
        '#.........#',
        '#.........#',
        '##F#####F##'
      ]
    },
    // K2: Einbahn + Barriere + Bombe + Schlüssel
    {
      spawn: { x: 5, y: 13 }, par: 40,
      hints: [
        'Folge zuerst dem rechten Einbahn-Strom nach oben zur Bombe.',
        'Sprenge die Riss-Wand in der Mitte, betätige den Barrieren-Schalter und hol dir links den Schlüssel.',
        'Über die Mitte erreichst du schließlich die Kristall-Tür oben.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####D#####',
        '#...r.r...#',
        '#.k.#.#.M.#',
        '#.#b#X#b#.#',
        '#s#..t..#n#',
        '#s#.###.#n#',
        '#s#.....#n#',
        '#.ddd.aaa.#',
        '#.#.....#.#',
        '#.........#',
        '#..#...#..#',
        '#.........#',
        '##F#####F##'
      ]
    },
    // K3: Eis + Spiegel + Block + Einbahn
    {
      spawn: { x: 5, y: 13 }, par: 40,
      hints: [
        'Schiebe den Steinblock über den Aufwärts-Pfeil aus dem Lichtweg auf die Druckplatte!',
        'Drehe alle vier Spiegel so, dass das Licht oben herum bis zum Empfänger unten in der Mitte gelangt.',
        'Wenn Druckplatte und Empfänger aktiv sind, öffnet sich das Kristall-Tor.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####G#####',
        '#...P.....#',
        '#...n...#.#',
        '#.\\.n.../.#',
        '#..InIII..#',
        '#...n.#...#',
        '#..#B#....#',
        '>.\\#.*..\\.#',
        '#.........#',
        '#.#.....#.#',
        '#.........#',
        '#.........#',
        '##F#####F##'
      ]
    }
  ];

  // --- Deterministische Puzzle-Builder für einzigartige, lösbare Level-Variationen ---
  // Jede Variation verändert Layout, Hindernisse, Spiegel-Startwinkel, Farben oder Positionen sauber,
  // ohne jemals das Grundrätsel kaputt zu machen — und wird zusätzlich von unserem Node-BFS-Skript geprüft!

  function makeIceVariant(seed, name, hasKey, hasRelic) {
    // Deterministisches Eis-Rätsel mit garantiertem Pfad über Stopper-Säulen
    const rng = rngOf(seed);
    const g = [];
    for (let y = 0; y < 15; y++) {
      g.push(Array(11).fill('I'));
    }
    for (let x = 0; x < 11; x++) { g[0][x] = '#'; g[14][x] = '#'; }
    for (let y = 0; y < 15; y++) { g[y][0] = '#'; g[y][10] = '#'; }
    g[0][2] = 'F'; g[0][8] = 'F'; g[14][2] = 'F'; g[14][8] = 'F';
    // Ziel oben Mitte
    for (let x = 1; x <= 9; x++) g[1][x] = '#';
    g[1][4] = '.'; g[1][5] = 'c'; g[1][6] = '.';
    g[2][5] = hasKey ? 'D' : '.';
    g[2][4] = '#'; g[2][6] = '#';
    g[13][5] = '.';

    // Konstruiere eine zufällige Zickzack-Route von (5,13) nach (5,3) mit Stoppern
    const wp = [{ x: 5, y: 13 }];
    const rows = [11, 9, 7, 5, 3];
    let cx = 5, cy = 13;
    const cols = [2, 8, 3, 7, 1, 9];
    for (let i = 0; i < rows.length; i++) {
      const ny = rows[i];
      // Nach oben bis ny -> Stopper bei (cx, ny - 1)
      if (ny - 1 > 2) g[ny - 1][cx] = '#';
      wp.push({ x: cx, y: ny });
      cy = ny;
      // Dann seitlich zu einer neuen Spalte (bei letzter Reihe direkt zu x=5)
      let nx = (i === rows.length - 1) ? 5 : cols[(Math.floor(rng() * cols.length) + i) % cols.length];
      if (nx === cx) nx = cx <= 5 ? 8 : 2;
      // Stopper hinter nx platzieren
      const stepX = nx > cx ? 1 : -1;
      if (nx + stepX >= 1 && nx + stepX <= 9 && !(ny === 3 && nx + stepX === 5)) {
        g[ny][nx + stepX] = '#';
      }
      // Zwischenraum frei halten (Eis)
      const minX = Math.min(cx, nx), maxX = Math.max(cx, nx);
      for (let x = minX; x <= maxX; x++) g[ny][x] = 'I';
      cx = nx;
      wp.push({ x: cx, y: cy });
    }
    // Sicherstellen, dass Pfad-Segmente frei von Stoppern sind
    for (let i = 0; i < wp.length - 1; i++) {
      const a = wp[i], b = wp[i + 1];
      if (a.x === b.x) {
        for (let y = Math.min(a.y, b.y); y <= Math.max(a.y, b.y); y++) {
          if (g[y][a.x] === '#') g[y][a.x] = 'I';
        }
      } else {
        for (let x = Math.min(a.x, b.x); x <= Math.max(a.x, b.x); x++) {
          if (g[a.y][x] === '#') g[a.y][x] = 'I';
        }
      }
    }
    // Stopper direkt hinter den Wendepunkten wieder sicherstellen (falls überschrieben, Punkt bleibt erreichbar)
    for (let i = 1; i < wp.length - 1; i++) {
      const prev = wp[i - 1], cur = wp[i], next = wp[i + 1];
      const dx = Math.sign(cur.x - prev.x), dy = Math.sign(cur.y - prev.y);
      const bx = cur.x + dx, by = cur.y + dy;
      if (bx >= 1 && bx <= 9 && by >= 3 && by <= 13 && !(bx === next.x && by === next.y)) {
        // Nur setzen wenn nicht auf dem restlichen Pfad
        let onPath = false;
        for (let j = i; j < wp.length - 1; j++) {
          const p1 = wp[j], p2 = wp[j + 1];
          if (p1.x === p2.x && bx === p1.x && by >= Math.min(p1.y, p2.y) && by <= Math.max(p1.y, p2.y)) onPath = true;
          if (p1.y === p2.y && by === p1.y && bx >= Math.min(p1.x, p2.x) && bx <= Math.max(p1.x, p2.x)) onPath = true;
        }
        if (!onPath) g[by][bx] = '#';
      }
    }
    g[3][5] = '.';
    g[13][5] = '.';
    if (hasKey) {
      const kp = wp[Math.min(4, wp.length - 2)];
      g[kp.y][kp.x] = 'k';
    }
    if (hasRelic) {
      const rp = wp[Math.min(2, wp.length - 2)];
      if (g[rp.y][rp.x] !== 'k') g[rp.y][rp.x] = 'R';
      else g[wp[1].y][wp[1].x] = 'R';
    }

    return {
      name,
      spawn: { x: 5, y: 13 },
      par: 26,
      hints: [
        'Rutsche gezielt von Stopper zu Stopper über die Eisfläche nach Norden.',
        hasKey ? 'Sammle unterwegs den Schlüssel auf der Eisbahn ein, bevor du zur Nordtür rutschst.' : 'Nutze die Steinpfeiler, um deine Richtung in der Mitte zu wechseln.',
        'Vor der Zielkammer liegt ein sicheres Steinfeld als letzte Bremsstation.'
      ],
      map: gridToMap(g)
    };
  }

  function makeMirrorVariant(seed, name, opts = {}) {
    // Spiegel-Kammer mit optionaler Barriere, Bombe oder Portal, 4 Spiegeln + zufälligen Startwinkeln
    const rng = rngOf(seed);
    const leftSide = rng() > 0.5;
    const g = cloneGrid([
      '##F#####F##',
      '####.c.####',
      '#####G#####',
      '#.........#',
      '#.........#',
      '#.........#',
      '#.........#',
      '#.........#',
      '#.........#',
      '#.........#',
      '#.........#',
      '#.........#',
      '#.........#',
      '#.........#',
      '##F#####F##'
    ]);
    const yTop = 4 + (seed % 2);
    const yBot = 9 + (seed % 2);
    const x1 = 2 + (seed % 2);
    const x2 = 8 - (seed % 2);
    const yMid = Math.floor((yTop + yBot) / 2);

    if (leftSide) {
      g[yBot][0] = '>';
      g[yBot][x1] = '\\'; // falsch gestartet -> Spieler muss zu '/' drehen
      g[yTop][x1] = '\\'; // falsch -> '/'
      g[yTop][x2] = '/';  // falsch -> '\'
      g[yBot][x2] = '\\'; // falsch -> '/'
      g[yBot][5] = '*';
      // Trennwand damit Strahl nicht direkt vom Emitter ins Ziel geht!
      g[yBot][x1 + 1] = '#';
      g[yBot - 1][x1 + 1] = '#';
    } else {
      g[yBot][10] = '<';
      g[yBot][x2] = '/';  // falsch -> '\'
      g[yTop][x2] = '/';  // falsch -> '\'
      g[yTop][x1] = '\\'; // falsch -> '/'
      g[yBot][x1] = '/';  // falsch -> '\'
      g[yBot][5] = '*';
      g[yBot][x2 - 1] = '#';
      g[yBot - 1][x2 - 1] = '#';
    }

    if (opts.bomb) {
      g[yTop][5] = 'X';
      g[12][leftSide ? 8 : 2] = 'M';
    }
    if (opts.barrier) {
      g[yTop][5] = 'r';
      g[11][5] = 't';
    }
    if (opts.waterPortal) {
      for (let x = 1; x <= 9; x++) g[yMid][x] = '~';
      g[yTop + 1][x1] = 'p';
      g[12][x1] = 'p';
      g[yTop + 1][x2] = 'q';
      g[12][x2] = 'q';
    }
    if (opts.ice) {
      for (let x = x1 + 1; x < x2; x++) {
        if (g[yMid][x] === '.') g[yMid][x] = 'I';
      }
    }
    if (opts.relic) {
      g[12][leftSide ? 9 : 1] = 'R';
    }
    return {
      name,
      spawn: { x: 5, y: 13 },
      par: opts.waterPortal ? 36 : 28,
      hints: [
        'Leite den goldenen Lichtstrahl über alle 4 Spiegel in einem Bogen bis zum Empfänger (*).',
        opts.bomb ? 'Sammle zuerst die Bombe ein und sprenge die Riss-Wand im oberen Lichtweg!'
          : opts.barrier ? 'Schalte in der Mitte auf Rot um, damit der Strahl die obere Barriere durchquert.'
          : opts.waterPortal ? 'Nutze die Runen-Teleporter unten, um zu den oberen Spiegeln zu gelangen.'
          : 'Tippe auf einen Spiegel, um ihn zwischen / und \\ zu drehen.',
        'Sobald der Empfänger aufleuchtet, öffnet sich das Gitter oben zum Kristall!'
      ],
      map: gridToMap(g)
    };
  }

  function makeBarrierVariant(seed, name, hasKey, hasRelic) {
    // Garantierte lösbare Barrieren-Kammer mit 3 Schichten & alternierenden Rot/Blau-Toren
    const flip = seed % 2 === 1;
    const g = cloneGrid([
      '##F#####F##',
      '####.c.####',
      hasKey ? '#####D#####' : '#####.#####',
      '#.........#',
      '##r#####b##',
      '#...#t#...#',
      '#.........#',
      '##b#####r##',
      '#...#t#...#',
      '#.........#',
      '##r#####b##',
      '#....t....#',
      '#.........#',
      '#.........#',
      '##F#####F##'
    ]);
    // Eine Seite jeder Schicht als Wand schließen, damit man wirklich umschalten muss!
    g[10][2] = '#'; // Unten nur rechts (Blau) offen -> durch Blau nach Schicht 2!
    g[7][2] = '#';  // Mitte nur rechts (Rot) offen -> in Schicht 2 schalten!
    g[4][8] = '#';  // Oben nur links (Rot) offen -> weiter durch Rot oder nochmal umschalten!
    if (seed % 3 === 0) {
      g[4][2] = 'b'; // Oben links Blau -> muss in Schicht 3 nochmal zurückschalten!
    }
    if (hasKey) g[6][1] = 'k';
    if (hasRelic) g[3][9] = 'R';
    const map = flip ? flipMapX(gridToMap(g)) : gridToMap(g);
    return {
      name,
      spawn: { x: 5, y: 13 },
      par: 34,
      hints: [
        'Starte durch die offenen blauen Barrieren und wechsle am Kristallschalter auf Rot.',
        hasKey ? 'Vergiss nicht, den Schlüssel in der mittleren Kammer einzusammeln!' : 'Achte darauf, beim Schalten auf sicherem Steinboden zu stehen.',
        'Arbeite dich Schicht für Schicht bis zum Kristall im Norden vor.'
      ],
      map
    };
  }

  function makeArrowVariant(seed, name, opts = {}) {
    const flip = seed % 2 === 1;
    const g = cloneGrid([
      '##F#####F##',
      '####.c.####',
      opts.gems ? '#####G#####' : (opts.key ? '#####D#####' : '#####.#####'),
      '#.........#',
      '#..aaaaa..#',
      '#s#######n#',
      '#s#.....#n#',
      '#s#.d.d.#n#',
      '#s#.#n#.#n#',
      '#s#.#n#.#n#',
      '#....n....#',
      '#..dd.dd..#',
      '#.........#',
      '#.........#',
      '##F#####F##'
    ]);
    if (opts.gems) {
      g[3][1] = 'j'; g[3][9] = 'j'; g[6][5] = 'j';
      g[11][1] = 'j';
    }
    if (opts.key) {
      g[6][5] = 'k';
    }
    if (opts.bomb) {
      g[4][5] = 'X';
      g[12][2] = 'M';
    }
    if (opts.relic) {
      g[12][9] = 'R';
    }
    const map = flip ? flipMapX(gridToMap(g)) : gridToMap(g);
    return {
      name,
      spawn: { x: 5, y: 13 },
      par: 32,
      hints: [
        'Einbahn-Pfeile schieben dich automatisch weiter und blockieren die Gegenrichtung.',
        opts.gems ? 'Sammle alle 4 Edelsteine entlang der Pfeilbahnen ein, um das Tor zu öffnen.'
          : opts.key ? 'Nutze den mittleren Strom, um den Schlüssel im Zentrum zu bergen!'
          : 'Folge dem äußeren Strom nach oben und nutze die richtige Abzweigung zum Kristall.',
        opts.bomb ? 'Mit der Bombe unten sprengst du die Riss-Wand auf dem oberen Förderband!' : 'Falls du falsch abgebogen bist, bringt dich der Rückstrom sauber nach unten.'
      ],
      map
    };
  }

  function makeBombVariant(seed, name, opts = {}) {
    const flip = seed % 2 === 1;
    const g = cloneGrid([
      '##F#####F##',
      '####.c.####',
      opts.key ? '#####D#####' : '#####G#####',
      '#.........#',
      '#####X#####',
      '#.j.....j.#',
      '##X#####X##',
      '#.........#',
      '#.M.#.#.M.#',
      '###.#X#.###',
      '#....M....#',
      '#.#.....#.#',
      '#.........#',
      '#.........#',
      '##F#####F##'
    ]);
    if (opts.key) {
      g[5][2] = 'k';
      g[5][8] = '.';
    } else {
      g[7][5] = 'j';
      g[5][4] = 'M';
    }
    if (opts.enemy) g[7][3] = 'e';
    if (opts.relic) g[12][9] = 'R';
    const map = flip ? flipMapX(gridToMap(g)) : gridToMap(g);
    return {
      name,
      spawn: { x: 5, y: 13 },
      par: 34,
      hints: [
        'Sammle die Bomben ein und tippe neben einer Riss-Wand, um sie aufzusprengen.',
        opts.key ? 'Sprenge dir links den Weg zum Schlüssel frei und danach den Durchgang oben in der Mitte.'
          : 'Sammle alle 3 Edelsteine hinter den Riss-Wänden ein, um das Kristall-Tor zu öffnen.',
        'Falls dir Bomben fehlen, setzt Reset (↺) oben die Kammer blitzschnell zurück.'
      ],
      map
    };
  }

  function makePortalVariant(seed, name, opts = {}) {
    const flip = seed % 2 === 1;
    const g = cloneGrid([
      '##F#####F##',
      '####.c.####',
      opts.key ? '#####D#####' : '#####G#####',
      '#...u.j...#',
      '###########',
      '#.p..j..q.#',
      '#...###...#',
      '#.j..u..q.#',
      '###########',
      '#.........#',
      '#..#...#..#',
      '#.p.....q.#',
      '#.........#',
      '#.........#',
      '##F#####F##'
    ]);
    if (opts.key) {
      g[3][6] = '.';
      g[5][5] = 'k';
      g[7][2] = '.';
    }
    if (opts.bomb) {
      g[5][3] = 'X';
      g[12][5] = 'M';
    }
    if (opts.relic) g[7][5] === 'u' ? (g[3][2] = 'R') : (g[7][5] = 'R');
    const map = flip ? flipMapX(gridToMap(g)) : gridToMap(g);
    return {
      name,
      spawn: { x: 5, y: 13 },
      par: 28,
      hints: [
        'Erkunde die getrennten Kammern über die farblich zusammengehörigen Runen-Portale.',
        opts.bomb ? 'Nimm die Bombe unten mit, um auf der mittleren Insel die Riss-Wand zu sprengen!'
          : opts.key ? 'Der Schlüssel liegt auf der mittleren Runen-Insel — nutze danach Portal u zur Tür.'
          : 'Sammle alle 3 Edelsteine auf den Runen-Inseln, um das Kristall-Tor zu öffnen.',
        'Jedes Portal funktioniert in beide Richtungen.'
      ],
      map
    };
  }

  function makeColorVariant(seed, name, order, text, hasRelic) {
    const g = cloneGrid([
      '##F#####F##',
      '####.c.####',
      '#####G#####',
      '#.........#',
      '#.1..#..2.#',
      '#...#.#...#',
      '#....m....#',
      '#.#.....#.#',
      '#.........#',
      '#.3..#..4.#',
      '#.........#',
      '#..#...#..#',
      '#.........#',
      '#.........#',
      '##F#####F##'
    ]);
    if (seed % 2 === 1) {
      g[6][2] = 'e';
      g[8][7] = 'e';
    }
    if (hasRelic) g[3][9] = 'R';
    const names = { 1: 'Blau(1)', 2: 'Rot(2)', 3: 'Grün(3)', 4: 'Gelb(4)' };
    return {
      name,
      spawn: { x: 5, y: 13 },
      par: 34,
      order,
      text,
      hints: [
        'Lies zuerst die Steintafel in der Mitte (Tippen/A), um das Element-Rätsel zu erfahren.',
        '1=Blau (Himmel), 2=Rot (Feuer), 3=Grün (Gras), 4=Gelb (Sonne).',
        'Richtige Folge: ' + order.map(n => names[n]).join(' → ') + '.'
      ],
      map: gridToMap(g)
    };
  }

  // --- 10 EINZIGARTIGE BOSS-ARENEN (Level 10, 20, 30, ..., 100) ---
  function makeBossRoom(chapter, num, name, theme, cfg) {
    return {
      id: 'l' + num,
      num,
      chapter,
      name: 'Boss: ' + name,
      theme,
      isBoss: true,
      final: num === 100,
      spawn: cfg.spawn || { x: 5, y: 13 },
      startSword: true,
      startBombs: cfg.startBombs || 0,
      par: cfg.par || 48,
      boss: {
        name,
        color: cfg.color,
        maxHp: cfg.maxHp || 3,
        positions: cfg.positions || [{ x: 5, y: 5 }, { x: 7, y: 5 }, { x: 3, y: 5 }],
        resetMirrors: cfg.resetMirrors || [{ x: 2, y: 7, ch: '\\' }, { x: 8, y: 7, ch: '/' }],
        attackStyle: cfg.attackStyle || 'classic',
        speedMul: cfg.speedMul || 1.0
      },
      hints: cfg.hints,
      map: cfg.map
    };
  }

  const BOSSES = {
    // Boss 1 (Lvl 10): Eis-Golem — Eis-Spuren in der Arena!
    10: makeBossRoom(1, 10, 'Eis-Golem', 'ice', {
      color: '#67e8f9', maxHp: 3, attackStyle: 'classic', speedMul: 0.9,
      positions: [{ x: 5, y: 5 }, { x: 7, y: 5 }, { x: 5, y: 5 }],
      hints: [
        'Der Eis-Golem trägt einen Frostschild! Drehe einen der unteren Spiegel (Tippen/A), um das Licht auf ihn zu lenken.',
        'Sobald der Schild bricht, schlage mit dem Schwert zu — oder halte den Strahl kurz auf ihm.',
        'Nutze die Eisbahnen zum schnellen Ausweichen vor den orange leuchtenden Gefahrenzonen!'
      ],
      map: [
        '##F#####F##',
        '#~~.....~~#',
        '#~~..c..~~#',
        '#####G#####',
        '#.........#',
        '#./.....\\.#',
        '#..IIIII..#',
        '>.\\...../.<',
        '#..IIIII..#',
        '#..#...#..#',
        '#.........#',
        '#..IIIII..#',
        '#.........#',
        '#F.......F#',
        '##F#####F##'
      ]
    }),
    // Boss 2 (Lvl 20): Tiefenwächter — Wasserkanäle mit Stegen!
    20: makeBossRoom(2, 20, 'Tiefenwächter', 'water', {
      color: '#38bdf8', maxHp: 3, attackStyle: 'classic', speedMul: 0.95,
      positions: [{ x: 5, y: 5 }, { x: 3, y: 5 }, { x: 7, y: 5 }],
      hints: [
        'Lenke das Schreinlicht über die unteren Spiegel auf den Tiefenwächter, um seinen Wasserschild zu brechen.',
        'Halte den Strahl auf ihm oder nähere dich über die Stege für einen Schwerttreffer.',
        'Weiche den leuchtenden Angriffsfeldern über die Mittelbrücke aus.'
      ],
      map: [
        '##F#####F##',
        '#~~.....~~#',
        '#~~..c..~~#',
        '#####G#####',
        '#.........#',
        '#./.....\\.#',
        '#~~~...~~~#',
        '>.\\...../.<',
        '#.........#',
        '#.~#...#~.#',
        '#.........#',
        '#.........#',
        '#.........#',
        '#F.......F#',
        '##F#####F##'
      ]
    }),
    // Boss 3 (Lvl 30): Prisma-Hüter — Kreuz-Angriffsmuster!
    30: makeBossRoom(3, 30, 'Prisma-Hüter', 'color', {
      color: '#a78bfa', maxHp: 3, attackStyle: 'cross', speedMul: 1.0,
      positions: [{ x: 5, y: 5 }, { x: 7, y: 5 }, { x: 3, y: 5 }],
      hints: [
        'Der Prisma-Hüter entfesselt Kreuz-Wellen über die Arena — die Seiten bei den Spiegeln bieten Deckung.',
        'Drehe die unteren Spiegel (Tippen/A), um seinen Prismaschild mit Licht zu brechen.',
        'Wiederhole das Manöver in allen 3 Phasen, bis der Kapitel-Kristall frei ist!'
      ],
      map: [
        '##F#####F##',
        '#.........#',
        '#....c....#',
        '#####G#####',
        '#.........#',
        '#./.....\\.#',
        '#.........#',
        '>.\\...../.<',
        '#.........#',
        '#..#...#..#',
        '#.........#',
        '#.#.....#.#',
        '#.........#',
        '#F.......F#',
        '##F#####F##'
      ]
    }),
    // Boss 4 (Lvl 40): Phasen-Ritter — Rote Barriere schützt den Lichtweg!
    40: makeBossRoom(4, 40, 'Phasen-Ritter', 'barrier', {
      color: '#818cf8', maxHp: 3, attackStyle: 'ring', speedMul: 1.0,
      positions: [{ x: 5, y: 5 }, { x: 7, y: 5 }, { x: 5, y: 5 }],
      hints: [
        'Die roten Barrieren blockieren zuerst die oberen Lichtwege! Tippe auf den Kristallschalter (t) in der Mitte.',
        'Sobald Rot offen ist, drehe einen der unteren Spiegel, um den Phasen-Ritter zu blenden.',
        'Nach 3 gebrochenen Phasen öffnet sich das Tor zum Kapitel-Kristall!'
      ],
      map: [
        '##F#####F##',
        '#.........#',
        '#....c....#',
        '#####G#####',
        '#.........#',
        '#./r...r\\.#',
        '#.........#',
        '>.\\...../.<',
        '#....t....#',
        '#..#...#..#',
        '#.........#',
        '#.........#',
        '#.........#',
        '#F.......F#',
        '##F#####F##'
      ]
    }),
    // Boss 5 (Lvl 50): Strom-Konstrukt — Einbahn-Katapultbahnen!
    50: makeBossRoom(5, 50, 'Strom-Konstrukt', 'wind', {
      color: '#34d399', maxHp: 3, attackStyle: 'cross', speedMul: 1.05,
      positions: [{ x: 5, y: 5 }, { x: 3, y: 5 }, { x: 7, y: 5 }],
      hints: [
        'Nutze die Einbahn-Pfeile am Boden, um blitzschnell zwischen linkem und rechtem Spiegel zu wechseln!',
        'Lenke das goldene Licht auf das Strom-Konstrukt, um seinen Schild zu zerstören.',
        'Halte den Strahl kurz auf ihm oder schlage direkt zu.'
      ],
      map: [
        '##F#####F##',
        '#.........#',
        '#....c....#',
        '#####G#####',
        '#.........#',
        '#./.....\\.#',
        '#.........#',
        '>.\\...../.<',
        '#...ddd...#',
        '#..#...#..#',
        '#...aaa...#',
        '#.........#',
        '#.........#',
        '#F.......F#',
        '##F#####F##'
      ]
    }),
    // Boss 6 (Lvl 60): Obsidian-Koloss — Riss-Säule sprengen, um Licht freizulegen!
    60: makeBossRoom(6, 60, 'Obsidian-Koloss', 'lava', {
      color: '#fb923c', maxHp: 3, attackStyle: 'ring', speedMul: 1.05,
      positions: [{ x: 5, y: 5 }, { x: 7, y: 5 }, { x: 3, y: 5 }],
      hints: [
        'Eine Obsidian-Riss-Wand blockiert den linken Lichtstrahl! Sammle die Bombe unten ein.',
        'Sprenge die Riss-Wand vor dem linken Spiegel — oder nutze schon vorher den rechten Lichtweg!',
        'Brich den Schild des Kolosses dreimal per Lichtstrahl, um ihn zu besiegen.'
      ],
      map: [
        '##F#####F##',
        '#.........#',
        '#....c....#',
        '#####G#####',
        '#.........#',
        '#./.....\\.#',
        '#.X.......#',
        '>.\\...../.<',
        '#.........#',
        '#..#...#..#',
        '#....M....#',
        '#.........#',
        '#.........#',
        '#F.......F#',
        '##F#####F##'
      ]
    }),
    // Boss 7 (Lvl 70): Spiegel-Archon — 4-Spiegel-Duell!
    70: makeBossRoom(7, 70, 'Spiegel-Archon', 'shrine', {
      color: '#fbbf24', maxHp: 3, attackStyle: 'cross', speedMul: 1.08,
      positions: [{ x: 5, y: 5 }, { x: 7, y: 5 }, { x: 3, y: 5 }],
      hints: [
        'Der Spiegel-Archon wechselt nach jedem Treffer die Seite — behalte beide Emitter im Blick!',
        'Drehe die unteren Kristallspiegel (Tippen/A), um seinen Lichtschild zu brechen.',
        'Nach 3 Phasen zerbricht sein Schild endgültig.'
      ],
      map: [
        '##F#####F##',
        '#~~.....~~#',
        '#~~..c..~~#',
        '#####G#####',
        '#.........#',
        '#./.....\\.#',
        '#.........#',
        '>.\\...../.<',
        '#.........#',
        '#..#...#..#',
        '#.........#',
        '#.#.....#.#',
        '#.........#',
        '#F.......F#',
        '##F#####F##'
      ]
    }),
    // Boss 8 (Lvl 80): Portal-Phantom — Runen-Teleporter für Blitzwechsel!
    80: makeBossRoom(8, 80, 'Portal-Phantom', 'portal', {
      color: '#c084fc', maxHp: 3, attackStyle: 'ring', speedMul: 1.1,
      positions: [{ x: 5, y: 5 }, { x: 3, y: 5 }, { x: 7, y: 5 }],
      hints: [
        'Mit den Runen-Portalen links und rechts springst du augenblicklich quer durch die Arena!',
        'Weiche den Gefahrenzonen per Portal aus und richte die Spiegel auf das Portal-Phantom.',
        'Brich seinen Schild 3 Mal mit dem Lichtstrahl.'
      ],
      map: [
        '##F#####F##',
        '#.........#',
        '#....c....#',
        '#####G#####',
        '#.........#',
        '#./.....\\.#',
        '#.........#',
        '>.\\...../.<',
        '#.p.....p.#',
        '#..#...#..#',
        '#.........#',
        '#.........#',
        '#.........#',
        '#F.......F#',
        '##F#####F##'
      ]
    }),
    // Boss 9 (Lvl 90): Tempel-Souverän — Kombi-Arena (Barriere + Bombe + Portal)!
    90: makeBossRoom(9, 90, 'Tempel-Souverän', 'vault', {
      color: '#f472b6', maxHp: 3, attackStyle: 'cross', speedMul: 1.12,
      positions: [{ x: 5, y: 5 }, { x: 7, y: 5 }, { x: 3, y: 5 }],
      hints: [
        'Betätige den Kristallschalter in der Mitte, um die roten Licht-Barrieren zu öffnen.',
        'Nutze die Runen-Portale, um schnell zwischen den Spiegeln zu wechseln und Gefahrenzonen zu entkommen.',
        'Sobald das Licht den Souverän blendet, zerbricht sein Schild!'
      ],
      map: [
        '##F#####F##',
        '#.........#',
        '#....c....#',
        '#####G#####',
        '#.........#',
        '#./r...r\\.#',
        '#.........#',
        '>.\\...../.<',
        '#.p..t..p.#',
        '#..#...#..#',
        '#.........#',
        '#.........#',
        '#.........#',
        '#F.......F#',
        '##F#####F##'
      ]
    }),
    // Boss 10 (Lvl 100): ENDBOSS — Großer Kristallwächter (4 Phasen!)
    100: makeBossRoom(10, 100, 'Großer Kristallwächter', 'citadel', {
      color: '#22d3ee', maxHp: 4, attackStyle: 'cross', speedMul: 1.15,
      positions: [{ x: 5, y: 5 }, { x: 7, y: 5 }, { x: 3, y: 5 }, { x: 5, y: 5 }],
      hints: [
        'Der Große Kristallwächter besitzt 4 Phasen! Öffne zuerst am Schalter die roten Licht-Barrieren.',
        'Nutze die Runen-Portale zum blitzschnellen Seitenwechsel und lenke das Licht über die Spiegel auf ihn.',
        'Halte den Lichtstrahl auf ihm oder schlage mit dem Schwert zu — nach 4 Phasen gehört der Große Tempelkristall dir!'
      ],
      map: [
        '##F#####F##',
        '#~~.....~~#',
        '#~~..c..~~#',
        '#####G#####',
        '#.........#',
        '#./r...r\\.#',
        '#.........#',
        '>.\\...../.<',
        '#.p..t..p.#',
        '#..#...#..#',
        '#...III...#',
        '#.........#',
        '#.........#',
        '#F.......F#',
        '##F#####F##'
      ]
    })
  };

  // --- Zusammenbau aller 100 Level (Kapitel 1–10 × 10 Level) ---
  function withRelic(tpl, rx, ry) {
    const g = cloneGrid(tpl.map);
    if (g[ry] && g[ry][rx] === '.') g[ry][rx] = 'R';
    return { ...tpl, map: gridToMap(g) };
  }
  function flipTpl(tpl) {
    return {
      ...tpl,
      spawn: { x: 10 - tpl.spawn.x, y: tpl.spawn.y },
      map: flipMapX(tpl.map)
    };
  }
  function mk(num, chapter, name, theme, tpl) {
    return {
      id: 'l' + num,
      num,
      chapter,
      name,
      theme,
      spawn: tpl.spawn,
      startSword: tpl.startSword !== undefined ? tpl.startSword : (num > 1),
      startBombs: tpl.startBombs || 0,
      par: tpl.par || 36,
      order: tpl.order || null,
      text: tpl.text || '',
      hints: tpl.hints,
      map: tpl.map
    };
  }

  const ROOMS = [
    // === KAPITEL 1: Vorhalle & Eis (Level 1–10) ===
    mk(1,  1, 'Vorhalle',               'stone', TPL_BLOCKS[0]),
    mk(2,  1, 'Säulengang',             'stone', TPL_BLOCKS[1]),
    mk(3,  1, 'Erster Frost',           'ice',   TPL_ICE[0]),
    mk(4,  1, 'Eishalle',               'ice',   TPL_ICE[1]),
    mk(5,  1, 'Frost-Gewölbe',          'ice',   withRelic(TPL_ICE[2], 9, 11)), // Relikt #1
    mk(6,  1, 'Zwillings-Blöcke',       'stone', TPL_BLOCKS[2]),
    mk(7,  1, 'Gletscher-Kurve',        'ice',   TPL_ICE[4]),
    mk(8,  1, 'Gefrorener Schrein',     'ice',   TPL_ICE[3]),
    mk(9,  1, 'Wächter-Kreuzgang',      'stone', TPL_BLOCKS[3]),
    BOSSES[10],

    // === KAPITEL 2: Versunkene Kammern (Level 11–20) ===
    mk(11, 2, 'Wasserkammer',           'water', TPL_WATER[0]),
    mk(12, 2, 'Doppelkanal',            'water', TPL_WATER[1]),
    mk(13, 2, 'Eisbrücke',              'water', TPL_WATER[2]),
    mk(14, 2, 'Insel-Schleuse',         'water', TPL_WATER[3]),
    mk(15, 2, 'Sunken-Bucht',           'water', withRelic(flipTpl(TPL_WATER[0]), 9, 1)), // Relikt #2
    mk(16, 2, 'Flut-Passage',           'water', flipTpl(TPL_WATER[1])),
    mk(17, 2, 'Kristall-Furt',          'water', flipTpl(TPL_WATER[3])),
    mk(18, 2, 'Gletscher-Graben',       'water', flipTpl(TPL_WATER[2])),
    mk(19, 2, 'Quell-Zisterne',         'water', makeIceVariant(19, 'Quell-Zisterne', true, false)),
    BOSSES[20],

    // === KAPITEL 3: Hallen der Elemente (Level 21–30) ===
    mk(21, 3, 'Halle der Farben',       'color', TPL_COLOR_RUIN[0]),
    mk(22, 3, 'Brüchiger Boden',        'ruin',  TPL_COLOR_RUIN[1]),
    mk(23, 3, 'Wächter-Gewölbe',        'ruin',  TPL_COLOR_RUIN[2]),
    mk(24, 3, 'Sonnen-Orakel',          'color', TPL_COLOR_RUIN[3]),
    mk(25, 3, 'Schlangen-Ruine',        'ruin',  withRelic(TPL_COLOR_RUIN[4], 5, 8)), // Relikt #3
    mk(26, 3, 'Feuer-Rätsel',           'color', makeColorVariant(26, 'Feuer-Rätsel', [2, 3, 1, 4], 'Steintafel: „Feuer zündet zuerst, Gras beruhigt es, Himmel folgt und Sonne krönt den Schluss.“', false)),
    mk(27, 3, 'Riss-Katakombe',         'ruin',  flipTpl(TPL_COLOR_RUIN[1])),
    mk(28, 3, 'Himmels-Harmonie',       'color', makeColorVariant(28, 'Himmels-Harmonie', [1, 4, 2, 3], 'Steintafel: „Himmel ruft die Sonne, Sonne weckt das Feuer, Gras wächst am Ende.“', false)),
    mk(29, 3, 'Verfallene Schatzhalle', 'ruin',  flipTpl(TPL_COLOR_RUIN[2])),
    BOSSES[30],

    // === KAPITEL 4: Barrieren-Labyrinth (Level 31–40) ===
    mk(31, 4, 'Barrieren-Labyrinth',    'barrier', TPL_BARRIER[0]),
    mk(32, 4, 'Schalt-Schleuse',        'barrier', TPL_BARRIER[2]),
    mk(33, 4, 'Kristall-Weiche',        'barrier', TPL_BARRIER[1]),
    mk(34, 4, 'Phasen-Korridor',        'barrier', makeBarrierVariant(34, 'Phasen-Korridor', false, false)),
    mk(35, 4, 'Spiegel-Schleuse',       'barrier', makeBarrierVariant(35, 'Spiegel-Schleuse', true, true)), // Relikt #4
    mk(36, 4, 'Rot-Blau-Gitter',        'barrier', flipTpl(TPL_BARRIER[0])),
    mk(37, 4, 'Doppel-Weiche',          'barrier', flipTpl(TPL_BARRIER[1])),
    mk(38, 4, 'Schlüssel-Schaltkreis',  'barrier', flipTpl(TPL_BARRIER[2])),
    mk(39, 4, 'Energie-Tresor',         'barrier', makeBarrierVariant(39, 'Energie-Tresor', true, false)),
    BOSSES[40],

    // === KAPITEL 5: Einbahn-Katakomben (Level 41–50) ===
    mk(41, 5, 'Strom-Einstieg',         'wind', TPL_ARROW[0]),
    mk(42, 5, 'Förderband-Halle',       'wind', TPL_ARROW[1]),
    mk(43, 5, 'Wind-Schleife',          'wind', TPL_ARROW[2]),
    mk(44, 5, 'Strömungs-Brücke',       'wind', TPL_ARROW[3]),
    mk(45, 5, 'Rückenwind-Kammer',      'wind', makeArrowVariant(45, 'Rückenwind-Kammer', { key: true, relic: true })), // Relikt #5
    mk(46, 5, 'Gegenstrom-Gänge',       'wind', flipTpl(TPL_ARROW[0])),
    mk(47, 5, 'Pfeil-Schmiede',         'wind', makeArrowVariant(47, 'Pfeil-Schmiede', { gems: true })),
    mk(48, 5, 'Treib-Kanal',            'wind', flipTpl(TPL_ARROW[3])),
    mk(49, 5, 'Wirbel-Kammer',          'wind', makeArrowVariant(49, 'Wirbel-Kammer', { gems: true })),
    BOSSES[50],

    // === KAPITEL 6: Spreng-Gewölbe (Level 51–60) ===
    mk(51, 6, 'Pulver-Vorhalle',        'lava', TPL_BOMB[0]),
    mk(52, 6, 'Spreng-Schacht',         'lava', TPL_BOMB[1]),
    mk(53, 6, 'Licht-Durchbruch',       'lava', TPL_BOMB[2]),
    mk(54, 6, 'Schatz-Stollen',         'lava', TPL_BOMB[3]),
    mk(55, 6, 'Obsidian-Bruch',         'lava', makeBombVariant(55, 'Obsidian-Bruch', { key: true, relic: true })), // Relikt #6
    mk(56, 6, 'Glut-Passage',           'lava', flipTpl(TPL_BOMB[0])),
    mk(57, 6, 'Krater-Kammer',          'lava', makeBombVariant(57, 'Krater-Kammer', { enemy: true })),
    mk(58, 6, 'Strahlen-Bruch',         'lava', flipTpl(TPL_BOMB[2])),
    mk(59, 6, 'Magma-Tresor',           'lava', flipTpl(TPL_BOMB[1])),
    BOSSES[60],

    // === KAPITEL 7: Lichtspiegel-Sanktum (Level 61–70) ===
    mk(61, 7, 'Vier-Spiegel-Sanktum',   'shrine', TPL_MIRROR[0]),
    mk(62, 7, 'Doppel-Strahl',          'shrine', TPL_MIRROR[1]),
    mk(63, 7, 'Licht-Schranke',         'shrine', TPL_MIRROR[2]),
    mk(64, 7, 'Gold-Reflexion',         'shrine', makeMirrorVariant(64, 'Gold-Reflexion', {})),
    mk(65, 7, 'Sonnen-Bogen',           'shrine', makeMirrorVariant(65, 'Sonnen-Bogen', { relic: true })), // Relikt #7
    mk(66, 7, 'Zwillings-Prisma',       'shrine', flipTpl(TPL_MIRROR[1])),
    mk(67, 7, 'Phasen-Strahl',          'shrine', makeMirrorVariant(67, 'Phasen-Strahl', { barrier: true })),
    mk(68, 7, 'Eis-Spiegelung',         'shrine', makeMirrorVariant(68, 'Eis-Spiegelung', { ice: true })),
    mk(69, 7, 'Strahlen-Gewölbe',       'shrine', makeMirrorVariant(69, 'Strahlen-Gewölbe', { bomb: true })),
    BOSSES[70],

    // === KAPITEL 8: Runen-Portale (Level 71–80) ===
    mk(71, 8, 'Runen-Inseln',           'portal', TPL_PORTAL[0]),
    mk(72, 8, 'Sternen-Sprung',         'portal', TPL_PORTAL[1]),
    mk(73, 8, 'Portal-Spiegel',         'portal', TPL_PORTAL[2]),
    mk(74, 8, 'Äther-Kammern',          'portal', makePortalVariant(74, 'Äther-Kammern', { key: true })),
    mk(75, 8, 'Schatten-Teleporter',    'portal', makePortalVariant(75, 'Schatten-Teleporter', { relic: true })), // Relikt #8
    mk(76, 8, 'Dreifach-Runen',         'portal', flipTpl(TPL_PORTAL[0])),
    mk(77, 8, 'Spreng-Portal',          'portal', makePortalVariant(77, 'Spreng-Portal', { bomb: true })),
    mk(78, 8, 'Kristall-Archipel',      'portal', flipTpl(TPL_PORTAL[1])),
    mk(79, 8, 'Wasser-Runen-Sanktum',   'portal', makeMirrorVariant(79, 'Wasser-Runen-Sanktum', { waterPortal: true })),
    BOSSES[80],

    // === KAPITEL 9: Meister-Kombikammern (Level 81–90) ===
    mk(81, 9, 'Kammer des Lichts',      'vault', TPL_COMBO[0]),
    mk(82, 9, 'Spreng-Licht-Portal',    'vault', TPL_COMBO[1]),
    mk(83, 9, 'Wind-Phasen-Tresor',     'vault', TPL_COMBO[2]),
    mk(84, 9, 'Eis-Strahlen-Schrein',   'vault', TPL_COMBO[3]),
    mk(85, 9, 'Relikt-Sanktum',         'vault', makeMirrorVariant(85, 'Relikt-Sanktum', { waterPortal: true, bomb: true, relic: true })), // Relikt #9
    mk(86, 9, 'Spiegel-Katakombe',      'vault', flipTpl(TPL_COMBO[0])),
    mk(87, 9, 'Strom-Spreng-Labyrinth', 'vault', makeArrowVariant(87, 'Strom-Spreng-Labyrinth', { key: true, bomb: true })),
    mk(88, 9, 'Frost-Phasen-Spiegel',   'vault', makeMirrorVariant(88, 'Frost-Phasen-Spiegel', { ice: true, barrier: true })),
    mk(89, 9, 'Runen-Spreng-Bogen',     'vault', flipTpl(TPL_COMBO[1])),
    BOSSES[90],

    // === KAPITEL 10: Kristall-Zitadelle (Level 91–100) ===
    mk(91, 10, 'Zitadellen-Tor',        'citadel', makeMirrorVariant(91, 'Zitadellen-Tor', { barrier: true, ice: true })),
    mk(92, 10, 'Großmeister-Weiche',    'citadel', flipTpl(TPL_COMBO[2])),
    mk(93, 10, 'Frost-Licht-Kammer',    'citadel', flipTpl(TPL_COMBO[3])),
    mk(94, 10, 'Äther-Bruch',           'citadel', makePortalVariant(94, 'Äther-Bruch', { key: true, bomb: true })),
    mk(95, 10, 'Krone der Relikte',     'citadel', withRelic(TPL_COMBO[0], 1, 13)), // Relikt #10
    mk(96, 10, 'Diamant-Strömung',      'citadel', makeArrowVariant(96, 'Diamant-Strömung', { gems: true, bomb: true })),
    mk(97, 10, 'Vier-Elemente-Prüfung', 'citadel', makeColorVariant(97, 'Vier-Elemente-Prüfung', [3, 1, 4, 2], 'Steintafel: „Gras grüßt den Himmel, Sonne strahlt vor dem letzten Feuer.“', false)),
    mk(98, 10, 'Zitadellen-Prisma',     'citadel', makeMirrorVariant(98, 'Zitadellen-Prisma', { waterPortal: true, barrier: true })),
    mk(99, 10, 'Vorhof des Wächters',   'citadel', makeBombVariant(99, 'Vorhof des Wächters', { key: true, enemy: true })),
    BOSSES[100]
  ];

  G.WORLD = {
    start: { room: 'l1', x: 5, y: 13 },
    chapters: CHAPTERS,
    rooms: ROOMS.map(room=>({...room,...(G.CHAMBER_REMIX?.[room.num]||{})}))
  };
})(typeof window !== 'undefined' ? window : globalThis);
