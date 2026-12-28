// Generic browser guest for Room v1. Only the host runs the simulation.
export class Duet {
  constructor(game, status, packet) {
    this.game = game;
    this.status = status;
    this.packet = packet;
    this.retry = 0;
    this.socket = null;
    this.online = false;
    this.rtt = 0;
    this.code = "";
    this.interval = setInterval(() => this.watch(), 1000);
    window.addEventListener("pagehide", () => this.suspend());
    window.addEventListener("pageshow", () => {
      if (this.code && !this.socket && !this.timer) this.connect();
    });
  }

  join(pin) {
    this.code = pin;
    this.retry = 0;
    this.connect();
  }

  connect() {
    this.suspend();
    const url = "ws://" + location.hostname + ":" + (Number(location.port) + 1) + "/";
    this.status(this.retry ? "reconnect" : "connecting");
    const socket = new WebSocket(url);
    this.socket = socket;
    this.last = performance.now();
    socket.onopen = () => {
      if (socket === this.socket) socket.send(JSON.stringify({op:"join", game:this.game, v:1, pin:this.code}));
    };
    socket.onmessage = event => {
      if (socket !== this.socket) return;
      this.last = performance.now();
      let data;
      try { data = JSON.parse(event.data); } catch { return; }
      if (data.op === "reject" || data.op === "closed") {
        const reason = data.reason || "closed";
        this.suspend();
        if (reason === "full" && this.retry < 3) this.reconnect();
        else {
          this.code = "";
          this.status(reason);
        }
      } else if (data.op === "welcome") {
        this.online = true;
        this.retry = 0;
        this.status("online");
      } else if (data.op === "pong") {
        this.rtt = Math.round(this.last - this.ping);
      } else if (this.online) this.packet(data);
    };
    socket.onclose = () => {
      if (socket !== this.socket) return;
      this.socket = null;
      this.online = false;
      this.reconnect();
    };
  }

  reconnect() {
    if (!this.code) return;
    this.status("reconnect");
    this.retry++;
    this.timer = setTimeout(() => this.connect(), Math.min(this.retry * 520, 3000));
  }

  watch() {
    if (!this.socket) return;
    if (performance.now() - this.last > 4500) {
      this.suspend();
      this.reconnect();
    } else if (this.online) {
      this.ping = performance.now();
      this.send({op:"ping"});
    }
  }

  send(data) {
    if (!this.online || this.socket.readyState !== WebSocket.OPEN || this.socket.bufferedAmount > 8192) return false;
    this.socket.send(JSON.stringify(data));
    return true;
  }

  suspend() {
    clearTimeout(this.timer);
    this.timer = 0;
    if (this.socket) this.socket.close();
    this.socket = null;
    this.online = false;
  }

  leave() {
    this.send({op:"leave"});
    this.code = "";
    this.suspend();
    this.status("left");
  }
}
