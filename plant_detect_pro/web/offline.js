let leafSession;
let localBackend = location.origin === 'http://127.0.0.1:5175';
async function predictPlant(pixels) {
  if (localBackend) {
    try {
      const res = await fetch('/api/offline/predict', {
        method: 'POST', headers: {'Content-Type':'application/octet-stream'},
        body: pixels, signal: AbortSignal.timeout(5000), redirect: 'error'
      });
      if (res.ok) {
        const scores = new Float32Array(await res.arrayBuffer());
        if (scores.length === 38) return scores;
      }
    } catch (_) {
      // Keep the scan on this device even if the local service is unavailable.
    }
    localBackend = false;
  }
  if (!leafSession) {
    leafSession = (async () => {
      if (!window.ort) {
        await new Promise((resolve, reject) => {
          const script = document.createElement('script');
          script.src = 'ort/ort.wasm.min.js';
          script.onload = resolve;
          script.onerror = reject;
          document.head.append(script);
        });
      }
      ort.env.wasm.numThreads = 1;
      ort.env.wasm.wasmPaths = new URL('ort/', document.baseURI).href;
      return ort.InferenceSession.create('assets/assets/model.onnx', {executionProviders:['wasm']});
    })().catch(error => { leafSession = undefined; throw error; });
  }
  const session = await leafSession;
  const output = await session.run({
    pixel_values: new ort.Tensor('float32', pixels, [1, 3, 224, 224])
  });
  return output.logits.data;
}
