// Regenerate launcher resources with flutter test tool/render_icons.dart.
import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('render Siptime launcher resources', () async {
    const ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
    const android = 'android/app/src/main/res';
    final manifest = jsonDecode(File('$ios/Contents.json').readAsStringSync());
    const splash =
        'ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage';
    final icons = <String, int>{
      '$splash.png': 100,
      '$splash@2x.png': 200,
      '$splash@3x.png': 300,
    };
    for (final entry in manifest['images']) {
      final size = double.parse(entry['size'].split('x').first);
      final scale = double.parse(entry['scale'].split('x').first);
      icons['$ios/${entry['filename']}'] = (size * scale).round();
    }
    for (final item in {
      'm': 48,
      'h': 72,
      'xh': 96,
      'xxh': 144,
      'xxxh': 192,
    }.entries) {
      icons['$android/mipmap-${item.key}dpi/ic_launcher.png'] = item.value;
    }
    for (final icon in icons.entries) {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder)..scale(icon.value / 100);
      canvas.drawColor(const Color(0xff052638), BlendMode.src);
      canvas.drawCircle(
        const Offset(50, 46),
        46,
        Paint()
          ..shader = Gradient.radial(const Offset(50, 46), 46, const [
            Color(0xff166c91),
            Color(0xff052638),
          ]),
      );
      canvas.drawOval(
        const Rect.fromLTWH(14, 62, 72, 20),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xff40b6de),
      );
      final shape = Path()
        ..moveTo(50, 14)
        ..cubicTo(43, 27, 30, 39, 30, 51)
        ..cubicTo(30, 77, 70, 77, 70, 51)
        ..cubicTo(70, 39, 57, 27, 50, 14);
      canvas.drawPath(
        shape,
        Paint()
          ..shader = Gradient.linear(
            const Offset(35, 22),
            const Offset(62, 72),
            const [Color(0xffd1ff80), Color(0xff6de6ff), Color(0xff328aec)],
            const [0, .56, 1],
          ),
      );
      canvas.drawPath(
        Path()
          ..moveTo(40, 44)
          ..quadraticBezierTo(34, 54, 42, 59),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 3
          ..color = const Color(0xffedffda),
      );
      final image = recorder.endRecording().toImageSync(icon.value, icon.value);
      final bytes = await image.toByteData(format: ImageByteFormat.png);
      File(icon.key).writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    }
  });
}
