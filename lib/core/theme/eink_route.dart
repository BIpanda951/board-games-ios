import 'package:flutter/material.dart';

/// Создаёт маршрут: мгновенный без анимаций в режиме E-Ink или стандартный.
Route<T> buildAppRoute<T>(Widget page, {required bool eInkMode}) {
  if (eInkMode) {
    return PageRouteBuilder<T>(
      pageBuilder: (_, _, _) => page,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    );
  }
  return MaterialPageRoute<T>(builder: (_) => page);
}
