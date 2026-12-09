import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

import '../../core/app_theme.dart';
import '../../core/sound_engine.dart';
import '../../core/storage.dart';
import '../../core/widgets/confetti_overlay.dart';
import '../../core/widgets/game_scaffold.dart';
import 'coloring_models.dart';
import 'coloring_templates.dart';

class PrincessColoringGame extends StatefulWidget {
  const PrincessColoringGame({super.key});

  @override
  State<PrincessColoringGame> createState() => _PrincessColoringGameState();
}

enum _ColoringTool {
  fill('Fyld', Icons.format_color_fill_rounded, Color(0xFFFF66B2)),
  glitter('Glimmer', Icons.auto_awesome_rounded, Color(0xFF9B5DE5)),
  brush('Pensel', Icons.brush_rounded, Color(0xFF00BBF9)),
  sticker('Stempler', Icons.star_rounded, Color(0xFFFF9F1C)),
  eraser('Viskelæder', Icons.cleaning_services_rounded, Color(0xFF64748B));

  const _ColoringTool(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;
}

class _PageArtworkState {
  final Map<String, RegionFill> fills = {};
  final List<ColoringStroke> strokes = [];
  final List<ColoringSticker> stickers = [];
  final List<VoidCallback> undoStack = [];
}

class _PrincessColoringGameState extends State<PrincessColoringGame> {
  static const _gameId = 'prinsesse_malebog';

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
      colors: [Color(0xFFFFFFFF), Color(0xFFCAF0F8), Color(0xFF90E0EF), Color(0xFFA5B4FC)],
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
  final Map<String, _PageArtworkState> _artworkByPage = {};

  int _templateIndex = 0;
  bool _showGallery = false;
  String _galleryFilter = 'Alle';

  _ColoringTool _tool = _ColoringTool.fill;
  int _selectedSwatchIndex = 0;
  String _selectedSticker = _stickers.first;
  double _brushFactor = 0.022;
  ColoringStroke? _activeStroke;
  int _confettiKey = 0;

  GradientSwatch get _selectedSwatch => _palette[_selectedSwatchIndex];

  ColoringPageTemplate get _template =>
      PrincessColoringTemplates.all[_templateIndex];

  _PageArtworkState _stateFor(String pageId) =>
      _artworkByPage.putIfAbsent(pageId, _PageArtworkState.new);

  _PageArtworkState get _art => _stateFor(_template.id);

  String? _hitTestRegion(Offset localPos, Size canvasSize) {
    final regions = _template.regions;
    // Reverse order so top-most small elements (gems, sash, crown) win first.
    for (var i = regions.length - 1; i >= 0; i--) {
      final path = regions[i].pathBuilder(canvasSize);
      if (path.contains(localPos)) {
        return regions[i].id;
      }
    }
    return null;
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
      return;
    }

    if (_tool == _ColoringTool.fill ||
        _tool == _ColoringTool.glitter ||
        _tool == _ColoringTool.eraser) {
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
      } else {
        final nextFill = RegionFill(
          colors: _selectedSwatch.colors,
          begin: _selectedSwatch.begin,
          end: _selectedSwatch.end,
          glitter: _tool == _ColoringTool.glitter,
        );
        if (_tool == _ColoringTool.glitter) {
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
    _activeStroke = null;
  }

  void _undo() {
    if (_art.undoStack.isEmpty) return;
    SoundEngine.instance.playClick();
    setState(() {
      final undoAction = _art.undoStack.removeLast();
      undoAction();
    });
  }

  void _clearCurrentPage() {
    if (_art.fills.isEmpty && _art.strokes.isEmpty && _art.stickers.isEmpty) {
      return;
    }
    SoundEngine.instance.playClick();
    setState(() {
      _art.fills.clear();
      _art.strokes.clear();
      _art.stickers.clear();
      _art.undoStack.clear();
    });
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
      setState(() => _confettiKey += 1);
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
    setState(() {
      _templateIndex = index;
      _showGallery = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasArtwork = _art.fills.isNotEmpty ||
        _art.strokes.isNotEmpty ||
        _art.stickers.isNotEmpty;

    return GameScaffold(
      title: 'Prinsesse-malebog',
      accentColor: const Color(0xFFFF4D94),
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
      body: Stack(
        children: [
          _showGallery ? _buildGalleryView() : _buildStudioView(),
          ConfettiOverlay(burstKey: _confettiKey),
        ],
      ),
    );
  }

  Widget _buildGalleryView() {
    const categories = ['Alle', 'Prinsesser', 'Eventyr', 'Dyr & Magi', 'Natur', 'Skatte'];
    final all = PrincessColoringTemplates.all;
    final visibleIndices = <int>[
      for (var i = 0; i < all.length; i++)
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
              return GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                itemCount: visibleIndices.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  childAspectRatio: 0.88,
                ),
                itemBuilder: (context, idx) {
                  final templateIdx = visibleIndices[idx];
                  final tpl = all[templateIdx];
                  final art = _artworkByPage[tpl.id];
                  final selected = templateIdx == _templateIndex;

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
                      child: Column(
                        children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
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
    return Column(
      children: [
        // Template switcher + tools bar (wraps cleanly so all tools stay visible)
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
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      tooltip: 'Forrige tegning',
                      onPressed: () => _selectTemplate(
                        (_templateIndex - 1 + PrincessColoringTemplates.all.length) %
                            PrincessColoringTemplates.all.length,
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
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      tooltip: 'Næste tegning',
                      onPressed: () => _selectTemplate(
                        (_templateIndex + 1) %
                            PrincessColoringTemplates.all.length,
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
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
              child: AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final size = Size(constraints.maxWidth, constraints.maxHeight);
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
                            color: const Color(0xFFFF4D94).withValues(alpha: 0.14),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(21),
                        child: RepaintBoundary(
                          key: _canvasKey,
                          child: GestureDetector(
                            key: const ValueKey('coloring_canvas'),
                            behavior: HitTestBehavior.opaque,
                            onTapUp: (d) => _onTapCanvas(d.localPosition, size),
                            onPanStart: (d) => _onPanStart(d.localPosition, size),
                            onPanUpdate: (d) => _onPanUpdate(d.localPosition, size),
                            onPanEnd: (_) => _onPanEnd(),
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
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        // Bottom royal palette / sticker tray
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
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
          child: Row(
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
                                            color: primary.withValues(alpha: 0.45),
                                            blurRadius: 8,
                                            offset: const Offset(0, 2),
                                          ),
                                        ]
                                      : null,
                                ),
                                child: (_tool == _ColoringTool.glitter && active) ||
                                        swatch.isFantasy
                                    ? Icon(
                                        Icons.auto_awesome_rounded,
                                        size: active ? 18 : 14,
                                        color: primary.computeLuminance() > 0.68
                                            ? AppTheme.ink.withValues(alpha: 0.75)
                                            : Colors.white.withValues(alpha: 0.92),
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
        ),
      ],
    );
  }
}

class _ModePill extends StatelessWidget {
  const _ModePill({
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
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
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

    // 1. Base white paper
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);

    // Group stay-inside-the-lines brush strokes by target regionId
    final strokesByRegion = <String, List<ColoringStroke>>{};
    final freeStrokes = <ColoringStroke>[];
    for (final s in strokes) {
      if (s.regionId != null) {
        strokesByRegion.putIfAbsent(s.regionId!, () => []).add(s);
      } else {
        freeStrokes.add(s);
      }
    }

    // 2. Layered back-to-front regions: silky gradient fill -> sheen ->
    // optional glitter -> clipped brush strokes -> crisp ink outline.
    for (final region in template.regions) {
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

        // Soft satin top-left radial sheen for dimensional storybook depth
        canvas.save();
        canvas.clipPath(path);
        canvas.drawRect(
          safeBounds,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.55, -0.55),
              radius: 1.05,
              colors: [
                Colors.white.withValues(alpha: 0.24),
                Colors.white.withValues(alpha: 0.0),
              ],
            ).createShader(safeBounds),
        );
        if (fill.glitter) {
          _paintGlitterSparkles(canvas, safeBounds, region.id.hashCode);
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

    // 3. Any unclipped fallback strokes
    for (final s in freeStrokes) {
      _paintStroke(canvas, size, s);
    }

    // 4. Facial features & storybook detail ink lines on top
    for (final d in template.details) {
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

    // 5. Stickers on top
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

  void _paintGlitterSparkles(Canvas canvas, Rect bounds, int seed) {
    final rng = math.Random(seed);
    final area = bounds.width * bounds.height;
    final count = (area / 520).round().clamp(6, isThumbnail ? 14 : 42);
    final dotPaint = Paint()..color = Colors.white.withValues(alpha: 0.85);
    final goldPaint = Paint()..color = const Color(0xFFFFF3B0).withValues(alpha: 0.9);

    for (var i = 0; i < count; i++) {
      final x = bounds.left + rng.nextDouble() * bounds.width;
      final y = bounds.top + rng.nextDouble() * bounds.height;
      final r = (1.5 + rng.nextDouble() * 3.0) * (isThumbnail ? 0.6 : 1.0);
      if (i % 3 == 0) {
        // Tiny 4-point diamond sparkle
        final star = Path()
          ..moveTo(x, y - r * 1.9)
          ..lineTo(x + r * 0.55, y - r * 0.55)
          ..lineTo(x + r * 1.9, y)
          ..lineTo(x + r * 0.55, y + r * 0.55)
          ..lineTo(x, y + r * 1.9)
          ..lineTo(x - r * 0.55, y + r * 0.55)
          ..lineTo(x - r * 1.9, y)
          ..lineTo(x - r * 0.55, y - r * 0.55)
          ..close();
        canvas.drawPath(star, i % 6 == 0 ? goldPaint : dotPaint);
      } else {
        canvas.drawCircle(Offset(x, y), r * 0.65, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ColoringPagePainter oldDelegate) => true;
}
