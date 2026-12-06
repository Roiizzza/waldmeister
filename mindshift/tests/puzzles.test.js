const test = require("node:test");
const assert = require("node:assert/strict");
const { puzzles, chapters, isCorrect } = require("../puzzles.js");

test("campaign contains 100 sequential levels in ten chapters", () => {
  assert.equal(puzzles.length, 100);
  assert.equal(chapters.length, 10);
  assert.deepEqual(puzzles.map(p => p.id), Array.from({ length: 100 }, (_, i) => i + 1));
  for (let chapter = 1; chapter <= 10; chapter++) assert.equal(puzzles.filter(p => p.chapter === chapter).length, 10);
});

test("every tenth level is a difficulty-five boss", () => {
  const bosses = puzzles.filter(p => p.boss);
  assert.deepEqual(bosses.map(p => p.id), [10,20,30,40,50,60,70,80,90,100]);
  bosses.forEach(p => assert.equal(p.difficulty, 5));
  puzzles.filter(p => p.id % 10 !== 0).forEach(p => assert.equal(p.boss, false));
});

test("all levels include complete player-facing copy", () => {
  for (const puzzle of puzzles) {
    assert.ok(puzzle.title.length > 3, `title ${puzzle.id}`);
    assert.ok(puzzle.instruction.length > 10, `instruction ${puzzle.id}`);
    assert.ok(puzzle.hint.length > 8, `hint ${puzzle.id}`);
    assert.ok(puzzle.explanation.length > 8, `explanation ${puzzle.id}`);
  }
});

test("all canonical answers are accepted", () => {
  for (const puzzle of puzzles) assert.equal(isCorrect(puzzle, puzzle.answer ?? puzzle.sequence), true, `level ${puzzle.id}`);
});

test("representative wrong answers are rejected for every level", () => {
  for (const puzzle of puzzles) {
    let wrong = "definitely-wrong";
    if (puzzle.type === "choice") wrong = (Number(puzzle.answer) + 1) % puzzle.options.length;
    if (puzzle.type === "order") wrong = [...puzzle.answer].reverse();
    if (puzzle.type === "memory") wrong = [];
    if (puzzle.type === "toggle") wrong = Array(9).fill(0);
    assert.equal(isCorrect(puzzle, wrong), false, `level ${puzzle.id}`);
  }
});

test("every generated light board is solvable", () => {
  for (const puzzle of puzzles.filter(p => p.type === "toggle")) {
    let solved = false;
    for (let mask = 0; mask < 512 && !solved; mask++) {
      const board = [...puzzle.start];
      for (let index = 0; index < 9; index++) if ((mask >> index) & 1) {
        const row = Math.floor(index / 3), col = index % 3;
        for (const [r, c] of [[row,col],[row-1,col],[row+1,col],[row,col-1],[row,col+1]])
          if (r >= 0 && r < 3 && c >= 0 && c < 3) board[r * 3 + c] ^= 1;
      }
      solved = isCorrect(puzzle, board);
    }
    assert.equal(solved, true, `level ${puzzle.id}`);
  }
});

test("campaign uses all supported interaction formats", () => {
  assert.deepEqual(new Set(puzzles.map(p => p.type)), new Set(["choice", "input", "memory", "toggle", "order", "multi"]));
});



