import 'package:flutter/material.dart';

enum BodySide { left, right }

class OrganPoint {
  final String id;
  final BodySide side;
  final double dx; // local x in the 300-wide body space
  final double dy; // local y in the 300-wide body space
  const OrganPoint(this.id, this.side, this.dx, this.dy);
}

/// Anatomical hotspot layout for the interactive Body Map.
/// Ported 1:1 from the web app's `organLayout.ts` (post-fix — the
/// mobile offset there was originally wrong; verified by rendering
/// before porting so the same mistake doesn't carry over here).
///
/// Order also sets the top-to-bottom reading order of the desktop
/// callout columns.
/// Anatomical hotspot layout — ported from web v2.0.0 organLayout.ts.
/// Coordinates are in a 300x700 local body space.
const List<OrganPoint> kOrganPoints = [
  // Head
  OrganPoint('brain', BodySide.left, 150, 46),
  OrganPoint('eyes', BodySide.right, 179, 86),
  OrganPoint('ears', BodySide.left, 102, 99),
  OrganPoint('teeth', BodySide.right, 150, 135),
  // Chest
  OrganPoint('heart', BodySide.left, 175, 330),
  OrganPoint('lungs', BodySide.right, 235, 300),
  OrganPoint('muscles', BodySide.right, 35, 200),
  // Upper abdomen
  OrganPoint('stomach', BodySide.right, 220, 430),
  OrganPoint('liver', BodySide.left, 100, 410),
  OrganPoint('gallbladder', BodySide.left, 88, 465),
  OrganPoint('pancreas', BodySide.left, 120, 490),
  OrganPoint('spleen', BodySide.right, 255, 435),
  OrganPoint('skin', BodySide.right, 5, 540),
  OrganPoint('kidneys', BodySide.left, 70, 730),
  // Lower abdomen
  OrganPoint('small_intestine', BodySide.left, 150, 600),
  OrganPoint('large_intestine', BodySide.right, 150, 513),
  OrganPoint('bladder', BodySide.left, 150, 800),
  OrganPoint('reproductive', BodySide.right, 150, 730),
  // Body structure
  OrganPoint('bones', BodySide.left, 60, 825),
  OrganPoint('nails', BodySide.right, 250, 825),
];

// Desktop canvas constants — matches web v2.0.0
const double kDeskW = 820;
const double kDeskH = 950;
const double kDeskBodyOffsetX = 260;
const double kDeskBodyOffsetY = 0;
const double kDeskTopPad = 46;
const double kDeskRowH = 84;
const double kDeskChipW = 176;
const double kDeskChipH = 46;
const double kDeskSideMargin = 14;

Offset deskDot(OrganPoint o) => Offset(o.dx + kDeskBodyOffsetX, o.dy + kDeskBodyOffsetY);

class ChipRow {
  final OrganPoint organ;
  final double cy;
  const ChipRow(this.organ, this.cy);
}

class DeskChipLayout {
  final List<ChipRow> left;
  final List<ChipRow> right;
  const DeskChipLayout(this.left, this.right);
}

DeskChipLayout deskChipLayout() {
  final left = kOrganPoints.where((o) => o.side == BodySide.left).toList();
  final right = kOrganPoints.where((o) => o.side == BodySide.right).toList();
  List<ChipRow> rows(List<OrganPoint> items) => [
        for (var i = 0; i < items.length; i++)
          ChipRow(items[i], kDeskTopPad + i * kDeskRowH + kDeskChipH / 2),
      ];
  return DeskChipLayout(rows(left), rows(right));
}

// Mobile canvas constants (dots-only diagram + list beneath).
// The silhouette renders unshifted on mobile — its local coordinate
// space already matches this canvas, so the dot offset is (0, 0).
const double kMobW = 300;
const double kMobH = 700;

// Mobile dot mapping — from web v2.0.0 mobDot function
Offset mobDot(OrganPoint o) => Offset(o.dx, o.dy);
