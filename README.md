# SpilleKassen

En reklamefri, 100% offline-kompatibel Flutter Web **PWA** med 11 sjove minispil på dansk til børn (6–10+ år).

**Spil online eller installér som app:** https://sigurdmeldgaard.github.io/games/

## Spil i SpilleKassen

| Kategori | Spil | Højdepunkter |
|---|---|---|
| **Arkade** | **Klods-knuser**, **Slange-spil** | Touch, D-pad, mus og tastatur, Let/Mellem/Svær (bløde vægge på Let i Slange-spil, bonusser og ekstra bolde i Klods-knuser) |
| **Hjernegymnastik** | **Hemmelig PC**, **Trædoku**, **Vendespil**, **Labyrint** | Pirat-computer til escape room (login med `FISKEBASSE`, piratfisk-pauseskærm, skærm-vågen skrivebord), 9×9 træpuslespil, 3D-vendespil og labyrinter med lommelygte |
| **Læring** | **Matematik-raket**, **Ord-rod** | Begynder (6+, prikhjælp) → Udforsker (8+) → Mester (10+, gange/division og manglende tal); danske ord med æ, ø og å i 3 sværhedsgrader |
| **Kreativ** | **Prinsesse-malebog**, **Tegnestue**, **Regnbue-musik** | 12 eventyr- og prinsessetegninger med tryk-og-fyld, glimmerfarver og inden-for-stregerne pensel; fri tegnestue og 8-toners xylofon/synth med guidede sange og Melodi-ekko |

## Byg og kør lokalt

```bash
flutter analyze
flutter test
flutter run -d chrome

# Produktion (offline PWA til GitHub Pages)
flutter build web --release --no-wasm-dry-run --web-content-hash --no-web-resources-cdn --base-href "/games/"
```
