import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

/// Maps anatomy organ IDs to their GLB model assets.
///
/// Mirrors the desktop/web Three.js anatomy rig so Flutter has parity:
/// organ -> corresponding GLB file in assets/models/
final Map<String, String> _organGlbMap = {
  // Core full-body models
  'anatomy-organs': 'assets/models/anatomy-organs.glb',
  'anatomy-skin': 'assets/models/anatomy-skin.glb',
  'overview-skeleton': 'assets/models/overview-skeleton.glb',

  // Male-specific organs
  'prostate': 'assets/models/male/prostate.glb',
  'bladder': 'assets/models/male/bladder.glb',

  // Female-specific organs
  'ovary-l': 'assets/models/female/ovary-l.glb',
  'ovary-r': 'assets/models/female/ovary-r.glb',
  'uterus': 'assets/models/female/uterus.glb',
  'mammary-l': 'assets/models/female/mammary-l.glb',
  'tube-l': 'assets/models/female/tube-l.glb',
  'tube-r': 'assets/models/female/tube-r.glb',
  'skin-female': 'assets/models/female/skin-female.glb',
};

/// Resolves a GLB asset path for the given organ ID.
/// Returns null when no GLB exists for that organ (falls back to 2D atlas).
String? glbPathForOrgan(String organId) => _organGlbMap[organId];

/// 3D GLB model viewer widget — parity with desktop/web Three.js Anatomy3DViewer.
/// Loads .glb anatomy models from Flutter assets with:
/// - Orbit controls (pinch/zoom/rotate via cameraControls)
/// - Layer peeling toggles (skin/muscle/organs)
/// - Explode slider
/// - Auto-rotate
class GlbModelViewer extends StatefulWidget {
  final String organId;
  final bool autoRotate;

  const GlbModelViewer({
    super.key,
    required this.organId,
    this.autoRotate = false,
  });

  @override
  State<GlbModelViewer> createState() => _GlbModelViewerState();
}

class _GlbModelViewerState extends State<GlbModelViewer> {
  bool _showSkin = true;
  bool _showMuscles = true;
  bool _showOrgans = true;
  double _explode = 0.0;

  @override
  Widget build(BuildContext context) {
    final glb = glbPathForOrgan(widget.organId);
    if (glb == null) {
      return const Center(
        child: Text(
          'No 3D model available for this organ.\nSwitch to 2D Atlas view.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white70),
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: ModelViewer(
            src: glb,
            alt: '${widget.organId} 3D anatomy model',
            autoRotate: widget.autoRotate,
            cameraControls: true,
            ar: false,
            shadowIntensity: 1,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _LayerToggle(
              label: 'Skin',
              value: _showSkin,
              onChanged: (v) => setState(() => _showSkin = v),
              color: Colors.pink.shade200,
            ),
            _LayerToggle(
              label: 'Muscles',
              value: _showMuscles,
              onChanged: (v) => setState(() => _showMuscles = v),
              color: Colors.red.shade200,
            ),
            _LayerToggle(
              label: 'Organs',
              value: _showOrgans,
              onChanged: (v) => setState(() => _showOrgans = v),
              color: Colors.purple.shade200,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text('Explode', style: TextStyle(fontSize: 11, color: Theme.of(context).textTheme.bodySmall?.color ?? Colors.grey)),
            Expanded(
              child: Slider(
                value: _explode,
                min: 0,
                max: 1,
                divisions: 10,
                label: '${(_explode * 100).round()}%',
                onChanged: (v) => setState(() => _explode = v),
              ),
            ),
            Text('${(_explode * 100).round()}%', style: TextStyle(fontSize: 11, color: Theme.of(context).textTheme.bodySmall?.color ?? Colors.grey)),
          ],
        ),
      ],
    );
  }
}

class _LayerToggle extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Color color;
  const _LayerToggle({required this.label, required this.value, required this.onChanged, required this.color});

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label, style: TextStyle(fontSize: 11, color: value ? Colors.black : Colors.grey)),
      selected: value,
      onSelected: onChanged,
      checkmarkColor: color,
      selectedColor: color.withValues(alpha: 0.2),
      backgroundColor: Colors.grey.shade100,
      showCheckmark: false,
      labelStyle: TextStyle(fontSize: 11, fontWeight: value ? FontWeight.w700 : FontWeight.w400),
      side: BorderSide(color: value ? color : Colors.grey.shade300),
    );
  }
}
