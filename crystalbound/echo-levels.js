(function (G) {
  G.ECHO_LEVELS = [
    {name:'Der erste Nachhall',tip:'Geh auf die Platte A und setze dort dein Echo.',rows:[
      '#########',
      '#..a#.*X#',
      '#...A...#',
      '#@..#...#',
      '#########']},
    {name:'Gegenlicht',tip:'Hol den Splitter links, bevor du den Ausgang erreichst.',rows:[
      '###########',
      '#a...#...X#',
      '#.##.#.#..#',
      '#.@..A.#*.#',
      '#.##.#....#',
      '#.*..#....#',
      '###########']},
    {name:'Das Gegengewicht',tip:'Du hast nur ein Echo. Der Stein kann die zweite Platte halten.',rows:[
      '###########',
      '#a...#..#X#',
      '#....A..B.#',
      '#.O..#..#*#',
      '#.b..#..#.#',
      '#@...#..#.#',
      '###########']},
    {name:'Falscher Heimweg',tip:'Pfeile lassen dich nur in ihrer Richtung vom Feld gehen.',rows:[
      '###########',
      '#a←..#...X#',
      '#.##.#..*.#',
      '#..↓.A....#',
      '###..#.##.#',
      '#@...#....#',
      '###########']},
    {name:'Ein Griff durchs Nichts',tip:'Gleiche Portalzeichen sind verbunden. Suche die Platte auf der anderen Seite der Mauer.',rows:[
      '###########',
      '#..P#..*.X#',
      '#a..###A###',
      '#####.....#',
      '#@.P......#',
      '#.........#',
      '###########']},
    {name:'Weg der Last',tip:'Stell dich so zum Stein, dass du ihn nicht in die Ecke schiebst.',rows:[
      '############',
      '#a...#..#*X#',
      '#...OA..B..#',
      '#....#.b####',
      '#.##.#..#..#',
      '#....#..#..#',
      '#@...#..#..#',
      '############']},
    {name:'Die tiefe Kammer',tip:'Das Echo hält ein Tor in der Vorhalle. Der Stein gehört schon in den Mittelgang.',rows:[
      '#############',
      '#...a#..*#..#',
      '#..O.A...B.X#',
      '#....#..b#..#',
      '#@.*.#...#..#',
      '#############']},
    {name:'Prisma der Umwege',tip:'Du kannst den Stein im Mittelgang umkreisen. Das Portal versetzt dich ohne den Stein.',rows:[
      '#############',
      '#a..#..*#P.X#',
      '#...A.O.B...#',
      '#...#.b.#####',
      '#...#...#P.##',
      '#@..#...#*..#',
      '#...#...#...#',
      '#############']
    },
    {name:'Drei Siegel',tip:'Zwei Steine, ein Echo. Öffne jedes Siegel, bevor du dich einschließt.',rows:[
      '###############',
      '#a...#.*.#...X#',
      '#...OA...B....#',
      '#....#..b###C##',
      '#@O.c#...#.*..#',
      '#....#...#....#',
      '###############']},
    {name:'Das letzte Echo',tip:'Plane den Weg über alle Splitter. Mit Rückgängig kannst du auch ein Echo zurückholen.',rows:[
      '###############',
      '#a←..#..*#..*X#',
      '#...OA...B....#',
      '#....#..b###C##',
      '#@O.c#...#.*..#',
      '#P.P.#...#....#',
      '###############']}
  ];
})(typeof window!=='undefined'?window:globalThis);
