# PlayBox Arcade

An ad-free, 100% offline-capable Flutter Web **Progressive Web App (PWA)** packed with mini-games tailored for kids (ages 6–10+).

## Included Games

| Category | Games | Highlights |
|---|---|---|
| **Arcade** | **Brick Breaker**, **Snack Snake** | Touch drag/swipe, on-screen D-pad, keyboard/mouse controls, Easy/Normal/Hard modes (wrap-around walls on Easy Snake, multi-ball & wide paddle power-ups) |
| **Puzzles** | **Memory Match**, **Maze Explorer** | 3D card flip with 4 themes (Animals, Space, Dinos, Yummy), procedural mazes (9×9 to 19×19), Torchlight mode, and smart hints |
| **Learning** | **Math Rockets**, **Word Scramble** | Starter (6+, visual dots) → Explorer (8+) → Master (10+, multiplication, division & missing numbers); 3-to-9-letter themed word puzzles |
| **Creative** | **Doodle Studio**, **Rainbow Music** | Brushes, rainbow pen, neon glow on night canvas, sticker stamps, coloring-page stencils, PNG save; 8-bar xylophone/synth with guided songs & Melody Echo (Simon Says) |

## Features

- **Zero ads, zero trackers, zero external CDN requests** when built with `--no-web-resources-cdn`.
- **Offline PWA**: Custom `web/sw.js` service worker + `web/manifest.json` + custom icons for Android Chrome ("Install app" / "Add to Home Screen") and Chromebooks.
- **Zero-asset Web Audio**: Procedural Web Audio synthesizer for game sounds and musical instruments with a global mute toggle.
- **Local persistence**: High scores and stars saved locally in browser `localStorage`.

## Build & Run

```bash
# Run tests & static analysis
flutter analyze
flutter test

# Local development server
flutter run -d chrome

# Production offline PWA build (bundles CanvasKit locally)
flutter build web --release --no-wasm-dry-run --web-content-hash --no-web-resources-cdn
```

Serve `build/web/` from any static HTTPS host (or `localhost`), open it in Chrome on an Android tablet/phone or Chromebook, and choose **Install app** to add **PlayBox** to the home screen.

## Adding a New Mini-Game

1. Create a folder under `lib/games/<your_game>/` using `GameScaffold` for consistent navigation, sound toggle, and styling.
2. Add one `GameDefinition` entry to `lib/games/game_registry.dart`.
