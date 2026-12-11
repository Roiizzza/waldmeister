// Bully – zentrale Konstanten. Alle Längen in Metern, Zeiten in Sekunden.
// Koordinaten: x = Längsachse (Tore bei ±GOAL_X), z = Querachse, y = Höhe.
// Team 0 (Heim, du) greift Richtung +x an, Team 1 (Gast) Richtung -x.

export const RINK = {
  L: 30,          // halbe Länge bis zur Bande
  W: 13,          // halbe Breite
  R: 8.5,         // Eckradius
  GOAL_X: 26.6,   // Torlinie
  GOAL_HW: 0.915, // halbe Torbreite
  GOAL_H: 1.22,   // Torhöhe
  GOAL_D: 1.1,    // Tiefe des Netzes
  BLUE: 7.6,      // blaue Linie
  BOARD_H: 1.07,
  GLASS_H: 1.85,
  CREASE_R: 1.83,
};

export const DOTS = {
  center: [0, 0],
  endX: 20.4,
  neutralX: 6.1,
  z: 6.7,
};

export const PHYS = {
  puckR: 0.038,
  puckFric: 0.75,     // m/s² Gleitreibung auf dem Eis
  puckDrag: 0.035,    // Luft/Eis-Widerstand proportional zur Geschwindigkeit
  grav: 9.81,
  boardRest: 0.55,
  skaterR: 0.42,
  accel: 7.2,
  brake: 13,
  glide: 0.9,         // Abbremsen ohne Eingabe
  maxSpeed: 8.0,
  sprintSpeed: 10.0,
  bladeDist: 1.05,
  bladeSide: 0.26,
  pickupR: 0.6,
  receiveR: 0.95,
  pokeReach: 1.75,
  goalieSpeed: 3.6,
};

export const DIFF = {
  leicht: { speed: 0.84, react: 0.42, shotErr: 0.55, poke: 0.35, check: 0.0, goalieSpeed: 2.7, goalieDelay: 0.26, goalieSize: 0.9, decide: 0.45, passErr: 0.9 },
  normal: { speed: 0.94, react: 0.28, shotErr: 0.35, poke: 0.5, check: 0.25, goalieSpeed: 3.4, goalieDelay: 0.18, goalieSize: 1.0, decide: 0.3, passErr: 0.55 },
  schwer: { speed: 1.02, react: 0.16, shotErr: 0.2, poke: 0.65, check: 0.55, goalieSpeed: 4.1, goalieDelay: 0.11, goalieSize: 1.08, decide: 0.18, passErr: 0.3 },
};

export const DEFAULTS = {
  periodMin: 3,
  periods: 3,
  offside: false,
  icing: false,
  overtime: 'sd',      // 'sd' = Sudden Death, 'none' = Unentschieden möglich
  difficulty: 'normal',
  role: 'skater',      // 'skater' | 'goalie'
  sens: 1,
  invertY: false,
  quality: 'hoch',
  marker: true,
  sound: true,
};

export const TEAMS = [
  { name: 'Bully', short: 'BUL', color: 0x1f6fd6, color2: 0xf2f4f7, css: '#2f80ed' },
  { name: 'Frost', short: 'FRO', color: 0xd63a2f, color2: 0x1b1b1f, css: '#e2483d' },
];

export const STORE_KEY = 'bully:settings';
