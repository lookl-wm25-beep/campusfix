import { createServer } from 'node:http';
import { createServer as createHttpsServer } from 'node:https';
import { readFileSync } from 'node:fs';
import { WebSocketServer, WebSocket } from 'ws';
import { pool } from './db.js';
import { createApp, sessionUser } from './app.js';
import { startReportRetention } from './report-retention.js';

const sockets=new Set();
const publish=ids=>{for(const ws of sockets) if(ids.includes(ws.userId) && ws.readyState===WebSocket.OPEN) ws.send(JSON.stringify({type:'refresh'}));};
const revoke=id=>{for(const ws of sockets) if(ws.userId===id) ws.close(4001,'Session revoked');};
const stopReportRetention=startReportRetention(pool,publish);
const app=createApp(pool,publish,revoke);
const server=createServer(app);
const servers=[server];
if (process.env.TLS_CERT_PATH && process.env.TLS_KEY_PATH) {
  const secureServer=createHttpsServer({cert:readFileSync(process.env.TLS_CERT_PATH),key:readFileSync(process.env.TLS_KEY_PATH)},app);
  servers.push(secureServer);
  secureServer.listen(Number(process.env.HTTPS_PORT || 3443),process.env.HOST || '127.0.0.1',()=>console.log('CampusFix HTTPS API listening on port '+(process.env.HTTPS_PORT || 3443)));
}
const wss=new WebSocketServer({noServer:true,path:'/events',maxPayload:1024});
for (const listener of servers) listener.on('upgrade',(req,socket,head)=>{
  if (req.url !== '/events') { socket.destroy(); return; }
  wss.handleUpgrade(req,socket,head,ws=>wss.emit('connection',ws,req));
});
wss.on('connection',ws=>{
  const timeout=setTimeout(()=>ws.close(4001,'Authentication required'),5000);
  ws.once('message',async raw=>{
    try {
      const {token}=JSON.parse(raw.toString());
      const user=await sessionUser(pool,token);
      if(!user) return ws.close(4001,'Invalid session');
      clearTimeout(timeout);ws.userId=user.id;ws.token=token;sockets.add(ws);
      ws.send(JSON.stringify({type:'connected'}));
    }catch{ws.close(4001,'Invalid session');}
  });
  ws.on('error',()=>{});
  ws.on('close',()=>{clearTimeout(timeout);sockets.delete(ws);});
});
const heartbeat=setInterval(async()=>{
  for(const ws of sockets) {
    try { if(!await sessionUser(pool,ws.token)) ws.close(4001,'Session expired'); else if(ws.readyState===WebSocket.OPEN) ws.ping(); }
    catch {ws.close(1011,'Database unavailable');}
  }
},30000);
server.listen(Number(process.env.PORT || 3000),process.env.HOST || '127.0.0.1',()=>console.log('CampusFix API listening on port '+(process.env.PORT || 3000)));
async function shutdown(){stopReportRetention();clearInterval(heartbeat);for(const ws of sockets)ws.close();wss.close();for(const listener of servers)listener.close();await pool.end();}
process.on('SIGINT',shutdown);process.on('SIGTERM',shutdown);
