import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Icons cut from the customer's iOS calculator screenshots.
class _AssetIcon extends StatelessWidget {
  const _AssetIcon(this.name, {required this.width, required this.height, this.color});

  final String name;
  final double width;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/ui/$name.png',
      width: width,
      height: height,
      fit: BoxFit.contain,
      color: color,
      filterQuality: FilterQuality.high,
    );
  }
}

class HistoryClockIcon extends StatelessWidget {
  const HistoryClockIcon({super.key, this.size = 22, this.color = Colors.white});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return _AssetIcon('clock', width: size, height: size, color: color);
  }
}

class ModeCalculatorIcon extends StatelessWidget {
  const ModeCalculatorIcon({super.key, this.size = 22, this.color = Colors.white});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return _AssetIcon('calculator', width: size * 153 / 211, height: size, color: color);
  }
}

class BackspaceIcon extends StatelessWidget {
  const BackspaceIcon({super.key, this.size = 34, this.color = Colors.white});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return _AssetIcon('backspace', width: size * 357 / 305, height: size, color: color);
  }
}

class MenuBasicIcon extends StatelessWidget {
  const MenuBasicIcon({super.key, this.size = 24});
  final double size;

  @override
  Widget build(BuildContext context) {
    return _AssetIcon('menu_basic', width: size, height: size * 0.95);
  }
}

class MenuScientificIcon extends StatelessWidget {
  const MenuScientificIcon({super.key, this.size = 24});
  final double size;

  @override
  Widget build(BuildContext context) {
    return _AssetIcon('menu_scientific', width: size * 1.45, height: size * 0.56);
  }
}

class MenuNotesIcon extends StatelessWidget {
  const MenuNotesIcon({super.key, this.size = 26});
  final double size;

  @override
  Widget build(BuildContext context) {
    return _AssetIcon('menu_notes', width: size, height: size);
  }
}

class MenuConvertIcon extends StatelessWidget {
  const MenuConvertIcon({super.key, this.size = 24, this.color = Colors.white});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return _AssetIcon('menu_convert', width: size, height: size * 0.49, color: color);
  }
}

class SwapVerticalIcon extends StatelessWidget {
  const SwapVerticalIcon({super.key, this.size = 26, this.color = const Color(0xFFFF9500)});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return _AssetIcon('swap', width: size * 1.05, height: size);
  }
}

class UnitChevronIcon extends StatelessWidget {
  const UnitChevronIcon({super.key, this.size = 14, this.color = const Color(0xFF8E8E93)});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return _AssetIcon('unit_chevron', width: size, height: size * 1.4);
  }
}

class PlusMinusIcon extends StatelessWidget {
  const PlusMinusIcon({super.key, this.size = 34, this.color = Colors.white});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return _AssetIcon('plus_minus', width: size, height: size, color: color);
  }
}

class MenuCheckIcon extends StatelessWidget {
  const MenuCheckIcon({super.key, this.size = 20, this.color = Colors.white});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return _AssetIcon('check', width: size, height: size, color: color);
  }
}

class CloseIcon extends StatelessWidget {
  const CloseIcon({super.key, this.size = 18, this.color = Colors.white});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _ClosePainter(color)),
    );
  }
}

class _ClosePainter extends CustomPainter {
  const _ClosePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.width * 0.09
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(size.width * 0.18, size.height * 0.18), Offset(size.width * 0.82, size.height * 0.82), paint);
    canvas.drawLine(Offset(size.width * 0.82, size.height * 0.18), Offset(size.width * 0.18, size.height * 0.82), paint);
  }

  @override
  bool shouldRepaint(covariant _ClosePainter oldDelegate) => oldDelegate.color != color;
}

double degToRad(double deg) => deg * math.pi / 180;
