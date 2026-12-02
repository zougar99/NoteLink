import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

/// Renders a QR code from a [QrImage] using a custom painter.
class QrImageView extends StatelessWidget {
  const QrImageView({super.key, required this.data, this.size = 220.0, this.backgroundColor = Colors.white, this.foregroundColor = Colors.black});

  final String data;
  final double size;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    final QrCode code = QrCode(payload: QrPayload.fromString(data));
    final QrImage image = QrImage(code);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _QrPainter(image: image, background: backgroundColor, foreground: foregroundColor),
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter({required this.image, required this.background, required this.foreground});

  final QrImage image;
  final Color background;
  final Color foreground;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(background, BlendMode.src);
    final Paint paint = Paint()
      ..color = foreground
      ..style = PaintingStyle.fill;
    final double cell = size.width / image.moduleCount;
    for (int row = 0; row < image.moduleCount; row++) {
      for (int col = 0; col < image.moduleCount; col++) {
        if (image.isDark(row, col)) {
          canvas.drawRect(Rect.fromLTWH(col * cell, row * cell, cell + 0.5, cell + 0.5), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrPainter oldDelegate) => oldDelegate.image != image;
}
