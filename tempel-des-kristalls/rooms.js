/* 12-Raum-Tempel (4x3-Raster, rx: 0..3, ry: 0..2) + Geheime Bonus-Kammer (r12).
   Legende:
   # Wand   F Wandfackel   . Boden   I Eis   ~ Wasser   = Steinbrücke   P Druckplatte
   G Tor    D verschlossene Tür   S Bonus-Portal   B Steinblock
   k Schlüssel   w Schwert   c Kristall   j Edelstein   R Geheimes Relikt   m Steintafel
   x brüchiger Boden   r / b rote / blaue Barriere   t Kristallschalter
   1 2 3 4 Element-Farbschalter (1=Blau/Himmel, 2=Rot/Feuer, 3=Grün/Gras, 4=Gelb/Sonne)
   ^ v < > Lichtsender   / \ drehbarer Spiegel   * Kristall-Empfänger   p / q Runen-Teleporter
   e / E Gegner (waagerecht / senkrecht) */
(function (G) {
  G.WORLD = {
    start: { room: 'r0', x: 5, y: 13 },
    rooms: [
      {
        id: 'r0',
        name: 'Vorhalle',
        rx: 0, ry: 2,
        theme: 'stone',
        spawn: { x: 5, y: 13 },
        par: 48,
        hints: [
          'Sammle zuerst das Schwert unten links ein, falls dir der Wächter im Weg steht.',
          'Schiebe die beiden Steinblöcke nach links bzw. rechts um die Pfeiler herum auf die gelben Druckplatten.',
          'Sobald beide Platten gedrückt sind, öffnet sich das Gitter oben links zum Schlüssel für die Nordtür.'
        ],
        map: [
          '##F##D##F##',
          '#.k.#.....#',
          '#...G.....#',
          '#...#.....#',
          '#####.....#',
          '#.........#',
          '#.P.....P.#',
          '#.........#',
          '#..##.##..#',
          '#...B.B...#',
          '#....e....#',
          '#.#.....#.#',
          '#.........#',
          '#.w.....S.#',
          '##F#####F##'
        ]
      },
      {
        id: 'r1',
        name: 'Eishalle',
        rx: 0, ry: 1,
        theme: 'ice',
        spawn: { x: 5, y: 14 },
        clearOnExit: 'up',
        par: 30,
        text: 'Steintafel I (Eishalle): „Das Feuer entflammt nie als Erstes und nie als Letztes. Das Gras wächst vor dem Himmel.“',
        hints: [
          'Auf Eis rutschst du immer bis zum nächsten Hindernis. Der Schlüssel für die Nordtür liegt im Raum östlich von hier.',
          'Starte ab dem Eingang nach oben, rechts, oben, links, oben — so arbeitest du dich zur oberen Eisfläche vor.',
          'Lies oben links die Steintafel (A) und rutsche dann zum Ausgang im Osten. Mit dem Schlüssel kommst du von Osten schnell zur Nordtür.'
        ],
        map: [
          '##m##D##F##',
          '#IIIIIIIII#',
          '#IIIIIIIII#',
          '##III.II#I#',
          '#I#IIIIIII#',
          '#I#IIIIIII#',
          '#IIIIIIII##',
          '#IIIIIIIII.',
          '#I#IIII#II#',
          '#IIIII#II##',
          '#III###III#',
          '#II#IIIIII#',
          '##III#IIII#',
          '#IIII.IIII#',
          '##F##.##F##'
        ]
      },
      {
        id: 'r2',
        name: 'Wasserkammer',
        rx: 1, ry: 1,
        theme: 'water',
        spawn: { x: 0, y: 7 },
        par: 60,
        text: 'Steintafel II (Wasserkammer): „Die Sonne leuchtet direkt vor dem Feuer. Das Gras beginnt den Reigen.“',
        hints: [
          'Steinblöcke versinken im Wasser und bilden eine feste Brücke. Zwei Blöcke reichen für die Lücke in der Mitte.',
          'Schiebe zwei Blöcke nacheinander in Spalte 6 (Mitte) von unten nach oben in die beiden Wasserfelder.',
          'Oben erwarten dich der zweite Schlüssel, eine zweite Steintafel links und ein geheimes Relikt oben rechts!'
        ],
        map: [
          '#F#m####F##',
          '#........R#',
          '#....k....#',
          '#.........#',
          '#####~#####',
          '#####~#####',
          '#.........#',
          '..........#',
          '#.#.....#.#',
          '#.B.......#',
          '#.......B.#',
          '#...#.#...#',
          '#..B......#',
          '#.........#',
          '##F#####F##'
        ]
      },
      {
        id: 'r3',
        name: 'Halle der Farben',
        rx: 0, ry: 0,
        theme: 'color',
        spawn: { x: 5, y: 14 },
        par: 45,
        order: [3, 4, 2, 1],
        hints: [
          'Die vier Element-Schalter oben stehen für Himmel (Blau), Feuer (Rot), Gras (Grün) und Sonne (Gelb).',
          'Laut den beiden Tafeln (📜) beginnt Gras (Grün), und Sonne (Gelb) kommt direkt vor Feuer (Rot), das nicht Letztes sein darf.',
          'Die richtige Reihenfolge ist: Grün (Gras) → Gelb (Sonne) → Rot (Feuer) → Blau (Himmel).'
        ],
        map: [
          '#F1#2#3#4F#',
          '#.........#',
          '#.........#',
          '#.##...##.#',
          '#.........#',
          '#....e....#',
          '#..#...#..#',
          '#.........G',
          '#.........#',
          '#.##...##.#',
          '#.........#',
          '#....e....#',
          '#.E.......#',
          '#........R#',
          '##F##.##F##'
        ]
      },
      {
        id: 'r4',
        name: 'Brüchiger Boden',
        rx: 1, ry: 0,
        theme: 'ruin',
        spawn: { x: 0, y: 7 },
        par: 28,
        hints: [
          'Jedes rissige Feld bricht weg, sobald du es verlässt. Sammle alle 4 Edelsteine, um das Osttor zu öffnen.',
          'Hol dir zuerst den Edelstein ganz oben links, bevor du in die Mitte gehst — von dort kommst du sauber nach unten.',
          'Route: Links rein → hoch zum oberen Stein → nach rechts und in die Mitte absteigen → unteren Stein holen → über das Ostfeld zum Tor.'
        ],
        map: [
          '##F#####F##',
          '###########',
          '###########',
          '##xxxj#####',
          '##xxxx#x###',
          '##xx#######',
          '##xxx#x####',
          '..xjxxxxx.G',
          '##x##xx#x##',
          '###x#xj#x##',
          '##xxxxx####',
          '##xx#xx####',
          '###########',
          '###########',
          '##F#####F##'
        ]
      },
      {
        id: 'r5',
        name: 'Gefrorener Schrein',
        rx: 2, ry: 0,
        theme: 'ice',
        spawn: { x: 0, y: 7 },
        par: 44,
        hints: [
          'Beide Steinblöcke müssen auf die gelben Druckplatten oben rechts gleiten.',
          'Schiebe zuerst den rechten Block nach oben auf die obere Platte, bevor du den linken Block über die Eisbahn holst.',
          'Nutze die kleinen Steinpfeiler als Stopper, um den linken Block nach oben rechts in Position zu lenken.'
        ],
        map: [
          '##F#####F##',
          '#.#I#II#I##',
          '#.I#IIIIIP#',
          '#.####IIIP#',
          '#.IIIIII#I#',
          '#.I#IIIIII#',
          '#.#II#I#II#',
          '..###I#I#B#',
          '#.#III#III#',
          '#.I#IIII#I#',
          '#.IBIIIIII#',
          '#.I##IIIII#',
          '#.III#IIII#',
          '#.........G',
          '##F#####F##'
        ]
      },
      {
        id: 'r6',
        name: 'Eisbrücke',
        rx: 3, ry: 0,
        theme: 'ice',
        spawn: { x: 0, y: 13 },
        clearOnExit: 'down',
        par: 48,
        hints: [
          'Der Ausgang im Süden liegt hinter einem Wassergraben. Nutze den freien Gang links, um in die Eishalle hinaufzugehen.',
          'Schiebe den oberen Block nach rechts an die Wand, dann hinunter, nach links gegen den Mittelpfeiler — und geradeaus nach Süden ins Wasser.',
          'Den zweiten Block schiebst du nach links, dann hinunter bis zum Stopper, nach rechts in die Mitte und nach Süden über die erste Brücke ins zweite Wasserfeld.'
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
          '....#.#..R#',
          '##F##.##F##'
        ]
      },
      {
        id: 'r7',
        name: 'Barrieren-Labyrinth',
        rx: 3, ry: 1,
        theme: 'barrier',
        spawn: { x: 5, y: 0 },
        clearOnExit: 'down',
        par: 40,
        hints: [
          'Rote und blaue Barrieren wechseln mit den Kristallschaltern (A). Du kannst nur umschalten, wenn du auf sicherem Steinboden stehst.',
          'Starte oben links durch die blauen Durchgänge zum West-Schalter und schalte dort auf Rot um.',
          'Quere bei Rot die Mitte nach Osten zum Ost-Schalter, schalte zurück auf Blau und folge dem Südost-Gang bis zum Ausgang.'
        ],
        map: [
          '##F##.##F##',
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
          '#####b#####',
          '##F##.##F##'
        ]
      },
      {
        id: 'r8',
        name: 'Steinlabyrinth',
        rx: 3, ry: 2,
        theme: 'stone',
        spawn: { x: 5, y: 0 },
        par: 50,
        hints: [
          'Alle drei Druckplatten müssen belegt werden, um das Westtor zu öffnen. Blöcke lassen sich nur schieben, nie ziehen.',
          'Der obere Block gehört direkt ein Feld nach unten auf die rechte obere Platte. Der untere linke Block kommt ein Feld hoch auf die untere Platte.',
          'Den unteren rechten Block schiebst du links in die Mittelgasse und dann geradeaus nach oben auf die mittlere Platte.'
        ],
        map: [
          '##F##.##F##',
          '#........R#',
          '#........##',
          '#......B#.#',
          '#....P.P..#',
          '#......#..#',
          '###.#.#...#',
          'G......#..#',
          '#.#...#...#',
          '#.......#.#',
          '#...#.....#',
          '#..#P.##..#',
          '#...B.B...#',
          '#.........#',
          '##F#####F##'
        ]
      },
      {
        id: 'r9',
        name: 'Kristall-Weiche',
        rx: 2, ry: 2,
        theme: 'barrier',
        spawn: { x: 10, y: 7 },
        par: 54,
        hints: [
          'Beide Steinblöcke müssen auf die Druckplatten links, um das Westtor zum letzten Schlüssel zu öffnen. Danach wartet oben die finale Tempeltür.',
          'Solange Blau offen ist, kannst du unten durch den blauen Gang gelangen und den unteren Block nach links auf die untere Platte schieben.',
          'Gehe danach durch den blauen Durchgang in die Nordost-Kammer, schalte dort auf Rot um und schiebe den oberen Block durch die roten Felder auf die obere Platte.'
        ],
        map: [
          '##F##D##F##',
          '#....r....#',
          '#.P..r.B..#',
          '#....r..t.#',
          '###r###b###',
          '#....t....#',
          '#.........#',
          'G..........',
          '#.........#',
          '#....t....#',
          '###b###r###',
          '#....b..t.#',
          '#.P..b.B..#',
          '#R...b....#',
          '##F#####F##'
        ]
      },
      {
        id: 'r10',
        name: 'Wächter-Gewölbe',
        rx: 1, ry: 2,
        theme: 'vault',
        spawn: { x: 10, y: 7 },
        par: 50,
        hints: [
          'Sammle alle 4 Edelsteine auf dem brüchigen Boden ein, um das Gitter oben rechts zum Meisterschlüssel zu öffnen.',
          'Nutze das Schwert gegen den Wächter auf der Mittelinsel und plane deine Route so, dass du wieder rechts auf festem Boden ankommst.',
          'Nach dem Öffnen des Gitters gehst du über den sicheren rechten Steingang zum Schlüssel und direkt zurück zur Kristall-Weiche.'
        ],
        map: [
          '##F#####F##',
          '######..k.#',
          '##jxx#....#',
          '##x#x###G##',
          '##x#xxx#..#',
          '##xx##x#..#',
          '##j#..x#..#',
          '##x#e.x....',
          '##x#..x#..#',
          '##xx##x#..#',
          '##x#xxx#..#',
          '##jxx#xj..#',
          '###########',
          '###########',
          '##F#####F##'
        ]
      },
      {
        id: 'r11',
        name: 'Kristallschrein',
        rx: 2, ry: 1,
        theme: 'shrine',
        spawn: { x: 5, y: 14 },
        boss: { x: 5, y: 5 },
        par: 45,
        hints: [
          'Der Kristallwächter trägt einen unverwundbaren Schild! Drehe einen der unteren Kristallspiegel (A), um das goldene Schreinlicht auf ihn zu lenken.',
          'Sobald der Lichtstrahl seinen Schild bricht, schlage sofort mit dem Schwert zu — oder halte den Strahl kurz auf ihm.',
          'Weiche den orange leuchtenden Boden-Warnungen aus und wiederhole das Spiegel-Manöver in allen 3 Phasen, bis der Tempelkristall frei ist!'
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
          '#.........#',
          '#.........#',
          '#F.......F#',
          '##F##.##F##'
        ]
      },
      {
        id: 'r12',
        name: 'Kammer des Lichts',
        rx: 0, ry: 3,
        theme: 'shrine',
        bonus: true,
        spawn: { x: 5, y: 13 },
        par: 46,
        hints: [
          'Nutze die beiden Runen-Teleporter unten, um die beiden oberen Spiegel-Inseln über dem Wasser zu erreichen.',
          'Richte alle vier Spiegel so aus, dass der Strahl links hoch, über das Wasser nach rechts, dann hinunter und nach links zum Empfänger-Kristall fliegt.',
          'Vergiss nicht, den Steinblock aus dem unteren Lichtstrahl auf die gelbe Druckplatte zu schieben — erst dann öffnet sich die Schatzkammer!'
        ],
        map: [
          '##F#####F##',
          '#...~~~...#',
          '#.\\.~~~./.#',
          '#.p.~~~.q.#',
          '##~##~##~##',
          '#...#R#...#',
          '#...#G#...#',
          '#.........#',
          '>.\\.......#',
          '#...*.B.\\.#',
          '#.........#',
          '#.....P...#',
          '#.p.....q.#',
          '#.........#',
          '##F##.##F##'
        ]
      }
    ]
  };
})(typeof window !== 'undefined' ? window : globalThis);
