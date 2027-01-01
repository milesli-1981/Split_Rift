import {showClosing} from "./epilogue.js";
import {Duet} from "./duet.js";
import {Lane} from "./board.js";

const $ = id => document.getElementById(id);
const pages = ["pair", "lobby", "battle", "result"];
const lane = new Lane($("lane"));
let current = "", roster = null, frame = null, selected = -1, sequence = 0;
const pointers = new Map();
const controls = {x:0, y:0, hold:false, bomb:false, shake:false};
const client = new Duet("split-rift/1", connection, receive);
const messages = {
  connecting:"正在连接电脑…", reconnect:"连接中断，正在尝试重连…", pin:"房间码不正确，请重新输入。",
  full:"房间已有手机加入，请等待对方退出。", wait:"尝试次数过多，请稍后再试。",
  closed:"电脑已关闭房间。请在电脑上重新开房。", left:"已离开房间。", version:"版本不匹配，请刷新页面。",
  online:"连接成功，正在读取对局…"
};

function show(page) {
  if (page === current) return;
  current = page;
  for (const name of pages) $(name).hidden = name !== page;
}

function connection(status) {
  clearControls();
  frame = null;
  selected = -1;
  lane.clear();
  show("pair");
  $("notice").textContent = messages[status] || "请输入电脑显示的六位房间码";
  $("join").hidden = status === "connecting" || status === "online";
  $("networkNote").textContent = status === "reconnect"
    ? "请检查 Wi-Fi、电脑房间和防火墙。如已重新开房，请重新扫码。"
    : "请让手机和电脑接入同一个局域网。";
  if (status === "pin") $("pin").value = "";
  if (status === "online" && document.hidden) client.send({op:"away",hidden:true});
}

function receive(data) {
  if (data.op === "roster") {
    roster = data;
    lane.roster = data;
    $("match").textContent = data.arena + "　·　对手 " + data.names[data.host];
    const choices = data.names.map((name, i) => {
      const button = document.createElement("button");
      const img = document.createElement("img");
      const label = document.createElement("span");
      img.src = "/p" + i + ".png";
      img.alt = "";
      label.textContent = name;
      button.append(img, label);
      button.onclick = () => choose(i, false);
      return button;
    });
    $("heroes").replaceChildren(...choices);
    return;
  }
  if (data.op !== "state" || !roster) return;
  const changed = !frame || frame.epoch !== data.epoch;
  if (changed) {
    clearControls();
    sequence = 0;
  }
  frame = data;
  if (data.phase === "lobby") {
    show("lobby");
    if (selected !== data.hero) paintChoice(data.hero);
    $("ready").classList.toggle("waiting", data.ready);
    $("ready").textContent = data.ready ? "取消准备" : "准备出战";
    $("hint").textContent = data.ready ? "已准备。请在电脑按回车开战。" : "左手移动，右手蓄力或施放大招，默认自动射击。";
  } else if (data.phase === "result" || data.phase === "review") {
    if (changed) finish(data);
  } else {
    show("battle");
    drawHud(data);
    lane.push(data);
    if (changed && data.phase === "battle") drive();
  }
}

function paintChoice(i) {
  selected = i;
  [...$("heroes").children].forEach((b,index) => b.setAttribute("aria-pressed",String(index === i)));
  $("skill").textContent = roster.skills[i] + "　·　" + roster.bombs[i];
  $("desc").textContent = roster.desc[i] + (roster.rites ? " " + roster.rites[i] : "");
}

function choose(i, ready) {
  if (frame?.phase !== "lobby") return;
  paintChoice(i);
  client.send({op:"select", epoch:frame.epoch, hero:i, ready});
}

function finish(data) {
  show("result");
  lane.clear();
  $("reason").textContent=roster.arena+"　·　"+(data.end==="ko"?"击破决胜":"时间到");
  // Phone controls the right seat. Its own ending always opens first.
  showClosing($("totals"),$("verdict"),roster,[data.me,data.foe],
    data.winner===2?2:1-data.winner,0,["我方","电脑"],data.end);
  $("next").textContent = data.phase === "review" ? "电脑正在回看本局。" : "在电脑上按回车可再战，手机无需重新加入。";
}

function setText(id, value) {
  if ($(id).textContent !== value) $(id).textContent = value;
}

function life(bar, count) {
  while (bar.children.length < 5) bar.append(document.createElement("i"));
  [...bar.children].forEach((node,i) => node.classList.toggle("gone", i >= count));
}

function drawHud(s) {
  const a = s.me, b = s.foe;
  setText("me", "我 · " + roster.names[a.id]);
  const otherTime=b.aspect?.[2];
  setText("foe", roster.names[b.id]+" · "+(otherTime?Math.ceil(otherTime/1000)+"秒":"电脑"));
  setText("clock", Math.floor(s.seconds / 60) + ":" + String(s.seconds % 60).padStart(2,"0"));
  setText("delay", client.rtt ? client.rtt + " ms" : "局域网");
  life($("mylife"),a.hp);
  life($("theirlife"),b.hp);
  setText("score",a.score + " ∶ " + b.score);
  setText("chain",a.stun ? "轻点挣脱" : a.chain > 1 ? a.chain + " 连击" : "");
  const mark = a.aspect;
  const rite = mark ? (mark[2] ? "法相 " + Math.ceil(mark[2]/1000) + "秒" : "法相 " + mark[0] + "/" + mark[1]) : a.max + " 阶";
  setText("chargeInfo", "灵力 " + a.energy + " · " + rite);
  setText("stock", "× " + a.bombs);
  $("bomb").classList.toggle("spent", !a.bombs);
  setText("level", a.cool ? (a.cool / 10).toFixed(1) + "s" : a.tier > 0 ? a.tier + " 阶" : "按住");
  const meter=$("meter");
  meter.classList.toggle("on",a.charge>0);
  [...meter.children].forEach((cell,i)=>{
    const percent=v=>Math.max(0,Math.min(100,v-100*i))+"%";
    cell.style.setProperty("--stored",percent(10*a.energy));
    cell.style.setProperty("--filled",percent(a.charge));
    cell.classList.toggle("ready",i<a.tier);
  });
  const paused = s.phase === "pause";
  $("veil").hidden = !paused && !s.waiting && s.phase !== "intro" && s.winner < 0;
  if (!$("veil").hidden) {
    setText("headline", s.waiting ? "同步中" : paused ? "暂歇" : s.phase === "intro" ? roster.arena : "胜负已分");
    setText("caption", s.waiting ? "连接恢复后自动继续" : paused ? (s.reason ? s.reason + " · " : "") + "请在电脑上继续" : s.phase === "intro" ? "即将开战 · " + s.count : "");
  }
  $("pause").disabled = paused;
}

// Absolute held state is sent regularly. One-shot edges are cleared only
// after the WebSocket accepts them. The host checks epoch and sequence again.
function drive() {
  if (!client.online || frame?.phase !== "battle" || document.hidden) return;
  const msg = {op:"input", epoch:frame.epoch, seq:++sequence, ...controls};
  if (client.send(msg)) controls.bomb = controls.shake = false;
}

function clearControls() {
  pointers.clear();
  for (const id of ["hold","bomb"]) $(id).classList.remove("pressed");
  controls.hold = controls.bomb = controls.shake = false;
  controls.x = controls.y = 0;
  $("knob").style.transform = "";
}

function steer(e) {
  const r = $("base").getBoundingClientRect();
  const x = e.clientX - r.left - r.width / 2;
  const y = e.clientY - r.top - r.height / 2;
  const length = Math.hypot(x,y);
  const distance = r.width * .36;
  const magnitude = Math.min(1, Math.max(0, (length / distance - .09) / .91));
  controls.x = Math.round(1000 * magnitude * x / (length || 1));
  controls.y = Math.round(1000 * magnitude * y / (length || 1));
  $("knob").style.transform = "translate(" + controls.x * distance / 1000 + "px," + controls.y * distance / 1000 + "px)";
}

function release(e) {
  const id = pointers.get(e.pointerId);
  if (!id) return;
  pointers.delete(e.pointerId);
  if (id === "stick") {
    controls.x = controls.y = 0;
    $("knob").style.transform = "";
  } else {
    $(id).classList.remove("pressed");
    if (id !== "bomb") controls[id] = false;
  }
  drive();
}

for (const id of ["stick", "hold", "bomb"]) {
  const element = $(id);
  element.onpointerdown = e => {
    e.preventDefault();
    if (frame?.phase !== "battle" || [...pointers.values()].includes(id)) return;
    pointers.set(e.pointerId,id);
    element.setPointerCapture(e.pointerId);
    if (id === "stick") steer(e);
    else {
      element.classList.add("pressed");
      controls[id] = true;
    }
    controls.shake = true;
    drive();
  };
  element.onpointerup = element.onpointercancel = element.onlostpointercapture = release;
}
$("stick").onpointermove = e => {
  if (pointers.get(e.pointerId) === "stick") steer(e);
};
$("controls").oncontextmenu = e => e.preventDefault();
$("pause").onclick = () => {
  clearControls();
  if (frame) client.send({op:"pause", epoch:frame.epoch});
};
$("ready").onclick = () => choose(selected, !frame.ready);
$("exit").onclick = $("leave").onclick = () => client.leave();
$("join").onsubmit = event => {
  event.preventDefault();
  if (/^[0-9]{6}$/.test($("pin").value)) client.join($("pin").value);
};
document.addEventListener("visibilitychange", () => {
  clearControls();
  client.send({op:"away",hidden:document.hidden});
});
window.addEventListener("blur", () => {
  clearControls();
  if (frame?.phase === "battle") client.send({op:"pause",epoch:frame.epoch});
});
setInterval(drive, 1000 / 30);
const pin = location.hash.slice(1);
if (/^[0-9]{6}$/.test(pin)) client.join(pin);
