// Demo Boardroom (MUSE / Node-RED): room logic.
// step(state, event) -> { state, actions } is pure: the same behaviour as
// netlinx/DemoBoardroom.axs, written as a state machine the flow drives.
// Events and actions are described in muse/README.md.

const { matrix, display, pjlink, qrc, shades } = require("./devices");
const { BTN, LVL, TXT } = require("./panel-map");

const IN = { PC: 1, HDMI1: 2, HDMI2: 3, WIRELESS: 4, CODEC: 5 };
const OUT = { DISPLAY: 1, PROJ: 2 };
const RELAY_SCREEN = 4; // MU-2300 relay 4, maintained: closed = down
const GAIN_MIN = -60;
const GAIN_MAX = 0;
const COOLDOWN_S = 20;
const AUTO_OFF_HOUR = 22;
const AUTO_OFF_WARN_S = 300;
const OFFLINE_AFTER_MS = 30000; // 3 missed polls at 10 s
const TECH_PIN = "1988"; // demo PIN, documented in the README
const DEVICES = [
  ["matrix", "Matrix", BTN.ONLINE_MATRIX],
  ["display", "Display", BTN.ONLINE_DISPLAY],
  ["projector", "Projector", BTN.ONLINE_PROJ],
  ["dsp", "DSP", BTN.ONLINE_DSP],
  ["shades", "Shades", null],
];
const SOURCE_BUTTONS = [BTN.SRC_PC, BTN.SRC_HDMI1, BTN.SRC_HDMI2, BTN.SRC_WIRELESS, BTN.SRC_CODEC];
const LIGHT_BUTTONS = [BTN.LIGHT_1, BTN.LIGHT_2, BTN.LIGHT_3];

function createRoom() {
  return {
    mode: "off", // "off" | "present" | "vc"
    selectedSrc: IN.HDMI1,
    lastTableSrc: IN.HDMI1,
    routes: { 1: 0, 2: 0 },
    projector: "off",
    gain: -20,
    pgmMute: false,
    micMute: true,
    lightScene: 0,
    volumeHeld: 0, // +1 up, -1 down, 0 none
    countdown: 0,
    countdownKind: null, // "cooldown" | "autoOff"
    autoOffArmed: false,
    now: null, // ms of the last tick
    lastSeen: {}, // device -> ms
    online: {}, // device -> boolean
    offlineText: null,
    rpcId: 0,
  };
}

function step(input, event) {
  const s = JSON.parse(JSON.stringify(input)); // structuredClone is not in the Node-RED sandbox
  const actions = [];
  const send = (to, command) => actions.push({ to, command });
  const text = (address, value) => actions.push({ to: "panel", kind: "text", address, text: value });
  const channel = (ch, on) => actions.push({ to: "panel", kind: "channel", channel: ch, on });
  const popup = (name, show) => actions.push({ to: "panel", kind: "popup", name, show });
  const pulse = (relay) => actions.push({ to: "relay", relay, kind: "pulse", ms: 1000 });
  const screen = (down) => actions.push({ to: "relay", relay: RELAY_SCREEN, kind: "set", closed: down });
  const DSP_CONTROLS = ["ProgramGain", "ProgramMute", "MicMute"];
  // Read the controls back straight away so feedback doesn't wait for the 10 s poll.
  const dspSet = (name, value) => {
    send("dsp", qrc.set(++s.rpcId, name, value));
    send("dsp", qrc.get(++s.rpcId, DSP_CONTROLS));
  };

  const modeFeedback = () => {
    channel(BTN.MODE_PRESENT, s.mode === "present");
    channel(BTN.MODE_VC, s.mode === "vc");
  };
  const routeFeedback = () => {
    SOURCE_BUTTONS.forEach((ch, n) => channel(ch, s.selectedSrc === n + 1));
    const onDisplay = s.routes[OUT.DISPLAY] === s.selectedSrc;
    const onProj = s.routes[OUT.PROJ] === s.selectedSrc;
    channel(BTN.DEST_DISPLAY, onDisplay);
    channel(BTN.DEST_PROJ, onProj);
    channel(BTN.DEST_BOTH, onDisplay && onProj);
  };
  const lights = (scene) => {
    s.lightScene = scene;
    pulse(scene); // scenes 1-3 are relays 1-3
    LIGHT_BUTTONS.forEach((ch, n) => channel(ch, scene === n + 1));
  };
  const route = (input, output) => send("matrix", matrix.route(input, output));
  const startCountdown = (kind, seconds) => {
    s.countdownKind = kind;
    s.countdown = seconds;
    text(TXT.COUNTDOWN, `${seconds} s`);
    popup("_Countdown", true);
  };
  const stopCountdown = () => {
    s.countdown = 0;
    s.countdownKind = null;
    popup("_Countdown", false);
  };
  const volume = (direction) => {
    const target = Math.min(GAIN_MAX, Math.max(GAIN_MIN, s.gain + direction));
    if (target === s.gain) return;
    s.gain = target;
    dspSet("ProgramGain", target);
  };

  const presentation = () => {
    s.mode = "present";
    send("projector", pjlink.power(true));
    screen(true);
    lights(2);
    s.selectedSrc = s.lastTableSrc;
    route(s.lastTableSrc, OUT.PROJ);
    popup("_Sources", true);
    text(TXT.STATUS, "Presentation");
    modeFeedback();
  };
  const videoCall = () => {
    s.mode = "vc";
    send("display", display.power(true));
    s.selectedSrc = IN.CODEC;
    route(IN.CODEC, OUT.DISPLAY);
    dspSet("MicMute", 0);
    lights(3);
    popup("_Sources", true);
    text(TXT.STATUS, "Video call");
    modeFeedback();
  };
  const systemOff = () => {
    const projectorWasOn = s.projector === "on" || s.projector === "warming";
    s.mode = "off";
    send("display", display.power(false));
    send("projector", pjlink.power(false));
    dspSet("MicMute", 1);
    route(0, OUT.DISPLAY);
    route(0, OUT.PROJ);
    screen(false);
    lights(1);
    popup("_Sources", false);
    popup("_ConfirmOff", false);
    if (s.countdownKind) stopCountdown();
    if (projectorWasOn) {
      text(TXT.STATUS, "Projector cooling down");
      startCountdown("cooldown", COOLDOWN_S);
    } else {
      text(TXT.STATUS, "System off");
    }
    modeFeedback();
  };

  const onButton = (ch) => {
    if (s.countdownKind === "autoOff") {
      stopCountdown();
      text(TXT.STATUS, "Auto-off cancelled");
    }
    const src = SOURCE_BUTTONS.indexOf(ch);
    const light = LIGHT_BUTTONS.indexOf(ch);
    if (src >= 0) {
      s.selectedSrc = src + 1;
      if (s.selectedSrc >= IN.HDMI1 && s.selectedSrc <= IN.WIRELESS) s.lastTableSrc = s.selectedSrc;
      routeFeedback();
      return;
    }
    if (light >= 0) return lights(light + 1);
    if (ch >= BTN.RELAY_TEST_1 && ch <= BTN.RELAY_TEST_4) return pulse(ch - BTN.RELAY_TEST_1 + 1);
    switch (ch) {
      case BTN.MODE_PRESENT: return presentation();
      case BTN.MODE_VC: return videoCall();
      case BTN.MODE_OFF: return popup("_ConfirmOff", true);
      case BTN.CONFIRM_YES: return systemOff();
      case BTN.CONFIRM_NO: return popup("_ConfirmOff", false);
      case BTN.DEST_DISPLAY:
      case BTN.DEST_BOTH:
        send("display", display.power(true));
        route(s.selectedSrc, OUT.DISPLAY);
        if (ch === BTN.DEST_DISPLAY) return;
      // falls through for "both"
      case BTN.DEST_PROJ:
        send("projector", pjlink.power(true));
        return route(s.selectedSrc, OUT.PROJ);
      case BTN.VOL_UP:
        s.volumeHeld = 1;
        return volume(1);
      case BTN.VOL_DN:
        s.volumeHeld = -1;
        return volume(-1);
      case BTN.PGM_MUTE: return dspSet("ProgramMute", s.pgmMute ? 0 : 1);
      case BTN.MIC_MUTE: return dspSet("MicMute", s.micMute ? 0 : 1);
      case BTN.BLIND_UP: return send("shades", shades.move("UP"));
      case BTN.BLIND_DN: return send("shades", shades.move("DOWN"));
      case BTN.BLIND_STOP: return send("shades", shades.move("STOP"));
      case BTN.SCREEN_UP: return screen(false);
      case BTN.SCREEN_DN: return screen(true);
      case BTN.TECH: return actions.push({ to: "panel", kind: "keypad", prompt: "Enter technician PIN" });
      default: return undefined; // relay tests 5-8 have no relay on the MU-2300
    }
  };

  const onDevice = (name, ev) => {
    s.lastSeen[name] = s.now ?? 0;
    if (name === "projector" && ev && ev.type === "ok") return send("projector", pjlink.queryPower());
    if (!ev || ev.type === "alive" || ev.type === "ok") return;
    if (name === "matrix" && ev.type === "route") {
      s.routes[ev.output] = ev.input;
      return routeFeedback();
    }
    if (name === "projector") {
      if (ev.type === "busy") return text(TXT.STATUS, "Projector is cooling, try again in a moment");
      if (ev.type === "lamp") return text(TXT.LAMP, `${ev.hours} h`);
      if (ev.type === "power") {
        const before = s.projector;
        s.projector = ev.state;
        if (before === ev.state) return;
        if (ev.state === "warming") text(TXT.STATUS, "Projector warming up...");
        if (before === "warming" && ev.state === "on" && s.mode !== "off") text(TXT.STATUS, "Ready");
        if (before === "cooling" && ev.state === "off" && s.countdownKind === "cooldown") {
          stopCountdown();
          text(TXT.STATUS, "System off");
        }
      }
      return;
    }
    if (name === "dsp" && ev.type === "controls") {
      const v = ev.values;
      if (typeof v.ProgramGain === "number") {
        s.gain = v.ProgramGain;
        const clamped = Math.min(GAIN_MAX, Math.max(GAIN_MIN, v.ProgramGain));
        const level = Math.round(((clamped - GAIN_MIN) * 255) / (GAIN_MAX - GAIN_MIN));
        actions.push({ to: "panel", kind: "level", level: LVL.PGM_VOL, value: level });
      }
      if (v.ProgramMute !== undefined) {
        s.pgmMute = v.ProgramMute === 1;
        channel(BTN.PGM_MUTE, s.pgmMute);
      }
      if (v.MicMute !== undefined) {
        s.micMute = v.MicMute === 1;
        channel(BTN.MIC_MUTE, s.micMute);
      }
    }
  };

  const onTick = (date) => {
    s.now = date.getTime();
    if (s.countdown > 0) {
      s.countdown -= 1;
      text(TXT.COUNTDOWN, `${s.countdown} s`);
      if (s.countdown === 0) {
        if (s.countdownKind === "autoOff") systemOff();
        else stopCountdown();
      }
    }
    const hour = date.getHours();
    if (hour === AUTO_OFF_HOUR && date.getMinutes() === 0 && !s.autoOffArmed && s.mode !== "off") {
      s.autoOffArmed = true;
      text(TXT.STATUS, "Room turns off in 5 minutes. Touch the screen to keep it on.");
      startCountdown("autoOff", AUTO_OFF_WARN_S);
    }
    if (hour !== AUTO_OFF_HOUR) s.autoOffArmed = false;

    const offline = [];
    for (const [name, label, fb] of DEVICES) {
      const seen = s.lastSeen[name];
      const online = seen !== undefined && s.now - seen <= OFFLINE_AFTER_MS;
      if (!online) offline.push(label);
      if (fb !== null && s.online[name] !== online) channel(fb, online);
      s.online[name] = online;
    }
    const offlineText = offline.length ? `Offline: ${offline.join(", ")}` : "";
    if (offlineText !== s.offlineText) {
      s.offlineText = offlineText;
      text(TXT.OFFLINE, offlineText);
    }
  };

  switch (event.type) {
    case "button":
      if (event.pressed) onButton(event.channel);
      else if (event.channel === BTN.VOL_UP || event.channel === BTN.VOL_DN) s.volumeHeld = 0;
      break;
    case "ramp":
      if (s.volumeHeld) volume(s.volumeHeld);
      break;
    case "keypad":
      if (event.text === TECH_PIN) popup("_Tech", true);
      else if (event.text !== "ABORT") text(TXT.STATUS, "Wrong PIN");
      break;
    case "device":
      onDevice(event.device, event.event);
      break;
    case "tick":
      onTick(event.now);
      break;
    default:
      break;
  }
  return { state: s, actions };
}

module.exports = { createRoom, step };
