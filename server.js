// Node 18+. Env: ANTHROPIC_API_KEY, APP_TOKEN. Host behind HTTPS.
const http = require('http');
const { ANTHROPIC_API_KEY: key, APP_TOKEN: token, MODEL = 'claude-haiku-5-5', PORT = 3000 } = process.env;
if (!key || !token) throw new Error('Set ANTHROPIC_API_KEY and APP_TOKEN');

http.createServer(async (req, res) => {
  const end = (code, msg) => { res.statusCode = code; res.end(msg); };
  if (req.headers.authorization !== `Bearer ${token}`) return end(401, 'Unauthorized');
  if (req.url === '/health') return end(200, 'ok');
  if (req.method !== 'POST' || req.url !== '/chat') return end(404);
  try {
    let body = '';
    req.setEncoding('utf8');
    for await (const c of req) { body += c; if (body.length > 1e5) return end(413); }
    const { messages, system } = JSON.parse(body);
    while (messages[0]?.role !== 'user') messages.shift();
    const api = await fetch('https://api.anthropic.com/v1/messages', {
      method: 'POST',
      headers: { 'x-api-key': key, 'anthropic-version': '2023-06-01', 'content-type': 'application/json' },
      body: JSON.stringify({ model: MODEL, max_tokens: 1500, stream: true, system, messages,
        tools: [{ type: 'web_search_20250305', name: 'web_search', max_uses: 3 }] }),
    });
    if (!api.ok) { console.error(await api.text()); return end(502, 'AI error'); }
    res.setHeader('content-type', 'text/plain; charset=utf-8');
    let buf = '';
    const dec = new TextDecoder();
    for await (const chunk of api.body) {
      buf += dec.decode(chunk, { stream: true });
      const lines = buf.split('\n');
      buf = lines.pop();
      for (const l of lines) {
        if (!l.startsWith('data:')) continue;
        const d = JSON.parse(l.slice(5)).delta;
        if (d?.type === 'text_delta') res.write(d.text);
      }
    }
    res.end();
  } catch (e) {
    console.error(e);
    res.headersSent ? res.end() : end(500, 'Error');
  }
}).listen(PORT);
