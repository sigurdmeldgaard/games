# SpilleKassen

En reklamefri, 100% offline-kompatibel Flutter Web **PWA** med 12 sjove minispil på dansk til børn (6–10+ år).

**Spil online eller installér som app:** https://sigurdmeldgaard.github.io/games/

## Spil i SpilleKassen

| Kategori | Spil | Højdepunkter |
|---|---|---|
| **Arkade** | **Klods-knuser**, **Slange-spil** | Touch, D-pad, mus og tastatur, Let/Mellem/Svær (bløde vægge på Let i Slange-spil, bonusser og ekstra bolde i Klods-knuser) |
| **Hjernegymnastik** | **Hemmelig PC**, **Trædoku**, **Vendespil**, **Labyrint** | Pirat-computer til escape room (login med `FISKEBASSE`, piratfisk-pauseskærm, skærm-vågen skrivebord), 9×9 træpuslespil, 3D-vendespil og labyrinter med lommelygte |
| **Læring** | **Matematik-raket**, **Ord-rod** | Begynder (6+, prikhjælp) → Udforsker (8+) → Mester (10+, gange/division og manglende tal); danske ord med æ, ø og å i 3 sværhedsgrader |
| **Kreativ** | **Element-Lab**, **Prinsesse-malebog**, **Tegnestue**, **Regnbue-musik** | Fysik-sandkasse og *Incredible Machine*-spil med 20 golf-baner (få golfbolden i hul med sand, vand, ild, is, olie, planter, syre, lava, krudt, ost, mus, katte og koblede maskiner) + fri sandkasse; 12 eventyrtegninger + lav dine egne prinsesse-skabeloner fra fotos (offline `ndarray` Wasm); fri tegnestue og 8-toners musik |

## Byg og kør lokalt

```bash
flutter analyze
flutter test
(cd packages/photo_coloring_worker && dart pub get && dart test)
dart run tool/build_photo_worker.dart
flutter run -d chrome

# Produktion (offline Wasm PWA til GitHub Pages)
dart run tool/build_photo_worker.dart
flutter build web --release --wasm --web-content-hash --no-web-resources-cdn --base-href "/games/"
```
