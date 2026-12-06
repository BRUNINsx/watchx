// Local MQTT-over-WebSocket broker for interop tests: node broker.mjs <port>
import pkg from 'aedes';
import { WebSocketServer, createWebSocketStream } from 'ws';
const port = Number(process.argv[2] || 18083);
const aedes = pkg.createBroker ? await pkg.createBroker() : (pkg.Aedes ? new pkg.Aedes() : pkg());
const wss = new WebSocketServer({ port, handleProtocols: (p) => (p.has('mqtt') ? 'mqtt' : false) });
wss.on('connection', (ws) => aedes.handle(createWebSocketStream(ws)));
console.log(JSON.stringify({ type: 'broker', port }));
