"use strict";
// A sparse draft always sits on top of the active source revision.
const $ = (s, root = document) => root.querySelector(s);
const $$ = (s, root = document) => [...root.querySelectorAll(s)];
const el = id => document.getElementById(id);
const html = value => String(value).replace(/[&<>"']/g, c =>
  ({"&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;"})[c]);
const paths = {
  search: "M20 20l-5.2-5.2M17 10.5a6.5 6.5 0 1 1-13 0 6.5 6.5 0 1 1 13 0",
  folder: "M3 6a2 2 0 0 1 2-2h5l2 3h7a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2zM3 10h18",
  filter: "M3 5h18M6 12h12M9 19h6", right: "M9 6l6 6-6 6", x: "M6 6l12 12M6 18L18 6",
  undo: "M4 10l5-5M4 10l5 5M4 10h11a5 5 0 0 1 0 10h-2",
  redo: "M20 10l-5-5M20 10l-5 5M20 10H9a5 5 0 0 0 0 10h2",
  reset: "M3 10a9 9 0 1 1 1.5 7M3 4v6h6",
  save: "M4 3h12l5 5v12H3V3h1M8 3v6h7V3M8 20v-7h8v7",
  play: "M6 4v16l13-8z", stop: "M5 5h14v14H5z",
  swap: "M3 8h17l-4-4M21 16H4l4 4", help: "M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M9 9a3 3 0 1 1 4 3l-1 1v.6M12 17h.01",
  dice: "M3 5q0-2 2-2h14q2 0 2 2v14q0 2-2 2H5q-2 0-2-2zM7 7h.5M12 12h.5M17 17h.5M7 17h.5M17 7h.5",
  chart: "M4 4v16h16M7 15l5-6 3 3 6-8", check: "M4 12l5 5L20 6",
  download: "M12 3v12l-5-5M12 15l5-5M4 16v4h16v-4",
  upload: "M12 15V3l-5 5M12 3l5 5M4 16v4h16v-4", minus: "M5 12h14", plus: "M5 12h14M12 5v14",
  foe: "M3 4l4 4 5-3 5 3 4-4-2 10-7 7-7-7zM8 12l2 1m6-1-2 1M12 16v2",
  boss: "M2 6l6 5 4-8 4 8 6-5-3 12H5zM6 21h12M12 13v2",
  moon: "M20 14A9 9 0 1 1 10 3a7 7 0 0 0 10 11M17 2v6M14 5h6",
  fiend: "M4 20V11a8 8 0 0 1 16 0v9l-4-3-4 4-4-4zM8 11l2 1m6-1-2 1",
  fire: "M11 2C12 8 4 10 5 15a7 7 0 0 0 14-2l-2-5-2 4C15 6 13 4 11 2zM12 21c-4-2-2-5 0-7 0 3 5 5 0 7",
  duel: "M4 3l4 1 11 13-2 2L4 7zM15 20l5-5M18 18l3 3M4 21l5-5M4 15l5 5M14 8l4-4 3-1-1 4-4 4",
  blast: "M12 2l3 6 6-2-3 6 4 4-7 1-3 5-3-5-7-1 4-4-3-6 6 2zM12 10v4M10 12h4",
  wave: "M2 7q5-4 10 0t10 0M2 12q5-4 10 0t10 0M2 17q5-4 10 0t10 0",
  trash: "M3 6h18M9 6V3h6v3M5 6l1 15h12l1-15M10 10v7M14 10v7",
  info: "M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M12 11v5M12 7.5h.01",
};
const icon = name => `<svg class="ico" viewBox="0 0 24 24" aria-hidden="true"><path d="${paths[name]}"/></svg>`;
$$("[data-icon]").forEach(node => node.outerHTML = icon(node.dataset.icon));

const sections = {hero: "人物", enemy: "怪物", general: "通用", wave: "波次"};
const headings = {hero: "出战人物", enemy: "敌方单位", general: "战斗规则", wave: "出怪队形"};
const scenes = ["clouds", "gates", "wood", "haze"];
const conditions = ["标准对局", "满灵开局", "对手召唤", "火球对练"];
const conditionsHint = ["", "双方以 30 点灵力开局，覆盖初始灵力。", "对手的首领开局即登场，双方正常出怪。",
  "暂停出怪，每 2.5 秒双方各送出一颗火球。"];
const order = ["left", "right", "mode", "stage", "level", "wave", "scenario", "seed", "auto", "seconds"];
const fmt = n => Number(Number(n).toFixed(5)).toString();
const eq = (a, b) => Object.keys(a).length === Object.keys(b).length && Object.keys(a).every(k => a[k] === b[k]);
let data, fields, pages, vals = {}, prefs, pageId, onlyDirty = false, search = "", last = null;
let history = [], future = [], rows = new Map(), latestState = {}, invalid = new Set();
let draftTimer, draftBusy, toastTimer, polling, dragging, editing, compareBusy = false;
let epoch = 0, saved = 0, modalAction = null, viewing = 0;
const current = id => vals[id] ?? fields[id].base;
const changedCount = p => Object.keys(vals).filter(k => fields[k].page === p).length;
const frame = () => ({changes:{...vals}, settings:{...prefs}});
const payload = () => ({rev:data.rev, ...frame()});
const sameFrame = (a, b) => eq(a.changes, b.changes) && eq(a.settings, b.settings);
const tag = (name, active) => active ? ` ${name}` : "";
function toast(message, bad = false) {
  const node = el("toast");
  clearTimeout(toastTimer);
  node.textContent = message;
  node.hidden = false;
  node.classList.toggle("bad", bad);
  if (el("dialog").open) el("dialog").append(node);
  else document.body.append(node);
  toastTimer = setTimeout(() => node.hidden = true, bad ? 5400 : 2600);
}
async function api(route, body, keepalive = false) {
  const response = await fetch("/api/" + route, body === undefined ? {} : {
    method: "POST", headers: {"Content-Type": "application/json", "X-Rift-Lab": data.token},
    body: JSON.stringify(body), keepalive
  });
  const obj = await response.json();
  if (!response.ok) throw new Error(obj.error || "请求失败");
  return obj;
}
const error = err => toast(err instanceof TypeError ? "本机工具已断开，请双击「数值调试」重新打开。" : err.message, true);

function draftStatus(text, good = false) {
  el("draft").innerHTML = (good ? icon("check") : "") + html(text);
}
function scheduleDraft() {
  epoch++;
  clearTimeout(draftTimer);
  if (invalid.size) return draftStatus("修正参数后保存");
  draftStatus("正在保存草稿…");
  draftTimer = setTimeout(flushDraft, 400);
}
async function flushDraft() {
  if (draftBusy || invalid.size || saved === epoch) return;
  const stamp = epoch;
  draftBusy = true;
  try {
    await api("draft", payload());
    saved = stamp;
    if (stamp === epoch) draftStatus("草稿已保存", true);
  } catch (e) {
    draftStatus("草稿未保存");
    error(e);
  } finally {
    draftBusy = false;
    if (stamp !== epoch) flushDraft();
  }
}
window.addEventListener("pagehide", () => {
  if (data && saved !== epoch && !invalid.size) api("draft", payload(), true).catch(() => {});
});
function remember(before) {
  if (sameFrame(before, frame())) return;
  history.push(before);
  if (history.length > 120) history.shift();
  future = [];
  refresh();
  scheduleDraft();
}
function restore(next) {
  vals = {...next.changes};
  prefs = {...next.settings};
  editing = dragging = null;
  drawEditor(true);
  syncSetup();
  refresh();
  scheduleDraft();
}
function undo(redo = false) {
  const from = redo ? future : history;
  if (!from.length) return;
  (redo ? history : future).push(frame());
  restore(from.pop());
}
function patch(f, value) {
  if (value === f.base) delete vals[f.id];
  else vals[f.id] = value;
}
function normalize(field, raw) {
  const n = raw.trim() === "" ? NaN : Number(raw);
  if (!Number.isFinite(n)) return current(field.id);
  const fixed = Math.max(field.min, Math.min(field.max, n));
  return Number(fmt(field.min + Math.round((fixed-field.min)/field.step)*field.step));
}
function setField(id, value) {
  const before = frame();
  patch(fields[id], value);
  if (onlyDirty || search) drawEditor(true);
  remember(before);
  updateRow(id);
}
function pick(page, track = true) {
  pageId = page.id;
  search = el("query").value = "";
  onlyDirty = false;
  if (track && (page.tab === "hero" || page.tab === "wave")) {
    const before = frame();
    if (page.tab === "hero") prefs.left = data.keys.indexOf(page.id);
    if (page.tab === "wave") prefs.wave = Number(page.id.slice(4)) - 1;
    if (!sameFrame(before, frame())) scheduleDraft();
    syncSetup();
  }
  drawNav();
  drawEditor();
  refresh();
  $(".navitem.active")?.scrollIntoView({block:"nearest", inline:"nearest"});
}
const fieldMatch = f => {
  const p = pages[f.page];
  const words = [sections[p.tab], p.title, p.info, f.group, f.label, f.hint, f.id, ...(f.choices || [])].join(" ").toLowerCase();
  return (!onlyDirty || f.id in vals) && search.toLowerCase().split(/\s+/).every(w => words.includes(w));
};
function drawNav() {
  const tab = pages[pageId].tab;
  const list = data.pages.filter(p => p.tab === tab);
  el("tabs").innerHTML = Object.entries(sections).map(([k, name]) =>
    `<button data-tab="${k}" aria-pressed="${k === tab}">${name}<em></em></button>`).join("");
  el("railHeading").innerHTML = headings[tab] + `<span>${String(list.length).padStart(2,"0")}</span>`;
  el("pages").innerHTML = list.map((p, i) => {
    const portrait = tab === "hero" ? `<img src="/${p.id}.png" alt="">` :
      (tab === "wave" ? String(i+1).padStart(2, "0") : icon(p.icon));
    const sub = tab === "hero" ? data.meta.skills[i] : p.info;
    return `<button class="navitem${tag("active", pageId===p.id)}" data-page="${p.id}" aria-pressed="${pageId===p.id}">
      <span class="avatar">${portrait}</span><span class="navtitle">${html(p.title)}<small>${html(sub)}</small></span>
      <b class="badge" hidden></b></button>`;
  }).join("");
}
function banner(p) {
  const idx = data.keys.indexOf(p.id);
  const art = scenes[idx >= 0 ? [0,1,3,2,3,0][idx] : (p.tab === "enemy" ? 3 : 0)];
  const title = p.tab === "hero" ? `<span class="seal">${html(p.info)}</span>` : "";
  const desc = idx >= 0 ? [["蓄力", "skills"],["反击","ex"],["大招","bombs"]].map(([label,key]) =>
    `<span>${label} <b>${html(data.meta[key][idx])}</b></span>`).join("") : html(p.info);
  const image = idx >= 0 ? `<img class="portrait hero-${p.id}" src="/${p.id}.png" alt="">` : icon(p.icon);
  return `<section class="hero scene-${art}${tag("abstract",idx<0)}">
    <div class="art"><div class="halo"></div>${image}</div>
    <div class="heroCopy"><div class="title"><h2>${html(p.title)}</h2>${title}</div>
    <div class="sub">${desc}</div><div class="metrics" id="metrics"></div></div>
  </section>`;
}
function metrics() {
  if (!el("metrics")) return;
  const p = pages[pageId];
  const get = key => current(p.id+"."+key);
  let list;
  if (p.tab === "hero") {
    const average = get("power") + (p.id === "forge" ? get("third")/3 : 0);
    list = [["射速", (1/get("fire")).toFixed(2)+" 发/秒"],["普攻秒伤", (average/get("fire")).toFixed(2)],
            ["三层蓄力", (3*get("charge")).toFixed(2)+" 秒"]];
  } else if (p.tab === "wave") {
    const groups = data.fields.filter(f => f.page === pageId && f.id.endsWith(".count"))
                      .map(f => current(f.id));
    list = [["单侧", groups.reduce((a,b)=>a+b,0)+" 只"],["双侧", groups.reduce((a,b)=>a+b,0)*2+" 只"],
            ["起始波", "第 "+(prefs.wave+1)+" 波"]];
  } else {
    list = ({
      foe: [["二档普攻击破", Math.ceil(current("foe.hp")/current(data.keys[prefs.left]+".power"))+" 发"],
            ["我方", data.names[prefs.left]]],
      boss: [["法相", data.meta.bosses[prefs.right]], ["本体", "不可击破"],
             [data.meta.aspect_marks[prefs.right], current("aspect."+data.keys[prefs.right])+" 次"],
             ["首轮", (data.keys[prefs.right] === "forge" ? data.meta.glass_first : current("boss.start"))+" 秒"],
             ["退场", data.keys[prefs.right] === "forge" ? "两轮折光" : "10 秒"]],
      moon: [["出现", current("moon.at")+" 秒"], ["增益时长", current("moon.time")+" 秒"]],
      fiend: [["最迟", current("fiend.at")+" 秒"], ["最高速度", (current("fiend.speed")+current("fiend.extra"))+" 像素/秒"]],
      match: [["时限",current("match.time")+" 秒"], ["初始大招", current("match.bombs")+" 次"]],
      fireball: [["蓄力火球击破",Math.ceil(current("fireball.hp")/current(data.keys[prefs.left]+".power"))+" 发"],
                 ["三反基础半径", (current("fireball.size")+current("fireball.grow")*3)+" 像素"]],
      combo: [["最高伤害", current("combo.damage")+current("combo.depth")-1+" 点"],
              ["单只连爆加分上限",(current("combo.depth")-1)*current("combo.bonus")+" 分"]],
      spawn: [["首波入场",fmt(current("spawn.start")+current("spawn.lead"))+" 秒"],
              ["最快间隔",current("spawn.min")+" 秒"]]
    })[pageId];
  }
  el("metrics").innerHTML = list.map(([key,n]) => `<span>${key} <strong>${html(n)}</strong></span>`).join("");
}

function row(f) {
  const hint = `${f.min} – ${f.max} ${f.unit}　步长 ${f.step}${f.hint ? "\n"+f.hint : ""}`;
  const attrs = `min="${f.min}" max="${f.max}" step="${f.step}" aria-label="${html(f.label)}"`;
  const control = f.choices ?
    `<select class="choice" aria-label="${html(f.label)}">${f.choices.map((s,i) => `<option value="${i}">${s}</option>`).join("")}</select>` :
    `<span class="scale"><input type="range" ${attrs} title="${html(hint)}"></span>
     <div class="spin"><button data-step="-1" aria-label="减小${html(f.label)}">${icon("minus")}</button>
      <input type="number" ${attrs} inputmode="decimal"><button data-step="1" aria-label="增大${html(f.label)}">${icon("plus")}</button></div>`;
  return `<div class="row" data-id="${f.id}"><div class="label"><span>${html(f.label)}</span>
    <button class="hint" aria-label="${html(hint)}" data-hint="${html(hint)}">${icon("info")}</button></div>
    ${control}<span class="unit">${f.unit}</span>
    <button class="base" data-base aria-label="将${html(f.label)}恢复为${f.base}" title="恢复默认值">
      ${f.choices ? f.choices[f.base] : fmt(f.base)}${icon("reset")}</button></div>`;
}
function drawEditor(keep = false) {
  const offset = el("scroll").scrollTop;
  const p = pages[pageId];
  const filtering = search || onlyDirty;
  const showing = filtering ? data.fields.filter(fieldMatch) : data.fields.filter(f => f.page === pageId);
  const groups = new Map();
  for (const f of showing) {
    const key = f.page+"/"+f.group;
    if (!groups.has(key)) groups.set(key, []);
    groups.get(key).push(f);
  }
  let out = filtering ? `<div class="resultsHead"><h2>${search ? "搜索结果" : "已改动参数"} <small>${showing.length}</small></h2>
    <button class="text" data-action="clear">返回${html(p.title)} ${icon("x")}</button></div>` : banner(p);
  if (!showing.length) out += `<div class="empty">${search ? "没有找到相关参数" : "数值与当前工程一致"}
    <button class="text" data-action="clear">返回编辑</button></div>`;
  out += `<div class="groupList">`;
  let g = 0;
  for (const group of groups.values()) {
    const f = group[0];
    const target = pages[f.page];
    const title = filtering ? `<button data-jump="${target.id}">${html(target.title)} ${icon("right")}</button>` : "";
    out += `<section class="group"><header><h3>${title}${html(f.group)}</h3>
      <span class="rule"></span>${!filtering && g===0 && p.tab==="wave" ? '<button class="text" data-action="preview">预览队形</button>' : ""}
      ${!filtering && g===0 ? '<button class="text" data-action="resetPage">恢复本页</button>' : ""}
      <span class="baseLabel">默认值</span></header>${group.map(row).join("")}</section>`;
    g++;
  }
  el("editor").innerHTML = out + "</div>";
  rows = new Map($$(".row",el("editor")).map(n => [n.dataset.id, n]));
  for (const f of showing) updateRow(f.id);
  el("scroll").scrollTop = keep ? offset : 0;
  el("filter").setAttribute("aria-pressed", onlyDirty);
  metrics();
}
function updateRow(id) {
  const n = rows.get(id);
  if (!n) return;
  const f = fields[id];
  const v = current(id);
  n.classList.toggle("changed", id in vals);
  n.classList.toggle("invalid", invalid.has(id));
  $(".base",n).disabled = !(id in vals);
  if (f.choices) $(".choice",n).value = v;
  else {
    const slider = $("input[type=range]",n), num = $("input[type=number]",n);
    slider.value = v;
    if (num !== document.activeElement || !editing) num.value = fmt(v);
    const pct = x => (100 * (x-f.min)/(f.max-f.min)).toFixed(3)+"%";
    n.style.setProperty("--value", pct(v));
    n.style.setProperty("--ratio", (f.base-f.min)/(f.max-f.min));
    $("[data-step='-1']",n).disabled = v <= f.min;
    $("[data-step='1']",n).disabled = v >= f.max;
  }
}
function refresh() {
  const problems = data.rules.filter(r => r.strict ? current(r.a) >= current(r.b) : current(r.a) > current(r.b));
  const prev = invalid;
  invalid = new Set(problems.flatMap(p => [p.a, p.b]));
  const warn = el("validation");
  warn.hidden = !problems.length;
  if (problems.length) warn.innerHTML = `<button data-jump="${fields[problems[0].a].page}">${html(problems[0].msg)} · 定位</button>`;
  for (const id of new Set([...prev, ...invalid])) updateRow(id);
  for (const b of $$("[data-page]")) {
    const badge = $(".badge", b);
    badge.textContent = changedCount(b.dataset.page);
    badge.hidden = badge.textContent === "0";
  }
  const ids = Object.keys(vals);
  for (const b of $$("[data-tab]")) {
    b.classList.toggle("marked", ids.some(id => pages[fields[id].page].tab === b.dataset.tab));
  }
  el("count").textContent = ids.length;
  el("libraryCount").textContent = data.profiles.length || "";
  $("[data-action=undo]").disabled = !history.length;
  $("[data-action=redo]").disabled = !future.length;
  $("[data-action=save]").disabled = !!invalid.size;
  $("[data-action=reset]").disabled = !ids.length;
  const reset = $("[data-action=resetPage]");
  if (reset) reset.disabled = !changedCount(pageId);
  const previewBtn = $("[data-action=preview]");
  if (previewBtn) previewBtn.disabled = !!invalid.size || !data.engine;
  const savedDoc = data.profiles.find(x => !x.error && sameFrame(x, frame()));
  el("docName").textContent = savedDoc ? "方案 · " + savedDoc.name : (ids.length ? "自定义草稿" : "工程默认值");
  metrics();
  showState(latestState);
}
function finishNumber(t) {
  const id = t.closest(".row").dataset.id;
  const n = normalize(fields[id], t.value);
  const before = editing || frame();
  editing = null;
  patch(fields[id], n);
  t.value = fmt(n);
  updateRow(id);
  remember(before);
  if (onlyDirty && !(id in vals)) drawEditor(true);
}
const editor = el("editor");
editor.addEventListener("focusin", e => {
  if (e.target.type === "number") editing = frame();
});
editor.addEventListener("focusout", e => {
  if (e.target.type === "number" && editing) finishNumber(e.target);
});
editor.addEventListener("keydown", e => {
  const t = e.target;
  if (t.type !== "number") return;
  if (e.key === "Escape") {
    const id = t.closest(".row").dataset.id;
    t.value = fmt(current(id));
    t.blur();
  }
  if (e.key === "Enter") t.blur();
});
editor.addEventListener("input", e => {
  const t = e.target;
  if (t.type !== "range") return;
  if (!dragging) dragging = frame();
  const f = fields[t.closest(".row").dataset.id];
  patch(f, Number(t.value));
  updateRow(f.id);
  refresh();
});
editor.addEventListener("change", e => {
  const t = e.target, id = t.closest(".row").dataset.id;
  if (t.type === "range") {
    if (dragging) remember(dragging);
    dragging = null;
    if (onlyDirty && !(id in vals)) drawEditor(true);
  } else if (t.matches("select")) setField(id, Number(t.value));
  else if (t.type === "number") finishNumber(t);
});
editor.addEventListener("click", e => {
  const step = e.target.closest("[data-step]");
  const row = e.target.closest(".row");
  if (!row) return;
  const id = row.dataset.id, f = fields[id];
  if (step) setField(id, normalize(f, String(current(id)+Number(step.dataset.step)*f.step)));
  if (e.target.closest("[data-base]")) setField(id, f.base);
});
el("query").addEventListener("input", e => {
  search = e.target.value.trim();
  drawEditor(); refresh();
});
function hint(t) {
  const n = el("hint");
  if (!t) return n.hidden = true;
  n.innerText = t.dataset.hint;
  n.hidden = false;
  const box = t.getBoundingClientRect();
  n.style.left = Math.min(innerWidth - n.offsetWidth - 12, Math.max(10,box.left - 10))+"px";
  n.style.top = (box.top > n.offsetHeight + 12 ? box.top-n.offsetHeight-7 : box.bottom+7)+"px";
}
document.addEventListener("pointerover", e => hint(e.target.closest("[data-hint]")));
document.addEventListener("focusin", e => hint(e.target.closest("[data-hint]")));
document.addEventListener("scroll", () => hint(null), true);

function setupOptions() {
  const options = {left:data.names, right:data.names, stage:data.meta.stages, level:data.meta.difficulties,
    wave:data.pages.filter(p=>p.tab==="wave").map(p=>p.title), scenario:conditions};
  for (const [key, arr] of Object.entries(options)) {
    $("[data-option="+key+"]").innerHTML = arr.map((s,i)=>`<option value="${i}">${html(s)}</option>`).join("");
  }
  $("[data-option=seconds]").innerHTML = [10,30,60,120,180,300].map(s=>`<option value="${s}">${s} 秒</option>`).join("");
}
function syncSetup() {
  for (const t of $$("[data-option]")) {
    const key = t.dataset.option;
    if (t.type === "checkbox") t.checked = Boolean(prefs[key]);
    else {
      if (key==="seconds" && ![...t.options].some(o=>Number(o.value)===prefs.seconds)) {
        t.add(new Option(prefs.seconds+" 秒", String(prefs.seconds)));
      }
      t.value = prefs[key];
    }
    t.disabled = (key==="wave" && prefs.scenario===3) || (key==="auto" && prefs.mode===1);
  }
  for (const b of $$("[data-mode]")) b.setAttribute("aria-pressed", prefs.mode===Number(b.dataset.mode));
  el("players").className = "players scene-"+scenes[prefs.stage];
  el("players").innerHTML = `<img class="p1" src="/${data.keys[prefs.left]}.png" alt="我方">
    <img class="p2" src="/${data.keys[prefs.right]}.png" alt="对手">
    <button data-action="swap" title="交换双方" aria-label="交换双方">${icon("swap")}</button>`;
  el("scenarioHint").textContent = conditionsHint[prefs.scenario];
  showState(latestState);
  metrics();
}
function changeSetup(changes) {
  const before = frame();
  Object.assign(prefs,changes);
  syncSetup();
  remember(before);
}
el("play").addEventListener("change", e => {
  const key = e.target.dataset.option;
  if (!key) return;
  let v = key === "auto" ? Number(e.target.checked) : Number(e.target.value);
  if (key==="seed") v = Math.min(999999999,Math.max(1,Math.floor(v)||1));
  changeSetup({[key]:v});
});
const seconds = ticks => (ticks/60).toFixed(1).replace(/\.0$/, "")+" 秒";
function showState(s) {
  latestState = s;
  const active = s.active, busy = s.busy || s.phase === "starting";
  const pending = active && s.applied && (!eq(s.applied.changes,vals) || order.some(k => k!=="seconds" && s.applied.settings[k]!==prefs[k]));
  const state = el("state");
  state.className = "state"+tag("on",active)+tag("fail",s.phase==="error");
  state.textContent = s.phase==="error" ? "启动失败" : busy ? "准备中" : active ?
    pending ? "修改待应用" : s.live?.paused ? "已暂停" : "试玩中" : s.phase==="closed" ? "已结束" : "未启动";
  el("launch").innerHTML = icon(active ? "reset":"play")+(busy ? "正在准备" : active ? "应用并重开" : "启动试玩");
  el("launch").disabled = busy || !!invalid.size || !data.engine;
  el("measure").disabled = compareBusy || !!invalid.size || !data.engine;
  $("[data-action=stop]").hidden = !active;
  $("[data-action=stop]").disabled = !!s.busy;
  const live = el("live");
  if (!data.engine) live.textContent = "未找到 Godot，请检查使用说明。";
  else if (busy || s.phase === "error") live.textContent = s.note;
  else if (active && s.live?.pilots) {
    const pilots = s.live.pilots;
    live.innerHTML = `<div class="scoreHead"><span>${s.live.winner<0 ? "实战" : "结算"} · ${seconds(s.live.tick)}</span>
      <span>生命 / 击破 / 得分</span></div>` + pilots.map(p =>
      `<div><b>${html(data.names[p.hero])}</b><span>${p.hp}　/　${p.kills}　/　${p.score}</span></div>`).join("");
  } else live.textContent = "";
}
async function poll() {
  if (polling) return;
  polling = true;
  try {
    showState(await api("status"));
  } catch {
    el("state").textContent="已断开";
    el("live").textContent="请双击「数值调试」重新打开本地服务。";
  } finally {
    polling = false;
    setTimeout(poll, latestState.active || latestState.busy ? 800 : 5000);
  }
}
async function launch(stop = false) {
  if (!stop && invalid.size) return;
  el("launch").disabled = true;
  try { showState(await api(stop ? "stop" : "play", payload())); }
  finally { showState(latestState); }
}

function modal(title, body, kind = "") {
  const d = el("dialog");
  el("toast").hidden = true;
  d.className = kind;
  el("dialogTitle").textContent = title;
  el("dialogBody").innerHTML = body;
  if (!d.open) d.showModal();
  el("dialogBody").scrollTop = 0;
}
function confirmDialog(title, text, label, callback) {
  modalAction = callback;
  modal(title, `<p>${html(text)}</p><div class="controls">
    <button data-action="close">取消</button><button class="primary" data-action="ok">${label}</button></div>`);
}
function saveDialog() {
  modal("保存方案", `<p>保存 ${Object.keys(vals).length} 项改动和本次试玩设置。其余参数跟随工程默认值。</p>
    <label class="formLabel">方案名<input id="name" maxlength="32" placeholder="例如　剑冢加速测试" autocomplete="off"></label>
    <div class="controls"><button data-action="close">取消</button><button data-action="saveAs" class="primary">保存</button></div>`);
  el("name").focus();
  el("name").addEventListener("keydown", e => {
    if (e.key==="Enter" && !e.isComposing) $("[data-action=saveAs]").click();
  });
}
async function saveAs(name, id) {
  name = name.trim();
  if (!name) return toast("请填写方案名", true);
  const exists = data.profiles.find(p=>p.name.toLowerCase()===name.toLowerCase());
  if (exists && !id) {
    return confirmDialog("覆盖已有方案", "「"+exists.name+"」已存在，确定用当前数值替换它？", "确认覆盖",
      () => saveAs(name, exists.id));
  }
  const reply = await api("save",{...payload(), name, id});
  data.profiles = reply.profiles;
  el("dialog").close();
  refresh();
  toast("已保存「"+name+"」");
}
function library() {
  const list = data.profiles.map(p => `<li><div><b>${html(p.name)}</b>
    <small>${p.error ? "版本不兼容或文件损坏" : html(Object.keys(p.changes).length+" 项改动 · "+p.updated.slice(0,16).replace("T"," ")+" · v"+p.version)}</small></div>
    <button class="plain" data-load="${p.id}" ${p.error?"disabled":""}>载入</button>
    <button class="tool" title="移除" aria-label="移除方案" data-remove="${p.id}">${icon("trash")}</button></li>`).join("");
  modal("方案库", `<div class="libTools"><button data-action="download">${icon("download")}导出当前 JSON</button>
    <button data-action="import">${icon("upload")}导入 JSON</button></div>
    <ul class="profiles">${list || '<li class="empty">还没有命名方案，调整后可点「保存方案」。</li>'}</ul>
    <p>载入会替换当前草稿，可以撤销。已保存的方案保留在本机。</p>
    <div class="controls"><button data-action="close">关闭</button>
    <button class="primary" data-action="save" ${invalid.size?"disabled":""}>保存当前方案</button></div>`);
}
function loadProfile(obj) {
  const before = frame();
  el("dialog").close();
  pageId = fields[Object.keys(obj.changes)[0]]?.page || data.keys[obj.settings.left];
  onlyDirty = false;
  search = el("query").value = "";
  restore(obj);
  drawNav();
  remember(before);
  refresh();
  toast(obj.rev && obj.rev!==data.rev ? "已按当前工程重新载入差异参数" : "已载入 "+Object.keys(vals).length+" 项改动");
}
function download() {
  if (invalid.size) return toast("请先修正数值",true);
  const doc = {format:data.format, version:data.version, ...payload()};
  const bytes = new Blob([JSON.stringify(doc,null,2)+"\n"], {type:"application/json"});
  const a = document.createElement("a");
  a.download = "裂隙斗法-数值方案-"+new Date().toISOString().replace(/\D/g,"").slice(0,14)+".json";
  a.href = URL.createObjectURL(bytes);
  a.click();
  setTimeout(()=>URL.revokeObjectURL(a.href),5000);
}
el("import").addEventListener("change", async e => {
  const file = e.target.files[0];
  e.target.value = "";
  if (!file) return;
  try {
    if (file.size>96000) throw new Error("文件过大，请选择本工具导出的方案。");
    const profile = JSON.parse(await file.text());
    const reply = await api("import", {profile, rev:data.rev});
    loadProfile({...reply,rev:profile.rev});
  } catch(err) {
    if (err instanceof SyntaxError) toast("无法解析这个 JSON 文件",true);
    else error(err);
  }
});
async function preview() {
  const wave = Number(pageId.slice(4))-1;
  const sent = payload();
  sent.settings.wave=wave;
  const title = "第 "+String(wave+1).padStart(2,"0")+" 波 · 队形预览";
  const key = pageId;
  modal(title,'<div class="empty" id="sampling">正在读取飞行轨迹…</div>',"formation");
  const pending = el("sampling");
  let tape;
  try {
    tape = await api("formation",sent);
  } catch (e) {
    pending.textContent=e.message;
    return;
  }
  if (!el("dialog").open || el("sampling")!==pending) return;
  const palette = ["#a4e2cc","#f0baa1","#abcff5"];
  const groups = [...new Set(tape.tracks.map(t=>t.group))];
  const details = groups.map(group => {
    const k=key+"."+(group+1)+".";
    const style=fields[k+"style"].choices[current(k+"style")];
    return `<span style="--swatch:${palette[group]}">${group+1} 组 · ${style} × ${current(k+"count")}</span>`;
  }).join("");
  const lines = groups.map(group=>{
    const path=tape.tracks.find(t=>t.group===group);
    return `<polyline stroke="${palette[group]}" points="${path.points.map(p=>p.join(",")).join(" ")}"/>`;
  }).join("");
  modal(title,`<div class="legend">${details}</div>
    <svg class="lane" viewBox="0 0 800 900" role="img" aria-label="本波怪物轨迹预览">
      <defs><pattern id="grid" width="100" height="100" patternUnits="userSpaceOnUse">
        <path d="M100 0H0V100" stroke="#fff" opacity=".1" stroke-width="2" fill="none"/></pattern></defs>
      <rect width="800" height="900" fill="url(#grid)"/>
      <g fill="none" opacity=".68" stroke-dasharray="10 10" stroke-width="3">${lines}</g>
      <path d="M400 679l24 58-24-14-24 14z" fill="#fff" opacity=".8"/>
      <g id="dots"></g>
    </svg>
    <div class="scrub"><button id="toggle" class="plain" type="button">暂停</button>
      <input type="range" aria-label="预览时间" id="timeline" min="0" max="${tape.duration}" step="1"><output id="time"></output>
    </div><p>金圈为护甲怪，白色箭头是我方位置。按单侧实际轨迹采样，从预警开始计时，预览时不射击、不碰撞。</p>`,"formation");
  const slider=el("timeline"), toggle=el("toggle"), layer=el("dots");
  let playing = !matchMedia("(prefers-reduced-motion: reduce)").matches;
  let tick=Math.min(tape.duration-1,tape.tracks[0].start+34), lastTime=performance.now();
  function paint() {
    slider.value=Math.round(tick);
    el("time").textContent=(tick/60).toFixed(2)+" 秒";
    toggle.textContent=playing?"暂停":"播放";
    layer.innerHTML=tape.tracks.map(q=>{
      if (tick<q.start || tick>=q.end || !q.points.length) return "";
      const j=(tick-q.start)/tape.stride,i=Math.min(Math.floor(j),q.points.length-1);
      const a=q.points[i], b=q.points[i+1]||a;
      const x=a[0]+(b[0]-a[0])*(j-i),y=a[1]+(b[1]-a[1])*(j-i);
      const ring=q.armor ? `<circle r="${q.radius+9}" fill="none" stroke="#ffce62" stroke-width="6"/>` : "";
      return `<g transform="translate(${x} ${y})">${ring}<circle r="${q.radius}" fill="${palette[q.group]}" stroke="#133531" stroke-width="2"/></g>`;
    }).join("");
  }
  function step(now) {
    if (!el("dialog").open || el("timeline")!==slider) return;
    if (playing) {
      tick=(tick+Math.min(90,now-lastTime)*.06)%tape.duration;
      paint();
    }
    lastTime=now;
    requestAnimationFrame(step);
  }
  toggle.onclick=()=>{playing=!playing;paint();};
  slider.oninput=()=>{playing=false;tick=Number(slider.value);paint();};
  paint();
  requestAnimationFrame(step);
}
async function measure() {
  if (compareBusy || invalid.size) return;
  compareBusy = true;
  const sent = payload();
  el("measure").textContent = "正在模拟两局…";
  showState(latestState);
  try {
    last = {...sent, ...(await api("compare",sent))};
    el("last").hidden = false;
    viewing = 0;
    if (!el("dialog").open) result();
    else toast("对比已完成，可在试玩区查看");
  } finally {
    compareBusy = false;
    el("measure").innerHTML = icon("chart")+"默认值对比";
    showState(latestState);
  }
}
function chart() {
  const series = [last.base.samples, last.current.samples];
  const hi = Math.max(100, ...series.flatMap(a=>a.map(b=>b[viewing+1])));
  const ticks = Math.max(last.base.tick,last.current.tick);
  const lines = series.map((a,i)=>{
    const points = a.map(b=>[Math.round(b[0]*486/ticks)+8,115-100*b[viewing+1]/hi]);
    const [x,y] = points[points.length-1];
    return `<g class="line${i}"><polyline points="${points.map(p=>p.join(",")).join(" ")}"/><circle cx="${x}" cy="${y}" r="3.5"/></g>`;
  });
  return `<div class="plot"><div><b>得分走势</b><span class="defaultKey">工程默认</span><span class="testKey">本次方案</span></div>
    <svg viewBox="0 0 505 124" role="img" aria-label="得分随时间变化">
      <path d="M8 15H494M8 65H494M8 115H494"/>${lines.join("")}</svg>
    <small><span>0 秒</span><span>${seconds(ticks)}</span></small></div>`;
}
function result() {
  if (!last) return;
  const setup = last.settings, defaultRun = last.base, trial = last.current;
  const summary = s => ["我方胜","对手胜","平局"][s.winner] || "未分胜负";
  const pair = [setup.left,setup.right].map((i,k)=>`<button aria-pressed="${k===viewing}" data-view="${k}">
    ${k?"对手":"我方"} · ${html(data.names[i])}</button>`).join("");
  const stats = {score:"得分",hp:"剩余生命",kills:"击破数",cascade:"最高连爆数",depth:"最深爆炸重数",bonus:"连爆加分",
    chain:"最高连击",casts:"蓄力施法",bombs:"大招",returns:"反弹",conversions:"转化"};
  const rows = Object.entries(stats).map(([key,label]) => {
    const base = defaultRun.pilots[viewing][key], value = trial.pilots[viewing][key], d = value-base;
    return `<tr><td>${label}</td><td>${base}</td><td>${value}</td>
      <td class="${d>0?"up":d<0?"down":""}">${d>0?"+":""}${d||"–"}</td></tr>`;
  }).join("");
  const obs = [html(data.meta.difficulties[setup.level]),conditions[setup.scenario],
               "种子 "+setup.seed, "最多 "+setup.seconds+" 秒",Object.keys(last.changes).length+" 项改动"];
  if (setup.scenario!==3) obs.splice(2,0,"第 "+(setup.wave+1)+" 波起");
  modal("默认值对比", `<p>${obs.join(" · ")}</p>
    ${!sameFrame(last,frame()) ? '<p class="warning">当前设置已变动，以下是上次对比结果。</p>' : ""}
    <div class="segmented">${pair}</div>
    ${chart()}<table><thead><tr><th>对局统计</th><th>工程默认</th><th>本次方案</th><th>变化</th></tr></thead>
    <tbody><tr><td>战果</td><td>${summary(defaultRun)}</td><td>${summary(trial)}</td><td>–</td></tr>
    <tr><td>实际用时</td><td>${seconds(defaultRun.tick)}</td><td>${seconds(trial.tick)}</td><td>–</td></tr>
    ${rows}</tbody></table>
    <p>双方由相同难度的电脑操控，使用同一随机种子。提前击倒即结算，折线在结算处终止。一组对局只代表这次开局条件下的表现。</p>`, "results");
}
function help() {
  modal("使用说明", `<h3>编辑与保存</h3>
    <p>选中人物或波次时，试玩区同步切换我方或起始波次。拖动滑块微调，也能直接输入数字，回车后按范围和步长校正。悬停字段旁的提示可看范围。</p>
    <p>点行尾默认值可恢复单项。「仅看改动」会列出所有差异。工具自动保存有效草稿，方案库可以存多套数值，也支持导入和导出 JSON。</p>
    <h3>进入试玩</h3><p>启动独立的 Godot 调试副本。改值后按「应用并重开」，从同一种子开始新一局。第一次使用需要导入资源。调试窗口不读取玩家配置，也不会更新纪录。</p>
    <p>一号玩家用 WASD 移动，空格或 Z 蓄力，X 放大招。关闭自动射击后短按射击。按 Esc 可暂停。电脑观战适合检查同条件对局。火球对练会暂停出怪。</p>
    <h3>查看结果</h3><p>默认值对比按真实战斗逻辑分别模拟两场电脑对战。理论秒伤按单发伤害除以射击间隔计算，未计命中率、蓄力与硬直。</p>
    <p>调试用 Godot 4.5，可用环境变量 RIFT_GODOT 指定引擎。参数文件在 tools/balance_lab/profiles，缓存位于 .rift-work/balance-lab。</p>
    <p>快捷键　/ 搜索　Ctrl S 保存方案　Ctrl Z 撤销　Ctrl Y 重做</p>`);
}
function reset(all) {
  const ids = Object.keys(vals).filter(k => all || fields[k].page === pageId);
  if (!ids.length) return;
  const apply = () => {
    const before = frame();
    for (const k of ids) delete vals[k];
    drawEditor(true); remember(before);
  };
  if (!all) apply();
  else confirmDialog("恢复全部默认值", "将清除当前草稿的 "+ids.length+" 项改动，保留已保存的方案和试玩设置。","恢复默认",apply);
}
const actions = {
  filter:()=>{onlyDirty=!onlyDirty;drawEditor();refresh();},
  clear:()=>pick(pages[pageId],false), undo:()=>undo(), redo:()=>undo(true),
  reset:()=>reset(true), resetPage:()=>reset(false),
  launch:()=>launch(),stop:()=>launch(true),measure,result,help,preview,
  swap:()=>changeSetup({left:prefs.right,right:prefs.left}),
  seed:()=>changeSetup({seed:Math.floor(Math.random()*999999999)+1}),
  save:saveDialog,saveAs:()=>saveAs(el("name").value),library,download,
  import:()=>el("import").click(),close:()=>el("dialog").close(),
  drawer:()=>el("desk").classList.add("drawer"),hideDrawer:()=>el("desk").classList.remove("drawer"),
  ok:()=>{el("dialog").close();return modalAction?.();}
};
document.addEventListener("click", async e=>{
  if (!data) return;
  const button=e.target.closest("button, [data-action]");
  if (!button || button.disabled) return;
  const a = button.dataset;
  try {
    if (a.action) await actions[a.action]();
    if (a.tab) {
      const preferred = {hero:data.keys[prefs.left],wave:"wave"+(prefs.wave+1)};
      pick(pages[preferred[a.tab]] || data.pages.find(p=>p.tab===a.tab),false);
    }
    if (a.page) pick(pages[a.page]);
    if (a.jump) pick(pages[a.jump],false);
    if (a.mode!==undefined) changeSetup({mode:Number(a.mode)});
    if (a.load) loadProfile(data.profiles.find(p=>p.id===a.load));
    if (a.remove) {
      const item = data.profiles.find(p=>p.id===a.remove);
      confirmDialog("移除方案","「"+item.name+"」将移到本地归档，当前草稿不会改变。","移除",async()=>{
        data.profiles=(await api("remove",{rev:data.rev,id:a.remove})).profiles;
        refresh(); library();
      });
    }
    if (a.view!==undefined) {viewing=Number(a.view);result();}
  } catch(err){error(err);}
});
document.addEventListener("keydown", e=>{
  if (!data || e.isComposing || el("dialog").open) return;
  if (e.key==="Escape") {
    if (el("desk").classList.contains("drawer")) actions.hideDrawer();
    else if (!e.target.matches("input[type=number]") && (search || onlyDirty)) actions.clear();
    return;
  }
  const k=e.key.toLowerCase();
  if ((e.ctrlKey || e.metaKey) && k==="s") {
    e.preventDefault();document.activeElement.blur();
    if (!invalid.size) saveDialog();
    return;
  }
  if (e.target.matches("input:not([type=range]), select")) return;
  if ((e.ctrlKey || e.metaKey) && ["z","y"].includes(k)) {
    e.preventDefault();undo(k==="y" || e.shiftKey);
  }
  if (k==="/") {e.preventDefault();el("query").focus();}
});
async function init() {
  try {
    data = await api("config");
    const narrow = matchMedia("(max-width: 433px)");
    const placeholder = () => el("query").placeholder = narrow.matches ? "搜索" : "搜索全部参数";
    placeholder();
    narrow.addEventListener("change",placeholder);
    fields = Object.fromEntries(data.fields.map(f=>[f.id,f]));
    pages = Object.fromEntries(data.pages.map(p=>[p.id,p]));
    vals = {...(data.draft?.changes || {})};
    prefs = {...(data.draft?.settings || data.settings)};
    pageId = data.keys[prefs.left];
    el("version").textContent = "v"+data.version;
    drawNav(); drawEditor(); setupOptions();syncSetup();refresh();
    draftStatus(data.draft ? "草稿已载入":"已同步工程",true);
    if (data.warning) toast(data.warning,true);
    poll();
  } catch(e) {
    el("editor").innerHTML=`<div class="empty">载入失败<p>${html(e.message)}</p>请用项目中的「数值调试」打开本页。</div>`;
    console.error(e);
  }
}
init();
