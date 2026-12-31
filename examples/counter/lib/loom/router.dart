import 'package:flutter/material.dart';

/// one route builder for every flow edge. the transition comes straight
/// from the edge definition, so changing it in the schema changes the app.
Route<T> loomRoute<T>(
  WidgetBuilder builder, {
  String kind = 'none',
  int durationMs = 300,
  Curve curve = Curves.easeInOut,
}) {
  final duration = Duration(milliseconds: durationMs);
  Widget animated(Animation<double> a, Animation<double> secondary, Widget child) {
    switch (kind) {
      case 'fade':
        return FadeTransition(opacity: a, child: child);
      case 'slideUp':
        return SlideTransition(
          position: Tween(begin: const Offset(0, 1), end: Offset.zero)
              .chain(CurveTween(curve: curve))
              .animate(a),
          child: child,
        );
      case 'slideLeft':
        return SlideTransition(
          position: Tween(begin: const Offset(1, 0), end: Offset.zero)
              .chain(CurveTween(curve: curve))
              .animate(a),
          child: child,
        );
      default:
        return child;
    }
  }

  return PageRouteBuilder<T>(
    transitionDuration: kind == 'none' ? Duration.zero : duration,
    reverseTransitionDuration: kind == 'none' ? Duration.zero : duration,
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        animated(animation, secondaryAnimation, child),
  );
}
