// watcher.js
// Uses only Node.js built-in modules (net, http, child_process, fs) — no npm install required.
// Requires: Node.js 18+, and `ffmpeg` installed on the watcher machine (NOT on the camera) for Level 3 checks.

const net = require('net');
const http = require('http');
const fs = require('fs');
const path = require('path');
const { spawn } = require('child_process');

const CONFIG_PATH = path.join(__dirname, 'cameras.json');
const LOG_PATH = path.join(__dirname, 'events.log');

// In-memory state: tracks current confirmed status + consecutive check counters per camera
const state = {}; // { [cameraId]: { status: 'up'|'down'|'unknown', consecutiveUp, consecutiveDown } }

function loadConfig() {
  const raw = fs.readFileSync(CONFIG_PATH, 'utf8');
  return JSON.parse(raw);
}

// ---------- Level 1: TCP reachability ----------
function tcpCheck(host, port, timeoutMs) {
  return new Promise((resolve) => {
    const socket = new net.Socket();
    let done = false;
    const finish = (result) => {
      if (done) return;
      done = true;
      socket.destroy();
      resolve(result);
    };
    socket.setTimeout(timeoutMs);
    socket.once('connect', () => finish(true));
    socket.once('timeout', () => finish(false));
    socket.once('error', () => finish(false));
    socket.connect(port, host);
  });
}

// ---------- Level 2: HTTP reachability (optional, camera's web UI) ----------
function httpCheck(url, timeoutMs) {
  return new Promise((resolve) => {
    if (!url) return resolve(true); // skip if not configured
    const req = http.get(url, { timeout: timeoutMs }, (res) => {
      res.resume(); // drain
      resolve(res.statusCode < 500);
    });
    req.on('timeout', () => { req.destroy(); resolve(false); });
    req.on('error', () => resolve(false));
  });
}

// ---------- Level 3: RTSP frame pull via ffmpeg ----------
function frameCheck(rtspUrl, timeoutMs) {
  return new Promise((resolve) => {
    if (!rtspUrl) return resolve(true); // skip if not configured
    const ff = spawn('ffmpeg', [
      '-rtsp_transport', 'tcp',
      '-y',
      '-i', rtspUrl,
      '-frames:v', '1',
      '-f', 'null', '-'
    ]);

    let finished = false;
    const timer = setTimeout(() => {
      if (!finished) { finished = true; ff.kill('SIGKILL'); resolve(false); }
    }, timeoutMs);

    ff.on('close', (code) => {
      if (finished) return;
      finished = true;
      clearTimeout(timer);
      resolve(code === 0);
    });
    ff.on('error', () => {
      if (finished) return;
      finished = true;
      clearTimeout(timer);
      resolve(false); // e.g. ffmpeg not installed
    });
  });
}

// ---------- Logging ----------
function logLine(text) {
  const line = `${new Date().toISOString()} ${text}`;
  console.log(line);
  fs.appendFileSync(LOG_PATH, line + '\n');
}

// ---------- Hooks: wire these to your alerting + Besu logging later ----------
async function onStateChange(camera, newStatus) {
  logLine(`STATE CHANGE: ${camera.id} (${camera.location}) -> ${newStatus.toUpperCase()}`);

  // TODO: replace with real alert (Slack webhook / Twilio / SendGrid)
  // await sendAlert(camera, newStatus);

  // TODO: replace with real Besu write
  // await logToLedger(camera.id, newStatus);
}

// ---------- Core check + debounce ----------
async function checkCamera(camera, settings, runFrameCheck) {
  if (!state[camera.id]) {
    state[camera.id] = { status: 'unknown', consecutiveUp: 0, consecutiveDown: 0 };
  }
  const s = state[camera.id];

  const tcpOk = await tcpCheck(camera.host, camera.port, settings.tcpTimeoutMs);
  let httpOk = true;
  let frameOk = true;

  if (tcpOk) {
    httpOk = await httpCheck(camera.httpUrl, settings.tcpTimeoutMs);
  }
  if (tcpOk && httpOk && runFrameCheck && camera.enableFrameCheck) {
    frameOk = await frameCheck(camera.rtspUrl, settings.frameCheckTimeoutMs);
  }

  const isUpThisCheck = tcpOk && httpOk && frameOk;

  if (isUpThisCheck) {
    s.consecutiveUp += 1;
    s.consecutiveDown = 0;
  } else {
    s.consecutiveDown += 1;
    s.consecutiveUp = 0;
  }

  // Debounce: only flip confirmed status after N consistent results
  if (s.status !== 'up' && s.consecutiveUp >= settings.consecutiveSuccessesToMarkUp) {
    s.status = 'up';
    await onStateChange(camera, 'online');
  } else if (s.status !== 'down' && s.consecutiveDown >= settings.consecutiveFailuresToMarkDown) {
    s.status = 'down';
    await onStateChange(camera, 'offline');
  }

  return { id: camera.id, tcpOk, httpOk, frameOk, confirmedStatus: s.status };
}

// ---------- Main loop ----------
let tickCount = 0;

async function tick() {
  const config = loadConfig(); // reloaded every tick so you can add cameras without restarting
  const { cameras, settings } = config;

  tickCount += 1;
  const runFrameCheck = (tickCount * settings.pollIntervalSeconds) % settings.frameCheckIntervalSeconds === 0;

  const results = await Promise.all(
    cameras.map((cam) => checkCamera(cam, settings, runFrameCheck))
  );

  results.forEach((r) => {
    console.log(
      `[check] ${r.id}: tcp=${r.tcpOk} http=${r.httpOk} frame=${r.frameOk} -> confirmed=${r.confirmedStatus}`
    );
  });
}

function start() {
  const config = loadConfig();
  logLine(`Watcher starting. Monitoring ${config.cameras.length} camera(s). Poll interval: ${config.settings.pollIntervalSeconds}s`);
  tick(); // run immediately on start
  setInterval(tick, config.settings.pollIntervalSeconds * 1000);
}

start();