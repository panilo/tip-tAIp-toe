const STORAGE_KEY = "tip-taip-toe-learning-v1";
const THEME_STORAGE_KEY = "tip-taip-toe-theme-v1";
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

const cells = [...document.querySelectorAll(".cell")];
const gamePanel = document.querySelector(".game-panel");
const boardScene = document.querySelector("#board-scene");
const boardEl = document.querySelector("#board");
const resultOverlay = document.querySelector("#result-overlay");
const bgCanvas = document.querySelector("#bg-canvas");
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
let lastPointerMove = 0;
let parallaxTicking = false;

function readThemePreference() {
  try {
    return localStorage.getItem(THEME_STORAGE_KEY) === "light" ? "light" : "dark";
  } catch (error) {
    showToast("Theme preference could not be loaded. Using the dark theme.");
    return "dark";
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
  themeMeta.content = isLight ? "#f5f7fc" : "#10111d";
  favicon.href = isLight ? "favicon-light.svg" : "favicon.svg";

  if (!persist) return;
  try {
    localStorage.setItem(THEME_STORAGE_KEY, activeTheme);
  } catch (error) {
    showToast("Theme changed, but this browser could not save the preference.");
  }
  drawBackground();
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
    const boardRect = boardScene.getBoundingClientRect();
    spawnParticles("--lime", boardRect, 48);
  } else if (winner === AGENT) {
    stats.agent += 1;
    updatePendingTransition(1);
    resultTitle.textContent = "You lost...";
    resultCopy.textContent = "TAI takes this round. Run it back?";
    setStatus("TAI takes this round. Want a rematch?", "agent");
    const boardRect = boardScene.getBoundingClientRect();
    spawnParticles("--violet", boardRect, 28);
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
  currentStarter = nextStarter;
  board = Array(9).fill(null);
  pendingTransition = null;
  gameOver = false;
  round += 1;
  roundLabel.textContent = `ROUND ${String(round).padStart(2, "0")}`;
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
    const previouslyMarked = cell.classList.contains("mark-x") || cell.classList.contains("mark-o");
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
        if (!previouslyMarked) {
          spawnParticles(
            mark === HUMAN ? "--lime" : "--violet",
            cell.getBoundingClientRect(),
            12
          );
        }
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
}

function highlightWinningLine(winner) {
  if (!winner) return;
  const line = WINNING_LINES.find(candidate => candidate.every(index => board[index] === winner));
  line?.forEach(index => {
    cells[index].classList.add("winning");
    if (winner === AGENT) cells[index].classList.add("winning-agent");
  });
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

function prefersReducedMotion() {
  return window.matchMedia("(prefers-reduced-motion: reduce)").matches;
}

function spawnParticles(color, sourceRect, count = 36) {
  if (prefersReducedMotion()) return;
  const cx = sourceRect.left + sourceRect.width / 2;
  const cy = sourceRect.top + sourceRect.height / 2;
  const particleColor =
    color.startsWith("#") || color.startsWith("rgba") || color.startsWith("rgb(")
      ? color
      : getComputedStyle(document.documentElement).getPropertyValue(color).trim();

  for (let i = 0; i < count; i++) {
    const particle = document.createElement("span");
    particle.className = "particle";
    particle.style.background = particleColor;
    particle.style.left = `${cx}px`;
    particle.style.top = `${cy}px`;
    particle.style.boxShadow = `0 0 8px ${particleColor}`;
    const angle = Math.random() * Math.PI * 2;
    const distance = 60 + Math.random() * 120;
    const size = 3 + Math.random() * 5;
    particle.style.width = `${size}px`;
    particle.style.height = `${size}px`;
    document.body.appendChild(particle);

    const animation = particle.animate(
      [
        { transform: "translate(-50%, -50%) scale(1)", opacity: 1 },
        {
          transform: `translate(calc(-50% + ${Math.cos(angle) * distance}px), calc(-50% + ${Math.sin(angle) * distance}px - ${40 + Math.random() * 40}px)) scale(0)`,
          opacity: 0,
        },
      ],
      {
        duration: 700 + Math.random() * 500,
        easing: "cubic-bezier(.2,.75,.25,1)",
        fill: "forwards",
      }
    );
    animation.onfinish = () => particle.remove();
  }
}

function setupParallax() {
  if (!boardScene || prefersReducedMotion()) return;

  const onMove = (x, y) => {
    lastPointerMove = performance.now();
    if (parallaxTicking) return;
    parallaxTicking = true;
    requestAnimationFrame(() => {
      parallaxTicking = false;
      const rect = boardScene.getBoundingClientRect();
      const cx = rect.left + rect.width / 2;
      const cy = rect.top + rect.height / 2;
      const rx = Math.max(-1, Math.min(1, (y - cy) / (window.innerHeight / 2))) * -8;
      const ry = Math.max(-1, Math.min(1, (x - cx) / (window.innerWidth / 2))) * 10;
      boardEl.style.transform = `perspective(1200px) rotateX(${8 + rx}deg) rotateY(${-2 + ry}deg) translateZ(-20px)`;
    });
  };

  document.addEventListener("mousemove", (e) => onMove(e.clientX, e.clientY));
  document.addEventListener("touchmove", (e) => {
    if (e.touches[0]) onMove(e.touches[0].clientX, e.touches[0].clientY);
  }, { passive: true });

  window.setInterval(() => {
    if (performance.now() - lastPointerMove > 120) {
      boardEl.style.transform = "";
    }
  }, 150);
}

function drawBackground() {
  if (!bgCanvas) return;
  const ctx = bgCanvas.getContext("2d");
  let width, height;
  const dpr = Math.min(window.devicePixelRatio || 1, 2);
  const orbs = [];

  function resize() {
    width = window.innerWidth;
    height = window.innerHeight;
    bgCanvas.width = width * dpr;
    bgCanvas.height = height * dpr;
    ctx.scale(dpr, dpr);
  }

  function initOrbs() {
    orbs.length = 0;
    const isLight = document.documentElement.dataset.theme === "light";
    const colors = isLight
      ? ["rgba(234,51,66,.10)", "rgba(45,109,232,.10)", "rgba(184,160,255,.08)"]
      : ["rgba(214,249,90,.07)", "rgba(184,160,255,.10)", "rgba(109,90,198,.08)"];
    for (let i = 0; i < 5; i++) {
      orbs.push({
        x: Math.random() * width,
        y: Math.random() * height,
        r: 80 + Math.random() * 220,
        dx: (Math.random() - 0.5) * 0.3,
        dy: (Math.random() - 0.5) * 0.3,
        color: colors[i % colors.length],
      });
    }
  }

  let frame = 0;
  function loop() {
    if (prefersReducedMotion() || frame++ % 2 !== 0) {
      requestAnimationFrame(loop);
      return;
    }
    ctx.clearRect(0, 0, width, height);
    for (const orb of orbs) {
      orb.x += orb.dx;
      orb.y += orb.dy;
      if (orb.x < -orb.r) orb.x = width + orb.r;
      if (orb.x > width + orb.r) orb.x = -orb.r;
      if (orb.y < -orb.r) orb.y = height + orb.r;
      if (orb.y > height + orb.r) orb.y = -orb.r;
      const gradient = ctx.createRadialGradient(orb.x, orb.y, 0, orb.x, orb.y, orb.r);
      gradient.addColorStop(0, orb.color);
      gradient.addColorStop(1, "rgba(0,0,0,0)");
      ctx.fillStyle = gradient;
      ctx.beginPath();
      ctx.arc(orb.x, orb.y, orb.r, 0, Math.PI * 2);
      ctx.fill();
    }
    requestAnimationFrame(loop);
  }

  resize();
  initOrbs();
  loop();
  window.addEventListener("resize", () => { resize(); initOrbs(); });
  window.matchMedia("(prefers-color-scheme: light)").addEventListener("change", initOrbs);
}

function resetLearning() {
  if (!window.confirm("Reset TAI's learned moves? This cannot be undone.")) return;
  qTable = {};
  stats.games = 0;
  saveLearning();
  renderStats();
  showToast("TAI's learning has been reset.");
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

applyTheme(readThemePreference());
readSavedLearning();
renderStats();
drawBackground();
setupParallax();
beginRound();
