import 'package:flutter/material.dart';

/// Плавный переход между экранами: мягкий fade + небольшой подъём
/// (slide-up) + едва заметный scale.
///
/// Дефолтные Material/Zoom-переходы на desktop и web ощущаются резкими
/// из-за большого смещения и быстрой кривой. Здесь движение короткое
/// (2.8% высоты), а кривая [Curves.easeOutCubic] даёт мягкое замедление.
/// Исходящий экран не анимируем: он остаётся под полупрозрачным новым
/// экраном, что даёт эффект fade-through без «провала» в чёрный.
class SmoothPageTransitionsBuilder extends PageTransitionsBuilder {
  const SmoothPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // CurveTween через .drive не создаёт отдельный CurvedAnimation с
    // жизненным циклом — чейн анимаций принадлежит маршруту.
    final curved = animation.drive(
      CurveTween(curve: Curves.easeOutCubic),
    );

    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.028),
          end: Offset.zero,
        ).animate(curved),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.985, end: 1.0).animate(curved),
          child: child,
        ),
      ),
    );
  }
}
