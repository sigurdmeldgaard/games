import 'dart:async';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/sound_engine.dart';
import 'coloring_models.dart';
import 'custom_photo_template.dart';
import 'photo_worker_bridge.dart';

/// Full-screen studio where kids/parents snap or choose a photo, tune the
/// `ndarray` simplification & edge-detection detail, and princessify the
/// template with draggable colorable props & royal frames.
class PhotoColoringStudioPage extends StatefulWidget {
  const PhotoColoringStudioPage({
    super.key,
    this.initialPhoto,
  });

  /// Optional pre-loaded photo (used by tests or deep links).
  final CapturedPhoto? initialPhoto;

  @override
  State<PhotoColoringStudioPage> createState() =>
      _PhotoColoringStudioPageState();
}

class _PhotoColoringStudioPageState extends State<PhotoColoringStudioPage> {
  final TextEditingController _titleController = TextEditingController();

  CapturedPhoto? _photo;
  ui.Image? _ghostPhotoImage;
  bool _showGhostPhoto = false;
  PhotoTraceResult? _trace;
  bool _analyzingPhoto = false;
  bool _processing = false;
  String? _error;

  double _detail = 0.45;
  bool _includeInnerLines = true;
  PrincessTheme _theme = PrincessTheme.princess;
  PrincessBackgroundScene _backgroundScene = PrincessBackgroundScene.castle;
  PrincessFrameStyle _frame = PrincessFrameStyle.royalMirror;
  List<PrincessProp> _props =
      List<PrincessProp>.from(CustomPhotoTemplateSpec.defaultPropsForTheme(PrincessTheme.princess));
  String? _selectedPropId = 'prop_crown_1';

  int _propCounter = 2;
  int _pickRunId = 0;
  int _processRunId = 0;
  Timer? _reprocessDebounce;

  @override
  void initState() {
    super.initState();
    _titleController.text = 'Prinsesse-foto';
    // Start warming up the photo engine & face/person detector in the background
    // so tracing feels instant once a photo is selected!
    unawaited(PhotoWorkerBridge.instance.warmup());

    if (widget.initialPhoto != null) {
      _applyCapturedPhoto(widget.initialPhoto!, runTrace: true);
    }
  }

  void _applyCapturedPhoto(CapturedPhoto captured, {required bool runTrace}) {
    final hasPerson = captured.hasSemanticPerson;
    final autoProps = CustomPhotoTemplateSpec.autoPropsForTheme(
      _theme,
      face: captured.faceData,
      pose: captured.poseAnchors,
      hasSemanticPerson: hasPerson,
    );
    _photo = captured;
    _backgroundScene = CustomPhotoTemplateSpec.defaultBackgroundForTheme(
      _theme,
      hasSemanticPerson: hasPerson,
    );
    _frame = CustomPhotoTemplateSpec.defaultFrameForTheme(
      _theme,
      hasSemanticPerson: hasPerson,
    );
    _props = List<PrincessProp>.from(autoProps);
    _selectedPropId = _props.isNotEmpty ? _props.first.id : null;
    if (captured.suggestedTitle != null &&
        captured.suggestedTitle!.isNotEmpty) {
      _titleController.text = captured.suggestedTitle!;
    }
    _decodeGhostPreview(captured);
    if (runTrace) {
      _runTrace();
    }
  }

  @override
  void dispose() {
    _reprocessDebounce?.cancel();
    _ghostPhotoImage?.dispose();
    _titleController.dispose();
    super.dispose();
  }

  void _decodeGhostPreview(CapturedPhoto photo) {
    try {
      ui.decodeImageFromPixels(
        photo.rgba,
        photo.width,
        photo.height,
        ui.PixelFormat.rgba8888,
        (img) {
          if (!mounted) {
            img.dispose();
            return;
          }
          final old = _ghostPhotoImage;
          setState(() => _ghostPhotoImage = img);
          old?.dispose();
        },
      );
    } catch (_) {
      // Optional ghost preview; safe to ignore if decoding fails.
    }
  }

  Future<void> _pickPhoto({required bool preferCamera}) async {
    if (_analyzingPhoto) return;
    SoundEngine.instance.playClick();
    final pickId = ++_pickRunId;
    setState(() => _error = null);
    try {
      final captured = await PhotoWorkerBridge.instance.pickAndDecodePhoto(
        preferCamera: preferCamera,
        targetSize: 360,
        onFileSelected: () {
          if (!mounted || pickId != _pickRunId) return;
          setState(() {
            _analyzingPhoto = true;
            _error = null;
          });
        },
      );
      if (!mounted || pickId != _pickRunId) return;
      if (captured == null) {
        setState(() => _analyzingPhoto = false);
        return;
      }
      setState(() {
        _analyzingPhoto = false;
        _applyCapturedPhoto(captured, runTrace: false);
      });
      await _runTrace();
    } catch (e) {
      if (!mounted || pickId != _pickRunId) return;
      setState(() {
        _analyzingPhoto = false;
        _error = 'Kunne ikke indlæse billedet. Prøv igen!';
      });
    }
  }

  void _scheduleRetrace() {
    _reprocessDebounce?.cancel();
    _reprocessDebounce = Timer(const Duration(milliseconds: 180), _runTrace);
  }

  Future<void> _runTrace() async {
    final photo = _photo;
    if (photo == null) return;
    final runId = ++_processRunId;
    setState(() {
      _processing = true;
      _error = null;
    });
    try {
      final result = await PhotoWorkerBridge.instance.processPhoto(
        photo,
        detail: _detail,
        includeInnerLines: _includeInnerLines,
      );
      if (!mounted || runId != _processRunId) return;
      setState(() {
        _trace = result;
        _processing = false;
      });
    } catch (_) {
      if (!mounted || runId != _processRunId) return;
      setState(() {
        _processing = false;
        _error = 'Kunne ikke lave tegningen. Prøv et andet billede!';
      });
    }
  }

  void _applyTheme(PrincessTheme theme) {
    SoundEngine.instance.playPop();
    final hasPerson = _photo?.hasSemanticPerson ?? false;
    final defaults = CustomPhotoTemplateSpec.autoPropsForTheme(
      theme,
      face: _photo?.faceData,
      pose: _photo?.poseAnchors,
      hasSemanticPerson: hasPerson,
    );
    setState(() {
      _theme = theme;
      _backgroundScene = CustomPhotoTemplateSpec.defaultBackgroundForTheme(
        theme,
        hasSemanticPerson: hasPerson,
      );
      _frame = CustomPhotoTemplateSpec.defaultFrameForTheme(
        theme,
        hasSemanticPerson: hasPerson,
      );
      _props = List<PrincessProp>.from(defaults);
      _selectedPropId = _props.isNotEmpty ? _props.first.id : null;
      final currentTitle = _titleController.text.trim();
      if (currentTitle.isEmpty ||
          currentTitle == 'Prinsesse-foto' ||
          currentTitle == 'Fe-foto' ||
          currentTitle == 'Enhjørning-foto' ||
          currentTitle == 'Mit foto') {
        _titleController.text = switch (theme) {
          PrincessTheme.princess => 'Prinsesse-foto',
          PrincessTheme.fairy => 'Fe-foto',
          PrincessTheme.unicorn => 'Enhjørning-foto',
          PrincessTheme.clean => 'Mit foto',
        };
      }
    });
  }

  void _addProp(PrincessPropKind kind) {
    SoundEngine.instance.playPop();
    final id = 'prop_${kind.name}_${_propCounter++}';
    final hasPerson = _photo?.hasSemanticPerson ?? false;
    final head = _photo?.faceData?.crownPlacement;
    final wings = _photo?.poseAnchors?.wingsPlacement;
    final wand = _photo?.poseAnchors?.wandPlacement;

    final (double cx, double cy, double scale, double rot, bool behind) =
        switch (kind) {
      PrincessPropKind.crown ||
      PrincessPropKind.tiara ||
      PrincessPropKind.unicornHorn =>
        head != null
            ? (head.cx, head.cy, head.scale, head.rotation, false)
            : (0.50, 0.17, 1.0, 0.0, false),
      PrincessPropKind.fairyWings => wings != null
          ? (wings.cx, wings.cy, wings.scale, wings.rotation, hasPerson)
          : (0.50, 0.52, 1.0, 0.0, hasPerson),
      PrincessPropKind.magicWand => wand != null
          ? (wand.cx, wand.cy, wand.scale, wand.rotation, false)
          : (0.80, 0.72, 0.90, -0.35, false),
      PrincessPropKind.heartRibbon =>
        head != null
            ? (head.cx, (head.cy + 0.04).clamp(0.10, 0.85), head.scale * 0.85, head.rotation, false)
            : (0.50, 0.25, 1.0, 0.0, false),
    };
    final prop = PrincessProp(
      id: id,
      kind: kind,
      cx: cx,
      cy: cy,
      scale: scale,
      rotation: rot,
      behindPerson: behind,
    );
    setState(() {
      _props = [..._props, prop];
      _selectedPropId = id;
    });
  }

  PrincessProp? get _selectedProp {
    final id = _selectedPropId;
    if (id == null) return null;
    for (final p in _props) {
      if (p.id == id) return p;
    }
    return null;
  }

  void _updateSelectedProp(PrincessProp Function(PrincessProp) transform) {
    final id = _selectedPropId;
    if (id == null) return;
    setState(() {
      _props = [
        for (final p in _props) p.id == id ? transform(p) : p,
      ];
    });
  }

  void _removeSelectedProp() {
    final id = _selectedPropId;
    if (id == null) return;
    SoundEngine.instance.playClick();
    setState(() {
      _props = [
        for (final p in _props)
          if (p.id != id) p,
      ];
      _selectedPropId = _props.isNotEmpty ? _props.last.id : null;
    });
  }

  CustomPhotoTemplateSpec? _buildSpec({String? idOverride}) {
    final trace = _trace;
    if (trace == null) return null;
    final cleanTitle = _titleController.text.trim();
    return CustomPhotoTemplateSpec(
      id: idOverride ?? 'foto_${DateTime.now().millisecondsSinceEpoch}',
      title: cleanTitle.isEmpty ? 'Mit foto' : cleanTitle,
      emoji: _theme.emoji,
      regions: trace.regions,
      details: trace.details,
      props: _props,
      frame: _frame,
      backgroundScene: _backgroundScene,
      faceData: _photo?.faceData,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
      engine: trace.engine,
    );
  }

  void _saveAndUse() {
    final spec = _buildSpec();
    if (spec == null) return;
    SoundEngine.instance.playWin();
    Navigator.of(context).pop(spec);
  }

  String? _hitTestProp(Offset localPos, Size size) {
    final nx = localPos.dx / size.width;
    final ny = localPos.dy / size.height;
    // Hit-test topmost props first
    for (var i = _props.length - 1; i >= 0; i--) {
      final p = _props[i];
      final radius = (p.kind == PrincessPropKind.fairyWings ? 0.24 : 0.14) * p.scale;
      final dx = nx - p.cx;
      final dy = ny - p.cy;
      if (dx * dx + dy * dy <= radius * radius) {
        return p.id;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final spec = _buildSpec(idOverride: 'preview');
    final previewTemplate = spec?.toColoringPageTemplate();

    return Scaffold(
      backgroundColor: const Color(0xFFFFF5FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.ink,
        elevation: 0,
        title: const Text(
          'Lav din egen tegning ✨',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
        actions: [
          if (_photo != null)
            TextButton.icon(
              onPressed: (_processing || _analyzingPhoto)
                  ? null
                  : () => _pickPhoto(preferCamera: false),
              icon: const Icon(Icons.photo_library_rounded, size: 18),
              label: const Text('Nyt foto'),
            ),
        ],
      ),
      body: SafeArea(
        child: _photo == null
            ? _buildCaptureStep()
            : _buildCustomizeStep(previewTemplate),
      ),
    );
  }

  Widget _buildCaptureStep() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFE5F1), Color(0xFFF3E8FF)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFF4D94).withValues(alpha: 0.18),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Text('📸👑', style: TextStyle(fontSize: 44)),
              ),
              const SizedBox(height: 16),
              const Text(
                'Tryl et foto om til en prinsesse-malebog!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Tag et billede af dig selv, et kæledyr eller en bamse — vi tegner stregen og tilføjer krone, fe-vinger eller enhjørning-horn helt offline på din enhed.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.ink.withValues(alpha: 0.72),
                  height: 1.4,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      color: Color(0xFFB91C1C),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              if (_analyzingPhoto)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 26,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: const Color(0xFFFFC2DC),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFF4D94).withValues(alpha: 0.12),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(
                        color: Color(0xFFFF4D94),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Finder ansigt og gør billedet klar... ✨',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Første gang tager et kort øjeblik, så det virker offline bagefter.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                          color: AppTheme.ink.withValues(alpha: 0.65),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: _BigCaptureButton(
                        key: const ValueKey('capture_camera_btn'),
                        icon: Icons.photo_camera_rounded,
                        label: 'Tag foto',
                        subtitle: 'Brug kameraet',
                        colors: const [Color(0xFFFF4D94), Color(0xFF9B5DE5)],
                        onTap: () => _pickPhoto(preferCamera: true),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _BigCaptureButton(
                        key: const ValueKey('capture_gallery_btn'),
                        icon: Icons.photo_library_rounded,
                        label: 'Vælg billede',
                        subtitle: 'Fra kamerarullen',
                        colors: const [Color(0xFF00BBF9), Color(0xFF4361EE)],
                        onTap: () => _pickPhoto(preferCamera: false),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.black12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.lock_rounded,
                      size: 14,
                      color: Color(0xFF06D6A0),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '100% privat & offline — billeder bliver på din enhed',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink.withValues(alpha: 0.72),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCustomizeStep(ColoringPageTemplate? previewTemplate) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 780;
        final previewPane = _buildPreviewPane(previewTemplate);
        final controlsPane = _buildControlsPane();

        if (wide) {
          return Row(
            children: [
              Expanded(
                flex: 11,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: previewPane,
                  ),
                ),
              ),
              Expanded(
                flex: 10,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      left: BorderSide(
                        color: const Color(0xFFFFC2DC).withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  child: controlsPane,
                ),
              ),
            ],
          );
        }

        return Column(
          children: [
            Expanded(
              flex: 11,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                  child: previewPane,
                ),
              ),
            ),
            Expanded(
              flex: 12,
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x14000000),
                      blurRadius: 14,
                      offset: Offset(0, -4),
                    ),
                  ],
                ),
                child: controlsPane,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPreviewPane(ColoringPageTemplate? previewTemplate) {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          return Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFFFC2DC), width: 3),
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
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (previewTemplate != null)
                    GestureDetector(
                      key: const ValueKey('photo_preview_canvas'),
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (d) {
                        final hit = _hitTestProp(d.localPosition, size);
                        setState(() => _selectedPropId = hit);
                      },
                      onPanStart: (d) {
                        final hit = _hitTestProp(d.localPosition, size);
                        if (hit != null) {
                          setState(() => _selectedPropId = hit);
                        }
                      },
                      onPanUpdate: (d) {
                        if (_selectedPropId == null) return;
                        _updateSelectedProp(
                          (p) => p.copyWith(
                            cx: p.cx + d.delta.dx / size.width,
                            cy: p.cy + d.delta.dy / size.height,
                          ),
                        );
                      },
                      child: CustomPaint(
                        painter: _PhotoPreviewPainter(
                          template: previewTemplate,
                          selectedProp: _selectedProp,
                          ghostPhoto: _showGhostPhoto ? _ghostPhotoImage : null,
                        ),
                        size: size,
                      ),
                    ),
                  if (_props.isNotEmpty && !_processing)
                    Positioned(
                      left: 10,
                      bottom: 10,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.90),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFFFC2DC)),
                          ),
                          child: const Text(
                            '👆 Træk pynt på plads',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (_processing || _analyzingPhoto)
                    Container(
                      color: Colors.white.withValues(alpha: 0.82),
                      child: const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(
                              color: Color(0xFFFF4D94),
                            ),
                            SizedBox(height: 12),
                            Text(
                              'Finder ansigt og tegner stregen... ✨',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: AppTheme.ink,
                              ),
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
    );
  }

  Widget _buildControlsPane() {
    final sel = _selectedProp;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Princessification theme presets
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const _SectionLabel('Prinsesse-stil'),
                      if (_trace != null)
                        Text(
                          '${_trace!.regions.length} felter',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.ink.withValues(alpha: 0.62),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in PrincessTheme.values)
                      ChoiceChip(
                        key: ValueKey('theme_${t.name}'),
                        selected: _theme == t,
                        showCheckmark: false,
                        selectedColor: const Color(0xFFFF4D94),
                        backgroundColor: const Color(0xFFF6F1F8),
                        label: Text(
                          '${t.emoji} ${t.label}',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            color: _theme == t ? Colors.white : AppTheme.ink,
                          ),
                        ),
                        onSelected: (_) => _applyTheme(t),
                      ),
                  ],
                ),
                const SizedBox(height: 12),

                // 2. Detail slider + Inner detail lines toggle
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const _SectionLabel('Enkel ↔ Detaljeret'),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          FilterChip(
                            key: const ValueKey('ghost_photo_toggle'),
                            selected: _showGhostPhoto,
                            selectedColor: const Color(0xFFE0F2FE),
                            checkmarkColor: const Color(0xFF0284C7),
                            label: const Text(
                              'Vis foto',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                            onSelected: (v) {
                              SoundEngine.instance.playClick();
                              setState(() => _showGhostPhoto = v);
                            },
                          ),
                          FilterChip(
                            key: const ValueKey('inner_lines_toggle'),
                            selected: _includeInnerLines,
                            selectedColor: const Color(0xFFFFE5F1),
                            checkmarkColor: const Color(0xFFFF4D94),
                            label: Text(
                              (_photo?.hasSemanticPerson ?? false)
                                  ? 'Tøjdetaljer'
                                  : 'Ansigtslinjer',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                            onSelected: (v) {
                              SoundEngine.instance.playClick();
                              setState(() => _includeInnerLines = v);
                              _runTrace();
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: const Color(0xFFFF4D94),
                    thumbColor: const Color(0xFFFF4D94),
                    overlayColor: const Color(0x33FF4D94),
                  ),
                  child: Slider(
                    key: const ValueKey('detail_slider'),
                    value: _detail,
                    min: 0.0,
                    max: 1.0,
                    divisions: 10,
                    onChanged: (v) {
                      setState(() => _detail = v);
                      _scheduleRetrace();
                    },
                  ),
                ),

                // 3. Add colorable princess props + selected prop adjuster
                const _SectionLabel('Tilføj farvelæg-pynt'),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final kind in PrincessPropKind.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ActionChip(
                            key: ValueKey('add_prop_${kind.name}'),
                            backgroundColor: const Color(0xFFFFF0F7),
                            side: const BorderSide(color: Color(0xFFFFC2DC)),
                            label: Text(
                              '+ ${kind.emoji} ${kind.label}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                                color: AppTheme.ink,
                              ),
                            ),
                            onPressed: () => _addProp(kind),
                          ),
                        ),
                    ],
                  ),
                ),

                if (sel != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF5FA),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFFFC2DC)),
                    ),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Valgt: ${sel.kind.emoji} ${sel.kind.label}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                            color: AppTheme.ink,
                          ),
                        ),
                        _MiniAdjustBtn(
                          icon: Icons.remove_rounded,
                          tooltip: 'Mindre',
                          onTap: () => _updateSelectedProp(
                            (p) => p.copyWith(scale: p.scale - 0.14),
                          ),
                        ),
                        _MiniAdjustBtn(
                          icon: Icons.add_rounded,
                          tooltip: 'Større',
                          onTap: () => _updateSelectedProp(
                            (p) => p.copyWith(scale: p.scale + 0.14),
                          ),
                        ),
                        _MiniAdjustBtn(
                          icon: Icons.rotate_left_rounded,
                          tooltip: 'Drej venstre',
                          onTap: () => _updateSelectedProp(
                            (p) => p.copyWith(rotation: p.rotation - 0.15),
                          ),
                        ),
                        _MiniAdjustBtn(
                          icon: Icons.rotate_right_rounded,
                          tooltip: 'Drej højre',
                          onTap: () => _updateSelectedProp(
                            (p) => p.copyWith(rotation: p.rotation + 0.15),
                          ),
                        ),
                        if (_photo?.hasSemanticPerson ?? false)
                          _MiniAdjustBtn(
                            icon: sel.behindPerson
                                ? Icons.flip_to_front_rounded
                                : Icons.flip_to_back_rounded,
                            tooltip: sel.behindPerson
                                ? 'Flyt foran'
                                : 'Flyt bagved',
                            onTap: () => _updateSelectedProp(
                              (p) => p.copyWith(behindPerson: !p.behindPerson),
                            ),
                          ),
                        _MiniAdjustBtn(
                          icon: Icons.delete_outline_rounded,
                          tooltip: 'Fjern',
                          color: const Color(0xFFE11D48),
                          onTap: _removeSelectedProp,
                        ),
                      ],
                    ),
                  ),
                ],

                if (_photo?.hasSemanticPerson ?? false) ...[
                  const SizedBox(height: 12),
                  const _SectionLabel('Eventyr-baggrund'),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final bg in PrincessBackgroundScene.values)
                        ChoiceChip(
                          key: ValueKey('bg_${bg.name}'),
                          selected: _backgroundScene == bg,
                          showCheckmark: false,
                          selectedColor: const Color(0xFF00BBF9),
                          backgroundColor: const Color(0xFFF6F1F8),
                          label: Text(
                            '${bg.emoji} ${bg.label}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              color: _backgroundScene == bg
                                  ? Colors.white
                                  : AppTheme.ink,
                            ),
                          ),
                          onSelected: (_) {
                            SoundEngine.instance.playClick();
                            setState(() => _backgroundScene = bg);
                          },
                        ),
                    ],
                  ),
                ],

                const SizedBox(height: 12),
                // 4. Frame style
                const _SectionLabel('Eventyr-ramme'),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final f in PrincessFrameStyle.values)
                      ChoiceChip(
                        key: ValueKey('frame_${f.name}'),
                        selected: _frame == f,
                        showCheckmark: false,
                        selectedColor: const Color(0xFF9B5DE5),
                        backgroundColor: const Color(0xFFF6F1F8),
                        label: Text(
                          f.label,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                            color: _frame == f ? Colors.white : AppTheme.ink,
                          ),
                        ),
                        onSelected: (_) {
                          SoundEngine.instance.playClick();
                          setState(() => _frame = f);
                        },
                      ),
                  ],
                ),

                const SizedBox(height: 12),
                // 5. Title field
                TextField(
                  key: const ValueKey('photo_title_field'),
                  controller: _titleController,
                  maxLength: 24,
                  decoration: InputDecoration(
                    labelText: 'Navn på tegning',
                    counterText: '',
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Colors.black12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Sticky save CTA
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              key: const ValueKey('save_photo_template_btn'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF4D94),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 2,
              ),
              onPressed: (_trace != null && !_processing) ? _saveAndUse : null,
              icon: const Icon(Icons.auto_awesome_rounded),
              label: const Text(
                'Mal denne tegning! 🎨',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontWeight: FontWeight.w900,
        fontSize: 13.5,
        color: AppTheme.ink,
      ),
    );
  }
}

class _MiniAdjustBtn extends StatelessWidget {
  const _MiniAdjustBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.color = AppTheme.ink,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.black12),
          ),
          child: Icon(icon, size: 17, color: color),
        ),
      ),
    );
  }
}

class _BigCaptureButton extends StatelessWidget {
  const _BigCaptureButton({
    super.key,
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.colors,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(22),
      elevation: 4,
      shadowColor: colors.first.withValues(alpha: 0.35),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 22),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: colors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 38, color: Colors.white),
              const SizedBox(height: 10),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.90),
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoPreviewPainter extends CustomPainter {
  const _PhotoPreviewPainter({
    required this.template,
    this.selectedProp,
    this.ghostPhoto,
  });

  final ColoringPageTemplate template;
  final PrincessProp? selectedProp;
  final ui.Image? ghostPhoto;

  @override
  void paint(Canvas canvas, Size size) {
    final scaleFactor = (size.shortestSide / 420.0).clamp(0.45, 1.5);
    const inkColor = Color(0xFF2B2D42);

    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);

    final showGhost = ghostPhoto != null;
    if (showGhost) {
      paintImage(
        canvas: canvas,
        rect: Offset.zero & size,
        image: ghostPhoto!,
        fit: BoxFit.cover,
        opacity: 0.36,
      );
    }

    void paintRegion(ColoringRegion region) {
      final path = region.pathBuilder(size);
      // When peeking at the original photo, keep photo regions transparent so
      // the underlying photo shines through, while keeping overlay props opaque.
      if (!showGhost || region.isOverlay) {
        canvas.drawPath(path, Paint()..color = region.defaultColor);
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

    for (final region in template.regions) {
      if (!region.isOverlay) paintRegion(region);
    }
    for (final d in template.details) {
      if (d.behindOverlay) paintDetail(d);
    }
    for (final region in template.regions) {
      if (region.isOverlay) paintRegion(region);
    }
    for (final d in template.details) {
      if (!d.behindOverlay) paintDetail(d);
    }

    // Highlight currently selected draggable prop with a soft pink ring.
    final sel = selectedProp;
    if (sel != null) {
      final center = Offset(sel.cx * size.width, sel.cy * size.height);
      final rad =
          (sel.kind == PrincessPropKind.fairyWings ? 0.22 : 0.13) *
          sel.scale *
          size.shortestSide;
      canvas.drawCircle(
        center,
        rad,
        Paint()
          ..color = const Color(0xFFFF4D94).withValues(alpha: 0.10)
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        center,
        rad,
        Paint()
          ..color = const Color(0xFFFF4D94).withValues(alpha: 0.72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PhotoPreviewPainter oldDelegate) => true;
}
