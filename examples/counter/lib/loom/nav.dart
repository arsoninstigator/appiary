import 'package:flutter/material.dart';

import '../screens/about.dart';
import 'router.dart';

// one function per flow edge. buttons call these; nothing else does.
Future<void> goToAbout(BuildContext context) {
  return Navigator.of(context).push<void>(
    loomRoute<void>(
      (_) => const AboutScreen(),
      kind: 'slideUp',
      durationMs: 320,
      curve: Curves.easeOut,
    ),
  );
}
