import 'package:flutter/material.dart';

enum HealthStatus { good, warn, bad }

class Organ {
  final String id;
  final IconData icon;

  const Organ({required this.id, required this.icon});
}

/// The 20 clinical organ trackers navigated via the body map.
/// Matches web v2.0.0 organ count and coverage.
const List<Organ> kOrgans = [
  Organ(id: 'brain', icon: Icons.psychology_outlined),
  Organ(id: 'eyes', icon: Icons.visibility_outlined),
  Organ(id: 'ears', icon: Icons.hearing_outlined),
  Organ(id: 'heart', icon: Icons.favorite_outline),
  Organ(id: 'pancreas', icon: Icons.speed_outlined),
  Organ(id: 'stomach', icon: Icons.restaurant_outlined),
  Organ(id: 'liver', icon: Icons.filter_alt_outlined),
  Organ(id: 'gallbladder', icon: Icons.water_drop_outlined),
  Organ(id: 'kidneys', icon: Icons.water_drop_outlined),
  Organ(id: 'lungs', icon: Icons.air_outlined),
  Organ(id: 'spleen', icon: Icons.circle_outlined),
  Organ(id: 'small_intestine', icon: Icons.horizontal_rule_outlined),
  Organ(id: 'large_intestine', icon: Icons.horizontal_rule_outlined),
  Organ(id: 'bladder', icon: Icons.wc_outlined),
  Organ(id: 'reproductive', icon: Icons.wc_outlined),
  Organ(id: 'teeth', icon: Icons.sentiment_satisfied_outlined),
  Organ(id: 'bones', icon: Icons.accessibility_new_outlined),
  Organ(id: 'muscles', icon: Icons.fitness_center_outlined),
  Organ(id: 'skin', icon: Icons.back_hand_outlined),
  Organ(id: 'nails', icon: Icons.front_hand_outlined),
];

class OrganStatusInfo {
  final HealthStatus status;
  final String? lastValue;
  const OrganStatusInfo({this.status = HealthStatus.good, this.lastValue});
}
