import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const PORT = Number(process.env.PORT || 3000);
const HOST = '0.0.0.0';
const WEB_DIR = path.resolve(__dirname, 'build', 'web');
const WEB_INDEX = path.join(WEB_DIR, 'index.html');
const FAVICON_PATH = path.resolve(__dirname, 'assets', 'icons', 'favicon.svg');

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.wasm': 'application/wasm',
  '.pck': 'application/octet-stream',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.webp': 'image/webp',
  '.ico': 'image/x-icon',
  '.ogg': 'audio/ogg',
  '.wav': 'audio/wav',
  '.mp3': 'audio/mpeg',
  '.ttf': 'font/ttf',
  '.woff2': 'font/woff2',
};

const FALLBACK_HTML = `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>Glacier Grenadier</title>
  <link rel="icon" type="image/svg+xml" href="/favicon.svg" />
  <meta name="theme-color" content="#0369a1" />
  <style>
    * { box-sizing: border-box; }
    body {
      margin: 0;
      min-height: 100vh;
      font-family: system-ui, -apple-system, Segoe UI, Roboto, sans-serif;
      color: #e0f2fe;
      background: radial-gradient(circle at 50% 0%, #0ea5e9 0%, #0369a1 32%, #082f49 74%, #020617 100%);
      display: flex;
      align-items: center;
      justify-content: center;
      padding: 24px;
    }
    main {
      width: 100%;
      max-width: 680px;
      background: rgba(6, 22, 46, 0.88);
      border: 2px solid rgba(125, 211, 252, 0.55);
      border-radius: 22px;
      padding: 32px;
      box-shadow: 0 24px 60px rgba(0, 0, 0, 0.48);
    }
    .header {
      display: flex;
      align-items: center;
      gap: 18px;
      margin-bottom: 18px;
    }
    .logo {
      width: 72px;
      height: 72px;
      flex-shrink: 0;
    }
    h1 {
      margin: 0;
      font-size: 2rem;
      letter-spacing: 0.02em;
      color: #fde047;
    }
    .sub {
      margin: 4px 0 0;
      color: #bae6fd;
      font-size: 0.98rem;
    }
    p {
      line-height: 1.55;
      color: #dbeafe;
      margin: 0 0 16px;
    }
    .box {
      background: rgba(8, 47, 73, 0.65);
      border: 1px solid rgba(125, 211, 252, 0.35);
      border-radius: 14px;
      padding: 16px 18px;
      margin-bottom: 16px;
    }
    h2 {
      margin: 0 0 10px;
      font-size: 0.92rem;
      letter-spacing: 0.08em;
      text-transform: uppercase;
      color: #7dd3fc;
    }
    ul {
      margin: 0;
      padding-left: 18px;
      line-height: 1.65;
      color: #e0f2fe;
      font-size: 0.95rem;
    }
    code {
      background: rgba(2, 6, 23, 0.65);
      border: 1px solid rgba(125, 211, 252, 0.25);
      border-radius: 6px;
      padding: 2px 7px;
      font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
      color: #fde68a;
      font-size: 0.9em;
    }
  </style>
</head>
<body>
  <main>
    <div class="header">
      <img class="logo" src="/favicon.svg" alt="Glacier Grenadier" />
      <div>
        <h1>GLACIER GRENADIER</h1>
        <p class="sub">Godot 4.5.2 3D Arcade Defense • Ready for Render Static Site</p>
      </div>
    </div>

    <p>
      The dev server is running on port 3000. Because this project is a <strong>Godot 4.5.2</strong> game
      (not a Vite/React app), the live WebGL preview appears here automatically once the HTML5 export
      is built at <code>build/web/index.html</code>.
    </p>

    <div class="box">
      <h2>Build &amp; Play</h2>
      <ul>
        <li>Deploy on Render as a <strong>Static Site</strong> with build command <code>bash render-build.sh</code> and publish directory <code>build/web</code>.</li>
        <li>Or open <code>project.godot</code> locally in <strong>Godot 4.5.2</strong> and press Play.</li>
        <li>Or run <code>bash render-build.sh</code> to export <code>build/web/index.html</code>, then refresh this page to play right here.</li>
      </ul>
    </div>

    <div class="box">
      <h2>Latest Updates Included</h2>
      <ul>
        <li><strong>Hold to Aim, Release to Throw</strong> (mouse, touch, or Space) with penguin wind-up animation and right-click cancel.</li>
        <li><strong>How To Play</strong> guide shown once before your first run and accessible from the Title and Pause menus.</li>
        <li><strong>Pause Menu</strong> (<code>Esc</code>/<code>P</code>), <strong>Daily Challenge</strong> with reload, <strong>4 Special Abilities</strong> (including Orbital Cannon), and <strong>9 Skins</strong> with 3D shop preview.</li>
      </ul>
    </div>
  </main>
</body>
</html>
`;

function sendFile(res, filePath) {
  const ext = path.extname(filePath).toLowerCase();
  const contentType = MIME_TYPES[ext] || 'application/octet-stream';
  const cacheControl = ext === '.html' ? 'no-cache' : 'public, max-age=3600';
  res.writeHead(200, {
    'Content-Type': contentType,
    'Cache-Control': cacheControl,
  });
  fs.createReadStream(filePath).pipe(res);
}

const server = http.createServer((req, res) => {
  const rawUrl = req.url || '/';
  let pathname = '/';
  try {
    pathname = decodeURIComponent(rawUrl.split('?')[0]);
  } catch {
    res.writeHead(400, { 'Content-Type': 'text/plain; charset=utf-8' });
    res.end('Bad request');
    return;
  }

  if (pathname === '/health') {
    res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8' });
    res.end(JSON.stringify({ ok: true, exported: fs.existsSync(WEB_INDEX) }));
    return;
  }

  if (pathname === '/favicon.svg') {
    const exportedIcon = path.join(WEB_DIR, 'favicon.svg');
    if (fs.existsSync(exportedIcon)) {
      sendFile(res, exportedIcon);
      return;
    }
    if (fs.existsSync(FAVICON_PATH)) {
      sendFile(res, FAVICON_PATH);
      return;
    }
  }

  if (fs.existsSync(WEB_INDEX)) {
    const relativePath = pathname === '/' ? 'index.html' : pathname.replace(/^\/+/, '');
    const candidate = path.resolve(WEB_DIR, relativePath);
    if (
      (candidate === WEB_DIR || candidate.startsWith(WEB_DIR + path.sep)) &&
      fs.existsSync(candidate) &&
      fs.statSync(candidate).isFile()
    ) {
      sendFile(res, candidate);
      return;
    }
    if (!path.extname(relativePath)) {
      sendFile(res, WEB_INDEX);
      return;
    }
    res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
    res.end('Not found');
    return;
  }

  res.writeHead(200, {
    'Content-Type': 'text/html; charset=utf-8',
    'Cache-Control': 'no-cache',
  });
  res.end(FALLBACK_HTML);
});

server.listen(PORT, HOST, () => {
  const mode = fs.existsSync(WEB_INDEX) ? 'serving build/web' : 'awaiting Godot Web export (build/web/index.html)';
  console.log(`Glacier Grenadier dev server listening on http://${HOST}:${PORT} (${mode})`);
});
