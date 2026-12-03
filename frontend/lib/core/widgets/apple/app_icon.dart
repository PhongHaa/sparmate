import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Biểu tượng app SparMate dạng "squircle" như icon macOS/iOS:
/// hai găng chạm nhau (lời đồng ý trước khi đấu tập) và tia va chạm.
class AppIconMark extends StatelessWidget {
  const AppIconMark({super.key, this.size = 64});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'SparMate',
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: ShapeDecoration(
          gradient: AppColors.brandGradient,
          shape: ContinuousRectangleBorder(borderRadius: BorderRadius.circular(size * 0.45)),
          shadows: [
            BoxShadow(
              color: const Color(0xFFFF3B30).withValues(alpha: 0.35),
              blurRadius: size * 0.3,
              offset: Offset(0, size * 0.1),
            ),
          ],
        ),
        child: CustomPaint(painter: const SparMateGlovesPainter()),
      ),
    );
  }
}

/// Vẽ logo trên khung 200×200 (cùng toạ độ với `assets/brand/sparmate-icon.svg`).
class SparMateGlovesPainter extends CustomPainter {
  const SparMateGlovesPainter({this.thumbColor = const Color(0xFFEC5A1C)});

  /// Màu nét ngón cái: trùng màu nền để tạo khe.
  final Color thumbColor;

  static const _cuff = Color(0xFFFFE3D6);
  static const _spark = Color(0xFFFFD25A);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 200;
    canvas
      ..save()
      ..scale(s)
      // Thu logo còn 84% và căn giữa (cụm hình gốc hơi lệch lên trong khung 200).
      ..translate(16, 23.56)
      ..scale(0.84);

    final fill = Paint()..isAntiAlias = true;
    final thumb = Paint()
      ..color = thumbColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;

    void glove() {
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(8, 88, 26, 46), const Radius.circular(7)),
        fill..color = _cuff,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(24, 78, 76, 64), const Radius.circular(30)),
        fill..color = Colors.white,
      );
      canvas.drawPath(
        Path()
          ..moveTo(56, 126)
          ..cubicTo(68, 117, 84, 117, 94, 124),
        thumb,
      );
    }

    glove();
    canvas
      ..save()
      ..translate(200, 0)
      ..scale(-1, 1);
    glove();
    canvas.restore();

    final spark = Paint()
      ..color = _spark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(const Offset(100, 64), const Offset(100, 40), spark)
      ..drawLine(const Offset(84, 68), const Offset(74, 50), spark)
      ..drawLine(const Offset(116, 68), const Offset(126, 50), spark)
      ..restore();
  }

  @override
  bool shouldRepaint(SparMateGlovesPainter oldDelegate) => oldDelegate.thumbColor != thumbColor;
}
