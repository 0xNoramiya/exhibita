// Exhibit A live board. Vanilla JS, driven entirely by the SSE event stream from server.py.
"use strict";

const $ = (s) => document.querySelector(s);
const esc = (s) => String(s ?? "").replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]));
const fmt = (n, d = 0) => (n == null || isNaN(n) ? "–" : Number(n).toLocaleString(undefined, { maximumFractionDigits: d, minimumFractionDigits: d }));

const FAMILY_COLORS = { "H-1": "#ef5b5b", "M-1": "#f0a04b", "M-2": "#e3d05b", "M-3": "#5aa9ff", "M-4": "#b18cff", "M-5": "#3cc7c0", "M-6": "#ff8fd0" };
const famColor = (f) => FAMILY_COLORS[f] || "#59626e";
const STATES = [
  ["generating", "#5aa9ff"], ["compiling", "#b18cff"], ["running", "#3cc7c0"], ["compile_error", "#6d4a4a"], ["reverted", "#f0a04b"],
  ["assert_failed", "#e3d05b"], ["passing", "#8fd9ab"], ["impact_measured", "#3ddc84"], ["fix_check", "#3cc7c0"], ["confirmed", "#3ddc84"], ["rejected", "#ef5b5b"],
];
const STATE_LABEL = {
  generating: "writing exploit", compiling: "compiling", running: "executing", compile_error: "compile error", reverted: "reverted",
  assert_failed: "assertion failed", passing: "passes, no impact", impact_measured: "impact measured", fix_check: "fix-fail check",
  confirmed: "CONFIRMED", rejected: "rejected (cheat)", timeout: "timeout", error: "error",
};

const S = {
  reports: new Map(), order: [], active: null, pinned: false, selectedVerdict: null,
  ring: [], lastProg: new Map(), totalTokens: 0, forgeRuns: 0, callTps: [], models: new Map(),
  runStart: null, runDone: false, lastTs: 0, evalData: null,
};

function report(rid) {
  if (!S.reports.has(rid)) {
    S.reports.set(rid, { rid, title: "", claimed: "", truth: {}, status: "queued", lanes: new Map(), round: 0, gens: [], log: [], claim: null, verdict: null });
    S.order.push(rid);
  }
  return S.reports.get(rid);
}

const handlers = {
  run_start(e) {
    S.resultsMode = e.mode === "results";
    S.runStart = e.ts; S.runDone = false; $("#runState").textContent = S.resultsMode ? "results" : "running";
  },
  inbox(e) {
    const r = report(e.report);
    Object.assign(r, { title: e.title || "", claimed: e.claimed_severity || "", truth: e.truth || {}, pseudonym: e.pseudonym });
    renderInbox(); renderScore();
  },
  report_start(e) {
    const r = report(e.report); r.status = "running"; r.started = e.ts;
    if (!S.pinned) setActive(e.report);
    renderInbox();
  },
  claim(e) { const r = report(e.report); r.claim = e.claim; if (S.active === e.report) renderActive(); },
  lanes_seeded(e) {
    const r = report(e.report);
    for (const l of e.lanes) r.lanes.set(l.id, { id: l.id, title: l.title, state: "queued", round: 0, score: null, why: l.title, tps: null, dead: false, adapt: l.adapt_poc });
    if (S.active === e.report) renderLanes();
  },
  round_start(e) { const r = report(e.report); r.round = e.round; if (S.active === e.report) $("#roundPill").textContent = `round ${e.round}`; },
  lane_state(e) { laneUpdate(e.report, e.lane, { state: e.state, round: e.round }); },
  lane_gen(e) {
    const r = report(e.report); r.gens.push(e);
    laneUpdate(e.report, e.lane, { tps: e.tps });
    if (e.model) S.models.set(e.model, (S.models.get(e.model) || 0) + 1);
  },
  lane_result(e) {
    S.forgeRuns += e.state === "compile_error" || e.state === "rejected" ? 0 : 1;
    laneUpdate(e.report, e.lane, { state: e.state, score: e.score, why: e.why + (e.stalled_at ? ` · ${e.stalled_at}` : "") });
    $("#forgeRuns").textContent = fmt(S.forgeRuns);
  },
  lane_branch(e) {
    const r = report(e.report);
    const dead = r.lanes.get(e.killed); if (dead) dead.dead = true;
    r.lanes.set(e.child, { id: e.child, title: `branch of ${e.parent}`, state: "queued", round: e.round, score: null, why: `branch of ${e.parent}: ${e.mutation}`, tps: null, dead: false });
    logLine(e.report, `round ${e.round}: killed ${e.killed}, branched ${e.parent} → ${e.child}`);
    if (S.active === e.report) renderLanes();
  },
  compile(e) { logLine(e.report, `round ${e.round}: ${e.files} files compiled in one solc job → ${e.compiled} ok, ${e.wall}s`); },
  fix_check(e) {
    logLine(e.report, `fix-fail oracle on ${e.lane}: ${e.verdict}${e.locations ? " @ " + e.locations.join(", ") : ""}`);
    if (e.verdict === "fix_fail") laneUpdate(e.report, e.lane, { state: "confirmed", why: "passes on vulnerable code, fails after minimal fix" });
  },
  swarm_note(e) { logLine(e.report, e.note); },
  report_error(e) { logLine(e.report, "error: " + e.error); },
  llm_progress(e) { trackTokens(e); },
  llm_call(e) {
    const key = `${e.report}|${e.lane}|${e.role}`;
    const last = S.lastProg.get(key);
    const delta = e.completion_tokens - (last ? last.tokens : 0);
    if (delta > 0 && !S.resultsMode) pushTokens(e.ts, delta);
    S.lastProg.delete(key);
    S.totalTokens += e.prompt_tokens + e.completion_tokens;
    if (e.tokens_per_s > 0) S.callTps.push(e.tokens_per_s);
    if (e.model_served && e.role !== "lane") S.models.set(e.model_served, (S.models.get(e.model_served) || 0) + 1);
    $("#totTok").textContent = fmt(S.totalTokens);
    const sorted = [...S.callTps].sort((a, b) => a - b);
    $("#callTps").textContent = fmt(sorted[Math.floor(sorted.length / 2)]);
    const top = [...S.models.entries()].sort((a, b) => b[1] - a[1])[0];
    if (top) $("#model").textContent = top[0].split("/").pop();
  },
  verdict(e) {
    const r = report(e.report); r.status = "done"; r.verdict = e;
    if (e.winning_lane) laneUpdate(e.report, e.winning_lane, { state: "confirmed" });
    if (S.resultsMode) { S.forgeRuns += e.attempts || 0; $("#forgeRuns").textContent = fmt(S.forgeRuns); }
    addVerdictCard(e); renderInbox(); renderScore(); renderClusters();
    if (S.resultsMode && !S.active) setActive(e.report);
  },
  run_done(e) {
    S.runDone = true; $("#runState").textContent = "done";
    fetch("/api/eval").then((r) => r.ok ? r.json() : null).then((d) => { if (d) { S.evalData = d; renderClusters(); renderEval(); } });
  },
  replay_start(e) { $("#runState").textContent = `replay ×${e.speed}`; },
};

function trackTokens(e) {
  const key = `${e.report}|${e.lane}|${e.role}`;
  const last = S.lastProg.get(key);
  let delta = e.est_tokens;
  if (last && e.elapsed >= last.elapsed) delta = e.est_tokens - last.tokens;
  S.lastProg.set(key, { tokens: e.est_tokens, elapsed: e.elapsed });
  if (delta > 0) pushTokens(e.ts, delta);
  if (e.lane && e.elapsed > 0.05) laneUpdate(e.report, e.lane, { tps: Math.round(e.est_tokens / Math.max(0.05, e.elapsed - (e.ttft || 0))) }, true);
}

function pushTokens(ts, n) { S.ring.push([ts, n]); S.lastTs = Math.max(S.lastTs, ts); }

function laneUpdate(rid, lane, patch, quiet) {
  if (!rid || !lane) return;
  const r = report(rid);
  if (!r.lanes.has(lane)) r.lanes.set(lane, { id: lane, state: "queued", round: 0, score: null, why: "", tps: null, dead: false });
  const l = r.lanes.get(lane);
  if (l.state === "confirmed" && patch.state && patch.state !== "confirmed") delete patch.state;
  Object.assign(l, patch);
  if (S.active === rid) renderLane(l);
}

function logLine(rid, text) {
  const r = report(rid); r.log.push(text);
  if (S.active === rid) { const el = $("#swarmLog"); el.insertAdjacentHTML("beforeend", `<div>${esc(text)}</div>`); el.scrollTop = el.scrollHeight; }
}

function setActive(rid) {
  S.active = rid; renderActive(); renderInbox();
  const r = S.reports.get(rid);
  if (S.resultsMode && r && !r.lanesLoaded) { r.lanesLoaded = true; loadRecordedLanes(r); }
}

// Results mode: show the recorded swarm (last attempt of every lane) from runs/<id>/lanes.json.
async function loadRecordedLanes(r) {
  const res = await fetch(`/runs/${r.rid}/lanes.json`);
  if (!res.ok) return;
  const lanes = await res.json();
  const stateOf = (a) => ({ compile_error: "compile_error", rejected: "rejected", timeout: "timeout", infra_error: "error",
    pass: Object.keys(a.impacts || {}).some((k) => k.startsWith("exhibit_measured:") && a.impacts[k] > 0) ? "impact_measured" : "passing" }[a.status]
    || ((a.reason || "").toLowerCase().startsWith("assert") ? "assert_failed" : "reverted"));
  for (const l of lanes) {
    const a = l.attempts[l.attempts.length - 1];
    if (!a) continue;
    r.lanes.set(l.id, { id: l.id, state: stateOf(a), round: a.round, score: a.score, why: `${l.hypothesis.title}${a.stalled_at ? " · " + a.stalled_at : ""}`,
      tps: null, dead: !l.alive, adapt: l.adapt_poc });
  }
  if (r.verdict && r.verdict.winning_lane && r.lanes.has(r.verdict.winning_lane) && r.verdict.verdict !== "UNCONFIRMED") r.lanes.get(r.verdict.winning_lane).state = "confirmed";
  r.round = r.verdict ? r.verdict.rounds_run : r.round;
  if (S.active === r.rid) renderActive();
}

function renderActive() {
  const r = S.reports.get(S.active); if (!r) return;
  $("#activeTitle").textContent = `#${r.rid} · ${r.title}`;
  const t = r.truth || {};
  $("#activeMeta").innerHTML = `claimed <span class="sev ${esc(r.claimed)}">${esc(r.claimed)}</span> · submitter ${esc(r.pseudonym || "")}`;
  $("#roundPill").textContent = r.round ? `round ${r.round}` : "round –";
  const c = r.claim;
  $("#claimBox").innerHTML = c ? `<b>Claim</b> (${esc(c.impact_type)}): ${esc(c.claimed_impact)}<br><b>Targets</b>: ${esc((c.target_functions || []).join(", ") || "–")}${c.has_coded_poc ? " · <b>report has a coded PoC</b>" : ""}` : "extracting claim…";
  $("#swarmLog").innerHTML = r.log.map((x) => `<div>${esc(x)}</div>`).join("");
  renderLanes();
}

function renderLanes() {
  const r = S.reports.get(S.active); const box = $("#lanes"); box.innerHTML = "";
  if (!r) return;
  for (const l of r.lanes.values()) { const d = document.createElement("div"); d.id = "lane-" + l.id; box.appendChild(d); renderLane(l); }
}

function renderLane(l) {
  let d = document.getElementById("lane-" + l.id);
  if (!d) { d = document.createElement("div"); d.id = "lane-" + l.id; $("#lanes").appendChild(d); }
  d.className = `lane s-${l.state}${l.dead ? " dead" : ""}`;
  d.title = l.why || "";
  d.innerHTML = `<div class="id"><span>${esc(l.id)}${l.adapt ? " ⧉" : ""}</span><span class="score">${l.score != null ? fmt(l.score) : ""}</span></div>
    <div class="st">${esc(STATE_LABEL[l.state] || l.state)}</div><div class="why">${esc(l.why || "")}</div>
    <div class="ltps">${l.tps ? fmt(l.tps) + " t/s" : ""}</div>`;
}

function renderInbox() {
  $("#inboxCount").textContent = `${S.order.length} reports`;
  $("#inboxList").innerHTML = S.order.map((rid) => {
    const r = S.reports.get(rid);
    const chip = r.verdict ? `<span class="chip ${r.verdict.verdict}">${r.verdict.verdict.replace("_BY_TRACE", "").replace("SEVERITY_", "SEV ")}</span>` : `<span class="chip ${r.status}">${r.status}</span>`;
    return `<li data-rid="${rid}" class="${rid === S.active ? "active" : ""}"><span class="rid">#${rid}</span><span class="t" title="${esc(r.title)}"><span class="sev ${esc(r.claimed)}">${esc(r.claimed[0] || "")}</span> ${esc(r.title)}</span>${chip}</li>`;
  }).join("");
}

function diffHtml(d) {
  return esc(d || "").split("\n").map((l) => l.startsWith("+") ? `<span class="diff-add">${l}</span>` : l.startsWith("-") ? `<span class="diff-del">${l}</span>` : l.startsWith("@@") ? `<span class="diff-hunk">${l}</span>` : l).join("\n");
}

function addVerdictCard(v) {
  const id = "card-" + v.report;
  document.getElementById(id)?.remove();
  const ok = (x) => (x ? `<span class="ok">✓</span>` : `<span class="bad">✗</span>`);
  const rows = [];
  if (v.verdict === "UNCONFIRMED") {
    const c = v.closest || {};
    rows.push(["search", `${v.attempts} attempts · ${v.rounds_run} rounds · ${v.lanes} lanes`], ["closest", `${c.lane || "–"} r${c.round || "–"} (score ${fmt(c.score)}) ${c.status || ""}`],
      ["stalled at", c.stalled_at || c.reason || "–"], ["stop", v.stop_reason]);
  } else {
    rows.push(["claimed → measured", `${v.claimed_severity} → ${v.measured_severity} (${v.severity_rule})`], ["measured impact", v.measured_impact],
      ["vuln-pass", `${ok(v.vuln_pass?.status === "pass")} passes on vulnerable code`],
      ["fix-fail", `${ok(v.fix_fail && v.fix_fail.status === "fail")} ${esc((v.fix_fail || {}).reason || "")}`],
      ["fix location", fixLocationText(v)],
      ["project tests", v.base_tests && v.base_tests.after_fix ? `${v.base_tests.after_fix[0]}/${v.base_tests.after_fix[1]} pass after fix` : "–"]);
    if (v.duplicate_of) rows.push(["duplicate of", `#${v.duplicate_of} (trace similarity ${fmt(v.duplicate_similarity, 2)})`]);
    rows.push(["found by", `${v.winning_lane} in round ${v.winning_round} of ${v.rounds_run}`]);
  }
  rows.push(["time · tokens", `${fmt(v.wall_s, 1)} s · ${fmt(v.tokens)} tok`]);
  const t = (S.reports.get(v.report) || {}).truth || {};
  const card = document.createElement("div");
  card.className = "card"; card.id = id;
  card.innerHTML = `<div class="top"><span class="chip ${v.verdict}">${v.verdict}</span><span class="muted">#${v.report} · Sherlock: ${esc(t.status || "?")}${t.family ? " " + t.family : ""}</span></div>
    <div class="title">${esc(v.title)}</div>
    <dl class="kv">${rows.map(([k, val]) => `<dt>${esc(k)}</dt><dd>${typeof val === "string" && val.includes("<span") ? val : esc(val)}</dd>`).join("")}</dl>
    ${v.poc && v.fix_diff ? fixSwitchHtml() : ""}
    <div class="actions">${v.poc ? `<button data-act="poc">PoC</button>` : ""}${v.fix_diff ? `<button data-act="diff">fix diff</button>` : ""}<button data-act="files">evidence</button>${v.poc ? `<button data-act="speed">speed replay</button>` : ""}</div>`;
  card.addEventListener("click", (ev) => {
    const side = ev.target.closest(".fs-seg button");
    if (side) runFixSwitch(v.report, side.dataset.code, card.querySelector(".fixswitch"));
    const act = ev.target.dataset?.act;
    selectVerdict(v.report);
    if (act === "poc") modal(`<h3>PoC #${v.report} (${v.winning_lane}, round ${v.winning_round})</h3><pre>${esc(v.poc)}</pre>`);
    if (act === "diff") modal(`<h3>Minimal fix #${v.report}</h3><p class="muted">${esc(v.fix_root_cause || "")}</p><pre>${diffHtml(v.fix_diff)}</pre>`);
    if (act === "files") window.open(`/runs/${v.report}/verdict.json`, "_blank");
    if (act === "speed") { tab("speed"); }
  });
  $("#verdictList").prepend(card);
}

// Fix switch: run the bundle's PoC again in the sandbox, on the pinned code or with the recorded fix.
function fixSwitchHtml() {
  return `<div class="fixswitch">
    <div class="fs-seg" role="group" aria-label="Code the PoC runs against">
      <button data-code="vulnerable" aria-pressed="false"><i></i>vulnerable code</button><button data-code="fixed" aria-pressed="false"><i></i>fixed code</button>
    </div>
    <div class="fs-out muted" aria-live="polite">Run the recorded PoC again, live in the sandbox.</div>
  </div>`;
}

// The fingerprint keeps only fix locations the attacker called; the rest of the diff is listed as a count.
function fixLocationText(v) {
  const all = v.fix_locations || [];
  const onPath = (v.fingerprint && v.fingerprint.fix_locations) || all;
  const off = all.length - onPath.length;
  return onPath.join(", ") + (off > 0 ? ` <span class="muted">(+${off} changed off the attack path)</span>` : "");
}

function impactText(impacts) {
  const parts = Object.entries(impacts || {}).map(([k, x]) => `${k.replace(/_/g, " ")} ${Math.abs(x) >= 1e15 ? fmt(x / 1e18, 2) : fmt(x)}`);
  return parts.length ? ` · measured: ${esc(parts.join(", "))}` : "";
}

async function runFixSwitch(rid, code, box) {
  box.dataset.want = code;
  box.querySelectorAll(".fs-seg button").forEach((b) => b.setAttribute("aria-pressed", String(b.dataset.code === code)));
  box.className = `fixswitch on-${code}`;
  const out = box.querySelector(".fs-out");
  const t0 = performance.now();
  const show = () => { if (box.dataset.want === code) out.innerHTML = `running the PoC on ${code} code in the sandbox… ${fmt((performance.now() - t0) / 1000)} s`; };
  show();
  const tick = setInterval(show, 500);
  try {
    const res = await fetch(`/api/run/${rid}/${code}`, { method: "POST" });
    const d = await res.json();
    if (box.dataset.want !== code) return;
    if (!res.ok) { out.innerHTML = `<span class="bad">${esc(d.error || res.statusText)}</span>`; return; }
    const pill = d.status === "pass" ? `<b class="pill pass">PASSES</b>` : d.status === "fail" ? `<b class="pill fail">FAILS</b>` : `<b class="pill">${esc(d.status)}</b>`;
    const why = d.status === "pass" ? (code === "fixed" ? " the fix does not stop it" : " attack works")
      : d.status === "fail" ? ` reverted: ${esc(d.reason || "")}` : ` ${esc(d.reason || "")}`;
    const age = Date.now() / 1000 - d.ran_at;
    out.innerHTML = `forge test · exploit ${pill}<span>${why}${d.status === "pass" ? impactText(d.impacts) : ""}</span>
      <span class="muted"> · ${age < 5 ? `live run, ${fmt(d.seconds, 1)} s` : `ran ${fmt(age / 60)} min ago in ${fmt(d.seconds, 1)} s`}</span>`;
  } finally { clearInterval(tick); }
}

function selectVerdict(rid) {
  S.selectedVerdict = rid;
  document.querySelectorAll(".card").forEach((c) => c.classList.toggle("sel", c.id === "card-" + rid));
  if (S.reports.has(rid)) { S.pinned = true; setActive(rid); }
  prepareSpeed(rid);
}

function renderScore() {
  const tb = $("#scoreTable tbody");
  tb.innerHTML = S.order.map((rid) => {
    const r = S.reports.get(rid), v = r.verdict, t = r.truth || {};
    const valid = t.status === "canonical" || t.status === "duplicate";
    const verified = v && v.verdict !== "UNCONFIRMED";
    let agree = "";
    if (v) agree = valid ? (verified ? `<span class="ok">✓ found</span>` : `<span class="bad">✗ missed</span>`) : (verified ? `<span class="warn">⚑ review</span>` : `<span class="ok">✓ not confirmed</span>`);
    if (v && verified && valid && v.measured_severity) agree += v.measured_severity === t.final_severity ? ` <span class="ok">sev ✓</span>` : ` <span class="warn">sev ≠</span>`;
    return `<tr><td class="num">${rid}</td><td class="t" title="${esc(r.title)}">${esc(r.title)}</td><td><span class="sev ${esc(r.claimed)}">${esc(r.claimed)}</span></td>
      <td>${v ? `<span class="chip ${v.verdict}">${v.verdict}</span>${v.duplicate_of ? " → #" + v.duplicate_of : ""}` : `<span class="chip ${r.status}">${r.status}</span>`}</td>
      <td>${v && verified && v.measured_severity ? `<span class="sev ${v.measured_severity}">${v.measured_severity}</span>` : ""}</td>
      <td>${esc(t.status || "")}${t.family ? ` <span class="dot" style="background:${famColor(t.family)}">${t.family}</span>` : ""}</td>
      <td>${t.final_severity ? `<span class="sev ${t.final_severity}">${t.final_severity}</span>` : ""}</td><td>${agree}</td>
      <td class="num">${v ? fmt(v.wall_s, 0) + " s" : ""}</td></tr>`;
  }).join("");
}

function clusterHtml(groups) {
  return Object.entries(groups).sort((a, b) => b[1].length - a[1].length).map(([canon, members]) =>
    `<div class="cluster" title="canonical #${canon}">${members.map((m) => { const f = (S.reports.get(m)?.truth || {}).family; return `<span class="dot" style="background:${famColor(f)}" title="#${m} truth: ${f || "not valid"}">${m}</span>`; }).join("")}</div>`).join("");
}

function renderClusters() {
  const trace = {};
  for (const rid of S.order) { const v = S.reports.get(rid).verdict; if (v && v.verdict !== "UNCONFIRMED") (trace[v.duplicate_of || rid] ??= []).push(rid); }
  $("#traceClusters").innerHTML = clusterHtml(trace) || `<span class="muted">appears as exploits are verified</span>`;
  const text = S.evalData?.clustering?.text_clusters_all;
  if (text) {
    const verified = new Set(Object.values(trace).flat());
    const filtered = {};
    for (const [k, v] of Object.entries(text)) { const m = v.filter((x) => verified.has(x)); if (m.length) filtered[k] = m; }
    $("#textClusters").innerHTML = clusterHtml(filtered) + `<div class="muted" style="width:100%;margin-top:6px">Same reports as the left panel; clustered from text alone.</div>`;
  } else $("#textClusters").innerHTML = `<span class="muted">computed when the run finishes</span>`;
  $("#clusterLegend").innerHTML = Object.entries(FAMILY_COLORS).map(([f, c]) => `<span><i style="background:${c}"></i>${f}</span>`).join("") + `<span><i style="background:#59626e"></i>not valid</span><span>colour = Sherlock ground truth; grouping = Exhibit A</span>`;
}

function renderEval() {
  const d = S.evalData; if (!d) return;
  const pct = (x) => (x == null ? "n/a" : Math.round(100 * x) + "%");
  const tr = d.clustering.trace, tx = d.clustering.text_tfidf.common_subset;
  $("#evalBox").innerHTML = `<table><tbody>
    <tr><td>Valid reports with a fix-fail-verified exploit</td><td class="num">${pct(d.recall_valid_exploit_verified.value)} (${d.recall_valid_exploit_verified.hits}/${d.recall_valid_exploit_verified.of})</td></tr>
    <tr><td>…first in their trace cluster (CONFIRMED or SEVERITY_MISMATCH)</td><td class="num">${d.recall_valid_strict.hits}</td></tr>
    <tr><td>Judged-invalid reports flagged for review</td><td class="num">${d.false_confirmation.ids.length}/${d.false_confirmation.of} ${d.false_confirmation.ids.length ? "(#" + d.false_confirmation.ids.join(", #") + ")" : ""}</td></tr>
    <tr><td>Severity agreement with final judging</td><td class="num">${pct(d.severity_agreement.value)} (${d.severity_agreement.agree}/${d.severity_agreement.of})</td></tr>
    <tr><td>Duplicate clustering: trace P/R, ARI</td><td class="num">${fmt(tr.pairwise.precision, 2)} / ${fmt(tr.pairwise.recall, 2)}, ARI ${fmt(tr.ari, 2)}</td></tr>
    <tr><td>Duplicate clustering: text TF-IDF P/R, ARI (same reports)</td><td class="num">${fmt(tx.pairwise.precision, 2)} / ${fmt(tx.pairwise.recall, 2)}, ARI ${fmt(tx.ari, 2)}</td></tr>
    <tr><td>Median wall time per report</td><td class="num">${fmt(d.speed.median_wall_s_per_report, 1)} s</td></tr>
    <tr><td>Decode tok/s p50 / p90</td><td class="num">${fmt(d.speed.tokens_per_s.p50)} / ${fmt(d.speed.tokens_per_s.p90)}</td></tr>
    <tr><td>Total tokens</td><td class="num">${fmt(d.speed.prompt_tokens + d.speed.completion_tokens)}</td></tr>
  </tbody></table><p class="muted">Full table: runs/eval.md</p>`;
}

function modal(html) { $("#modalBody").innerHTML = html; $("#modal").classList.remove("hidden"); }
$("#modalClose").onclick = () => $("#modal").classList.add("hidden");
$("#modal").onclick = (e) => { if (e.target.id === "modal") $("#modal").classList.add("hidden"); };

function tab(name) {
  document.querySelectorAll(".tabs button").forEach((b) => b.classList.toggle("on", b.dataset.tab === name));
  document.querySelectorAll(".panel").forEach((p) => p.classList.toggle("on", p.id === "panel-" + name));
  if (name === "collapse") renderCollapse(S.collapsed ? "stacked" : "scatter", false);
}

// Collapse: every report in the inbox, then the same reports grouped by trace cluster.
function collapseGroups() {
  const clusters = {}, unconfirmed = [];
  for (const rid of S.order) {
    const v = S.reports.get(rid).verdict;
    if (!v) continue;
    if (v.verdict === "UNCONFIRMED") unconfirmed.push(rid);
    else (clusters[v.duplicate_of || rid] ??= []).push(rid);
  }
  const groups = Object.entries(clusters).sort((a, b) => b[1].length - a[1].length).map(([canon, members]) => {
    const fams = members.map((m) => S.reports.get(m).truth?.family).filter(Boolean);
    const family = fams.length ? fams.sort((a, b) => fams.filter((x) => x === b).length - fams.filter((x) => x === a).length)[0] : null;
    return { canon, members, family };
  });
  return { groups, unconfirmed };
}

function renderCollapse(stage, animate) {
  const field = $("#collapseField"), W = field.clientWidth, H = field.clientHeight;
  const { groups, unconfirmed } = collapseGroups();
  const decided = groups.reduce((n, g) => n + g.members.length, 0) + unconfirmed.length;
  if (!decided) { field.innerHTML = `<p class="muted">Appears once verdicts are in.</p>`; return; }
  $("#collapseNote").textContent = stage === "stacked"
    ? `${decided} reports → ${groups.length} distinct exploits by trace, ${unconfirmed.length} with no working exploit`
    : `${decided} reports with a verdict, in inbox order`;
  $("#collapseBtn").textContent = stage === "stacked" ? "↺ Inbox order" : "▶ Collapse";
  const pos = {};
  const step = 52, cols = Math.max(1, Math.floor(W / step));
  S.order.forEach((rid, i) => { pos[rid] = { scatter: [(i % cols) * step, Math.floor(i / cols) * 26] }; });
  const colW = Math.min(150, W / Math.max(1, groups.length));
  groups.forEach((g, j) => g.members.forEach((rid, k) => { pos[rid].stacked = [j * colW + 12 + k * 4, 18 + k * 6]; }));
  unconfirmed.forEach((rid, k) => { pos[rid].stacked = [k * step, H - 24]; });
  const before = new Map([...field.querySelectorAll(".cchip")].map((el) => [el.dataset.rid, el.getBoundingClientRect()]));
  const still = !animate || matchMedia("(prefers-reduced-motion: reduce)").matches;
  field.innerHTML = groups.map((g, j) => `<div class="clabel" style="left:${j * colW + 12}px;top:${36 + g.members.length * 6}px;opacity:${stage === "stacked" ? 1 : 0}">
      <b>${g.members.length} report${g.members.length > 1 ? "s" : ""}</b><span style="color:${famColor(g.family)}">${g.family || "invalid"}</span>
      <small>${g.family ? "judges' issue" : "judged invalid · flagged"}</small></div>`).join("")
    + `<div class="clabel uncf" style="top:${H - 46}px;opacity:${stage === "stacked" && unconfirmed.length ? 1 : 0}">${unconfirmed.length} UNCONFIRMED: no working exploit found</div>`
    + Object.entries(pos).filter(([, p]) => p.stacked).map(([rid, p]) => {
      const [x, y] = p[stage];
      const f = S.reports.get(rid).truth?.family, uncf = unconfirmed.includes(rid);
      return `<span class="cchip${uncf && stage === "stacked" ? " dim" : ""}" data-rid="${rid}" style="left:${x}px;top:${y}px;border-left-color:${famColor(f)}">#${rid}</span>`;
    }).join("");
  if (still) return;
  field.querySelectorAll(".cchip").forEach((el, i) => {
    const a = before.get(el.dataset.rid), b = el.getBoundingClientRect();
    if (!a) return;
    el.animate([{ transform: `translate(${a.left - b.left}px, ${a.top - b.top}px)` }, { transform: "none" }],
      { duration: 650, delay: Math.min(i * 6, 400), easing: "cubic-bezier(.2,.8,.2,1)", fill: "backwards" });
  });
  field.querySelectorAll(".clabel").forEach((el) => el.animate([{ opacity: 0 }, { opacity: el.style.opacity }], { duration: 300, delay: 700, fill: "backwards" }));
}
$("#collapseBtn").onclick = () => { S.collapsed = !S.collapsed; renderCollapse(S.collapsed ? "stacked" : "scatter", true); };
document.querySelectorAll(".tabs button").forEach((b) => (b.onclick = () => tab(b.dataset.tab)));
$("#inboxList").addEventListener("click", (e) => { const li = e.target.closest("li"); if (li) { S.pinned = true; setActive(li.dataset.rid); } });
$("#lanes").addEventListener("dblclick", () => { S.pinned = false; });

let speedCall = null, speedPoc = "", raf = null;

async function prepareSpeed(rid) {
  const r = S.reports.get(rid), v = r?.verdict;
  $("#replayBtn").disabled = true;
  if (!v || !v.poc) { $("#speedTitle").textContent = `#${rid}: no PoC to replay (verdict ${v ? v.verdict : "pending"}).`; $("#speedNumbers").textContent = ""; return; }
  const calls = await fetch(`/api/calls/${rid}`).then((x) => (x.ok ? x.json() : []));
  const laneCalls = calls.filter((c) => c.role === "lane" && c.lane === v.winning_lane).sort((a, b) => a.started_at - b.started_at);
  speedCall = laneCalls[laneCalls.length - 1] || null;
  speedPoc = v.poc;
  // per-round critical path: the slowest lane of each round bounds that round's generation time.
  // Without live lane_gen events (results/replay mode), rebuild rounds from the call log: lane calls
  // of one round start within seconds of each other.
  let gens = r.gens;
  if (!gens.length) {
    const lc = calls.filter((c) => c.role === "lane").sort((a, b) => a.started_at - b.started_at);
    let round = 0, prev = null;
    gens = lc.map((c) => { if (prev === null || c.started_at - prev > 5) round++; prev = c.started_at; return { round, wall: c.wall_s, tokens: c.completion_tokens, ttft: c.ttft_s }; });
  }
  const byRound = {};
  for (const g of gens) { const x = (byRound[g.round] ??= { real: 0, sim: 0 }); x.real = Math.max(x.real, g.wall); x.sim = Math.max(x.sim, (g.ttft || 0) + g.tokens / 100); }
  const realGen = Object.values(byRound).reduce((a, x) => a + x.real, 0), simGen = Object.values(byRound).reduce((a, x) => a + x.sim, 0);
  const simTotal = v.wall_s - realGen + simGen;
  $("#speedTitle").textContent = `#${rid} · winning lane ${v.winning_lane}, round ${v.winning_round}`;
  $("#speedNumbers").innerHTML = speedCall
    ? `This call: ${fmt(speedCall.completion_tokens)} tokens, recorded ${fmt(speedCall.wall_s, 1)} s (${fmt(speedCall.tokens_per_s)} tok/s decode, TTFT ${fmt(speedCall.ttft_s, 2)} s) vs ${fmt((speedCall.ttft_s || 0) + speedCall.completion_tokens / 100, 1)} s at 100 tok/s.<br>
       Whole report: recorded ${fmt(v.wall_s, 0)} s to verdict; <b>simulated at 100 tok/s ≈ ${fmt(simTotal, 0)} s</b> (same token counts, same forge time, slowest lane per round).`
    : "No recorded call found for this lane.";
  $("#replayBtn").disabled = !speedCall;
  $("#realCode").textContent = ""; $("#simCode").textContent = "";
}

$("#replayBtn").onclick = () => {
  if (!speedCall) return;
  cancelAnimationFrame(raf);
  // marks: [seconds since start, total streamed chars (reasoning + content), content chars]
  const marks = speedCall.stream_marks || [];
  const contentEnd = marks.length ? marks[marks.length - 1][2] : speedPoc.length;
  const scale = speedPoc.length / Math.max(1, contentEnd);
  const realEnd = marks.length ? marks[marks.length - 1][0] : speedCall.wall_s;
  const simTtft = speedCall.ttft_s || 0, simDur = speedCall.completion_tokens / 100;
  const t0 = performance.now();
  const realChars = (t) => { if (!marks.length) return speedPoc.length * Math.min(1, t / realEnd); let c = 0; for (const [mt, , cc] of marks) { if (mt <= t) c = cc; else break; } return c * scale; };
  const step = () => {
    const t = (performance.now() - t0) / 1000;
    $("#realCode").textContent = speedPoc.slice(0, Math.floor(realChars(t))); $("#realCode").scrollTop = 1e9;
    const simFrac = t < simTtft ? 0 : Math.min(1, (t - simTtft) / simDur);
    $("#simCode").textContent = speedPoc.slice(0, Math.floor(simFrac * speedPoc.length)); $("#simCode").scrollTop = 1e9;
    $("#realClock").textContent = `${fmt(Math.min(t, realEnd), 1)} s${t >= realEnd ? " ✓ done" : ""}`;
    $("#simClock").textContent = `${fmt(Math.min(t, simTtft + simDur), 1)} s${simFrac >= 1 ? " ✓ done" : ` · ${Math.round(simFrac * 100)}%`}`;
    if (simFrac < 1 || t < realEnd) raf = requestAnimationFrame(step);
  };
  raf = requestAnimationFrame(step);
};

const spark = $("#spark").getContext("2d"), sparkHist = [];
setInterval(() => {
  const now = S.lastTs;
  S.ring = S.ring.filter(([ts]) => ts > now - 10);
  const tps = S.ring.filter(([ts]) => ts > now - 1.0).reduce((a, [, n]) => a + n, 0);
  const live = S.ring.length && (Date.now() / 1000 - now < 3 || S.replaying);
  $("#tps").textContent = fmt(live ? tps : 0);
  sparkHist.push(live ? tps : 0); if (sparkHist.length > 110) sparkHist.shift();
  const max = Math.max(1000, ...sparkHist);
  spark.clearRect(0, 0, 220, 34); spark.strokeStyle = "#f2c14e"; spark.lineWidth = 1.5; spark.beginPath();
  sparkHist.forEach((v, i) => { const x = i * 2, y = 33 - (v / max) * 31; i ? spark.lineTo(x, y) : spark.moveTo(x, y); });
  spark.stroke();
  if (S.runStart && !S.runDone) $("#runClock").textContent = `${fmt(Date.now() / 1000 - S.runStart, 0)} s elapsed`;
}, 250);

$("#legend").innerHTML = STATES.map(([s, c]) => `<span><i style="background:${c}"></i>${STATE_LABEL[s]}</span>`).join("");
function connect() {
  const es = new EventSource("/events");
  es.onmessage = (m) => {
    const e = JSON.parse(m.data);
    if (e.type === "history_end") { renderInbox(); renderScore(); renderClusters(); return; }
    if (e.replayed) S.replaying = true;
    const h = handlers[e.type];
    if (h) try { h(e); } catch (err) { console.error(e.type, err); }
  };
  es.onerror = () => { es.close(); setTimeout(connect, 2000); };
}
renderClusters();
connect();
