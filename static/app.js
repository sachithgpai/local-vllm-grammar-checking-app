const input = document.getElementById("input");
const diffEl = document.getElementById("diff");
const cleanEl = document.getElementById("clean");
const correctBtn = document.getElementById("correct-btn");
const copyBtn = document.getElementById("copy-btn");
const statusEl = document.getElementById("status");
const charCount = document.getElementById("char-count");
const spinner = document.getElementById("spinner");
const modeButtons = document.querySelectorAll(".mode");

let mode = "grammar";
let lastCorrected = "";

// --- Mode toggle -----------------------------------------------------------
modeButtons.forEach((btn) => {
  btn.addEventListener("click", () => {
    modeButtons.forEach((b) => {
      b.classList.remove("active");
      b.setAttribute("aria-checked", "false");
    });
    btn.classList.add("active");
    btn.setAttribute("aria-checked", "true");
    mode = btn.dataset.mode;
  });
});

// --- Char count ------------------------------------------------------------
input.addEventListener("input", () => {
  charCount.textContent = input.value.length;
});

// --- Triggers --------------------------------------------------------------
correctBtn.addEventListener("click", runCorrection);
input.addEventListener("keydown", (e) => {
  if ((e.metaKey || e.ctrlKey) && e.key === "Enter") {
    e.preventDefault();
    runCorrection();
  }
});

copyBtn.addEventListener("click", async () => {
  if (!lastCorrected) return;
  await navigator.clipboard.writeText(lastCorrected);
  copyBtn.textContent = "Copied!";
  setTimeout(() => (copyBtn.textContent = "Copy"), 1200);
});

// --- Rendering -------------------------------------------------------------
// Row 2: highlight insertions/deletions from the diff segments.
function renderDiff(segments) {
  diffEl.textContent = "";
  for (const seg of segments) {
    if (seg.op === "equal") {
      diffEl.appendChild(document.createTextNode(seg.text));
    } else {
      const el = document.createElement(seg.op === "insert" ? "ins" : "del");
      el.textContent = seg.text; // textContent avoids HTML injection
      diffEl.appendChild(el);
    }
  }
}

function showError(message) {
  diffEl.textContent = "";
  cleanEl.textContent = "";
  const span = document.createElement("span");
  span.className = "error";
  span.textContent = message;
  diffEl.appendChild(span);
}

// --- Main flow -------------------------------------------------------------
async function runCorrection() {
  const text = input.value;
  if (!text.trim()) {
    statusEl.textContent = "Enter some text first.";
    return;
  }
  correctBtn.disabled = true;
  copyBtn.disabled = true;
  spinner.classList.remove("hidden");
  statusEl.textContent = "Correcting…";
  diffEl.textContent = "";
  cleanEl.textContent = "";

  try {
    const res = await fetch("/api/correct", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ text, mode }),
    });
    const data = await res.json();
    if (!res.ok) throw new Error(data.detail || "Request failed");

    lastCorrected = data.corrected;
    renderDiff(data.segments);        // row 2: edits
    cleanEl.textContent = data.corrected; // row 3: clean text
    copyBtn.disabled = false;

    const changed = data.segments.some((s) => s.op !== "equal");
    statusEl.textContent = changed ? "" : "No changes needed — looks good!";
  } catch (err) {
    showError(err.message);
    statusEl.textContent = "";
  } finally {
    correctBtn.disabled = false;
    spinner.classList.add("hidden");
  }
}
