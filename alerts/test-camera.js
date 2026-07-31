// test-camera-server.js
// Simulates a camera's TCP+HTTP presence so you can test the watcher without real hardware.
// Run it, point a test entry in cameras.json at 127.0.0.1:9554, then stop this script (Ctrl+C)
// to simulate the camera going down, and restart it to simulate recovery.

const http = require('http');
const net = require('net');

const PORT = 9554;

const httpServer = http.createServer((req, res) => {
  res.writeHead(200);
  res.end('fake camera web UI OK');
});

const tcpServer = net.createServer((socket) => {
  socket.end();
});

tcpServer.listen(PORT, () => {
  console.log(`Fake camera TCP listening on port ${PORT}`);
});

httpServer.listen(PORT + 1, () => {
  console.log(`Fake camera HTTP listening on port ${PORT + 1}`);
  console.log(`Press Ctrl+C to simulate this camera going DOWN.`);
});