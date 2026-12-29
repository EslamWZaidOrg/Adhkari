import 'dart:math';

import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

/// The free margin around the symbol that scanners ask for, in modules.
const int _quiet = 4;

/// A QR code of [link] in dark modules on a light plate, in every look. The
/// symbol itself is at least [symbol] pixels wide and each module a whole
/// number of pixels, so that it stays sharp in the PNG. Error correction M, and
/// nothing is laid over it.
class QrPlate extends StatelessWidget {
  QrPlate(this.link, {required this.border, this.symbol = 150, super.key})
    : _image = QrImage(
        QrCode(
          payload: QrPayload.fromString(link),
          errorCorrectLevel: QrErrorCorrectLevel.medium,
        ),
      );

  final String link;
  final Color border;
  final double symbol;
  final QrImage _image;

  /// The pixels of one module.
  int get module => (symbol / _image.moduleCount).ceil();

  /// The side of the plate, the quiet zone included.
  double get side => ((_image.moduleCount + 2 * _quiet) * module).toDouble();

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(side),
    painter: _QrPainter(_image, module, link, border),
  );
}

class _QrPainter extends CustomPainter {
  const _QrPainter(this.image, this.module, this.link, this.border);

  final QrImage image;
  final int module;
  final String link;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final plate = RRect.fromRectAndRadius(
      Offset.zero & size,
      // Small enough to stay inside the quiet zone.
      Radius.circular(min(AppRadius.medium, module * 3.0)),
    );
    canvas
      ..drawRRect(plate, Paint()..color = AppColors.light.surface)
      ..drawRRect(
        plate,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = border,
      );
    // One path without smoothing, so that no seams show between modules.
    final dark = Path();
    final start = (_quiet * module).toDouble();
    for (var row = 0; row < image.moduleCount; row++) {
      for (var column = 0; column < image.moduleCount; column++) {
        if (!image.isDark(row, column)) continue;
        dark.addRect(
          Rect.fromLTWH(
            start + column * module,
            start + row * module,
            module.toDouble(),
            module.toDouble(),
          ),
        );
      }
    }
    canvas.drawPath(
      dark,
      Paint()
        ..isAntiAlias = false
        ..color = AppColors.dark.background,
    );
  }

  @override
  bool shouldRepaint(_QrPainter old) =>
      old.link != link || old.module != module || old.border != border;
}
