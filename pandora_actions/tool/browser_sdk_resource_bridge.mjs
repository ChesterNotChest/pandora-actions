// Test infrastructure only: serve the installed SDK's actual CanvasKit bytes
// when Flutter 3.47.5's Windows test server rejects its own asset paths.
// This neither patches the SDK nor intercepts application/API requests.
import {readFileSync} from 'node:fs';
import {resolve, sep} from 'node:path';

const [port, flutterRoot] = process.argv.slice(2);
if (!/^\d+$/.test(port ?? '') || Number(port) > 65535 || !flutterRoot) {
  console.error('Usage: node tool/browser_sdk_resource_bridge.mjs <test Chrome debug port> <Flutter SDK root>');
  process.exit(2);
}
const sdk = resolve(flutterRoot, 'bin/cache/flutter_web_sdk/canvaskit');
const tabs = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
const tab = tabs.find(t => {
  if (t.type !== 'page' || !t.url.startsWith('http://')) return false;
  const url = new URL(t.url);
  return ['localhost', '127.0.0.1'].includes(url.hostname) && url.pathname === '/static/index.html';
});
if (!tab) throw new Error('No local Flutter test host found; refusing other browser targets');
const testOrigin = new URL(tab.url).origin;
const ws = new WebSocket(tab.webSocketDebuggerUrl);
await new Promise(resolve => {ws.onopen = resolve;});
let id = 0;
const pending = new Map();
const send = (method, params = {}) => new Promise((resolve, reject) => {
  pending.set(++id, {resolve, reject});
  ws.send(JSON.stringify({id, method, params}));
});
ws.onmessage = async event => {
  const message = JSON.parse(event.data);
  if (message.id) {
    const callback = pending.get(message.id);
    pending.delete(message.id);
    if (callback) message.error ? callback.reject(message.error) : callback.resolve(message.result);
    return;
  }
  if (message.method !== 'Fetch.requestPaused') return;
  const request = message.params;
  const url = new URL(request.request.url);
  try {
    if (url.origin !== testOrigin || !url.pathname.startsWith('/canvaskit/')) {
      await send('Fetch.continueRequest', {requestId: request.requestId});
      return;
    }
    const relative = decodeURIComponent(url.pathname.slice('/canvaskit/'.length));
    const file = resolve(sdk, relative);
    if (!file.startsWith(sdk + sep) || !/\.(wasm|js)$/.test(file)) throw new Error('Invalid SDK resource path');
    const bytes = readFileSync(file);
    await send('Fetch.fulfillRequest', {
      requestId: request.requestId,
      responseCode: 200,
      responseHeaders: [
        {name: 'Content-Type', value: file.endsWith('.wasm') ? 'application/wasm' : 'text/javascript'},
        {name: 'Content-Length', value: String(bytes.length)},
      ],
      body: bytes.toString('base64'),
    });
    console.log('SDK resource', relative, bytes.length);
  } catch (error) {
    console.error(String(error));
    await send('Fetch.failRequest', {requestId: request.requestId, errorReason: 'Failed'});
  }
};
await send('Fetch.enable', {patterns: [{urlPattern: `${testOrigin}/canvaskit/*`, requestStage: 'Request'}]});
await send('Runtime.evaluate', {expression: "document.querySelector('iframe').contentWindow.location.reload()"});
console.log('Serving original SDK resources to the local Flutter test host');
const deadline = setTimeout(() => ws.close(), 240000);
await new Promise(resolve => {ws.onclose = resolve;});
clearTimeout(deadline);
