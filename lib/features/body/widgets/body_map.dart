import 'package:flutter/material.dart';

import '../../../core/i18n/app_localizations.dart';
import '../../../core/models/organ.dart';
import '../../../core/storage/local_store.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/omni_card.dart';

enum _AtlasSide { front, back }

enum _AtlasSex { male, female }

enum _AtlasLayer { surface, muscular, skeletal, organs }

class _AtlasAnchor {
  final String id;
  final Offset front; // 0..100 normalized percent inside 2:3 frame
  final Offset? back;
  final _AtlasSide preferredView;
  final _AtlasLayer bestLayer;
  final String region;

  const _AtlasAnchor({
    required this.id,
    required this.front,
    this.back,
    required this.preferredView,
    required this.bestLayer,
    required this.region,
  });
}

const List<_AtlasAnchor> _kAtlasAnchors = [
  // Head
  _AtlasAnchor(id: 'brain', front: Offset(50.0, 8.8), back: Offset(50.0, 7.8), preferredView: _AtlasSide.front, bestLayer: _AtlasLayer.organs, region: 'head'),
  _AtlasAnchor(id: 'eyes', front: Offset(47.0, 11.4), preferredView: _AtlasSide.front, bestLayer: _AtlasLayer.surface, region: 'head'),
  _AtlasAnchor(id: 'ears', front: Offset(43.8, 11.8), back: Offset(43.8, 10.6), preferredView: _AtlasSide.front, bestLayer: _AtlasLayer.surface, region: 'head'),
  _AtlasAnchor(id: 'teeth', front: Offset(50.0, 14.3), preferredView: _AtlasSide.front, bestLayer: _AtlasLayer.skeletal, region: 'head'),

  // Chest & upper limbs
  _AtlasAnchor(id: 'lungs', front: Offset(55.6, 29.0), back: Offset(45.2, 28.0), preferredView: _AtlasSide.front, bestLayer: _AtlasLayer.organs, region: 'chest'),
  _AtlasAnchor(id: 'heart', front: Offset(51.3, 29.6), preferredView: _AtlasSide.front, bestLayer: _AtlasLayer.organs, region: 'chest'),
  _AtlasAnchor(id: 'muscles', front: Offset(35.5, 26.8), back: Offset(63.0, 23.8), preferredView: _AtlasSide.front, bestLayer: _AtlasLayer.muscular, region: 'system'),

  // Upper abdomen & back
  _AtlasAnchor(id: 'liver', front: Offset(45.8, 36.2), back: Offset(56.2, 35.0), preferredView: _AtlasSide.front, bestLayer: _AtlasLayer.organs, region: 'abdomen'),
  _AtlasAnchor(id: 'gallbladder', front: Offset(44.7, 39.2), preferredView: _AtlasSide.front, bestLayer: _AtlasLayer.organs, region: 'abdomen'),
  _AtlasAnchor(id: 'stomach', front: Offset(53.6, 38.6), preferredView: _AtlasSide.front, bestLayer: _AtlasLayer.organs, region: 'abdomen'),
  _AtlasAnchor(id: 'spleen', front: Offset(56.8, 37.5), back: Offset(42.6, 34.8), preferredView: _AtlasSide.front, bestLayer: _AtlasLayer.organs, region: 'abdomen'),
  _AtlasAnchor(id: 'pancreas', front: Offset(51.0, 41.2), preferredView: _AtlasSide.front, bestLayer: _AtlasLayer.organs, region: 'abdomen'),
  _AtlasAnchor(id: 'kidneys', front: Offset(45.0, 40.4), back: Offset(44.6, 39.2), preferredView: _AtlasSide.back, bestLayer: _AtlasLayer.organs, region: 'abdomen'),

  // Lower abdomen & pelvis
  _AtlasAnchor(id: 'large_intestine', front: Offset(43.8, 44.5), back: Offset(55.6, 43.2), preferredView: _AtlasSide.front, bestLayer: _AtlasLayer.organs, region: 'abdomen'),
  _AtlasAnchor(id: 'small_intestine', front: Offset(50.2, 46.0), preferredView: _AtlasSide.front, bestLayer: _AtlasLayer.organs, region: 'abdomen'),
  _AtlasAnchor(id: 'bladder', front: Offset(50.0, 52.8), preferredView: _AtlasSide.front, bestLayer: _AtlasLayer.organs, region: 'pelvis'),
  _AtlasAnchor(id: 'reproductive', front: Offset(50.0, 55.4), preferredView: _AtlasSide.front, bestLayer: _AtlasLayer.organs, region: 'pelvis'),

  // Systemic anchors
  _AtlasAnchor(id: 'bones', front: Offset(41.6, 63.0), back: Offset(50.0, 29.0), preferredView: _AtlasSide.front, bestLayer: _AtlasLayer.skeletal, region: 'system'),
  _AtlasAnchor(id: 'skin', front: Offset(64.0, 42.5), back: Offset(38.2, 41.5), preferredView: _AtlasSide.front, bestLayer: _AtlasLayer.surface, region: 'system'),
  _AtlasAnchor(id: 'nails', front: Offset(75.0, 53.6), back: Offset(24.4, 53.0), preferredView: _AtlasSide.front, bestLayer: _AtlasLayer.surface, region: 'system'),
];

const Map<_AtlasLayer, double> _kLayerPreset = {
  _AtlasLayer.surface: 0.0,
  _AtlasLayer.muscular: 0.34,
  _AtlasLayer.skeletal: 0.67,
  _AtlasLayer.organs: 1.0,
};

const double _kDesktopBreakpoint = 860;

class BodyMap extends StatefulWidget {
  final List<Organ> organs;
  final Map<String, OrganStatusInfo> statuses;
  final void Function(String organId) onNavigate;

  const BodyMap({
    super.key,
    required this.organs,
    required this.statuses,
    required this.onNavigate,
  });

  @override
  State<BodyMap> createState() => _BodyMapState();
}

class _BodyMapState extends State<BodyMap> {
  _AtlasSide _side = _AtlasSide.front;
  _AtlasSex _sex = LocalStore.instance.getString('omni_anatomy_sex') == 'female'
      ? _AtlasSex.female
      : _AtlasSex.male;
  double _depthPeel = 1.0; // Start on vivid Internal Organs layer
  String _focusedId = 'heart';
  final TransformationController _zoomController = TransformationController();

  void _setSex(_AtlasSex next) {
    if (_sex == next) return;
    setState(() => _sex = next);
    LocalStore.instance.setString('omni_anatomy_sex', next == _AtlasSex.female ? 'female' : 'male');
  }

  @override
  void dispose() {
    _zoomController.dispose();
    super.dispose();
  }

  _AtlasLayer get _activeLayer {
    if (_depthPeel < 0.18) return _AtlasLayer.surface;
    if (_depthPeel < 0.50) return _AtlasLayer.muscular;
    if (_depthPeel < 0.83) return _AtlasLayer.skeletal;
    return _AtlasLayer.organs;
  }

  IconData _iconFor(String id) => widget.organs
      .firstWhere((o) => o.id == id, orElse: () => const Organ(id: '', icon: Icons.circle))
      .icon;

  HealthStatus _statusFor(String id) => widget.statuses[id]?.status ?? HealthStatus.good;

  Color _statusColor(BuildContext context, HealthStatus s) {
    final c = context.colors;
    switch (s) {
      case HealthStatus.good:
        return c.statusGood;
      case HealthStatus.warn:
        return c.statusWarn;
      case HealthStatus.bad:
        return c.statusBad;
    }
  }

  Map<_AtlasLayer, double> _layerWeights() {
    final d = _depthPeel.clamp(0.0, 1.0);
    if (_side == _AtlasSide.back) {
      return {
        _AtlasLayer.surface: 0.0,
        _AtlasLayer.muscular: d >= 0.94 ? 0.0 : d <= 0.05 ? 1.0 : 1.0 - d,
        _AtlasLayer.skeletal: 0.0,
        _AtlasLayer.organs: d >= 0.94 ? 1.0 : d <= 0.05 ? 0.0 : d,
      };
    }
    if (d <= 0.05) {
      return {
        _AtlasLayer.surface: 1.0,
        _AtlasLayer.muscular: 0.0,
        _AtlasLayer.skeletal: 0.0,
        _AtlasLayer.organs: 0.0,
      };
    }
    if (d >= 0.94) {
      return {
        _AtlasLayer.surface: 0.0,
        _AtlasLayer.muscular: 0.0,
        _AtlasLayer.skeletal: 0.0,
        _AtlasLayer.organs: 1.0,
      };
    }

    double tri(double center) {
      final v = 1.0 - ((d - center).abs() / 0.34);
      return v < 0.0 ? 0.0 : v;
    }

    final rawSurface = tri(0.0);
    final rawMuscular = tri(0.34);
    final rawSkeletal = tri(0.67);
    final rawOrgans = tri(1.0);
    final total = rawSurface + rawMuscular + rawSkeletal + rawOrgans;
    final denom = total > 0 ? total : 1.0;

    double norm(double v) {
      final base = v / denom;
      return (v > 0.5 ? base + 0.25 : base).clamp(0.0, 1.0);
    }

    return {
      _AtlasLayer.surface: norm(rawSurface),
      _AtlasLayer.muscular: norm(rawMuscular),
      _AtlasLayer.skeletal: norm(rawSkeletal),
      _AtlasLayer.organs: norm(rawOrgans),
    };
  }

  void _selectOrgan(String id, {bool navigate = false}) {
    final anchor = _kAtlasAnchors.firstWhere((a) => a.id == id, orElse: () => _kAtlasAnchors.first);
    setState(() {
      _focusedId = id;
      if (anchor.preferredView != _side && anchor.back != null) {
        _side = anchor.preferredView;
      }
      _depthPeel = _kLayerPreset[anchor.bestLayer] ?? 1.0;
    });
    if (navigate) {
      widget.onNavigate(id);
    }
  }

  void _resetZoom() {
    _zoomController.value = Matrix4.identity();
  }

  String _layerLabel(BuildContext context, _AtlasLayer layer) {
    switch (layer) {
      case _AtlasLayer.surface:
        return context.t('anatomy.layer_surface');
      case _AtlasLayer.muscular:
        return context.t('anatomy.layer_muscular');
      case _AtlasLayer.skeletal:
        return context.t('anatomy.layer_skeletal');
      case _AtlasLayer.organs:
        return context.t('anatomy.layer_organs');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final known = widget.organs.map((o) => o.id).toSet();
    final visibleAnchors = _kAtlasAnchors.where((a) {
      if (!known.contains(a.id)) return false;
      if (_side == _AtlasSide.back) return a.back != null;
      return true;
    }).toList();

    final activeAnchor = _kAtlasAnchors.firstWhere(
      (a) => a.id == _focusedId,
      orElse: () => _kAtlasAnchors.first,
    );
    final activeStatus = _statusFor(activeAnchor.id);
    final activeStatusColor = _statusColor(context, activeStatus);
    final activeReading = widget.statuses[activeAnchor.id]?.lastValue ?? context.t('status.no_data');

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= _kDesktopBreakpoint;

        final sexBar = Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _sexPill(context, _AtlasSex.male, Icons.male_rounded, context.t('anatomy.sex_male')),
              _sexPill(context, _AtlasSex.female, Icons.female_rounded, context.t('anatomy.sex_female')),
            ],
          ),
        );

        final layerBar = SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final layer in _AtlasLayer.values)
                  GestureDetector(
                    onTap: () => setState(() => _depthPeel = _kLayerPreset[layer]!),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                      decoration: BoxDecoration(
                        color: _activeLayer == layer ? c.accent : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _layerLabel(context, layer),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _activeLayer == layer ? c.accentText : c.textSecondary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );

        final atlasStage = _buildAtlasFrame(context, visibleAnchors, activeAnchor, activeStatusColor, activeReading);

        final focusedCard = OmniCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: c.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(_iconFor(activeAnchor.id), size: 20, color: c.accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.t('anatomy.region_${activeAnchor.region}').toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                            color: c.textMuted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          context.t('organs.${activeAnchor.id}'),
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.textPrimary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: activeStatusColor, shape: BoxShape.circle),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: c.border),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    context.t('anatomy.latest_reading'),
                    style: TextStyle(fontSize: 12, color: c.textMuted),
                  ),
                  Flexible(
                    child: Text(
                      activeReading,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: () => widget.onNavigate(activeAnchor.id),
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                label: Text(
                  context.t('anatomy.open_tracker'),
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: c.accent,
                  foregroundColor: c.accentText,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
        );

        final organList = GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: isWide ? 1 : 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: isWide ? 5.6 : 2.8,
          ),
          itemCount: _kAtlasAnchors.where((a) => known.contains(a.id)).length,
          itemBuilder: (context, index) {
            final anchors = _kAtlasAnchors.where((a) => known.contains(a.id)).toList();
            final anchor = anchors[index];
            final active = anchor.id == _focusedId;
            final dotColor = _statusColor(context, _statusFor(anchor.id));

            return OmniCard(
              onTap: () => _selectOrgan(anchor.id, navigate: true),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      context.t('organs.${anchor.id}'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                        color: active ? c.accent : c.textPrimary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, size: 16, color: c.textMuted),
                ],
              ),
            );
          },
        );

        if (isWide) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    context.t('anatomy.title'),
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.textPrimary),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      sexBar,
                      const SizedBox(width: 10),
                      layerBar,
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: organList),
                  const SizedBox(width: 20),
                  Expanded(flex: 5, child: atlasStage),
                  const SizedBox(width: 20),
                  Expanded(flex: 3, child: focusedCard),
                ],
              ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    context.t('anatomy.title'),
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c.textPrimary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                sexBar,
              ],
            ),
            const SizedBox(height: 10),
            layerBar,
            const SizedBox(height: 12),
            atlasStage,
            const SizedBox(height: 14),
            focusedCard,
            const SizedBox(height: 16),
            organList,
          ],
        );
      },
    );
  }

  Widget _buildAtlasFrame(
    BuildContext context,
    List<_AtlasAnchor> visibleAnchors,
    _AtlasAnchor activeAnchor,
    Color activeStatusColor,
    String activeReading,
  ) {
    final c = context.colors;
    final weights = _layerWeights();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: AspectRatio(
          aspectRatio: 2 / 3,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF070B0A),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: c.border),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 36,
                  offset: Offset(0, 16),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                // Subtle accent studio radial glow
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0, -0.22),
                        radius: 0.72,
                        colors: [
                          c.accent.withValues(alpha: 0.18),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),

                // Base silhouette underlay so body outline is always visible behind peeled internal organs
                _plateLayer(
                  _sex == _AtlasSex.female
                      ? (_side == _AtlasSide.front ? 'assets/anatomy/female_front_surface.jpg' : 'assets/anatomy/female_back_muscular.jpg')
                      : (_side == _AtlasSide.front ? 'assets/anatomy/front_surface.jpg' : 'assets/anatomy/back_muscular.jpg'),
                  0.32,
                ),

                // Pinch-to-zoom photorealistic multi-layer plate stack
                Positioned.fill(
                  child: InteractiveViewer(
                    transformationController: _zoomController,
                    minScale: 1.0,
                    maxScale: 2.8,
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final w = box.maxWidth;
                        final h = box.maxHeight;
                        return Stack(
                          children: [
                            RepaintBoundary(
                              child: Stack(
                                children: [
                                  if (_side == _AtlasSide.front) ...[
                                    _plateLayer(
                                      _sex == _AtlasSex.female ? 'assets/anatomy/female_front_surface.jpg' : 'assets/anatomy/front_surface.jpg',
                                      weights[_AtlasLayer.surface] ?? 0,
                                    ),
                                    _plateLayer(
                                      _sex == _AtlasSex.female ? 'assets/anatomy/female_front_muscular.jpg' : 'assets/anatomy/front_muscular.jpg',
                                      weights[_AtlasLayer.muscular] ?? 0,
                                    ),
                                    _plateLayer(
                                      _sex == _AtlasSex.female ? 'assets/anatomy/female_front_skeletal.jpg' : 'assets/anatomy/front_skeletal.jpg',
                                      weights[_AtlasLayer.skeletal] ?? 0,
                                    ),
                                    _plateLayer(
                                      _sex == _AtlasSex.female ? 'assets/anatomy/female_front_organs.jpg' : 'assets/anatomy/front_organs.jpg',
                                      weights[_AtlasLayer.organs] ?? 0,
                                    ),
                                  ] else ...[
                                    _plateLayer(
                                      _sex == _AtlasSex.female ? 'assets/anatomy/female_back_muscular.jpg' : 'assets/anatomy/back_muscular.jpg',
                                      weights[_AtlasLayer.muscular] ?? 0,
                                    ),
                                    _plateLayer(
                                      _sex == _AtlasSex.female ? 'assets/anatomy/female_back_organs.jpg' : 'assets/anatomy/back_organs.jpg',
                                      weights[_AtlasLayer.organs] ?? 0,
                                    ),
                                  ],
                                ],
                              ),
                            ),

                            // Organ hotspot markers
                            for (final anchor in visibleAnchors)
                              Builder(builder: (context) {
                                final basePt = (_side == _AtlasSide.back && anchor.back != null)
                                    ? anchor.back!
                                    : anchor.front;
                                final pt = (_sex == _AtlasSex.female && _side == _AtlasSide.front && anchor.id == 'reproductive')
                                    ? const Offset(50.0, 49.8)
                                    : (_sex == _AtlasSex.female && _side == _AtlasSide.front && anchor.id == 'bladder')
                                        ? const Offset(50.0, 52.8)
                                        : basePt;
                                final active = anchor.id == _focusedId;
                                final dotColor = _statusColor(context, _statusFor(anchor.id));
                                return Positioned(
                                  left: (pt.dx / 100.0) * w - 18,
                                  top: (pt.dy / 100.0) * h - 18,
                                  width: 36,
                                  height: 36,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => _selectOrgan(anchor.id, navigate: active),
                                    child: Center(
                                      child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          AnimatedContainer(
                                            duration: const Duration(milliseconds: 180),
                                            width: active ? 26 : 16,
                                            height: active ? 26 : 16,
                                            decoration: BoxDecoration(
                                              color: dotColor.withValues(alpha: active ? 0.34 : 0.20),
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          AnimatedContainer(
                                            duration: const Duration(milliseconds: 180),
                                            width: active ? 11 : 7.5,
                                            height: active ? 11 : 7.5,
                                            decoration: BoxDecoration(
                                              color: dotColor,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: active ? Colors.white : const Color(0xDD070B0A),
                                                width: active ? 2.0 : 1.5,
                                              ),
                                              boxShadow: [
                                                BoxShadow(color: dotColor.withValues(alpha: 0.8), blurRadius: 10),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }),
                          ],
                        );
                      },
                    ),
                  ),
                ),

                // Top floating Anterior / Posterior switch & zoom reset
                Positioned(
                  top: 12,
                  left: 12,
                  right: 12,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: const Color(0xB8070B0A),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: const Color(0x26FFFFFF)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _sidePill(context, _AtlasSide.front, context.t('anatomy.front')),
                            _sidePill(context, _AtlasSide.back, context.t('anatomy.back')),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: _resetZoom,
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: const Color(0xB8070B0A),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: const Color(0x26FFFFFF)),
                          ),
                          child: const Icon(Icons.center_focus_strong_rounded, size: 16, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),

                // Floating active organ readout
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 58,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xD0070B0A),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: const Color(0x2BFFFFFF)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(color: activeStatusColor, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            context.t('organs.${activeAnchor.id}'),
                            style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          activeReading,
                          style: const TextStyle(
                            color: Color(0xFFD1D5DB),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Bottom Depth-Peel slider bar
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xCC070B0A),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: const Color(0x26FFFFFF)),
                    ),
                    child: Row(
                      children: [
                        Text(
                          context.t('anatomy.layer_peel').toUpperCase(),
                          style: const TextStyle(
                            color: Color(0xFFD1D5DB),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                        ),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 3,
                              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                              activeTrackColor: c.accent,
                              inactiveTrackColor: const Color(0x33FFFFFF),
                              thumbColor: c.accent,
                            ),
                            child: Slider(
                              value: _depthPeel,
                              onChanged: (v) => setState(() => _depthPeel = v),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 34,
                          child: Text(
                            '${(_depthPeel * 100).round()}%',
                            textAlign: TextAlign.end,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _plateLayer(String assetPath, double opacity) {
    if (opacity <= 0.01) return const SizedBox.shrink();
    return Positioned.fill(
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Image.asset(
          assetPath,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          filterQuality: FilterQuality.high,
          errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
        ),
      ),
    );
  }

  Widget _sidePill(BuildContext context, _AtlasSide side, String label) {
    final active = _side == side;
    final c = context.colors;
    return GestureDetector(
      onTap: () => setState(() => _side = side),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? c.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: active ? c.accentText : const Color(0xFFD1D5DB),
          ),
        ),
      ),
    );
  }

  Widget _sexPill(BuildContext context, _AtlasSex sex, IconData icon, String label) {
    final active = _sex == sex;
    final c = context.colors;
    return GestureDetector(
      onTap: () => _setSex(sex),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: active ? c.accent.withValues(alpha: 0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: active ? c.accent : c.textSecondary),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: active ? c.accent : c.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
