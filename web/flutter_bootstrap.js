{{flutter_js}}
{{flutter_build_config}}

{
  // Chrome and Edge get the WebAssembly build, which is smaller and draws faster.
  // Every other browser gets the JavaScript one, and so does one where the first
  // doesn't load.
  const config = { suppressMultithreadingWarning: true };
  let began = false;
  const start = () => _flutter.loader.load({
    config,
    onEntrypointLoaded: async (engine) => {
      began = true;
      const app = await engine.initializeEngine(config);
      await app.runApp();
    },
  });
  start().catch((problem) => {
    const site = _flutter.buildConfig, plain = site.builds.filter((b) => b.compileTarget !== 'dart2wasm');
    if (began || !plain.length || plain.length === site.builds.length) throw problem;
    console.warn('Starting the JavaScript build instead:', problem);
    site.builds = plain;
    return start();
  });
}
