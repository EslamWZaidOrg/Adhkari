import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

/// Longer data gives a code too dense for a camera to read from a phone.
const maxWirdQrLength = 1000;

/// The code of [data], or null when it is too long to be read from a screen.
QrImage? wirdQrImage(String data) => data.length > maxWirdQrLength
    ? null
    : QrImage(
        QrCode(
          payload: QrPayload.fromString(data),
          errorCorrectLevel: QrErrorCorrectLevel.medium,
        ),
      );

/// A QR code on its own white card with the quiet margin that cameras need,
/// never mirrored.
class WirdQr extends StatelessWidget {
  const WirdQr(this.image, {required this.label, super.key});

  final QrImage image;
  final String label;

  @override
  Widget build(BuildContext context) => Center(
    child: Semantics(
      image: true,
      label: label,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: AspectRatio(
          aspectRatio: 1,
          child: RepaintBoundary(
            child: CustomPaint(painter: _QrPainter(image)),
          ),
        ),
      ),
    ),
  );
}

class _QrPainter extends CustomPainter {
  const _QrPainter(this.image);

  /// The margin around the code, in modules.
  static const _quiet = 4;

  final QrImage image;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(AppRadius.small),
      ),
      Paint()..color = QrColors.paper,
    );
    final count = image.moduleCount;
    final module = size.shortestSide / (count + 2 * _quiet);
    // One path without smoothing, so that no seams show between modules.
    final path = Path();
    for (var row = 0; row < count; row++) {
      for (var column = 0; column < count; column++) {
        if (image.isDark(row, column)) {
          path.addRect(
            Rect.fromLTWH(
              (column + _quiet) * module,
              (row + _quiet) * module,
              module,
              module,
            ),
          );
        }
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = QrColors.ink
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.image != image;
}
