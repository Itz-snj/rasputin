// Renders video.html to video.mp4. Needs Node 22+, Google Chrome and ffmpeg.
//   node render.mjs                full video
//   node render.mjs 3 12.5 20      stills at those seconds
import { spawn, spawnSync } from 'node:child_process'
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
const here = import.meta.dirname, FPS = 30, WORKERS = 4
const CHROME = process.env.CHROME ?? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
const work = fs.mkdtempSync(path.join(os.tmpdir(), 'rasputin-video-'))

const rows = fs.readFileSync(path.join(here, 'kills.txt'), 'utf8').trim().split('\n').map(l => l.split(' '))
const total = rows.find(r => r[0] === 'TOTAL')[1] / 1e6
const kills = rows.filter(r => r[0] === 'KILL').map(r => ({ ms: r[1] / 1e6, m: r[2] }))
const bad = kills.filter(k => k.m === 'x').map(k => k.ms)
const data = { total, kills, open: Math.min(...bad), close: Math.max(...bad), broken: bad.length, cut: 21, empty: 2 }
if (data.cut + data.empty !== data.broken) throw Error('counts do not match kills.txt')
const page = path.join(work, 'page.html')
fs.writeFileSync(page, fs.readFileSync(path.join(here, 'video.html'), 'utf8').replace('/*DATA*/null/**/', JSON.stringify(data)))

async function shoot(id, jobs) {
  const port = 9400 + id
  const chrome = spawn(CHROME, ['--headless=new', `--remote-debugging-port=${port}`, `--user-data-dir=${work}/p${id}`, '--no-first-run', '--hide-scrollbars', '--window-size=1920,1080', `file://${page}#still`], { stdio: 'ignore' })
  let tab
  for (let i = 0; i < 150 && !tab; i++) {
    await new Promise(r => setTimeout(r, 100))
    try { tab = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(x => x.type === 'page') } catch {}
  }
  const ws = new WebSocket(tab.webSocketDebuggerUrl); await new Promise(r => (ws.onopen = r))
  let n = 0; const wait = {}
  ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id) { wait[m.id](m.result); delete wait[m.id] } }
  const send = (method, params = {}) => new Promise(r => { wait[++n] = r; ws.send(JSON.stringify({ id: n, method, params })) })
  await send('Emulation.setDeviceMetricsOverride', { width: 1920, height: 1080, deviceScaleFactor: 1, mobile: false })
  await send('Runtime.evaluate', { expression: 'document.fonts.ready', awaitPromise: true })
  for (const [t, file] of jobs) {
    const r = await send('Runtime.evaluate', { expression: `render(${t});new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r)))`, awaitPromise: true })
    if (r.exceptionDetails) throw Error(r.exceptionDetails.exception.description)
    fs.writeFileSync(file, Buffer.from((await send('Page.captureScreenshot', { format: 'png' })).data, 'base64'))
  }
  ws.close(); chrome.kill()
}
const stills = process.argv.slice(2).map(Number)
if (stills.length) {
  await shoot(0, stills.map((t, i) => [t, path.join(process.env.OUT ?? here, `still-${i}.png`)]))
} else {
  const frames = Array.from({ length: 33.5 * FPS }, (_, i) => [i / FPS, path.join(work, `${String(i).padStart(5, '0')}.png`)])
  const size = Math.ceil(frames.length / WORKERS)
  await Promise.all(Array.from({ length: WORKERS }, (_, w) => shoot(w, frames.slice(w * size, (w + 1) * size))))
  const r = spawnSync('ffmpeg', ['-v', 'error', '-y', '-framerate', String(FPS), '-i', path.join(work, '%05d.png'), '-c:v', 'libx264', '-crf', '15', '-preset', 'slow', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', path.join(process.env.OUT ?? here, 'rasputin.mp4')], { stdio: 'inherit' })
  if (r.status) process.exit(r.status)
}
console.log('done')
