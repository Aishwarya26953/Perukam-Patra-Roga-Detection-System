import { spawnSync } from 'node:child_process'

// Keep the same origin so users always see their saved browser history.
const url = 'http://localhost:5173'
let running = false
try {
  const response = await fetch(url, {
    redirect: 'error',
    signal: AbortSignal.timeout(4000),
  })
  const html = await response.text()
  running = response.ok && html.includes('<title>Plant Disease Detection</title>') &&
    html.includes('flutter_bootstrap.js')
  if (!running) {
    console.error('Another service is using port 5173. Free that port and retry.')
    process.exit(1)
  }
} catch (error) {
  if (error.cause?.code !== 'ECONNREFUSED') {
    console.error('Could not verify the server at ' + url + '. Check the address and retry.')
    process.exit(1)
  }
}

if (running) {
  console.log('Plant Disease Detection is already running. Open ' + url)
} else {
  const result = spawnSync('flutter', [
    'run', '-d', 'web-server', '--web-hostname', 'localhost', '--web-port', '5173',
  ], {
    cwd: new URL('../plant_detect_pro/', import.meta.url),
    stdio: 'inherit',
    shell: process.platform === 'win32',
  })
  if (result.error) console.error(result.error.message)
  process.exitCode = result.status ?? 1
}
