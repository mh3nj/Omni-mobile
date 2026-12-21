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
/// Loads .glb anatomy models from Flutter assets with orbit controls.
class GlbModelViewer extends StatelessWidget {
  final String organId;
  final bool autoRotate;

  const GlbModelViewer({
    super.key,
    required this.organId,
    this.autoRotate = false,
  });

  @override
  Widget build(BuildContext context) {
    final glb = glbPathForOrgan(organId);
    if (glb == null) {
      return const Center(
        child: Text(
          'No 3D model available for this organ.\nSwitch to 2D Atlas view.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white70),
        ),
      );
    }

    return ModelViewer(
      src: glb,
      alt: '$organId 3D anatomy model',
      autoRotate: autoRotate,
      cameraControls: true,
      ar: false,
      shadowIntensity: 1,
    );
  }
}
