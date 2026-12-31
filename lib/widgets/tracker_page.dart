import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Full-page host for tracker screens that render only a Column (no own
/// Scaffold). Without a Scaffold/Material ancestor Flutter draws every Text
/// with the yellow error underline and the page cannot scroll.
Widget trackerPage(BuildContext context, Widget child) {
  final c = context.colors;
  return Scaffold(
    backgroundColor: c.bgPrimary,
    appBar: AppBar(
      backgroundColor: c.bgPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      title: const SizedBox.shrink(),
    ),
    body: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: child,
          ),
        ),
      ),
    ),
  );
}
