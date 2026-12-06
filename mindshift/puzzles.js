(function (root) {
  const chapters = ["Muster", "Zahlenlogik", "Visuelle Logik", "Gedächtnis", "Schaltlogik", "Sprachcodes", "Aussagenlogik", "Raum & Wege", "Wahrscheinlichkeit", "Finale"];
  const icons = ["◌", "∑", "◇", "⌁", "⊞", "⌗", "◈", "⌘", "⚄", "✦"];
  const words = ["MIND", "LOGIC", "BRAIN", "SHIFT", "NEON", "CODE", "FOCUS", "THINK", "NEXUS", "FINAL"];
  const sumWord = word => [...word].reduce((sum, char) => sum + char.charCodeAt(0) - 64, 0);
  const choiceOptions = (answer, step = 2) => {
    const values = [answer - step, answer, answer + step, answer + step * 2];
    const offset = Math.abs(answer) % 4;
    const options = values.map((_, i) => values[(i + offset) % 4]);
    return { options: options.map(String), answer: options.indexOf(answer) };
  };

  function sequenceLevel(id, n, boss) {
    const start = 2 + n, gap = 2 + n;
    const seq = Array.from({ length: 5 }, (_, i) => start + gap * i + i * (i - 1));
    const answerValue = start + gap * 5 + 20;
    return { id, title: boss ? "Musterarchitekt" : "Sequenzsprung", type: "choice", prompt: [...seq.map(String), "?"], ...choiceOptions(answerValue, n + 1), instruction: boss ? "Entschlüssle die wachsenden Abstände. Zwei Regeln wirken gleichzeitig." : "Welche Zahl setzt die Folge logisch fort?", hint: `Die Abstände beginnen bei ${gap} und wachsen jeweils um 2.`, explanation: `Der nächste Abstand ist ${gap + 8}; damit folgt ${answerValue}.` };
  }
  function numberLevel(id, n, boss) {
    const add = n + 2, input = n + 5, answer = input * (input + add);
    return { id, title: boss ? "Zahlenreaktor" : "Zahlenkern", type: "input", inputMode: "numeric", placeholder: "?", prompt: [2,3,4].map(x => `${x} → ${x * (x + add)}`).concat(`${input} → ?`), answer: String(answer), instruction: boss ? "Finde die verborgene Funktion. Der Abstand allein reicht nicht." : "Entschlüssle die Rechenregel.", hint: `Multipliziere jede Zahl mit der Zahl, die um ${add} größer ist.`, explanation: `${input} × ${input + add} = ${answer}.` };
  }
  function visualLevel(id, n, boss) {
    const sets = [["↗","↘","↙","↖","→"],["◐","◓","◑","◒","●"],["△","▽","△","▽","□"],["└","┌","┐","┘","┼"],["◇","◆","◇","◆","○"]];
    const options = sets[n % sets.length];
    return { id, title: boss ? "Matrixbruch" : "Fremdsignal", type: "choice", prompt: options, options, answer: 4, instruction: boss ? "Vier Zeichen bilden eine Transformationsgruppe. Welches gehört nicht dazu?" : "Welches Symbol verletzt die gemeinsame Regel?", hint: "Betrachte Rotation, Füllung und Form getrennt.", explanation: `${options[4]} gehört nicht zur Transformation der ersten vier Zeichen.` };
  }
  function memoryLevel(id, n, boss) {
    const length = boss ? 10 : 4 + Math.ceil(n / 2), sequence = Array.from({ length }, (_, i) => (i * (n + 2) + n + i * i) % 4);
    return { id, title: boss ? "Echosturm" : "Echokammer", type: "memory", labels: ["I","II","III","IV"], sequence, instruction: boss ? "Merke dir die lange Impulskette. Sie wird nur einmal gesendet." : "Merke dir den Impuls und wiederhole ihn.", hint: `Gruppiere die ${length} Signale in Zweierpaare.`, explanation: "Die vollständige Impulsfolge wurde korrekt reproduziert." };
  }
  function toggleLevel(id, n, boss) {
    const starts = [[1,0,1,0,1,0,1,0,1],[0,1,0,1,0,1,0,1,0],[1,1,0,0,1,0,0,1,1],[0,0,1,1,0,1,1,0,0],[1,0,0,0,1,0,0,0,1]];
    return { id, title: boss ? "Reaktorkern" : "Binärlicht", type: "toggle", size: 3, start: starts[n % starts.length], answer: Array(9).fill(1), instruction: boss ? "Synchronisiere den Reaktor. Jeder Impuls kippt einen Knoten und seine Nachbarn." : "Schalte alle Zellen ein.", hint: "Arbeite zeilenweise und beobachte die direkten Nachbarn.", explanation: "Alle neun Knoten senden synchron." };
  }
  function languageLevel(id, n, boss) {
    const word = words[n], answer = sumWord(word);
    return { id, title: boss ? "Chiffrenmeister" : "Codebruch", type: "input", inputMode: "numeric", placeholder: "Code", prompt: [[...word].join(" + ")], answer: String(answer), instruction: boss ? "A=1 bis Z=26. Berechne den vollständigen Schlüssel." : "A=1 bis Z=26. Addiere alle Buchstabenwerte.", hint: [...word].map(c => `${c}=${c.charCodeAt(0)-64}`).join(", "), explanation: `${word} ergibt den Code ${answer}.` };
  }
  function statementLevel(id, n, boss) {
    const names = ["Ava", "Bo", "Cy", "Dex"], answer = n % 4, options = [...names];
    const statements = names.map((name, i) => `${name}: ›Der Kern ist ${i === answer ? "nicht " : ""}bei ${names[answer]}.‹`);
    return { id, title: boss ? "Wahrheitslabyrinth" : "Wahrheitsmatrix", type: "choice", statements, options, answer, instruction: boss ? "Genau drei Aussagen sind wahr. Bei wem liegt der Kern?" : "Nur eine Person besitzt den Kern. Nutze die Aussagen.", hint: `Teste ${names[answer]} als Besitzer und prüfe alle Aussagen.`, explanation: `Nur ${names[answer]} erfüllt die vorgegebene Aussagenstruktur.` };
  }
  function orderLevel(id, n, boss) {
    const seed = n + 3, answer = Array.from({ length: boss ? 9 : 6 }, (_, i) => seed + i * i + i * seed).sort((a,b) => a-b);
    const values = [...answer].sort((a,b) => ((a * 7 + n) % 11) - ((b * 7 + n) % 11));
    return { id, title: boss ? "Hyperpfad" : "Neuronaler Pfad", type: "order", values, answer, instruction: boss ? "Aktiviere alle Knoten in streng aufsteigender Reihenfolge." : "Aktiviere die Knoten vom kleinsten zum größten Wert.", hint: "Suche immer den kleinsten noch nicht aktivierten Wert.", explanation: `Der korrekte Pfad lautet ${answer.join(" → ")}.` };
  }
  function probabilityLevel(id, n, boss) {
    const red = 2 + n, blue = 5 + n, total = red + blue, options = [`${red}/${total}`, `${blue}/${total}`, `1/${total}`, `${red + 1}/${total}`];
    return { id, title: boss ? "Risiko-Protokoll" : "Wahrscheinlichkeitskern", type: "choice", options, answer: 0, instruction: boss ? `Eine Kapsel enthält ${red} rote und ${blue} blaue Chips. Wie groß ist die Chance auf Rot?` : `${red} rote und ${blue} blaue Chips: Wie groß ist die Chance auf Rot?`, hint: "Günstige Ergebnisse geteilt durch alle möglichen Ergebnisse.", explanation: `${red} von ${total} Chips sind rot: ${red}/${total}.` };
  }
  function finalLevel(id, n, boss) {
    if (boss) return { id, title: "MindShift Omega", type: "multi", inputMode: "numeric", maxLength: 3, placeholder: "000", clues: ["682 — eine Ziffer korrekt und richtig platziert", "614 — eine korrekt, aber falsch platziert", "206 — zwei korrekt, beide falsch platziert", "738 — keine korrekt", "780 — eine korrekt, aber falsch platziert"], answer: "042", instruction: "Finaler Systemcode: Verbinde alle fünf Hinweise.", hint: "Aus 738 folgt, dass 7, 3 und 8 ausgeschlossen sind.", explanation: "Der finale Code lautet 042." };
    return [sequenceLevel, numberLevel, visualLevel, memoryLevel, toggleLevel, languageLevel, statementLevel, orderLevel, probabilityLevel][n % 9](id, n + 2, false);
  }

  const factories = [sequenceLevel, numberLevel, visualLevel, memoryLevel, toggleLevel, languageLevel, statementLevel, orderLevel, probabilityLevel, finalLevel];
  const puzzles = [];
  for (let chapter = 0; chapter < 10; chapter++) for (let index = 0; index < 10; index++) {
    const id = chapter * 10 + index + 1, boss = index === 9;
    puzzles.push({ chapter: chapter + 1, chapterTitle: chapters[chapter], icon: icons[chapter], difficulty: boss ? 5 : Math.min(5, 1 + Math.floor(id / 25)), boss, ...factories[chapter](id, index, boss) });
  }

  function isCorrect(puzzle, value) {
    if (puzzle.type === "order") return JSON.stringify(value) === JSON.stringify(puzzle.answer);
    if (puzzle.type === "toggle") return value.every((v, i) => v === puzzle.answer[i]);
    if (puzzle.type === "memory") return JSON.stringify(value) === JSON.stringify(puzzle.sequence);
    return String(value).trim().toLowerCase() === String(puzzle.answer).trim().toLowerCase();
  }
  const api = { puzzles, chapters, isCorrect };
  root.MindShiftData = api;
  if (typeof module !== "undefined" && module.exports) module.exports = api;
})(typeof globalThis !== "undefined" ? globalThis : this);



