const STORAGE_KEY = "tip-taip-toe-learning-v1";
const THEME_STORAGE_KEY = "tip-taip-toe-theme-v1";
const STYLE_STORAGE_KEY = "tip-taip-toe-ui-style-v1";
const PARTICLES_STORAGE_KEY = "tip-taip-toe-particles-v1";
const HUMAN = "X";
const AGENT = "O";
const LEARNING_RATE = 0.35;
const DISCOUNT_FACTOR = 0.85;
const EXPLORATION_RATE = 0.08;
const WINNING_LINES = [
  [0, 1, 2], [3, 4, 5], [6, 7, 8],
  [0, 3, 6], [1, 4, 7], [2, 5, 8],
  [0, 4, 8], [2, 4, 6]
];
const UI_STYLES = ["neon", "glass", "toy"];

const boardEl = document.querySelector("#board");
const boardInner = document.querySelector("#board-inner");
const cells = [...document.querySelectorAll(".cell")];
const gamePanel = document.querySelector(".game-panel");
const resultOverlay = document.querySelector("#result-overlay");
const resultTitle = document.querySelector("#result-title");
const resultCopy = document.querySelector("#result-copy");
const resultViewBoard = document.querySelector("#result-view-board");
const statusText = document.querySelector("#game-status");
const statusIndicator = document.querySelector("#status-indicator");
const roundLabel = document.querySelector("#round-label");
const starterHint = document.querySelector("#starter-hint");
const experienceCount = document.querySelector("#experience-count");
const experienceMeter = document.querySelector("#experience-meter");
const toast = document.querySelector("#toast");
const themeToggle = document.querySelector("#theme-toggle");
const themeIcon = document.querySelector("#theme-icon");
const themeLabel = document.querySelector("#theme-label");
const themeMeta = document.querySelector('meta[name="theme-color"]');
const favicon = document.querySelector("#app-favicon");
const winLine = document.querySelector("#win-line");
const particleBurst = document.querySelector("#particle-burst");
const styleChips = [...document.querySelectorAll(".style-chip")];
const particlesToggle = document.querySelector("#particles-toggle");

let board = Array(9).fill(null);
let qTable = {};
let stats = { human: 0, agent: 0, draws: 0, games: 0 };
let round = 1;
let currentStarter = Math.random() < 0.5 ? HUMAN : AGENT;
let nextStarter = currentStarter;
let humanTurn = true;
let gameOver = false;
let pendingTransition = null;
let agentTurnTimer = null;
let toastTimer;
let tiltListeners = null;
let particlesEnabled = true;
let ambientParticles = null;

const prefersReducedMotion = () => window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;

function readThemePreference() {
  try {
    return localStorage.getItem(THEME_STORAGE_KEY) === "light" ? "light" : "dark";
  } catch (error) {
    showToast("Theme preference could not be loaded. Using the dark theme.");
    return "dark";
  }
}

function readStylePreference() {
  try {
    const saved = localStorage.getItem(STYLE_STORAGE_KEY);
    return UI_STYLES.includes(saved) ? saved : "neon";
  } catch (error) {
    return "neon";
  }
}

function readParticlesPreference() {
  try {
    const saved = localStorage.getItem(PARTICLES_STORAGE_KEY);
    if (saved === null) return !prefersReducedMotion();
    return saved === "true";
  } catch (error) {
    return !prefersReducedMotion();
  }
}

function applyStyle(style, persist = false) {
  const activeStyle = UI_STYLES.includes(style) ? style : "neon";
  document.documentElement.dataset.uiStyle = activeStyle;
  styleChips.forEach(chip => {
    const selected = chip.dataset.value === activeStyle;
    chip.setAttribute("aria-pressed", String(selected));
  });
  if (window.tipTaiToeScene) window.tipTaiToeScene.updateStyle(activeStyle);
  if (persist) {
    try {
      localStorage.setItem(STYLE_STORAGE_KEY, activeStyle);
    } catch (error) {
      showToast("Style choice could not be saved.");
    }
  }
}

function applyParticles(enabled, persist = false) {
  particlesEnabled = enabled && !prefersReducedMotion();
  const on = particlesEnabled;
  if (particlesToggle) {
    particlesToggle.setAttribute("aria-pressed", String(on));
    particlesToggle.setAttribute("aria-label", `Particles ${on ? "on" : "off"}`);
  }
  if (window.tipTaiToeScene) window.tipTaiToeScene.setParticles(on);
  if (persist) {
    try {
      localStorage.setItem(PARTICLES_STORAGE_KEY, String(enabled));
    } catch (error) {
      showToast("Particles setting could not be saved.");
    }
  }
}

function applyTheme(theme, persist = false) {
  const isLight = theme === "light";
  const activeTheme = isLight ? "light" : "dark";
  document.documentElement.dataset.theme = activeTheme;
  themeToggle.setAttribute("aria-pressed", String(isLight));
  themeToggle.setAttribute("aria-label", `Switch to ${isLight ? "dark" : "light"} theme`);
  themeIcon.textContent = isLight ? "☾" : "☼";
  themeLabel.textContent = isLight ? "DARK THEME" : "LIGHT THEME";
  themeMeta.content = isLight ? "#f5f7fc" : "#0a0b14";
  favicon.href = isLight ? "favicon-light.svg" : "favicon.svg";
  if (window.tipTaiToeScene) window.tipTaiToeScene.updateTheme(activeTheme);

  if (!persist) return;
  try {
    localStorage.setItem(THEME_STORAGE_KEY, activeTheme);
  } catch (error) {
    showToast("Theme changed, but this browser could not save the preference.");
  }
}

function readSavedLearning() {
  try {
    const saved = JSON.parse(localStorage.getItem(STORAGE_KEY) || "{}");
    if (saved.qTable && typeof saved.qTable === "object" && !Array.isArray(saved.qTable)) {
      qTable = saved.qTable;
    }
    if (Number.isInteger(saved.games) && saved.games >= 0) stats.games = saved.games;
  } catch (error) {
    showToast("Saved learning could not be loaded. TAI will start fresh.");
  }
}

function saveLearning() {
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify({ qTable, games: stats.games }));
  } catch (error) {
    showToast("TAI could not save its learning in this browser.");
  }
}

function stateKey(position) {
  return position.map(mark => mark || "-").join("");
}

function availableActions(position) {
  return position.flatMap((mark, index) => mark === null ? [index] : []);
}

function qValue(state, action) {
  return qTable[state]?.[action] ?? 0;
}

function updateQ(state, action, reward, nextState = null) {
  const oldValue = qValue(state, action);
  const futureValue = nextState
    ? Math.max(...availableActions(nextState).map(nextAction => qValue(stateKey(nextState), nextAction)), 0)
    : 0;
  const updatedValue = oldValue + LEARNING_RATE * (reward + DISCOUNT_FACTOR * futureValue - oldValue);
  qTable[state] ??= {};
  qTable[state][action] = updatedValue;
}

function findWinningAction(mark) {
  for (const action of availableActions(board)) {
    board[action] = mark;
    const wins = hasWinner(board, mark);
    board[action] = null;
    if (wins) return action;
  }
  return null;
}

function chooseAgentAction() {
  const winningAction = findWinningAction(AGENT);
  if (winningAction !== null) return winningAction;

  const blockingAction = findWinningAction(HUMAN);
  if (blockingAction !== null) return blockingAction;

  const actions = availableActions(board);
  if (Math.random() < EXPLORATION_RATE) {
    return actions[Math.floor(Math.random() * actions.length)];
  }

  const state = stateKey(board);
  const bestValue = Math.max(...actions.map(action => qValue(state, action)));
  const bestActions = actions.filter(action => qValue(state, action) === bestValue);
  return bestActions[Math.floor(Math.random() * bestActions.length)];
}

function hasWinner(position, mark) {
  return WINNING_LINES.some(line => line.every(index => position[index] === mark));
}

function finishGame(winner) {
  gameOver = true;
  humanTurn = false;
  nextStarter = winner || (currentStarter === HUMAN ? AGENT : HUMAN);
  gamePanel.classList.remove("result-win", "result-loss", "result-draw");
  gamePanel.classList.add(winner === HUMAN ? "result-win" : winner === AGENT ? "result-loss" : "result-draw");
  renderBoard();
  stats.games += 1;

  if (winner === HUMAN) {
    stats.human += 1;
    updatePendingTransition(-1);
    resultTitle.textContent = "You won!";
    resultCopy.textContent = "TAI will remember this one.";
    setStatus("You got it. TAI will remember this one.", "human");
  } else if (winner === AGENT) {
    stats.agent += 1;
    updatePendingTransition(1);
    resultTitle.textContent = "You lost...";
    resultCopy.textContent = "TAI takes this round. Run it back?";
    setStatus("TAI takes this round. Want a rematch?", "agent");
  } else {
    stats.draws += 1;
    updatePendingTransition(0.2);
    resultTitle.textContent = "It's a draw!";
    resultCopy.textContent = "Neither of you gave in.";
    setStatus("A draw. TAI still learned from your moves.", "draw");
  }

  resultOverlay.setAttribute("aria-hidden", "false");
  saveLearning();
  renderStats();
  highlightWinningLine(winner);
  spawnParticles(winner);
  if (window.tipTaiToeScene) window.tipTaiToeScene.finishGame(winner);
}

function updatePendingTransition(reward, nextState = null) {
  if (!pendingTransition) return;
  updateQ(pendingTransition.state, pendingTransition.action, reward, nextState);
  pendingTransition = null;
}

function playAgentTurn() {
  if (gameOver) return;
  humanTurn = false;
  setStatus("TAI is thinking...", "agent");
  cells.forEach(cell => { cell.disabled = true; });

  agentTurnTimer = window.setTimeout(() => {
    agentTurnTimer = null;
    if (gameOver) return;
    const state = stateKey(board);
    const action = chooseAgentAction();
    board[action] = AGENT;
    pendingTransition = { state, action };
    renderBoard();
    if (window.tipTaiToeScene) window.tipTaiToeScene.placeMark(action, AGENT);

    if (hasWinner(board, AGENT)) {
      finishGame(AGENT);
      return;
    }
    if (availableActions(board).length === 0) {
      finishGame(null);
      return;
    }
    humanTurn = true;
    setStatus("Your move. Pick a square.", "human");
    renderBoard();
  }, 420);
}

function handleCellClick(event) {
  const action = Number(event.currentTarget.dataset.cell);
  if (!humanTurn || gameOver || board[action] !== null) return;

  board[action] = HUMAN;
  renderBoard();
  if (window.tipTaiToeScene) window.tipTaiToeScene.placeMark(action, HUMAN);
  if (hasWinner(board, HUMAN)) {
    finishGame(HUMAN);
    return;
  }
  if (availableActions(board).length === 0) {
    finishGame(null);
    return;
  }

  updatePendingTransition(0, board.slice());
  playAgentTurn();
}

function startNewGame() {
  if (agentTurnTimer !== null) {
    window.clearTimeout(agentTurnTimer);
    agentTurnTimer = null;
  }
  gamePanel.classList.remove("result-win", "result-loss", "result-draw");
  resultOverlay.setAttribute("aria-hidden", "true");
  winLine.classList.remove("visible");
  particleBurst.replaceChildren();
  currentStarter = nextStarter;
  board = Array(9).fill(null);
  pendingTransition = null;
  gameOver = false;
  round += 1;
  roundLabel.textContent = `ROUND ${String(round).padStart(2, "0")}`;
  if (window.tipTaiToeScene) window.tipTaiToeScene.startNewGame();
  beginRound();
}

function beginRound() {
  const humanStarts = currentStarter === HUMAN;
  humanTurn = humanStarts;
  starterHint.textContent = humanStarts
    ? "You start this round · tap any square"
    : "TAI starts this round · your turn follows";
  setStatus(humanStarts ? "Your move. Pick a square." : "TAI starts this round.", humanStarts ? "human" : "agent");
  renderBoard();
  if (!humanStarts) playAgentTurn();
}

function renderBoard() {
  cells.forEach((cell, index) => {
    const mark = board[index];
    const displayedMark = cell.classList.contains("mark-x")
      ? HUMAN
      : cell.classList.contains("mark-o") ? AGENT : null;
    if (displayedMark !== mark) {
      if (mark) {
        const shape = document.createElement("span");
        shape.className = mark === HUMAN ? "game-mark game-mark-x" : "game-mark game-mark-o";
        shape.setAttribute("aria-hidden", "true");
        if (mark === AGENT) {
          for (const className of ["game-mark-o-side", "game-mark-o-face"]) {
            const layer = document.createElement("span");
            layer.className = className;
            shape.append(layer);
          }
        }
        cell.replaceChildren(shape);
      } else {
        cell.replaceChildren();
      }
    }
    cell.classList.toggle("mark-x", mark === HUMAN);
    cell.classList.toggle("mark-o", mark === AGENT);
    cell.classList.remove("winning");
    cell.classList.remove("winning-agent");
    cell.disabled = !humanTurn || gameOver || mark !== null;
    const row = Math.floor(index / 3) + 1;
    const column = (index % 3) + 1;
    cell.setAttribute("aria-label", `Row ${row}, column ${column}, ${mark ? mark === HUMAN ? "X" : "O" : "empty"}`);
  });
  if (window.tipTaiToeScene) window.tipTaiToeScene.syncBoard(board);
}

function highlightWinningLine(winner) {
  if (!winner) return;
  const line = WINNING_LINES.find(candidate => candidate.every(index => board[index] === winner));
  if (!line) return;
  line.forEach(index => {
    cells[index].classList.add("winning");
    if (winner === AGENT) cells[index].classList.add("winning-agent");
  });

  const first = cells[line[0]];
  const last = cells[line[2]];
  const firstRect = first.getBoundingClientRect();
  const lastRect = last.getBoundingClientRect();
  const boardRect = boardEl.getBoundingClientRect();
  const x1 = firstRect.left + firstRect.width / 2 - boardRect.left;
  const y1 = firstRect.top + firstRect.height / 2 - boardRect.top;
  const x2 = lastRect.left + lastRect.width / 2 - boardRect.left;
  const y2 = lastRect.top + lastRect.height / 2 - boardRect.top;
  const length = Math.hypot(x2 - x1, y2 - y1);
  const angle = Math.atan2(y2 - y1, x2 - x1) * 180 / Math.PI;

  winLine.style.width = `${length}px`;
  winLine.style.left = `${x1}px`;
  winLine.style.top = `${y1}px`;
  winLine.style.transform = `translateY(-50%) rotate(${angle}deg)`;
  winLine.classList.toggle("agent", winner === AGENT);
  winLine.classList.add("visible");
}

function spawnParticles(winner) {
  if (!winner || !particleBurst) return;
  const colors = winner === HUMAN
    ? ["rgb(var(--lime-rgb))", "#ffffff"]
    : ["rgb(var(--violet-rgb))", "#ffffff"];
  const count = 28;
  const centerX = 50;
  const centerY = 50;
  for (let i = 0; i < count; i++) {
    const p = document.createElement("span");
    p.className = "particle";
    const angle = (Math.PI * 2 * i) / count + Math.random() * .4;
    const distance = 70 + Math.random() * 90;
    const tx = `${Math.cos(angle) * distance}px`;
    const ty = `${Math.sin(angle) * distance}px`;
    p.style.setProperty("--tx", tx);
    p.style.setProperty("--ty", ty);
    p.style.left = `${centerX}%`;
    p.style.top = `${centerY}%`;
    p.style.background = colors[i % colors.length];
    p.style.animationDelay = `${Math.random() * 120}ms`;
    particleBurst.appendChild(p);
  }
  window.setTimeout(() => particleBurst.replaceChildren(), 1100);
}

function renderStats() {
  document.querySelector("#human-score").textContent = stats.human;
  document.querySelector("#ai-score").textContent = stats.agent;
  document.querySelector("#draw-score").textContent = stats.draws;
  experienceCount.textContent = `${stats.games} ${stats.games === 1 ? "GAME" : "GAMES"}`;
  experienceMeter.style.width = `${Math.min(stats.games * 10, 100)}%`;
}

function setStatus(message, turn) {
  statusText.textContent = message;
  statusIndicator.style.background = turn === "agent" ? "var(--violet)" : turn === "draw" ? "var(--draw-text)" : "var(--lime)";
  statusIndicator.style.boxShadow = turn === "agent"
    ? "0 0 12px rgb(var(--violet-rgb) / 55%)"
    : turn === "draw" ? "none" : "0 0 12px rgb(var(--lime-rgb) / 55%)";
}

function showToast(message) {
  toast.textContent = message;
  toast.classList.add("visible");
  window.clearTimeout(toastTimer);
  toastTimer = window.setTimeout(() => toast.classList.remove("visible"), 3800);
}

function resetLearning() {
  if (!window.confirm("Reset TAI's learned moves? This cannot be undone.")) return;
  qTable = {};
  stats.games = 0;
  saveLearning();
  renderStats();
  showToast("TAI's learning has been reset.");
}

function initTilt() {
  const prefersReduced = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  const isCoarse = window.matchMedia && window.matchMedia("(pointer: coarse)").matches;
  if (prefersReduced || isCoarse || !boardEl) return;

  const onMove = (clientX, clientY) => {
    const rect = boardEl.getBoundingClientRect();
    const cx = rect.left + rect.width / 2;
    const cy = rect.top + rect.height / 2;
    const dx = (clientX - cx) / (rect.width / 2);
    const dy = (clientY - cy) / (rect.height / 2);
    const maxTilt = 7;
    const rotateX = Math.max(-maxTilt, Math.min(maxTilt, -dy * maxTilt));
    const rotateY = Math.max(-maxTilt, Math.min(maxTilt, dx * maxTilt));
    boardEl.style.setProperty("--tilt-x", `${rotateX}deg`);
    boardEl.style.setProperty("--tilt-y", `${rotateY}deg`);
  };

  const pointerMove = e => {
    onMove(e.clientX, e.clientY);
  };
  const leave = () => {
    boardEl.style.setProperty("--tilt-x", "3deg");
    boardEl.style.setProperty("--tilt-y", "-1deg");
  };

  boardEl.addEventListener("pointermove", pointerMove);
  boardEl.addEventListener("pointerleave", leave);
  boardEl.addEventListener("pointercancel", leave);
  boardEl.style.setProperty("--tilt-x", "3deg");
  boardEl.style.setProperty("--tilt-y", "-1deg");

  tiltListeners = { pointerMove, leave };
}

function destroyTilt() {
  if (!tiltListeners || !boardEl) return;
  boardEl.removeEventListener("pointermove", tiltListeners.pointerMove);
  boardEl.removeEventListener("pointerleave", tiltListeners.leave);
  boardEl.removeEventListener("pointercancel", tiltListeners.leave);
  tiltListeners = null;
}

cells.forEach(cell => cell.addEventListener("click", handleCellClick));
document.querySelector("#new-game").addEventListener("click", startNewGame);
document.querySelector("#result-new-game").addEventListener("click", startNewGame);
resultViewBoard.addEventListener("click", () => {
  gamePanel.classList.remove("result-win", "result-loss", "result-draw");
  resultOverlay.setAttribute("aria-hidden", "true");
  document.querySelector("#new-game").focus();
});
document.querySelector("#reset-learning").addEventListener("click", resetLearning);
themeToggle.addEventListener("click", () => {
  applyTheme(document.documentElement.dataset.theme === "light" ? "dark" : "light", true);
});

styleChips.forEach(chip => {
  chip.addEventListener("click", () => applyStyle(chip.dataset.value, true));
});

if (particlesToggle) {
  particlesToggle.addEventListener("click", () => {
    const next = particlesToggle.getAttribute("aria-pressed") !== "true";
    applyParticles(next, true);
  });
}

applyStyle(readStylePreference());
applyParticles(readParticlesPreference());
applyTheme(readThemePreference());
readSavedLearning();
renderStats();
beginRound();
initTilt();

window.addEventListener("beforeunload", destroyTilt);

// Three.js progressive enhancement for a true 3D board.
(function() {
  if (typeof window === "undefined") return;
  const reduced = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  if (reduced || window.threeLoadFailed) return;

  let sceneInstance = null;

  function createScene(THREE) {
    const container = document.querySelector("#three-board");
    if (!container) return null;

    const rect = container.getBoundingClientRect();
    const scene = new THREE.Scene();

    const camera = new THREE.PerspectiveCamera(40, rect.width / rect.height, 0.1, 100);
    camera.position.set(0, 0, 6.0);

    const renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true });
    renderer.setSize(rect.width, rect.height);
    renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    container.appendChild(renderer.domElement);
    renderer.domElement.style.cssText = "position:absolute;inset:0;pointer-events:none;";

    const isLight = () => document.documentElement.dataset.theme === "light";
    const uiStyle = () => document.documentElement.dataset.uiStyle || "neon";
    const palettes = {
      neon: {
        dark: { human: 0xc8ff3d, agent: 0xb983ff },
        light: { human: 0xff3355, agent: 0x2d5ff3 }
      },
      glass: {
        dark: { human: 0xd4e0ff, agent: 0x8bb4ff },
        light: { human: 0xc44a3a, agent: 0x2b5fd6 }
      },
      toy: {
        dark: { human: 0xffcf5e, agent: 0xff8ac7 },
        light: { human: 0xff9f1c, agent: 0xe83e8c }
      }
    };
    const palette = () => palettes[uiStyle()]?.[isLight() ? "light" : "dark"] || palettes.neon.dark;

    const group = new THREE.Group();
    scene.add(group);

    const ambientLight = new THREE.AmbientLight(0xffffff, 0.75);
    scene.add(ambientLight);
    const dirLight = new THREE.DirectionalLight(0xffffff, 1.0);
    dirLight.position.set(3, 4, 6);
    dirLight.castShadow = true;
    scene.add(dirLight);
    const fillLight = new THREE.PointLight(palette().agent, 0.8, 12);
    fillLight.position.set(-3, -2, 4);
    scene.add(fillLight);

    const marks3D = new Map();

    const WORLD_WIDTH = 4.4;

    function cellWorldPosition(index) {
      const cellEl = cells[index];
      if (!cellEl) return { x: 0, y: 0 };
      const cellRect = cellEl.getBoundingClientRect();
      const containerRect = container.getBoundingClientRect();
      const rx = (cellRect.left + cellRect.width / 2 - containerRect.left) / containerRect.width;
      const ry = (cellRect.top + cellRect.height / 2 - containerRect.top) / containerRect.height;
      return {
        x: (rx - 0.5) * WORLD_WIDTH,
        y: -(ry - 0.5) * WORLD_WIDTH
      };
    }

    function xMark(color) {
      const g = new THREE.Group();
      const barGeo = new THREE.CapsuleGeometry(0.13, 0.85, 4, 16);
      const mat = new THREE.MeshPhysicalMaterial({ color, metalness: 0.1, roughness: 0.25, clearcoat: 0.7, emissive: color, emissiveIntensity: 0.35 });
      const b1 = new THREE.Mesh(barGeo, mat);
      b1.rotation.z = Math.PI / 4;
      b1.castShadow = true;
      const b2 = new THREE.Mesh(barGeo, mat);
      b2.rotation.z = -Math.PI / 4;
      b2.castShadow = true;
      g.add(b1, b2);
      g.scale.setScalar(0);
      return g;
    }

    function oMark(color) {
      const geo = new THREE.TorusGeometry(0.38, 0.13, 16, 56);
      const mat = new THREE.MeshPhysicalMaterial({ color, metalness: 0.1, roughness: 0.25, clearcoat: 0.7, emissive: color, emissiveIntensity: 0.35 });
      const mesh = new THREE.Mesh(geo, mat);
      mesh.castShadow = true;
      const g = new THREE.Group();
      g.add(mesh);
      g.scale.setScalar(0);
      return g;
    }

    function syncBoard(boardState) {
      const pal = palette();
      fillLight.color.setHex(pal.agent);
      for (let i = 0; i < 9; i++) {
        const mark = boardState[i];
        if (!mark) {
          if (marks3D.has(i)) {
            const m = marks3D.get(i);
            group.remove(m);
            marks3D.delete(i);
          }
          continue;
        }
        const existing = marks3D.get(i);
        const color = mark === HUMAN ? pal.human : pal.agent;
        if (existing && existing.userData.mark === mark) {
          existing.position.set(cellWorldPosition(i).x, cellWorldPosition(i).y, 0.3);
          continue;
        }
        if (existing) group.remove(existing);
        const m = mark === HUMAN ? xMark(color) : oMark(color);
        const pos = cellWorldPosition(i);
        m.position.set(pos.x, pos.y, 0.3);
        m.userData = { index: i, mark };
        group.add(m);
        marks3D.set(i, m);
        animatePop(m);
      }
    }

    function animatePop(object) {
      const start = performance.now();
      function step(now) {
        const t = Math.min((now - start) / 420, 1);
        const s = Math.sin(t * Math.PI) * 1.25;
        const z = 0.3 + Math.sin(t * Math.PI) * 0.35;
        object.scale.setScalar(s);
        object.position.z = z;
        if (t < 1) requestAnimationFrame(step);
        else {
          object.scale.setScalar(1);
          object.position.z = 0.3;
        }
      }
      requestAnimationFrame(step);
    }

    const ambientParticleGroup = new THREE.Group();
    scene.add(ambientParticleGroup);
    const ambientPool = [];
    const ambientCount = 64;
    const ambientGeo = new THREE.SphereGeometry(0.04, 6, 6);
    for (let i = 0; i < ambientCount; i++) {
      const mat = new THREE.MeshBasicMaterial({
        color: palette().agent,
        transparent: true,
        opacity: 0
      });
      const mesh = new THREE.Mesh(ambientGeo, mat);
      mesh.position.set((Math.random() - 0.5) * 7, (Math.random() - 0.5) * 7, (Math.random() - 0.5) * 3 - 1);
      mesh.userData = {
        baseX: mesh.position.x,
        baseY: mesh.position.y,
        speed: 0.2 + Math.random() * 0.6,
        phase: Math.random() * Math.PI * 2,
        drift: (Math.random() - 0.5) * 0.003
      };
      ambientParticleGroup.add(mesh);
      ambientPool.push(mesh);
    }

    let ambientVisible = !reduced;
    function updateAmbientParticles(delta, time) {
      if (!ambientVisible) {
        ambientParticleGroup.visible = false;
        return;
      }
      ambientParticleGroup.visible = true;
      const pal = palette();
      ambientPool.forEach((p, i) => {
        const u = p.userData;
        p.position.x = u.baseX + Math.sin(time * u.speed + u.phase) * 0.4;
        p.position.y = u.baseY + Math.cos(time * u.speed * 0.7 + u.phase) * 0.35;
        p.position.z += u.drift;
        if (p.position.z > 3) p.position.z = -2;
        if (p.position.z < -2) p.position.z = 3;
        const opacity = 0.25 + Math.sin(time * u.speed * 2 + u.phase) * 0.15;
        p.material.opacity = opacity;
        p.material.color.setHex(i % 3 === 0 ? pal.human : pal.agent);
      });
    }

    let winningLineMesh = null;
    function drawWinLine(winner) {
      if (winningLineMesh) {
        group.remove(winningLineMesh);
        winningLineMesh = null;
      }
      const line = WINNING_LINES.find(candidate => candidate.every(index => board[index] === winner));
      if (!line) return;
      const p1 = cellWorldPosition(line[0]);
      const p2 = cellWorldPosition(line[2]);
      const distance = Math.hypot(p2.x - p1.x, p2.y - p1.y);
      const color = winner === HUMAN ? palette().human : palette().agent;
      const geo = new THREE.CapsuleGeometry(0.08, distance, 4, 12);
      const mat = new THREE.MeshBasicMaterial({ color, transparent: true, opacity: 0 });
      const mesh = new THREE.Mesh(geo, mat);
      mesh.position.set((p1.x + p2.x) / 2, (p1.y + p2.y) / 2, 0.55);
      mesh.rotation.z = Math.atan2(p2.y - p1.y, p2.x - p1.x) - Math.PI / 2;
      group.add(mesh);
      winningLineMesh = mesh;
      const start = performance.now();
      function fade(now) {
        const t = Math.min((now - start) / 500, 1);
        mesh.material.opacity = t;
        if (t < 1) requestAnimationFrame(fade);
      }
      requestAnimationFrame(fade);
    }

    function clearWinLine() {
      if (winningLineMesh) {
        group.remove(winningLineMesh);
        winningLineMesh = null;
      }
    }

    function burst(position, colorHex, count = 32) {
      if (!ambientVisible) return;
      const color = new THREE.Color(colorHex);
      const geo = new THREE.SphereGeometry(0.05, 7, 7);
      const ringGeo = new THREE.TorusGeometry(0.08, 0.025, 5, 10);
      const starGeo = new THREE.OctahedronGeometry(0.06, 0);
      const geos = [geo, ringGeo, starGeo];
      const particles = [];
      for (let i = 0; i < count; i++) {
        const mat = new THREE.MeshBasicMaterial({ color, transparent: true, opacity: 1 });
        const mesh = new THREE.Mesh(geos[i % geos.length], mat);
        const angle = (Math.PI * 2 * i) / count + Math.random() * 0.5;
        const spread = 0.15 + Math.random() * 0.25;
        const velocity = 0.04 + Math.random() * 0.06;
        mesh.position.set(position.x, position.y, 0.45 + Math.random() * 0.25);
        mesh.rotation.set(Math.random() * Math.PI, Math.random() * Math.PI, Math.random() * Math.PI);
        mesh.userData = {
          vx: Math.cos(angle) * velocity,
          vy: Math.sin(angle) * velocity,
          vz: 0.01 + Math.random() * 0.02,
          life: 1,
          rotSpeed: { x: (Math.random() - 0.5) * 0.3, y: (Math.random() - 0.5) * 0.3, z: (Math.random() - 0.5) * 0.3 }
        };
        group.add(mesh);
        particles.push(mesh);
      }
      const start = performance.now();
      function step(now) {
        const elapsed = (now - start) / 1000;
        particles.forEach(p => {
          p.userData.life -= 0.025;
          p.position.x += p.userData.vx;
          p.position.y += p.userData.vy;
          p.position.z += p.userData.vz;
          p.userData.vx *= 0.97;
          p.userData.vy *= 0.97;
          p.userData.vz *= 0.97;
          p.rotation.x += p.userData.rotSpeed.x;
          p.rotation.y += p.userData.rotSpeed.y;
          p.rotation.z += p.userData.rotSpeed.z;
          p.scale.setScalar(p.userData.life);
          p.material.opacity = p.userData.life;
        });
        if (elapsed < 1.0) requestAnimationFrame(step);
        else particles.forEach(p => group.remove(p));
      }
      requestAnimationFrame(step);
    }

    function celebrate(winner) {
      if (!ambientVisible) return;
      const pal = palette();
      const color = winner === HUMAN ? pal.human : pal.agent;
      const secondary = winner === HUMAN ? pal.agent : pal.human;
      const line = WINNING_LINES.find(candidate => candidate.every(index => board[index] === winner));
      if (line) {
        const p1 = cellWorldPosition(line[0]);
        const p2 = cellWorldPosition(line[2]);
        const center = { x: (p1.x + p2.x) / 2, y: (p1.y + p2.y) / 2 };
        burst(center, color, 72);
        setTimeout(() => burst(center, secondary, 48), 180);
      }
      for (let i = 0; i < 9; i++) {
        if (board[i] === winner) {
          burst(cellWorldPosition(i), color, 24);
        }
      }
    }

    function placeMark(index, mark) {
      const pal = palette();
      burst(cellWorldPosition(index), mark === HUMAN ? pal.human : pal.agent, 28);
    }

    let targetRotationX = 0.05;
    let targetRotationY = -0.02;
    let currentRotationX = targetRotationX;
    let currentRotationY = targetRotationY;
    let lastTime = performance.now();

    function syncTilt() {
      const board = document.querySelector("#board");
      if (!board) return;
      const x = parseFloat(getComputedStyle(board).getPropertyValue("--tilt-x")) || 0;
      const y = parseFloat(getComputedStyle(board).getPropertyValue("--tilt-y")) || 0;
      targetRotationX = x * 0.018;
      targetRotationY = y * 0.018;
    }

    let running = true;
    function animate() {
      if (!running) return;
      requestAnimationFrame(animate);
      const now = performance.now();
      const delta = (now - lastTime) / 1000;
      const time = now / 1000;
      lastTime = now;
      syncTilt();
      currentRotationX += (targetRotationX - currentRotationX) * 0.08;
      currentRotationY += (targetRotationY - currentRotationY) * 0.08;
      group.rotation.x = currentRotationX;
      group.rotation.y = currentRotationY;
      updateAmbientParticles(delta, time);
      renderer.render(scene, camera);
    }
    animate();

    function handleResize() {
      const r = container.getBoundingClientRect();
      camera.aspect = r.width / r.height;
      camera.updateProjectionMatrix();
      renderer.setSize(r.width, r.height);
      syncBoard(board);
      if (winningLineMesh && gameOver) {
        const winner = board[WINNING_LINES.find(line => line.every(index => board[index] === board[line[0]]))?.[0]];
        if (winner) drawWinLine(winner);
      }
    }

    window.addEventListener("resize", handleResize);

    return {
      updateTheme: () => {
        const pal = palette();
        fillLight.color.setHex(pal.agent);
        marks3D.forEach(m => {
          const mark = m.userData.mark;
          const color = mark === HUMAN ? pal.human : pal.agent;
          m.children.forEach(child => {
            if (child.material) {
              child.material.color.setHex(color);
              child.material.emissive.setHex(color);
            }
          });
        });
      },
      updateStyle: () => {
        const pal = palette();
        fillLight.color.setHex(pal.agent);
        ambientPool.forEach((p, i) => p.material.color.setHex(i % 3 === 0 ? pal.human : pal.agent));
        marks3D.forEach(m => {
          const mark = m.userData.mark;
          const color = mark === HUMAN ? pal.human : pal.agent;
          m.children.forEach(child => {
            if (child.material) {
              child.material.color.setHex(color);
              child.material.emissive.setHex(color);
            }
          });
        });
        if (winningLineMesh) winningLineMesh.material.color.setHex(pal.human);
      },
      setParticles: (enabled) => {
        ambientVisible = enabled;
        ambientParticleGroup.visible = enabled;
      },
      syncBoard,
      placeMark,
      finishGame: (winner) => {
        drawWinLine(winner);
        celebrate(winner);
      },
      startNewGame: () => {
        clearWinLine();
        marks3D.forEach(m => group.remove(m));
        marks3D.clear();
      },
      dispose: () => {
        running = false;
        window.removeEventListener("resize", handleResize);
        renderer.dispose();
        container.removeChild(renderer.domElement);
      }
    };
  }

  function tryInit() {
    if (window.THREE && document.querySelector("#three-board")) {
      sceneInstance = createScene(window.THREE);
      if (sceneInstance) window.tipTaiToeScene = sceneInstance;
      return;
    }
    if (!window.threeLoadFailed) setTimeout(tryInit, 200);
  }

  function ensureContainer() {
    const board = document.querySelector("#board");
    if (!board || board.querySelector("#three-board")) return;
    const overlay = document.createElement("div");
    overlay.id = "three-board";
    overlay.style.cssText = "position:absolute;inset:0;pointer-events:none;z-index:2;";
    overlay.setAttribute("aria-hidden", "true");
    board.appendChild(overlay);
    board.classList.add("three-active");
    tryInit();
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", ensureContainer);
  } else {
    ensureContainer();
  }
})();
