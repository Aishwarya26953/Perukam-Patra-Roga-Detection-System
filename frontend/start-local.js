import { spawn } from 'node:child_process'
import { fileURLToPath } from 'node:url'
import { setTimeout as delay } from 'node:timers/promises'

const site = 'http://localhost:5174'
const api = 'http://127.0.0.1:8000'
const windows = process.platform === 'win32'
let backend

async function check(url, expected) {
  try {
    const res = await fetch(url, { redirect: 'error', signal: AbortSignal.timeout(4000) })
    if (res.ok && (await res.text()).includes(expected)) return true
    throw new Error('Unexpected service at ' + url)
  } catch (err) {
    if (err.cause?.code === 'ECONNREFUSED') return false
    throw err
  }
}

async function start() {
  const ready = () => check(api + '/openapi.json', '"/detect"')
  if (!(await ready())) {
    const python = fileURLToPath(new URL(windows
      ? '../backend/.venv/Scripts/python.exe' : '../backend/.venv/bin/python', import.meta.url))
    backend = spawn(python,
      ['-m', 'uvicorn', 'main:app', '--host', '127.0.0.1', '--port', '8000'],
      { cwd: new URL('../backend/', import.meta.url), stdio: 'inherit' })
    backend.on('error', err => console.error(err.message))
    for (let i = 0; i < 60; i++) {
      await delay(500)
      if (!backend.pid || backend.exitCode !== null) throw new Error('Check backend/.venv and backend/.env')
      if (await ready()) break
    }
    if (!(await ready())) throw new Error('Local backend did not start')
  }
  console.log('Local API ready at ' + api + '/docs')
  if (await check(site, '<title>Plant Disease Detection</title>')) {
    console.log('Open ' + site)
    return
  }
  const flutter = spawn('flutter', ['run', '-d', 'web-server', '--web-hostname',
    'localhost', '--web-port', '5174', '--dart-define=LOCAL_LAPTOP=true'],
    { cwd: new URL('../plant_detect_pro/', import.meta.url), stdio: 'inherit', shell: windows })
  flutter.on('error', err => console.error(err.message))
  flutter.on('close', code => {
    backend?.kill()
    process.exitCode = code ?? 1
  })
}

start().catch(err => {
  backend?.kill()
  console.error(err.message)
  process.exitCode = 1
})
