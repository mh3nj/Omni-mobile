import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/models/organ.dart';
import '../../theme/app_colors.dart';
import 'activity_tracker_screen.dart';
import 'bladder_tracker_screen.dart';
import 'bp_tracker_screen.dart';
import 'dental_tracker_screen.dart';
import 'food_tracker_screen.dart';
import 'gallbladder_tracker_screen.dart';
import 'glucose_tracker_screen.dart';
import 'hearing_tracker_screen.dart';
import 'intestines_tracker_screen.dart';
import 'liver_tracker_screen.dart';
import 'lungs_tracker_screen.dart';
import 'nails_tracker_screen.dart';
import 'reproductive_tracker_screen.dart';
import 'skin_tracker_screen.dart';
import 'sleep_tracker_screen.dart';
import 'small_intestine_tracker_screen.dart';
import 'large_intestine_tracker_screen.dart';
import 'spleen_tracker_screen.dart';
import 'vision_tracker_screen.dart';
import 'water_tracker_screen.dart';
import 'weight_tracker_screen.dart';

/// Renders inline (no own Scaffold/AppBar — the shell already supplies
/// the back button) content for whichever organ was tapped on the body
/// map. All 16 organs are now fully wired to local storage.
class TrackerRouter extends StatelessWidget {
  final String organId;
  final VoidCallback onBack;
  const TrackerRouter({super.key, required this.organId, required this.onBack});

  @override
  Widget build(BuildContext context) {
    switch (organId) {
      case 'pancreas':
        return const GlucoseTrackerScreen();
      case 'kidneys':
        return const WaterTrackerScreen();
      case 'heart':
        return const BpTrackerScreen();
      case 'brain':
        return const SleepTrackerScreen();
      case 'bones':
        return const WeightTrackerScreen();
      case 'muscles':
        return const ActivityTrackerScreen();
      case 'teeth':
        return const DentalTrackerScreen();
      case 'liver':
        return const LiverTrackerScreen();
      case 'gallbladder':
        return const GallbladderTrackerScreen();
      case 'lungs':
        return const LungsTrackerScreen();
      case 'spleen':
        return const SpleenTrackerScreen();
      case 'small_intestine':
        return const SmallIntestineTrackerScreen();
      case 'large_intestine':
        return const LargeIntestineTrackerScreen();
      case 'intestines':
        return const IntestinesTrackerScreen();
      case 'stomach':
        return const FoodTrackerScreen();
      case 'nails':
        return const NailsTrackerScreen();
      case 'bladder':
        return const BladderTrackerScreen();
      case 'skin':
        return const SkinTrackerScreen();
      case 'eyes':
        return const VisionTrackerScreen();
      case 'ears':
        return const HearingTrackerScreen();
      case 'reproductive':
        return const ReproductiveTrackerScreen();
      default:
        return _ComingSoon(organId: organId);
    }
  }
}

class _ComingSoon extends StatelessWidget {
  final String organId;
  const _ComingSoon({required this.organId});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final organ = kOrgans.firstWhere((o) => o.id == organId, orElse: () => kOrgans.first);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(20)),
            child: Icon(organ.icon, size: 30, color: c.textSecondary),
          ),
          const SizedBox(height: 18),
          Text(context.t('organs.$organId'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
          const SizedBox(height: 6),
          Text(context.t('common.coming_soon'), style: TextStyle(color: c.textTertiary, fontSize: 13.5)),
        ],
      ),
    );
  }
}
