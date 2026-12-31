window.SPIEL = {
  g: 1, id: 'plus-und-minus', name: 'Plus & Minus', namen: ['Plus', 'Minus'],
  demo: [
    { g: 1, karte: ['.....x..'], bloecke: [[2, 0]], start: [0, 7] },
    { g: 1, karte: ['...~.x.', '.######'], bloecke: [[2, 0], [1, 0]], start: [7, 6] },
    { g: 1, karte: ['#bp###', '...D.x'], bloecke: [[8, 0]], start: [6, 1] },
    { g: 1, karte: ['....x#', '.y....'], bloecke: [[2, 0], [9, 1]], start: [0, 6] }
  ]
};
document.title = window.SPIEL.name;
