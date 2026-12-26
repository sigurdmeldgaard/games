import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

import '../../core/app_theme.dart';
import '../../core/sound_engine.dart';
import '../../core/storage.dart';
import '../../core/widgets/game_scaffold.dart';
import 'coloring_models.dart';
import 'coloring_templates.dart';
import 'custom_photo_template.dart';
import 'photo_studio_sheet.dart';

class PrincessColoringGame extends StatefulWidget {
  const PrincessColoringGame({super.key});

  @override
  State<PrincessColoringGame> createState() => _PrincessColoringGameState();
}

enum _ColoringTool {
  fill('Fyld', Icons.format_color_fill_rounded, Color(0xFFFF4D94)),
  brush('Pensel', Icons.brush_rounded, Color(0xFF00BBF9)),
  sticker('Stempler', Icons.star_rounded, Color(0xFFFF9F1C)),
  eraser('Viskelæder', Icons.cleaning_services_rounded, Color(0xFF64748B));

  const _ColoringTool(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;
}

class _PrincessColoringGameState extends State<PrincessColoringGame> {
  static const _gameId = 'prinsesse_malebog';
  static const _lastPageKey = 'prinsesse_last_page';
  static String _pageStorageKey(String pageId) => 'prinsesse_page_$pageId';

  static final List<GradientSwatch> _palette = [
    // 8 magical multi-color fantasy gradients
    const GradientSwatch(
      colors: [Color(0xFFFFB8DE), Color(0xFFFF4D94), Color(0xFF9B5DE5)],
      isFantasy: true,
    ),
    const GradientSwatch(
      colors: [Color(0xFFFFE66D), Color(0xFFFF7B54), Color(0xFFFF3D7F)],
      isFantasy: true,
    ),
    const GradientSwatch(
      colors: [Color(0xFF80FFDB), Color(0xFF00BBF9), Color(0xFF4361EE)],
      isFantasy: true,
    ),
    const GradientSwatch(
      colors: [
        Color(0xFFFF595E),
        Color(0xFFFFCA3A),
        Color(0xFF06D6A0),
        Color(0xFF4CC9F0),
        Color(0xFFC77DFF),
      ],
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      isFantasy: true,
    ),
    const GradientSwatch(
      colors: [Color(0xFF4CC9F0), Color(0xFF4361EE), Color(0xFF3A0CA3)],
      isFantasy: true,
    ),
    const GradientSwatch(
      colors: [Color(0xFFFFF8C9), Color(0xFFFFD166), Color(0xFFD9820B)],
      isFantasy: true,
    ),
    const GradientSwatch(
      colors: [Color(0xFFC7F9CC), Color(0xFF06D6A0), Color(0xFF0A9396)],
      isFantasy: true,
    ),
    const GradientSwatch(
      colors: [
        Color(0xFFFFFFFF),
        Color(0xFFCAF0F8),
        Color(0xFF90E0EF),
        Color(0xFFA5B4FC),
      ],
      isFantasy: true,
    ),
    // 18 rich tonal satin gradients
    GradientSwatch.tonal(const Color(0xFFFF4D94)), // Royal pink
    GradientSwatch.tonal(const Color(0xFFFF8EC4)), // Pastel rose
    GradientSwatch.tonal(const Color(0xFFE63946)), // Ruby red
    GradientSwatch.tonal(const Color(0xFFFF7B54)), // Coral peach
    GradientSwatch.tonal(const Color(0xFFFFD166)), // Crown gold
    GradientSwatch.tonal(const Color(0xFF8AC926)), // Meadow green
    GradientSwatch.tonal(const Color(0xFF06D6A0)), // Mint magic
    GradientSwatch.tonal(const Color(0xFF2EC4B6)), // Mermaid teal
    GradientSwatch.tonal(const Color(0xFF4CC9F0)), // Sky blue
    GradientSwatch.tonal(const Color(0xFF3A86FF)), // Royal blue
    GradientSwatch.tonal(const Color(0xFFC77DFF)), // Lavender
    GradientSwatch.tonal(const Color(0xFF7B2CBF)), // Fairy purple
    GradientSwatch.tonal(const Color(0xFFFFDBB5)), // Light skin
    GradientSwatch.tonal(const Color(0xFFE0AC69)), // Warm medium skin
    GradientSwatch.tonal(const Color(0xFF9E6235)), // Deep skin / chestnut
    GradientSwatch.tonal(const Color(0xFF5C3A21)), // Dark chocolate hair
    GradientSwatch.tonal(const Color(0xFF94A3B8)), // Silver
    const GradientSwatch(
      colors: [Color(0xFFFFFFFF), Color(0xFFF8FAFC), Color(0xFFE2E8F0)],
    ), // Pearl white
  ];

  static const _stickers = ['👑', '✨', '💖', '🦋', '🌸', '⭐', '🌈', '💎'];

  final GlobalKey _canvasKey = GlobalKey();
  final TransformationController _transformController =
      TransformationController();
  final Map<String, ColoringPageArtwork> _artworkByPage = {};
  List<CustomPhotoTemplateSpec> _customSpecs = [];
  List<ColoringPageTemplate> _customTemplates = [];

  int _templateIndex = 0;
  bool _showGallery = false;
  String _galleryFilter = 'Alle';

  _ColoringTool _tool = _ColoringTool.fill;
  FillPattern _fillPattern = FillPattern.silk;
  int _selectedSwatchIndex = 0;
  String _selectedSticker = _stickers.first;
  double _brushFactor = 0.022;
  ColoringStroke? _activeStroke;
  int _celebrationKey = 0;
  double _zoomScale = 1.0;
  Size _lastCanvasSize = const Size(360, 360);

  @override
  void initState() {
    super.initState();
    _restoreAllProgress();
    _transformController.addListener(_onTransformChanged);
  }

  @override
  void dispose() {
    _transformController.removeListener(_onTransformChanged);
    _transformController.dispose();
    super.dispose();
  }

  void _onTransformChanged() {
    final s = _transformController.value.getMaxScaleOnAxis();
    if ((s - _zoomScale).abs() > 0.02 && mounted) {
      setState(() => _zoomScale = s);
    }
  }

  void _setZoomScale(double targetScale) {
    final clamped = targetScale.clamp(1.0, 4.5);
    SoundEngine.instance.playClick();
    if (clamped <= 1.01) {
      _transformController.value = Matrix4.identity();
      setState(() => _zoomScale = 1.0);
      return;
    }
    final size = _lastCanvasSize;
    final current = _transformController.value;
    final curScale = current.getMaxScaleOnAxis();
    // Preserve current viewport center when stepping zoom in/out with buttons
    final viewCenter = Offset(size.width * 0.5, size.height * 0.5);
    final sceneCenter = _transformController.toScene(viewCenter);
    final ratio = clamped / curScale;
    final tx = (viewCenter.dx - sceneCenter.dx * clamped)
        .clamp(size.width * (1 - clamped), 0.0);
    final ty = (viewCenter.dy - sceneCenter.dy * clamped)
        .clamp(size.height * (1 - clamped), 0.0);
    if (ratio.isFinite) {
      final m = Matrix4.identity()
        ..translateByDouble(tx, ty, 0, 1)
        ..scaleByDouble(clamped, clamped, 1, 1);
      _transformController.value = m;
      setState(() => _zoomScale = clamped);
    }
  }

  void _resetZoom() {
    _transformController.value = Matrix4.identity();
    _zoomScale = 1.0;
  }

  List<ColoringPageTemplate> get _allTemplates => [
        ...PrincessColoringTemplates.all,
        ..._customTemplates,
      ];

  void _restoreAllProgress() {
    final storage = PlayBoxStorage.instance;
    _customSpecs = CustomPhotoStore.loadAll();
    _customTemplates = [
      for (final s in _customSpecs) s.toColoringPageTemplate(),
    ];
    final all = _allTemplates;
    final savedPageIdx = storage.getInt(_lastPageKey);
    if (savedPageIdx >= 0 && savedPageIdx < all.length) {
      _templateIndex = savedPageIdx;
    } else {
      _templateIndex = 0;
    }
    for (final tpl in all) {
      final raw = storage.getString(_pageStorageKey(tpl.id));
      if (raw != null && raw.isNotEmpty) {
        final restored = ColoringPageArtwork.tryRestore(raw);
        if (restored != null && !restored.isEmpty) {
          _artworkByPage[tpl.id] = restored;
        }
      }
    }
  }

  void _persistCurrentPage() {
    final storage = PlayBoxStorage.instance;
    final key = _pageStorageKey(_template.id);
    if (_art.isEmpty) {
      storage.setString(key, '');
    } else {
      storage.setString(key, _art.serialize());
    }
  }

  Future<void> _openPhotoStudio() async {
    SoundEngine.instance.playClick();
    final created = await Navigator.of(context).push<CustomPhotoTemplateSpec>(
      MaterialPageRoute(
        builder: (_) => const PhotoColoringStudioPage(),
      ),
    );
    if (!mounted || created == null) return;
    final updated = CustomPhotoStore.addAndPersist(created);
    setState(() {
      _customSpecs = updated;
      _customTemplates = [
        for (final s in _customSpecs) s.toColoringPageTemplate(),
      ];
      final idx = _allTemplates.indexWhere((t) => t.id == created.id);
      _templateIndex = idx >= 0 ? idx : PrincessColoringTemplates.all.length;
      _showGallery = false;
    });
    _resetZoom();
    PlayBoxStorage.instance.setInt(_lastPageKey, _templateIndex);
  }

  void _deleteCustomTemplate(String id) {
    SoundEngine.instance.playClick();
    final currentId = _template.id;
    final updated = CustomPhotoStore.deleteAndPersist(id);
    setState(() {
      _artworkByPage.remove(id);
      _customSpecs = updated;
      _customTemplates = [
        for (final s in _customSpecs) s.toColoringPageTemplate(),
      ];
      final all = _allTemplates;
      if (currentId == id) {
        _templateIndex = 0;
      } else {
        final nextIdx = all.indexWhere((t) => t.id == currentId);
        _templateIndex = nextIdx >= 0 ? nextIdx : 0;
      }
    });
    PlayBoxStorage.instance.setInt(_lastPageKey, _templateIndex);
  }

  GradientSwatch get _selectedSwatch => _palette[_selectedSwatchIndex];

  ColoringPageTemplate get _template {
    final all = _allTemplates;
    if (_templateIndex < 0 || _templateIndex >= all.length) {
      return all.first;
    }
    return all[_templateIndex];
  }

  ColoringPageArtwork _stateFor(String pageId) =>
      _artworkByPage.putIfAbsent(pageId, ColoringPageArtwork.new);

  ColoringPageArtwork get _art => _stateFor(_template.id);

  String? _hitTestRegion(Offset localPos, Size canvasSize) {
    final regions = _template.regions;
    final paths = <Path>[
      for (final r in regions) r.pathBuilder(canvasSize),
    ];

    var directIndex = -1;
    for (var i = regions.length - 1; i >= 0; i--) {
      if (paths[i].contains(localPos)) {
        directIndex = i;
        break;
      }
    }

    // Forgiving micro-target assist: if the finger landed just a few pixels
    // outside a tiny foreground detail (like a crown gem, pearl, or small star)
    // painted ABOVE the directly hit region, snap cleanly to that small detail!
    final canvasArea = canvasSize.width * canvasSize.height;
    final assistRadius = (13.0 / _zoomScale).clamp(3.0, 14.0);
    if (directIndex < regions.length - 1) {
      String? bestSmallId;
      var bestDistSq = double.infinity;

      for (var i = regions.length - 1; i > directIndex; i--) {
        final b = paths[i].getBounds();
        final area = b.width * b.height;
        if (area <= 0 || area > canvasArea * 0.022) continue;
        if (!b.inflate(assistRadius).contains(localPos)) continue;

        var touched = false;
        for (final rFrac in const [0.55, 1.0]) {
          final rad = assistRadius * rFrac;
          for (var a = 0; a < 8; a++) {
            final ang = a * math.pi / 4;
            final probe =
                localPos + Offset(math.cos(ang) * rad, math.sin(ang) * rad);
            if (paths[i].contains(probe)) {
              touched = true;
              break;
            }
          }
          if (touched) break;
        }
        if (touched) {
          final distSq = (b.center - localPos).distanceSquared;
          if (distSq < bestDistSq) {
            bestDistSq = distSq;
            bestSmallId = regions[i].id;
          }
        }
      }
      if (bestSmallId != null) return bestSmallId;
    }

    return directIndex >= 0 ? regions[directIndex].id : null;
  }

  void _onTapCanvas(Offset localPos, Size canvasSize) {
    if (_tool == _ColoringTool.sticker) {
      final sticker = ColoringSticker(
        normalizedPos: Offset(
          (localPos.dx / canvasSize.width).clamp(0.0, 1.0),
          (localPos.dy / canvasSize.height).clamp(0.0, 1.0),
        ),
        emoji: _selectedSticker,
        sizeFactor: 0.085,
      );
      SoundEngine.instance.playPop();
      setState(() {
        _art.stickers.add(sticker);
        _art.undoStack.add(() => _art.stickers.remove(sticker));
      });
      _persistCurrentPage();
      return;
    }

    if (_tool == _ColoringTool.fill || _tool == _ColoringTool.eraser) {
      final regionId = _hitTestRegion(localPos, canvasSize);
      if (regionId == null) return;

      final prevFill = _art.fills[regionId];
      if (_tool == _ColoringTool.eraser) {
        if (prevFill == null) return;
        SoundEngine.instance.playClick();
        setState(() {
          _art.fills.remove(regionId);
          _art.undoStack.add(() => _art.fills[regionId] = prevFill);
        });
        _persistCurrentPage();
      } else {
        final nextFill = RegionFill(
          colors: _selectedSwatch.colors,
          begin: _selectedSwatch.begin,
          end: _selectedSwatch.end,
          pattern: _fillPattern,
        );
        if (_fillPattern == FillPattern.glitter ||
            _fillPattern == FillPattern.stars) {
          SoundEngine.instance.playBonus();
        } else {
          SoundEngine.instance.playPop();
        }
        setState(() {
          _art.fills[regionId] = nextFill;
          _art.undoStack.add(() {
            if (prevFill == null) {
              _art.fills.remove(regionId);
            } else {
              _art.fills[regionId] = prevFill;
            }
          });
        });
        _persistCurrentPage();
      }
    }
  }

  void _onPanStart(Offset localPos, Size canvasSize) {
    if (_tool != _ColoringTool.brush) return;
    final regionId = _hitTestRegion(localPos, canvasSize);
    final pt = Offset(
      (localPos.dx / canvasSize.width).clamp(0.0, 1.0),
      (localPos.dy / canvasSize.height).clamp(0.0, 1.0),
    );
    final stroke = ColoringStroke(
      points: [pt],
      colors: _selectedSwatch.colors,
      widthFactor: _brushFactor,
      regionId: regionId,
    );
    setState(() {
      _activeStroke = stroke;
      _art.strokes.add(stroke);
      _art.undoStack.add(() => _art.strokes.remove(stroke));
    });
  }

  void _onPanUpdate(Offset localPos, Size canvasSize) {
    if (_tool != _ColoringTool.brush || _activeStroke == null) return;
    final pt = Offset(
      (localPos.dx / canvasSize.width).clamp(0.0, 1.0),
      (localPos.dy / canvasSize.height).clamp(0.0, 1.0),
    );
    setState(() {
      _activeStroke!.points.add(pt);
    });
  }

  void _onPanEnd() {
    if (_activeStroke != null) {
      _activeStroke = null;
      _persistCurrentPage();
    }
  }

  void _undo() {
    if (_art.undoStack.isEmpty) return;
    SoundEngine.instance.playClick();
    setState(() {
      final undoAction = _art.undoStack.removeLast();
      undoAction();
    });
    _persistCurrentPage();
  }

  void _clearCurrentPage() {
    if (_art.isEmpty) return;
    SoundEngine.instance.playClick();
    setState(() {
      _art.fills.clear();
      _art.strokes.clear();
      _art.stickers.clear();
      _art.undoStack.clear();
    });
    _persistCurrentPage();
  }

  Future<void> _saveImage() async {
    try {
      final boundary =
          _canvasKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      PlayBoxStorage.instance.downloadPng(
        data.buffer.asUint8List(),
        'spillekassen-${_template.id}.png',
      );
      PlayBoxStorage.instance.addStars(_gameId, 1);
      SoundEngine.instance.playWin();
      setState(() => _celebrationKey += 1);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gemte "${_template.title}"! 👑🎨'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (_) {
      // Ignore in headless test environment.
    }
  }

  void _selectTemplate(int index) {
    SoundEngine.instance.playPop();
    PlayBoxStorage.instance.setInt(_lastPageKey, index);
    _resetZoom();
    setState(() {
      _templateIndex = index;
      _showGallery = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasArtwork = !_art.isEmpty;

    return GameScaffold(
      title: 'Prinsesse-malebog',
      accentColor: const Color(0xFFFF4D94),
      celebrationKey: _celebrationKey,
      trailing: _showGallery
          ? [
              Material(
                color: const Color(0xFFFF4D94),
                borderRadius: BorderRadius.circular(14),
                elevation: 1,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    SoundEngine.instance.playClick();
                    setState(() => _showGallery = false);
                  },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.brush_rounded, size: 17, color: Colors.white),
                        SizedBox(width: 5),
                        Text(
                          'Mal',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ]
          : [
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Fortryd',
                onPressed: _art.undoStack.isEmpty ? null : _undo,
                icon: const Icon(Icons.undo_rounded),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Ryd tegning',
                onPressed: hasArtwork ? _clearCurrentPage : null,
                icon: const Icon(Icons.delete_outline_rounded),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Gem billede',
                onPressed: _saveImage,
                icon: const Icon(Icons.download_rounded),
              ),
            ],
      body: _showGallery ? _buildGalleryView() : _buildStudioView(),
    );
  }

  Widget _buildGalleryView() {
    const categories = [
      'Alle',
      CustomPhotoStore.categoryName,
      'Prinsesser',
      'Eventyr',
      'Dyr & Magi',
      'Natur',
      'Skatte',
    ];
    final all = _allTemplates;
    final customIds = {for (final s in _customSpecs) s.id};
    final showCreateCard = _galleryFilter == 'Alle' ||
        _galleryFilter == CustomPhotoStore.categoryName;
    final visibleIndices = <int>[
      // Show custom photos first when browsing Alle or Mine fotos
      for (var i = PrincessColoringTemplates.all.length; i < all.length; i++)
        if (_galleryFilter == 'Alle' || all[i].category == _galleryFilter) i,
      for (var i = 0; i < PrincessColoringTemplates.all.length; i++)
        if (_galleryFilter == 'Alle' || all[i].category == _galleryFilter) i,
    ];

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
          child: Row(
            children: categories.map((cat) {
              final active = cat == _galleryFilter;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  selected: active,
                  showCheckmark: false,
                  selectedColor: const Color(0xFFFF4D94),
                  backgroundColor: Colors.white,
                  label: Text(
                    cat,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: active ? Colors.white : AppTheme.ink,
                    ),
                  ),
                  onSelected: (_) {
                    SoundEngine.instance.playClick();
                    setState(() => _galleryFilter = cat);
                  },
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final cols = w >= 860 ? 4 : (w >= 560 ? 3 : 2);
              final totalItems =
                  visibleIndices.length + (showCreateCard ? 1 : 0);
              return GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                itemCount: totalItems,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  childAspectRatio: 0.88,
                ),
                itemBuilder: (context, idx) {
                  if (showCreateCard && idx == 0) {
                    return GestureDetector(
                      key: const ValueKey('gallery_create_from_photo'),
                      onTap: _openPhotoStudio,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFFE5F1), Color(0xFFF3E8FF)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: const Color(0xFFFF4D94),
                            width: 2.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFFF4D94)
                                  .withValues(alpha: 0.14),
                              blurRadius: 12,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('📸👑', style: TextStyle(fontSize: 38)),
                            SizedBox(height: 10),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 10),
                              child: Text(
                                'Lav fra foto',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 15,
                                  color: Color(0xFFD61F69),
                                ),
                              ),
                            ),
                            SizedBox(height: 4),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 10),
                              child: Text(
                                'Tag billede + krone',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11.5,
                                  color: AppTheme.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final templateIdx =
                      visibleIndices[showCreateCard ? idx - 1 : idx];
                  final tpl = all[templateIdx];
                  final art = _artworkByPage[tpl.id];
                  final selected = templateIdx == _templateIndex;
                  final isCustom = customIds.contains(tpl.id);

                  return GestureDetector(
                    key: ValueKey('template_card_${tpl.id}'),
                    onTap: () => _selectTemplate(templateIdx),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: selected
                              ? const Color(0xFFFF4D94)
                              : Colors.black12,
                          width: selected ? 3 : 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 12,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Stack(
                        children: [
                          Column(
                            children: [
                              Expanded(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(10, 10, 10, 4),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: CustomPaint(
                                      painter: _ColoringPagePainter(
                                        template: tpl,
                                        fills: art?.fills ?? const {},
                                        strokes: art?.strokes ?? const [],
                                        stickers: art?.stickers ?? const [],
                                        isThumbnail: true,
                                      ),
                                      size: Size.infinite,
                                    ),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(8, 2, 8, 10),
                                child: Text(
                                  '${tpl.emoji} ${tpl.title}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                    color: AppTheme.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (isCustom)
                            Positioned(
                              top: 6,
                              right: 6,
                              child: Material(
                                color: Colors.white.withValues(alpha: 0.92),
                                shape: const CircleBorder(),
                                child: InkWell(
                                  key: ValueKey('delete_custom_${tpl.id}'),
                                  customBorder: const CircleBorder(),
                                  onTap: () => _deleteCustomTemplate(tpl.id),
                                  child: const Padding(
                                    padding: EdgeInsets.all(5),
                                    child: Icon(
                                      Icons.delete_outline_rounded,
                                      size: 16,
                                      color: Color(0xFFE11D48),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStudioView() {
    final totalTemplates = _allTemplates.length;
    return Column(
      children: [
        // Template switcher + main tools
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _ModePill(
                icon: Icons.grid_view_rounded,
                label: 'Tegninger',
                color: const Color(0xFFFF4D94),
                selected: true,
                onTap: () {
                  SoundEngine.instance.playClick();
                  setState(() => _showGallery = true);
                },
              ),
              _ModePill(
                key: const ValueKey('open_photo_studio_btn'),
                icon: Icons.photo_camera_rounded,
                label: 'Foto',
                color: const Color(0xFF9B5DE5),
                selected: true,
                onTap: _openPhotoStudio,
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.black12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 32, minHeight: 32),
                      tooltip: 'Forrige tegning',
                      onPressed: () => _selectTemplate(
                        (_templateIndex - 1 + totalTemplates) % totalTemplates,
                      ),
                      icon: const Icon(Icons.chevron_left_rounded, size: 20),
                    ),
                    GestureDetector(
                      onTap: () {
                        SoundEngine.instance.playClick();
                        setState(() => _showGallery = true);
                      },
                      child: Text(
                        '${_template.emoji} ${_template.title}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 32, minHeight: 32),
                      tooltip: 'Næste tegning',
                      onPressed: () => _selectTemplate(
                        (_templateIndex + 1) % totalTemplates,
                      ),
                      icon: const Icon(Icons.chevron_right_rounded, size: 20),
                    ),
                  ],
                ),
              ),
              for (final t in _ColoringTool.values)
                _ModePill(
                  icon: t.icon,
                  label: t.label,
                  color: t.color,
                  selected: _tool == t,
                  onTap: () {
                    SoundEngine.instance.playClick();
                    setState(() => _tool = t);
                  },
                ),
            ],
          ),
        ),
        // Coloring book canvas
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
              child: AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final size =
                        Size(constraints.maxWidth, constraints.maxHeight);
                    _lastCanvasSize = size;
                    final isBrush = _tool == _ColoringTool.brush;
                    final isZoomed = _zoomScale > 1.05;

                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: const Color(0xFFFFC2DC),
                          width: 3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:
                                const Color(0xFFFF4D94).withValues(alpha: 0.14),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(21),
                        child: Stack(
                          children: [
                            InteractiveViewer(
                              transformationController: _transformController,
                              minScale: 1.0,
                              maxScale: 4.5,
                              panEnabled: !isBrush,
                              scaleEnabled: true,
                              child: RepaintBoundary(
                                key: _canvasKey,
                                child: GestureDetector(
                                  key: const ValueKey('coloring_canvas'),
                                  behavior: HitTestBehavior.opaque,
                                  onTapUp: (d) =>
                                      _onTapCanvas(d.localPosition, size),
                                  onPanStart: isBrush
                                      ? (d) => _onPanStart(d.localPosition, size)
                                      : null,
                                  onPanUpdate: isBrush
                                      ? (d) =>
                                          _onPanUpdate(d.localPosition, size)
                                      : null,
                                  onPanEnd: isBrush ? (_) => _onPanEnd() : null,
                                  child: CustomPaint(
                                    painter: _ColoringPagePainter(
                                      template: _template,
                                      fills: _art.fills,
                                      strokes: _art.strokes,
                                      stickers: _art.stickers,
                                    ),
                                    size: size,
                                  ),
                                ),
                              ),
                            ),
                            // Floating Zoom controls for easy painting of tiny shapes!
                            Positioned(
                              right: 8,
                              top: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.90),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: const Color(0xFFFFC2DC),
                                    width: 1.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.08),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _ZoomMiniBtn(
                                      key: const ValueKey('zoom_out_btn'),
                                      icon: Icons.zoom_out_rounded,
                                      tooltip: 'Zoom ud',
                                      enabled: isZoomed,
                                      onTap: () =>
                                          _setZoomScale(_zoomScale / 1.5),
                                    ),
                                    if (isZoomed)
                                      GestureDetector(
                                        key: const ValueKey('zoom_reset_btn'),
                                        onTap: () => _setZoomScale(1.0),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                          ),
                                          child: Text(
                                            '${_zoomScale.toStringAsFixed(1)}×',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w900,
                                              color: Color(0xFFFF4D94),
                                            ),
                                          ),
                                        ),
                                      ),
                                    _ZoomMiniBtn(
                                      key: const ValueKey('zoom_in_btn'),
                                      icon: Icons.zoom_in_rounded,
                                      tooltip: 'Zoom ind',
                                      enabled: _zoomScale < 4.4,
                                      onTap: () =>
                                          _setZoomScale(_zoomScale * 1.5),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        // Bottom tray: Fill Patterns strip (when Fyld is active) + Gradient Palette
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 12,
                offset: const Offset(0, -3),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_tool == _ColoringTool.fill) ...[
                SizedBox(
                  height: 34,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (var idx = 0; idx < FillPattern.values.length; idx++) ...[
                          if (idx > 0) const SizedBox(width: 6),
                          Builder(
                            builder: (context) {
                              final pat = FillPattern.values[idx];
                              final active = pat == _fillPattern;
                              final fgOnActive = _selectedSwatch.primaryColor
                                          .computeLuminance() >
                                      0.65
                                  ? AppTheme.ink
                                  : Colors.white;
                              return GestureDetector(
                                key: ValueKey('pattern_${pat.name}'),
                                onTap: () {
                                  SoundEngine.instance.playClick();
                                  setState(() => _fillPattern = pat);
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 140),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: active
                                        ? LinearGradient(
                                            colors: _selectedSwatch.colors,
                                          )
                                        : null,
                                    color: active
                                        ? null
                                        : const Color(0xFFF6F1F8),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: active
                                          ? AppTheme.ink
                                          : Colors.black.withValues(alpha: 0.08),
                                      width: active ? 2 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        pat.icon,
                                        size: 15,
                                        color: active
                                            ? fgOnActive
                                            : const Color(0xFF9B5DE5),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        pat.label,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                          color: active
                                              ? fgOnActive
                                              : AppTheme.ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: _tool == _ColoringTool.sticker
                          ? Row(
                              children: _stickers.map((emoji) {
                                final active = emoji == _selectedSticker;
                                return GestureDetector(
                                  onTap: () {
                                    SoundEngine.instance.playClick();
                                    setState(() => _selectedSticker = emoji);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 140),
                                    margin: const EdgeInsets.only(right: 8),
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: active
                                          ? const Color(0xFFFFE5F1)
                                          : const Color(0xFFF3F4F6),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: active
                                            ? const Color(0xFFFF4D94)
                                            : Colors.transparent,
                                        width: 2.5,
                                      ),
                                    ),
                                    child: Center(
                                      child: Text(
                                        emoji,
                                        style: const TextStyle(fontSize: 24),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            )
                          : Row(
                              children: List.generate(_palette.length, (i) {
                                final swatch = _palette[i];
                                final active = i == _selectedSwatchIndex &&
                                    _tool != _ColoringTool.eraser;
                                final primary = swatch.primaryColor;
                                return GestureDetector(
                                  key: ValueKey('swatch_$i'),
                                  onTap: () {
                                    SoundEngine.instance.playClick();
                                    setState(() {
                                      _selectedSwatchIndex = i;
                                      if (_tool == _ColoringTool.eraser) {
                                        _tool = _ColoringTool.fill;
                                      }
                                    });
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 140),
                                    margin: const EdgeInsets.only(right: 8),
                                    width: active ? 42 : 35,
                                    height: active ? 42 : 35,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: swatch.begin,
                                        end: swatch.end,
                                        colors: swatch.colors,
                                      ),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: active
                                            ? AppTheme.ink
                                            : (swatch.isFantasy
                                                ? const Color(0xFFFFD166)
                                                : Colors.black26),
                                        width: active
                                            ? 3.5
                                            : (swatch.isFantasy ? 2.2 : 1.5),
                                      ),
                                      boxShadow: active
                                          ? [
                                              BoxShadow(
                                                color: primary
                                                    .withValues(alpha: 0.45),
                                                blurRadius: 8,
                                                offset: const Offset(0, 2),
                                              ),
                                            ]
                                          : null,
                                    ),
                                    child: swatch.isFantasy
                                        ? Icon(
                                            Icons.auto_awesome_rounded,
                                            size: active ? 18 : 14,
                                            color: primary.computeLuminance() >
                                                    0.68
                                                ? AppTheme.ink
                                                    .withValues(alpha: 0.75)
                                                : Colors.white
                                                    .withValues(alpha: 0.92),
                                          )
                                        : null,
                                  ),
                                );
                              }),
                            ),
                    ),
                  ),
                  if (_tool == _ColoringTool.brush) ...[
                    const SizedBox(width: 8),
                    for (final factor in [0.012, 0.022, 0.038])
                      GestureDetector(
                        onTap: () {
                          SoundEngine.instance.playClick();
                          setState(() => _brushFactor = factor);
                        },
                        child: Container(
                          margin: const EdgeInsets.only(left: 5),
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: _brushFactor == factor
                                ? AppTheme.ink
                                : const Color(0xFFF3F4F6),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Container(
                              width: (factor * 460).clamp(6, 18),
                              height: (factor * 460).clamp(6, 18),
                              decoration: BoxDecoration(
                                color: _brushFactor == factor
                                    ? Colors.white
                                    : AppTheme.ink,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ZoomMiniBtn extends StatelessWidget {
  const _ZoomMiniBtn({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: enabled ? onTap : null,
        child: SizedBox(
          width: 32,
          height: 32,
          child: Icon(
            icon,
            size: 20,
            color: enabled ? AppTheme.ink : Colors.black26,
          ),
        ),
      ),
    );
  }
}

class _ModePill extends StatelessWidget {
  const _ModePill({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? color : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? color : Colors.black12,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : color,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: selected ? Colors.white : AppTheme.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ColoringPagePainter extends CustomPainter {
  const _ColoringPagePainter({
    required this.template,
    required this.fills,
    required this.strokes,
    required this.stickers,
    this.isThumbnail = false,
  });

  final ColoringPageTemplate template;
  final Map<String, RegionFill> fills;
  final List<ColoringStroke> strokes;
  final List<ColoringSticker> stickers;
  final bool isThumbnail;

  @override
  void paint(Canvas canvas, Size size) {
    final scaleFactor = (size.shortestSide / 420.0).clamp(0.45, 1.5);
    const inkColor = Color(0xFF2B2D42);

    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);

    final strokesByRegion = <String, List<ColoringStroke>>{};
    final freeStrokes = <ColoringStroke>[];
    for (final s in strokes) {
      if (s.regionId != null) {
        strokesByRegion.putIfAbsent(s.regionId!, () => []).add(s);
      } else {
        freeStrokes.add(s);
      }
    }

    void paintRegion(ColoringRegion region) {
      final path = region.pathBuilder(size);
      final fill = fills[region.id];

      if (fill != null) {
        final bounds = path.getBounds();
        final safeBounds = bounds.width > 0 && bounds.height > 0
            ? bounds
            : (Offset.zero & size);

        // Rich multi-stop gradient flood fill
        canvas.drawPath(
          path,
          Paint()
            ..shader = LinearGradient(
              begin: fill.begin,
              end: fill.end,
              colors: fill.colors,
            ).createShader(safeBounds),
        );

        // Soft satin radial sheen + optional fun fill pattern clipped inside!
        canvas.save();
        canvas.clipPath(path);
        canvas.drawRect(
          safeBounds,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.55, -0.55),
              radius: 1.05,
              colors: [
                Colors.white.withValues(alpha: 0.22),
                Colors.white.withValues(alpha: 0.0),
              ],
            ).createShader(safeBounds),
        );

        if (fill.pattern != FillPattern.silk) {
          _paintPattern(canvas, safeBounds, fill, region.id.hashCode, scaleFactor);
        }
        canvas.restore();
      } else {
        canvas.drawPath(path, Paint()..color = region.defaultColor);
      }

      final regionStrokes = strokesByRegion[region.id];
      if (regionStrokes != null && regionStrokes.isNotEmpty) {
        canvas.save();
        canvas.clipPath(path);
        for (final s in regionStrokes) {
          _paintStroke(canvas, size, s);
        }
        canvas.restore();
      }

      if (region.drawOutline) {
        canvas.drawPath(
          path,
          Paint()
            ..color = inkColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = region.strokeWidth * scaleFactor
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    void paintDetail(ColoringDetailLine d) {
      final path = d.pathBuilder(size);
      canvas.drawPath(
        path,
        Paint()
          ..color = d.color ?? inkColor
          ..style = d.filled ? PaintingStyle.fill : PaintingStyle.stroke
          ..strokeWidth = d.strokeWidth * scaleFactor
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // 1. Base regions (photo or built-in template regions)
    for (final region in template.regions) {
      if (!region.isOverlay) paintRegion(region);
    }

    // 2. Photo interior detail lines (drawn behind frames & princess props)
    for (final d in template.details) {
      if (d.behindOverlay) paintDetail(d);
    }

    // 3. Overlay regions (royal frames & colorable princess props)
    for (final region in template.regions) {
      if (region.isOverlay) paintRegion(region);
    }

    for (final s in freeStrokes) {
      _paintStroke(canvas, size, s);
    }

    // 4. Foreground details (storybook faces, prop sparkles)
    for (final d in template.details) {
      if (!d.behindOverlay) paintDetail(d);
    }

    for (final st in stickers) {
      final pos = Offset(
        st.normalizedPos.dx * size.width,
        st.normalizedPos.dy * size.height,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: st.emoji,
          style: TextStyle(fontSize: st.sizeFactor * size.shortestSide),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    }
  }

  void _paintPattern(
    Canvas canvas,
    Rect bounds,
    RegionFill fill,
    int seed,
    double scaleFactor,
  ) {
    final avgLum = fill.colors
            .map((c) => c.computeLuminance())
            .reduce((a, b) => a + b) /
        fill.colors.length;
    final isVeryLight = avgLum > 0.78;
    final mainColor = isVeryLight
        ? const Color(0xFF9B5DE5).withValues(alpha: 0.28)
        : Colors.white.withValues(alpha: 0.40);
    final accentColor = isVeryLight
        ? const Color(0xFFFF4D94).withValues(alpha: 0.30)
        : const Color(0xFFFFF3B0).withValues(alpha: 0.55);

    final unit = (isThumbnail ? 11.0 : 22.0) * scaleFactor.clamp(0.6, 1.3);

    switch (fill.pattern) {
      case FillPattern.silk:
        return;

      case FillPattern.glitter:
        final rng = math.Random(seed);
        final area = bounds.width * bounds.height;
        final count = (area / 480).round().clamp(8, isThumbnail ? 16 : 48);
        final whiteSparkle = Paint()..color = Colors.white.withValues(alpha: 0.88);
        final goldSparkle = Paint()..color = const Color(0xFFFFF3B0).withValues(alpha: 0.92);
        for (var i = 0; i < count; i++) {
          final x = bounds.left + rng.nextDouble() * bounds.width;
          final y = bounds.top + rng.nextDouble() * bounds.height;
          final r = (1.6 + rng.nextDouble() * 3.0) * (isThumbnail ? 0.55 : 1.0);
          if (i % 3 == 0) {
            final star = Path()
              ..moveTo(x, y - r * 2.0)
              ..lineTo(x + r * 0.55, y - r * 0.55)
              ..lineTo(x + r * 2.0, y)
              ..lineTo(x + r * 0.55, y + r * 0.55)
              ..lineTo(x, y + r * 2.0)
              ..lineTo(x - r * 0.55, y + r * 0.55)
              ..lineTo(x - r * 2.0, y)
              ..lineTo(x - r * 0.55, y - r * 0.55)
              ..close();
            canvas.drawPath(star, i % 6 == 0 ? goldSparkle : whiteSparkle);
          } else {
            canvas.drawCircle(Offset(x, y), r * 0.65, whiteSparkle);
          }
        }

      case FillPattern.polka:
        final p1 = Paint()..color = mainColor;
        final p2 = Paint()..color = accentColor;
        final step = unit * 1.15;
        var row = 0;
        for (var y = bounds.top - step; y <= bounds.bottom + step; y += step * 0.88) {
          final offsetX = row.isOdd ? step * 0.5 : 0.0;
          var col = 0;
          for (var x = bounds.left - step; x <= bounds.right + step; x += step) {
            final big = (row + col).isEven;
            canvas.drawCircle(
              Offset(x + offsetX, y),
              big ? step * 0.24 : step * 0.14,
              big ? p1 : p2,
            );
            col++;
          }
          row++;
        }

      case FillPattern.hearts:
        final p1 = Paint()..color = mainColor;
        final p2 = Paint()..color = accentColor;
        final step = unit * 1.35;
        final hr = step * 0.27;
        var row = 0;
        for (var y = bounds.top - step; y <= bounds.bottom + step; y += step * 0.92) {
          final offsetX = row.isOdd ? step * 0.5 : 0.0;
          var col = 0;
          for (var x = bounds.left - step; x <= bounds.right + step; x += step) {
            final cx = x + offsetX;
            final hp = Path()
              ..moveTo(cx, y + hr * 0.9)
              ..cubicTo(cx - hr * 1.2, y + hr * 0.2, cx - hr * 1.1, y - hr * 0.8, cx, y - hr * 0.25)
              ..cubicTo(cx + hr * 1.1, y - hr * 0.8, cx + hr * 1.2, y + hr * 0.2, cx, y + hr * 0.9)
              ..close();
            canvas.drawPath(hp, (row + col).isEven ? p1 : p2);
            col++;
          }
          row++;
        }

      case FillPattern.stripes:
        final stripeW = unit * 0.42;
        final step = unit * 1.1;
        final paint = Paint()
          ..color = mainColor
          ..strokeWidth = stripeW
          ..style = PaintingStyle.stroke;
        final diag = bounds.width + bounds.height;
        for (var d = -bounds.height; d <= diag; d += step) {
          canvas.drawLine(
            Offset(bounds.left + d, bounds.top - stripeW),
            Offset(bounds.left + d - bounds.height, bounds.bottom + stripeW),
            paint,
          );
        }

      case FillPattern.stars:
        final p1 = Paint()..color = accentColor;
        final p2 = Paint()..color = mainColor;
        final step = unit * 1.45;
        final rOut = step * 0.28;
        final rIn = rOut * 0.44;
        var row = 0;
        for (var y = bounds.top - step; y <= bounds.bottom + step; y += step * 0.92) {
          final offsetX = row.isOdd ? step * 0.5 : 0.0;
          var col = 0;
          for (var x = bounds.left - step; x <= bounds.right + step; x += step) {
            final cx = x + offsetX;
            final sp = Path();
            for (var k = 0; k < 10; k++) {
              final rad = k.isEven ? rOut : rIn;
              final a = -math.pi / 2 + k * math.pi / 5;
              final px = cx + math.cos(a) * rad;
              final py = y + math.sin(a) * rad;
              if (k == 0) {
                sp.moveTo(px, py);
              } else {
                sp.lineTo(px, py);
              }
            }
            sp.close();
            canvas.drawPath(sp, (row + col).isEven ? p1 : p2);
            col++;
          }
          row++;
        }

      case FillPattern.scales:
        final step = unit * 1.05;
        final r = step * 0.52;
        final arcStroke = Paint()
          ..color = mainColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = (isThumbnail ? 1.3 : 2.1) * scaleFactor;
        final sheenPaint = Paint()..color = accentColor.withValues(alpha: 0.22);
        var row = 0;
        for (var y = bounds.top - r; y <= bounds.bottom + r * 2; y += r * 0.85) {
          final offsetX = row.isOdd ? step * 0.5 : 0.0;
          for (var x = bounds.left - step; x <= bounds.right + step; x += step) {
            final rect = Rect.fromCircle(center: Offset(x + offsetX, y), radius: r);
            canvas.drawArc(rect, 0.15, math.pi - 0.30, false, sheenPaint);
            canvas.drawArc(rect, 0.1, math.pi - 0.2, false, arcStroke);
          }
          row++;
        }

      case FillPattern.diamonds:
        final step = unit * 1.25;
        final half = step * 0.5;
        final linePaint = Paint()
          ..color = mainColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = (isThumbnail ? 1.1 : 1.7) * scaleFactor;
        final dotPaint = Paint()..color = accentColor;
        for (var y = bounds.top - step; y <= bounds.bottom + step; y += step) {
          for (var x = bounds.left - step; x <= bounds.right + step; x += step) {
            final p = Path()
              ..moveTo(x, y - half)
              ..lineTo(x + half, y)
              ..lineTo(x, y + half)
              ..lineTo(x - half, y)
              ..close();
            canvas.drawPath(p, linePaint);
            canvas.drawCircle(Offset(x, y - half), step * 0.07, dotPaint);
          }
        }
    }
  }

  void _paintStroke(Canvas canvas, Size size, ColoringStroke s) {
    if (s.points.isEmpty) return;
    final strokeW = s.widthFactor * size.shortestSide;
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: s.colors,
      ).createShader(Offset.zero & size);

    if (s.points.length == 1) {
      canvas.drawCircle(
        Offset(s.points.first.dx * size.width, s.points.first.dy * size.height),
        strokeW * 0.5,
        paint,
      );
      return;
    }
    final p = Path()
      ..moveTo(
        s.points.first.dx * size.width,
        s.points.first.dy * size.height,
      );
    for (var i = 1; i < s.points.length; i++) {
      p.lineTo(s.points[i].dx * size.width, s.points[i].dy * size.height);
    }
    canvas.drawPath(
      p,
      paint
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _ColoringPagePainter oldDelegate) => true;
}
