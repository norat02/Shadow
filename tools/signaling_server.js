// Optional signaling server for ShadowChat Zero MAX.
// Only exchanges SDP/ICE setup info. Never relays message content.
// Run: node signaling_server.js  (default port 8080)
const http = require('http');
const url = require('url');

const messages = new Map();
const rooms = new Map();

function sendJson(res, code, obj) {
  res.writeHead(code, { 'Content-Type': 'application/json', 'Access-Control-Allow-Origin': '*' });
  res.end(JSON.stringify(obj));
}

const server = http.createServer((req, res) => {
  if (req.method === 'OPTIONS') { res.writeHead(204, { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Methods': '*' }); return res.end(); }
  const u = url.parse(req.url, true);
  if (req.method === 'POST' && u.pathname === '/signal') {
    let body = '';
    req.on('data', c => body += c);
    req.on('end', () => {
      const msg = JSON.parse(body);
      if (!messages.has(msg.to)) messages.set(msg.to, []);
      messages.get(msg.to).push(msg);
      sendJson(res, 200, { ok: true });
    });
    return;
  }
  if (req.method === 'GET' && u.pathname === '/signal') {
    const to = u.query.to;
    const since = parseInt(u.query.since || '0', 10);
    const list = (messages.get(to) || []).filter(m => (m.ts || 0) > since);
    sendJson(res, 200, list);
    return;
  }
  if (req.method === 'POST' && u.pathname === '/room') {
    const id = Math.random().toString(36).slice(2, 8);
    rooms.set(id, u.query.host || '');
    sendJson(res, 200, { roomId: id });
    return;
  }
  sendJson(res, 404, { error: 'not found' });
});

server.listen(process.env.PORT || 8080, () => console.log('signaling server on', server.address().port));
