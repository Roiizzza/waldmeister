/* Hand-authored remixes. Same campaign IDs and chapter unlocks. */
(function(G){
  'use strict';
  const rooms={};
  function chamber(n,name,theme,par,need,hints,raw,extras={}){
    const map=raw.trim().split('\n').map(l=>l.trim());
    if(map.length!==15||map.some(row=>row.length!==11)||map.join('').split('@').length!==2)throw Error('Kammer '+n+': Raster/Startpunkt falsch '+map.map(x=>x.length));
    const y=map.findIndex(row=>row.includes('@')),x=map[y].indexOf('@');map[y]=map[y].replace('@','.');
    rooms[n]={name,theme,par,need,hints,map,spawn:{x,y},layoutRevision:'remix-1',...extras};
  }
  chamber(1,'Das erste Siegel','stone',22,['push','gate'],[
    'Nur der Stein kann die goldene Druckplatte dauerhaft halten.',
    'Steine lassen sich schieben, aber nicht ziehen. Nähere dich dem Stein von Süden.',
    'Schiebe ihn nach oben. Gehe dann unter ihn und führe ihn über die Öffnung zur Platte.'
  ],`
###########
###########
#####c#####
#####G#####
###.....###
###....P###
###.....###
###.##..###
###.....###
###..B..###
###.....###
###.....###
###.....###
###..@..###
###########
  `,{startSword:false});
  chamber(3,'Eisweichen','ice',22,['ice','gem','gate'],[
    'Du rutschst auf Eis geradeaus und sammelst Splitter auch unterwegs.',
    'Die Steinränder stoppen dich. Nutze sie, um die nächste Reihe anzufahren.',
    'Hole die Splitter an den beiden seitlichen Ufern, bevor du nach Norden gehst.'
  ],`
###########
#####c#####
#####G#####
###.....###
##.IIIII.##
##III#III##
#jIIIII...#
###IIIII###
#...IIIIIj#
##III#III##
##.IIIII.##
##...#...##
###.....###
#####@#####
###########
  `);
  chamber(6,'Gewicht im Gegenlauf','stone',39,['push','gate'],[
    'Zwei Platten, zwei Blöcke. Starte an einer Flanke und plane den Zugang zur zweiten.',
    'Halte eine Spur frei, damit du hinter den zweiten Block gelangen kannst.',
    'Wenn du einen Block an die Außenwand drückst, hilft Rückgängig.'
  ],`
###########
#####c#####
#####G#####
###.....###
##..#.#..##
#..P...P..#
#.#.#.#.#.#
#.........#
#.B.#.#.B.#
#....#....#
#..#...#..#
#.........#
###.....###
#####@#####
###########
  `);
  chamber(8,'Frost als Werkzeug','ice',31,['slide','gate'],[
    'Der Stein gleitet über Eis genauso wie du.',
    'Am Nordrand halten Mauern den Stein direkt auf Höhe der Platte an.',
    'Sorge für eine gerade Linie zur goldenen Platte, bevor du ihn übers Eis schickst.'
  ],`

###########
#####c#####
#####G#####
#####.....#
#...P#....#
#IIIII.##.#
#IIIII....#
#IIIII###.#
#IIIII....#
#..B......#
#..##..##.#
#.........#
#...#...#.#
#####@#####
###########
  `);
  chamber(11,'Die zweite Furt','water',38,['splash','key','door'],[
    'Ein Stein im Wasser wird zur Brücke. Du brauchst beide Steine.',
    'Überquere zuerst den Kanal links, um den Schlüssel zu holen.',
    'Der rechte Stein ist für den Rückweg zur verschlossenen Tür.'
  ],`
###########
###########
#########c#
#########D#
#k..#.....#
#...#.#...#
#...#.....#
#~~~#~~~~~#
#.........#
#..B...B..#
#.........#
#.##...##.#
#.........#
#####@#####
###########
  `);
  chamber(16,'Brücke oder Gewicht?','water',38,['splash','push','gate'],[
    'Ein Stein muss ins Wasser, der andere auf die Druckplatte.',
    'Nur in der Mitte kannst du den Kanal von beiden Ufern erreichen.',
    'Baue erst die Furt. Führe den zweiten Stein über die Brücke und dann nach rechts.'
  ],`

###########
#####c#####
#####G#####
###.....###
###....P###
###.....###
####...####
#~~~~~~~###
####...####
###..B..###
###.....###
###.B...###
###.....###
#####@#####
###########
  `);
  chamber(18,'Verlorene Landzunge','water',44,['ice','splash','gem','gate'],[
    'Du brauchst einen Splitter auf jeder Uferseite. Suche erst den Weg zum linken Eisfeld.',
    'Ein Stein, der vom Eis ins Wasser rutscht, bleibt als Brücke liegen.',
    'Der andere Splitter liegt noch am Startufer. Hole ihn möglichst vor der Überfahrt.'
  ],`

###########
#####c#####
#####G#####
#..j......#
#IIIII#####
#.....#####
#~~~~~~~###
#..I...#..#
#..I...#j.#
#..I...#..#
#..B......#
#........##
#.##......#
#####@#####
###########
  `);
  chamber(24,'Orakel der Jahreszeit','color',51,['ding','gate'],[
    'Lies die Steintafel. Ihre Bilder stehen für Zahlen an den Schaltern.',
    'Grün ist Gras, Gelb die Sonne, Rot das Feuer, Blau der Himmel.',
    'Das Orakel will Grün → Gelb → Rot → Blau.'
  ],`

###########
#####c#####
#####G#####
#.........#
#3.......4#
#...#.#...#
#...#m#...#
#.........#
#....#....#
#.#.....#.#
#1.......2#
#.........#
###.....###
#####@#####
###########
  `,{order:[3,4,2,1],text:'Erst wächst das Gras. Die Sonne trocknet es, das Feuer entzündet es und zuletzt klärt sich der Himmel.'});
  chamber(27,'Kein Schritt zurück','ruin',33,['crumble','gem','gate'],[
    'Brüchige Felder brechen hinter dir weg. Plane den Rückweg vor dem Betreten.',
    'Jede Splitter-Nische hat zwei Verbindungen. Benutze nicht beide, bevor du den Splitter hast.',
    'Der mittlere Korridor ist sicher und führt zum Tor.'
  ],`
###########
#####c#####
#####G#####
#.........#
#xxx#.#xxx#
#..j#.#j..#
###x#.#x###
#...#.#...#
#.#xx.xx#.#
#...#.#...#
#xxx#.#xxx#
#.........#
###.....###
#####@#####
###########
  `);
  chamber(32,'Rot bleibt offen','barrier',34,['switch','key','door'],[
    'Rot ist anfangs fest, Blau offen. Ein Schalter kehrt beides um.',
    'Schalte um, um den Schlüssel hinter Rot zu holen. Gehe nicht nur durch Blau zum Ausgang.',
    'Der Schalter oben hilft dir, auf der anderen Seite wieder umzuschalten.'
  ],`
###########
#####c#####
#####D#####
#.........#
#.###b###.#
#.#..t..#.#
#k#.#.#.#.#
#r#.#.#.#.#
#.#.#.#.#.#
#.........#
###.###.###
#...t.....#
#.........#
#####@#####
###########
  `);
  chamber(36,'Phasenversatz','barrier',39,['switch','gem','gate'],[
    'Links und rechts liegt je ein Splitter hinter einer anderen Barriere.',
    'Schalte auf keinen Fall um, bevor du den zentralen Rückweg gesehen hast.',
    'Nimm zuerst den Splitter hinter Blau und benutze dann den Schalter für Rot.'
  ],`
###########
#####c#####
#####G#####
###.....###
#j#.....#j#
#.###.###.#
#.b.....r.#
#.###.###.#
#...#t#...#
#.#.#.#.#.#
#...#.#...#
###.....###
#.........#
#####@#####
###########
  `);
  chamber(43,'Windpost','wind',29,['arrow','gem','gate'],[
    'Pfeile tragen dich weiter, bis der Strom endet. Gegen die Spitze kommst du nicht hinein.',
    'Der Oststrom führt in die rechte, der Weststrom in die linke Nische.',
    'Zwei Splitter öffnen das Tor; die freie Mitte ist der Rückweg.'
  ],`

###########
#####c#####
#####G#####
#.........#
#.aaa.dd..#
#j###.###j#
#...#.#...#
###.#.#.###
#..n..ddd.#
#..n#.#...#
#..n#.#...#
#.........#
###.....###
#####@#####
###########
  `);
  chamber(48,'Kanal mit Rückenwind','wind',39,['arrow','splash','key','door'],[
    'Der Pfeil kann den Block bis an die Furt befördern. Es geht auch von Süden.',
    'Der Schlüssel ist am Westufer und kann nicht von der Tür aus erreicht werden.',
    'Ein Block im Wasser überbrückt die Furt; der Pfeil selbst ist keine Brücke.'
  ],`

###########
#########c#
#########D#
#..#......#
#k.#.###..#
#..#......#
#~~######n#
#n....#...#
#nB.......#
#.....#...#
#..##.#...#
#.........#
###.....###
#####@#####
###########
  `);
  chamber(54,'Zündstoff sparen','lava',40,['bomb','key','door'],[
    'Du brauchst die Bombe für die Wand vor dem Schlüssel, nicht für den Seitenstollen.',
    'Der Seitenstollen ist eine Sackgasse. Schau dir beide Seiten der Mauern an.',
    'Eine gesprengte Wand und der Türschlüssel reichen für den Hauptweg.'
  ],`
###########
#########c#
#########D#
#..#......#
#k.#.###..#
#..#......#
#X##.###..#
#....#..#.#
###..X..#.#
#M...#..#.#
#....#....#
###.....###
#.........#
#####@#####
###########
  `);
  chamber(58,'Licht im Sprengschacht','shrine',43,['bomb','mirror','gate'],[
    'Die Risswand versperrt den Lichtweg, nicht bloß einen Laufweg.',
    'Leite den Strahl am ersten Spiegel nach oben und am zweiten nach rechts.',
    'Sprenge die Wand im Nordgang zwischen den Spiegeln und dem Empfänger.'
  ],`

###########
#####c#####
#####G#####
#.........#
#.........#
#..\\..X.*.#
#.........#
#......#..#
#.........#
#.........#
#>.\\......#
#.........#
#....M....#
#####@#####
###########
  `);
  chamber(66,'Zwei Strahlen, ein Tor','shrine',40,['mirror','gate'],[
    'Beide Empfänger sind nötig. Die Lichtpfade laufen getrennt an den Wänden.',
    'Führe den linken Strahl nach Norden. Der rechte muss später noch nach links.',
    'Der dritte Spiegel steht nordöstlich. Lenke den rechten Strahl dort zum mittleren Empfänger.'
  ],`

###########
#####c#####
#####G#####
#.........#
##*##.#####
#.........#
#.........#
#....*../.#
#.........#
#.........#
#.........#
#>\\...../<#
#.........#
#####@#####
###########
  `);
  chamber(73,'Runen ohne Rückfahrt','portal',39,['teleport','gem','gate'],[
    'Gleiche Zeichen teleportieren dich zueinander, nicht zum nächsten beliebigen Portal.',
    'Das obere Tor erreichst du erst, wenn du auf beiden Inseln einen Splitter geholt hast.',
    'Der dritte Portaltyp bringt dich zur Zielinsel.'
  ],`

###########
#########c#
#########G#
#######..u#
#######.###
#..p#######
#j..#######
#...#######
#..q#######
###########
#..q#######
#j..###p..#
#..u###...#
#######.@.#
###########
  `);
  chamber(78,'Das Tor der zwei Runen','portal',46,['teleport','key','door'],[
    'Zum Schlüssel führt ein anderes Portal als zur Tür.',
    'Der direkte Gang im Südosten endet blind. Benutze die Runen.',
    'Teste, wohin beide Zeichen führen. Die Portale sind bidirektional.'
  ],`

###########
#########c#
#########D#
#######..q#
#######..##
#k...######
#....######
#p...######
###########
##...######
##.p.#...##
##........#
##.q....###
#####@#####
###########
  `);
  chamber(86,'Das Gegensiegel','vault',49,['push','mirror','gem','gate'],[
    'Das Tor verlangt drei Dinge: Platte, Licht und Splitter. Ein einzelnes Siegel genügt nicht.',
    'Der Splitter liegt östlich, der Stein gehört auf die Platte westlich der Mittelachse.',
    'Drehe den Spiegel am nördlichen Ende des Lichtwegs nach rechts zum Empfänger.'
  ],`

###########
#####c#####
#####G#####
#.........#
#..\\....*.#
#.........#
#......#..#
#P.......j#
#......#..#
#.B.......#
#..^......#
#.........#
###.....###
#####@#####
###########
  `,{allSeals:true});
  chamber(92,'Dreifache Prüfung','citadel',57,['switch','bomb','gem','mirror','gate'],[
    'Ein Pfad zum Splitter, ein Pfad für den Strahl. Beide sind nötig.',
    'Durch die roten und blauen Schranken gelangst du an die Bombe und zum Splitter.',
    'Sprenge die Wand im Lichtweg und richte den Spiegel auf den Empfänger.'
  ],`

###########
#####c#####
#####G#####
#.........#
#..\\..X.*.#
#.........#
##.....#..#
#j#....##.#
#r#....##.#
#.........#
#..^......#
#....t....#
#........b#
#####@###M#
###########
  `,{allSeals:true});
  chamber(84,'Der Eisstrom unter dem Licht','shrine',40,['splash','mirror','gate'],[
    'Der Strahl kommt über den Kanal, du noch nicht. Mach zuerst eine Brücke.',
    'Das Eis hilft dir, den Stein von Süden bis ins Wasser zu schieben.',
    'Stell dich am Nordufer neben den Spiegel und drehe ihn zum Empfänger.'
  ],`
###########
#####c#####
#####G#####
#.........#
#..\\....*.#
#.........#
#~~~~~~~~~#
#..I...#..#
#..I......#
#..I......#
#..B......#
#.........#
###^......#
#####@#####
###########
  `);
  chamber(94,'Der Preis der zweiten Rune','citadel',31,['teleport','bomb_pick','bomb','key','door'],[
    'Rune eins führt zu einer abgelegenen Kammer mit der Bombe.',
    'Hinter der Risswand findest du den Schlüssel und das zweite Portal.',
    'Die zweite Rune führt direkt vor die verschlossene Tür.'
  ],`
###########
#########c#
#########D#
#######..q#
#######..##
#p..#...###
#M..X.kq###
#...#...###
###########
#####...###
#####.#.###
#####.p.###
#####...###
#####@..###
###########
  `);
  chamber(97,'Die vier Zeugen','citadel',55,['ding','gem','mirror','gate'],[
    'Die Steintafel verrät die Reihenfolge. Die Runen sind nur eines von drei Siegeln.',
    'Feuer ist direkt nach Gras. Die Sonne steht nicht am Anfang. Der Himmel liegt hinter dem Feuer, aber noch vor der Sonne.',
    'Grün → Rot → Blau → Gelb. Danach müssen noch Licht und Splitter stimmen.'
  ],`
###########
#####c#####
#####G#####
#.........#
#..\\....*.#
#1.......4#
#.........#
#.....m...#
#j.......2#
#.........#
#..^......#
#...#..#..#
#3........#
#####@#####
###########
  `,{allSeals:true,order:[3,2,1,4],
    text:'Vier Zeugen traten vor. Das Feuer kam direkt nach dem Gras. Der Himmel trat nach dem Feuer ein, aber vor der Sonne.'});
  chamber(98,'Die Brücke, die zerfällt','citadel',48,['crumble','push','mirror','gate'],[
    'Der Übergang bricht hinter dir ein. Die Steinlast und der Lichtweg liegen jenseits der Fuge.',
    'Halte dich am Nordufer links, um den Stein von unten zu erreichen.',
    'Der Stein gehört auf die Platte. Für das Tor muss außerdem der Strahl nach rechts abbiegen.'
  ],`
###########
#####c#####
#####G#####
#.........#
#..\\....*.#
#P........#
#.........#
#.B^......#
#.........#
#####x#####
#.........#
#.....#...#
#.........#
#####@#####
###########
  `);
  G.CHAMBER_REMIX=rooms;
})(typeof window!=='undefined'?window:globalThis);
