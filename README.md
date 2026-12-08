# SpilleKassen

En reklamefri, 100% offline-kompatibel Flutter Web **PWA** med 8 sjove minispil på dansk til børn (6–10+ år).

**Spil online eller installér som app:** https://sigurdmeldgaard.github.io/games/

## Spil i SpilleKassen

| Kategori | Spil | Højdepunkter |
|---|---|---|
| **Arkade** | **Klods-knuser**, **Slange-spil** | Touch, D-pad, mus og tastatur, Let/Mellem/Svær (bløde vægge på Let i Slange-spil, bonusser og ekstra bolde i Klods-knuser) |
| **Hjernegymnastik** | **Vendespil**, **Labyrint** | 3D-kortvending med 4 temaer (Dyr, Rummet, Dinoer, Lækkerier), tilfældigt genererede labyrinter (9×9 til 19×19), lommelygte-tilstand og hjælp |
| **Læring** | **Matematik-raket**, **Ord-rod** | Begynder (6+, prikhjælp) → Udforsker (8+) → Mester (10+, gange/division og manglende tal); danske ord med æ, ø og å i 3 sværhedsgrader |
| **Kreativ** | **Tegnestue**, **Regnbue-musik** | Pensel, regnbue, neon på natpapir, stempler, malebogssider og gem billede; 8-toners xylofon/synth med guidede sange (*Lille Stjerne*, *Mester Jakob*, *Glædens Ode*) og Melodi-ekko |

## Byg og kør lokalt

```bash
flutter analyze
flutter test
flutter run -d chrome

# Produktion (offline PWA til GitHub Pages)
flutter build web --release --no-wasm-dry-run --web-content-hash --no-web-resources-cdn --base-href "/games/"
```
