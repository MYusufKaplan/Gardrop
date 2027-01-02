{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  config: {
    // Force canvaskit renderer but skip GPU requirement
    renderer: "canvaskit",
    canvasKitVariant: "auto",
  },
});
