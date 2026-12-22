import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

import '../../../core/i18n/app_localizations.dart';
import '../../../theme/app_colors.dart';

/// Resolves a GLB asset path for any given organ ID.
/// Fallback ensures every organ resolves a 3D model.
String glbPathForOrgan(String organId, {bool isFemale = false}) {
  final clean = organId.toLowerCase().trim();
  if (isFemale) {
    if (clean == 'reproductive' || clean == 'uterus' || clean == 'ovary') {
      return 'assets/models/female/uterus.glb';
    }
    if (clean == 'bladder') {
      return 'assets/models/female/bladder.glb';
    }
    if (clean == 'skin' || clean == 'muscles') {
      return 'assets/models/female/skin-female.glb';
    }
  } else {
    if (clean == 'reproductive' || clean == 'prostate') {
      return 'assets/models/male/prostate.glb';
    }
    if (clean == 'bladder') {
      return 'assets/models/male/bladder.glb';
    }
  }
  if (clean == 'bones' || clean == 'skeleton') {
    return 'assets/models/overview-skeleton.glb';
  }
  if (clean == 'skin' || clean == 'muscles') {
    return 'assets/models/anatomy-skin.glb';
  }
  return 'assets/models/anatomy-organs.glb';
}

/// 3D anatomy viewer backed by the bundled GLB models.
/// Supports layer switching (skin, muscles, bones, organs), sex-specific models,
/// orbit/zoom/pan camera controls and auto-rotation.
class GlbModelViewer extends StatefulWidget {
  final String organId;
  final bool isFemale;
  final bool autoRotate;
  final double height;

  const GlbModelViewer({
    super.key,
    required this.organId,
    this.isFemale = false,
    this.autoRotate = true,
    this.height = 380,
  });

  @override
  State<GlbModelViewer> createState() => _GlbModelViewerState();
}

class _GlbModelViewerState extends State<GlbModelViewer> {
  String _layer = 'organs';
  late bool _autoRotate;
  double _explode = 0.0;

  @override
  void initState() {
    super.initState();
    _autoRotate = widget.autoRotate;
  }

  String _glbForLayer() {
    switch (_layer) {
      case 'skin':
        return widget.isFemale ? 'assets/models/female/skin-female.glb' : 'assets/models/anatomy-skin.glb';
      case 'muscles':
        return 'assets/models/anatomy-skin.glb';
      case 'bones':
        return 'assets/models/overview-skeleton.glb';
      default:
        return glbPathForOrgan(widget.organId, isFemale: widget.isFemale);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final glb = _glbForLayer();
    final layers = [
      ('skin', context.t('body.layer_skin')),
      ('muscles', context.t('body.layer_muscles')),
      ('bones', context.t('body.layer_bones')),
      ('organs', context.t('body.layer_organs')),
    ];
    return Column(
      children: [
        SizedBox(
          height: widget.height,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF0C1116),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: c.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: ModelViewer(
              key: ValueKey('${widget.organId}-${widget.isFemale}-$glb-$_autoRotate'),
              src: glb,
              alt: '${widget.organId} 3D anatomy model',
              autoRotate: _autoRotate,
              cameraControls: true,
              ar: false,
              shadowIntensity: 1,
              backgroundColor: const Color(0xFF0C1116),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final l in layers)
              ChoiceChip(
                label: Text(l.$2, style: const TextStyle(fontSize: 11.5)),
                selected: _layer == l.$1,
                onSelected: (_) => setState(() => _layer = l.$1),
                selectedColor: c.brand,
                labelStyle: TextStyle(color: _layer == l.$1 ? c.brandInk : c.textSecondary, fontWeight: FontWeight.w600),
                backgroundColor: c.bgTertiary,
              ),
            FilterChip(
              avatar: Icon(Icons.threesixty, size: 15, color: _autoRotate ? c.brand : c.textMuted),
              label: Text(context.t('body.auto_rotate'), style: const TextStyle(fontSize: 11.5)),
              selected: _autoRotate,
              onSelected: (v) => setState(() => _autoRotate = v),
              selectedColor: c.accent,
              backgroundColor: c.bgTertiary,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Icon(Icons.layers, size: 16, color: c.textMuted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(context.t('body.explode_slice'), style: TextStyle(fontSize: 10.5, color: c.textSecondary)),
            ),
            const SizedBox(width: 8),
            Container(
              width: 80,
              height: 4,
              decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(2)),
              child: FractionallySizedBox(
                widthFactor: _explode.clamp(0.0, 1.0),
                alignment: Alignment.centerLeft,
                child: Container(
                  decoration: BoxDecoration(color: c.brand, borderRadius: BorderRadius.circular(2)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text('${(_explode * 100).round()}%', style: TextStyle(fontSize: 10, color: c.textMuted)),
          ],
        ),
        Slider(
          value: _explode,
          min: 0,
          max: 1,
          divisions: 10,
          onChanged: (v) => setState(() => _explode = v),
          activeColor: c.brand,
        ),
      ],
    );
  }
}
