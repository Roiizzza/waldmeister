(() => {
  const { puzzles, chapters, make, isCorrect } = window.MindShiftData;
  const STORAGE_KEY = "mindshift-progress-v01";
  const defaultState = { solved: [], score: 100, hints: [], current: 1, mistakes: {}, locks: {} };
  let state = loadState();
  let currentPuzzle = null;
  let currentAnswer = null;
  let memoryLocked = false;
  let category = null, completed = false, generation = 0, mazePos = [0,0];
  let lockTimer = null;

  const $ = (id) => document.getElementById(id);
  const views = [$("homeView"), $("gameView"), $("completeView")];

  function loadState() {
    try {
      const saved = JSON.parse(localStorage.getItem(STORAGE_KEY));
      return saved && Array.isArray(saved.solved) ? { ...defaultState, ...saved } : { ...defaultState };
    } catch { return { ...defaultState }; }
  }
  function saveState() { localStorage.setItem(STORAGE_KEY, JSON.stringify(state)); }
  function showView(view) { views.forEach(v => v.classList.toggle("active", v === view)); window.scrollTo({ top: 0, behavior: "smooth" }); }

  function updateHeader() {
    $("solvedCount").textContent = state.solved.length;
    $("scoreCount").textContent = state.score;
    const percent = state.solved.length;
    $("progressPercent").textContent = `${percent}%`;
    $("progressFill").style.width = `${percent}%`;
  }

  function renderHome() {
    generation++; clearInterval(lockTimer); memoryLocked=false; completed=false; updateHeader();
    const grid=$("levelGrid");
    $("continueButton").hidden = true;
    if(category===null){ grid.innerHTML=chapters.map((name,i)=>{const group=puzzles.filter(p=>p.chapter===i+1),done=group.filter(p=>state.solved.includes(p.id)).length;return `<button class="category-card" data-category="${i+1}"><span>${group[0].icon}</span><strong>${name}</strong><small>${done}/10 gelöst</small><i style="width:${done*10}%"></i></button>`;}).join("");grid.querySelectorAll("[data-category]").forEach(b=>b.onclick=()=>{category=Number(b.dataset.category);renderHome()}); }
    else {const group=puzzles.filter(p=>p.chapter===category);grid.innerHTML=`<button class="secondary-button" id="allCategories">← Alle Kategorien</button><h2>${chapters[category-1]}</h2><div class="chapter-grid">${group.map(p=>{const level=(p.id-1)%10+1,done=state.solved.includes(p.id),unlocked=level===1||done||state.solved.includes(p.id-1);return `<button class="level-tile ${p.boss?"boss":""} ${done?"solved":""}" data-level="${p.id}" ${unlocked?"":"disabled"}><span class="level-number">LEVEL ${level}${p.boss?" // BOSS":""}</span><span class="level-icon">${done?"✓":p.icon}</span><strong>${p.title}</strong><small>Schwierigkeit ${level}/10</small></button>`}).join("")}</div>`; $("allCategories").onclick=()=>{category=null;renderHome()};grid.querySelectorAll("[data-level]:not(:disabled)").forEach(b=>b.onclick=()=>openLevel(Number(b.dataset.level)));}
    showView($("homeView"));
  }
  function resolvePuzzle(base,rotate=false){const key=`mindshift-variant-${base.id}`;let v=Number(sessionStorage.getItem(key)||0);v=rotate?v+1:Math.floor(Math.random()*100000);sessionStorage.setItem(key,v);return make(base.id,v);}
  function openLevel(id) {
    const base = puzzles.find(p => p.id === id);
    currentPuzzle = base ? resolvePuzzle(base) : null;
    if (!currentPuzzle) return;
    generation++; completed=false; memoryLocked=false; category=currentPuzzle.chapter; state.current = id; saveState(); currentAnswer = currentPuzzle.type === "toggle" ? [...currentPuzzle.start] : []; mazePos=[0,0];
    $("levelTag").textContent = `${currentPuzzle.chapterTitle} // ${currentPuzzle.boss ? "BOSS" : "LEVEL"} ${(id-1)%10+1} / 10`;
    $("levelTitle").textContent = currentPuzzle.title;
    $("instruction").textContent = currentPuzzle.instruction;
    $("difficultyDots").innerHTML = Array.from({ length: 10 }, (_, i) => `<i class="${i < currentPuzzle.difficulty ? "on" : ""}"></i>`).join("");
    $("feedback").className = "feedback"; $("feedback").textContent = "";
    $("hintCost").textContent = state.hints.includes(id) ? "aktiv" : "−25";
    $("checkButton").disabled = false; $("checkButton").textContent = "Prüfen";
    renderPuzzle(); showView($("gameView")); applyActiveLock();
  }

  function renderPuzzle() {
    const p = currentPuzzle; const area = $("puzzleArea");
    if (p.type === "choice") {
      area.innerHTML = `${p.prompt ? `<div class="prompt-row">${p.prompt.map(x => `<span>${x}</span>`).join("")}</div>` : ""}
        ${p.statements ? `<div class="clue-list">${p.statements.map(x => `<p>${x}</p>`).join("")}</div>` : ""}
        <div class="option-grid">${p.options.map((x, i) => `<button class="option" data-value="${i}">${x}</button>`).join("")}</div>`;
      area.querySelectorAll(".option").forEach(btn => btn.addEventListener("click", () => { area.querySelectorAll(".option").forEach(b => b.classList.remove("selected")); btn.classList.add("selected"); currentAnswer = Number(btn.dataset.value); }));
    } else if (p.type === "input" || p.type === "multi") {
      area.innerHTML = `${p.prompt ? `<div class="mapping-list">${p.prompt.map(x => `<span>${x}</span>`).join("")}</div>` : ""}${p.clues ? `<div class="clue-list compact">${p.clues.map(x => `<p>${x}</p>`).join("")}</div>` : ""}<input class="code-input" id="answerInput" aria-label="Antwort" inputmode="${p.inputMode || "text"}" maxlength="${p.maxLength || 8}" placeholder="${p.placeholder || "Antwort"}" autocomplete="off">`;
      $("answerInput").addEventListener("input", e => currentAnswer = e.target.value);
    } else if (p.type === "order") {
      area.innerHTML = `<div class="order-output" id="orderOutput">Tippe den ersten Knoten</div><div class="node-field">${p.values.map(x => `<button class="node" data-value="${x}">${x}</button>`).join("")}</div>`;
      currentAnswer = [];
      area.querySelectorAll(".node").forEach(btn => btn.addEventListener("click", () => { if (btn.classList.contains("selected")) return; btn.classList.add("selected"); currentAnswer.push(Number(btn.dataset.value)); $("orderOutput").textContent = currentAnswer.join(" → "); }));
    } else if (p.type === "toggle") {
      area.innerHTML = `<div class="toggle-grid" style="grid-template-columns:repeat(${p.size},1fr)">${currentAnswer.map((v, i) => `<button class="light ${v ? "on" : ""}" data-index="${i}" aria-label="Zelle ${i + 1}"></button>`).join("")}</div>`;
      area.querySelectorAll(".light").forEach(btn => btn.addEventListener("click", () => toggleLight(Number(btn.dataset.index))));
    } else if (p.type === "memory") renderMemory();
    else if(p.type==="maze") renderMaze();
  }

  function renderMaze(){
    const p=currentPuzzle,area=$("puzzleArea"); 
    area.innerHTML=`<div class="maze-board" style="grid-template-columns:repeat(${p.grid.length},1fr)">${p.grid.flatMap((row,y)=>row.map((v,x)=>`<span class="${v==="■"?"wall":"path"} ${mazePos[0]===y&&mazePos[1]===x?"player":""}">${mazePos[0]===y&&mazePos[1]===x?"●":v==="Z"?"Z":v==="S"?"S":""}</span>`)).join("")}</div><div class="maze-controls"><button data-dir="U">↑</button><button data-dir="L">←</button><button data-dir="D">↓</button><button data-dir="R">→</button></div>`;
    area.querySelectorAll("[data-dir]").forEach(b=>b.onclick=()=>{if(completed)return;const d=b.dataset.dir,delta={U:[-1,0],D:[1,0],L:[0,-1],R:[0,1]}[d],y=mazePos[0]+delta[0],x=mazePos[1]+delta[1];if(p.grid[y]?.[x]&&p.grid[y][x]!=="■"){mazePos=[y,x];currentAnswer=p.grid[y][x]==="Z"?p.answer:"";renderMaze();}});
  }
  function toggleLight(index) {
    const size = currentPuzzle.size, row = Math.floor(index / size), col = index % size;
    [[row,col],[row-1,col],[row+1,col],[row,col-1],[row,col+1]].forEach(([r,c]) => { if (r >= 0 && r < size && c >= 0 && c < size) { const i = r * size + c; currentAnswer[i] = currentAnswer[i] ? 0 : 1; } });
    renderPuzzle();
  }

  function renderMemory() {
    const token=generation; const area = $("puzzleArea"); memoryLocked = true; currentAnswer = [];
    area.innerHTML = `<div class="memory-status" id="memoryStatus">Signal wird gesendet …</div><div class="memory-grid">${currentPuzzle.labels.map((x, i) => `<button class="memory-pad" data-value="${i}" disabled>${x}</button>`).join("")}</div>`;
    const pads = [...area.querySelectorAll(".memory-pad")];
    let delay = 400;
    currentPuzzle.sequence.forEach(value => { setTimeout(() => pads[value].classList.add("flash"), delay); setTimeout(() => pads[value].classList.remove("flash"), delay + 420); delay += 650; });
    setTimeout(() => { if(token!==generation||!$("memoryStatus"))return; memoryLocked = false; $("memoryStatus").textContent = "Jetzt wiederholen"; pads.forEach(pad => { pad.disabled = false; pad.addEventListener("click", () => { if (memoryLocked) return; currentAnswer.push(Number(pad.dataset.value)); pad.classList.add("tap"); setTimeout(() => pad.classList.remove("tap"), 180); $("memoryStatus").textContent = `${currentAnswer.length} / ${currentPuzzle.sequence.length}`; }); }); }, delay);
  }

  function checkAnswer() {
    if (completed) { if (state.solved.length===100)showComplete(); else if(currentPuzzle.boss)renderHome(); else openLevel(currentPuzzle.id+1); return; }
    if (memoryLocked || (state.locks[currentPuzzle.id]||0)>Date.now()) return;
    const feedback = $("feedback");
    if (currentAnswer === null || currentAnswer === "" || (Array.isArray(currentAnswer) && currentAnswer.length === 0)) { feedback.className = "feedback error"; feedback.textContent = "Wähle oder gib zuerst eine Antwort ein."; return; }
    if (!isCorrect(currentPuzzle, currentAnswer)) {
      flashScreen("error");
      const id = currentPuzzle.id;
      state.mistakes[id] = (state.mistakes[id] || 0) + 1;
      feedback.className = "feedback error";
      feedback.textContent = `Falsch – Versuch ${state.mistakes[id]} von 3. Neue Variante.`;
      document.querySelector(".game-card").classList.add("shake");
      setTimeout(() => document.querySelector(".game-card").classList.remove("shake"), 450);
      if (state.mistakes[id] >= 3) {
        state.mistakes[id] = 0; state.locks[id] = Date.now() + 60000; saveState(); applyActiveLock();
      } else {
        saveState();
        const base = puzzles.find(p => p.id === id);
        currentPuzzle = resolvePuzzle(base, true); generation++; memoryLocked=false; currentAnswer=currentPuzzle.type==="toggle"?[...currentPuzzle.start]:[]; mazePos=[0,0]; $("instruction").textContent=currentPuzzle.instruction; renderPuzzle();
      }
      return;
    }
    completed=true; flashScreen("success");
    state.mistakes[currentPuzzle.id] = 0; delete state.locks[currentPuzzle.id];
    if (!state.solved.includes(currentPuzzle.id)) { state.solved.push(currentPuzzle.id); state.score += 100 + currentPuzzle.difficulty * 20; state.solved.sort((a,b) => a-b); saveState(); }
    feedback.className = "feedback success"; feedback.textContent = currentPuzzle.explanation;
    $("checkButton").textContent = state.solved.length===100 ? "Abschließen" : currentPuzzle.boss ? "Zur Kategorie" : "Nächstes Level →";
    updateHeader();
  }

  function flashScreen(kind) {
    const className = kind === "success" ? "screen-success" : "screen-error";
    document.body.classList.remove("screen-success", "screen-error");
    void document.body.offsetWidth;
    document.body.classList.add(className);
    setTimeout(() => document.body.classList.remove(className), 700);
  }

  function applyActiveLock() {
    clearInterval(lockTimer);
    const id = currentPuzzle.id;
    const update = () => {
      const remaining = Math.ceil(((state.locks[id] || 0) - Date.now()) / 1000);
      if (remaining <= 0) {
        delete state.locks[id]; saveState(); clearInterval(lockTimer);
        $("checkButton").disabled = false; $("hintButton").disabled = false;
        $("checkButton").textContent = "Prüfen";
        return;
      }
      $("checkButton").disabled = true; $("hintButton").disabled = true;
      $("checkButton").textContent = `Gesperrt ${remaining}s`;
      $("feedback").className = "feedback error";
      $("feedback").textContent = "Drei Fehlversuche. Kurze Denkpause – danach geht es weiter.";
    };
    update();
    if ((state.locks[id] || 0) > Date.now()) lockTimer = setInterval(update, 1000);
  }

  function showHint() {
    const p = currentPuzzle;
    if (!state.hints.includes(p.id)) { state.hints.push(p.id); state.score = Math.max(0, state.score - 25); saveState(); }
    $("hintCost").textContent = "aktiv"; $("feedback").className = "feedback hint"; $("feedback").textContent = `Hinweis: ${p.hint}`; updateHeader();
  }
  function showComplete() { $("finalScore").textContent = state.score; showView($("completeView")); }

  $("continueButton").addEventListener("click", () => { const next = puzzles.find(p => !state.solved.includes(p.id)); next ? openLevel(next.id) : showComplete(); });
  $("homeButton").addEventListener("click", ()=>{category=null;renderHome()}); $("backButton").addEventListener("click", renderHome);
  $("restartButton").addEventListener("click", () => openLevel(currentPuzzle.id));
  $("hintButton").addEventListener("click", showHint); $("checkButton").addEventListener("click", checkAnswer);
  $("finishHomeButton").addEventListener("click", renderHome);
  $("resetProgressButton").addEventListener("click", () => $("confirmDialog").showModal());
  $("cancelReset").addEventListener("click", () => $("confirmDialog").close());
  $("confirmReset").addEventListener("click", () => { localStorage.removeItem(STORAGE_KEY); state = { solved: [], score: 100, hints: [], current: 1, mistakes: {}, locks: {} }; $("confirmDialog").close(); renderHome(); });
  renderHome();
})();





