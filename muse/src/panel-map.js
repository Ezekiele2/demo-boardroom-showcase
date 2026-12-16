// Demo Boardroom touch panel map: the same numbers as netlinx/include/PanelMap.axi
// and docs/panel-map.md (test/panel-map.test.js checks they agree).
// FB_ONLINE_* feedback channels are listed under BTN.

const BTN = Object.freeze({
  MODE_PRESENT: 1,
  MODE_VC: 2,
  MODE_OFF: 3,
  CONFIRM_YES: 4,
  CONFIRM_NO: 5,
  SRC_PC: 11,
  SRC_HDMI1: 12,
  SRC_HDMI2: 13,
  SRC_WIRELESS: 14,
  SRC_CODEC: 15,
  DEST_DISPLAY: 21,
  DEST_PROJ: 22,
  DEST_BOTH: 23,
  VOL_UP: 31,
  VOL_DN: 32,
  PGM_MUTE: 33,
  MIC_MUTE: 34,
  LIGHT_1: 41,
  LIGHT_2: 42,
  LIGHT_3: 43,
  BLIND_UP: 51,
  BLIND_DN: 52,
  BLIND_STOP: 53,
  SCREEN_UP: 61,
  SCREEN_DN: 62,
  TECH: 90,
  ONLINE_MATRIX: 101,
  ONLINE_DISPLAY: 102,
  ONLINE_PROJ: 103,
  ONLINE_DSP: 104,
  RELAY_TEST_1: 111,
  RELAY_TEST_2: 112,
  RELAY_TEST_3: 113,
  RELAY_TEST_4: 114,
  RELAY_TEST_5: 115,
  RELAY_TEST_6: 116,
  RELAY_TEST_7: 117,
  RELAY_TEST_8: 118,
});

const LVL = Object.freeze({
  PGM_VOL: 1,
});

const TXT = Object.freeze({
  STATUS: 1,
  COUNTDOWN: 2,
  LAMP: 3,
  OFFLINE: 4,
});

module.exports = { BTN, LVL, TXT };
