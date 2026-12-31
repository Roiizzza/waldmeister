window.SPIEL = {
  g: 0, id: 'schub-und-zug', name: 'Schub & Zug', namen: ['Schub', 'Zug'],
  demo: [
    { g: 0, karte: ['...g.x.'], bloecke: [[2, 0]], start: [1, 4] },
    { g: 0, karte: ['#bp####', '...D.x.'], bloecke: [[9, 0]], start: [8, 1] },
    { g: 0, karte: ['#..#####', '....~.x.', '#..#####'], bloecke: [[11, 0], [18, 0]], start: [10, 1] },
    { g: 0, karte: ['...g.x.', '...g.y.'], bloecke: [[2, 0], [9, 1]], start: [1, 4] }
  ]
};
document.title = window.SPIEL.name;
