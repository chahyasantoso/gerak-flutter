{{flutter_js}}
{{flutter_build_config}}

// Everything comes from this page's own folder, so it also runs where other hosts are blocked.
_flutter.loader.load({
  config: { canvasKitBaseUrl: 'canvaskit/', canvasKitVariant: 'full' },
  onEntrypointLoaded: async (initializer) => {
    const app = await initializer.initializeEngine();
    await app.runApp();
    document.getElementById('loading').remove();
  },
});
