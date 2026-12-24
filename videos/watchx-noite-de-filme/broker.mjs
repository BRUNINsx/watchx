import { WebSocketServer, createWebSocketStream } from 'ws'; import * as A from 'aedes';
const a = A.Aedes?.createBroker ? await A.Aedes.createBroker() : (A.default?.default ? A.default.default() : A.default());
new WebSocketServer({ host:'127.0.0.1', port: 8899, handleProtocols:()=>'mqtt' }).on('connection', (w,r) => a.handle(createWebSocketStream(w), r)); a.on('clientReady',c=>console.log('cliente',c.id)); console.log('ok');
