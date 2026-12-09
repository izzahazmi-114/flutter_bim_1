{{flutter_js}}
{{flutter_build_config}}

// Our release worker manages updates; do not start Flutter's legacy worker.
_flutter.loader.load({config: {canvasKitBaseUrl: 'canvaskit/'}});
