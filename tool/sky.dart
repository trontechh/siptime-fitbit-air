// Deterministic sky texture for the Flutter header. Render with dart tool/sky.dart.
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

final random = Random(4451);
final noise = List.generate(65536, (_) => random.nextDouble());
double mix(double a, double b, double k) => a + (b - a) * k;
double smooth(double f) => f * f * (3 - 2 * f);
double sample(double x, double y) {
  final i = x.floor(), j = y.floor();
  final u = smooth(x - i), v = smooth(y - j);
  double n(int a, int b) => noise[(a & 255) + ((b & 255) << 8)];
  return mix(
    mix(n(i, j), n(i + 1, j), u),
    mix(n(i, j + 1), n(i + 1, j + 1), u),
    v,
  );
}

double haze(double x, double y) {
  double k = .53, sum = 0;
  for (int i = 0; i < 6; i++) {
    sum += k * sample(x, y);
    k *= .47;
    final a = x;
    x = 1.84 * x + .79 * y + 1.5;
    y = 1.84 * y - .79 * a;
  }
  return sum;
}

double bell(double x) => exp(-x * x);
void main() {
  const w = 980, h = 980;
  final data = BytesBuilder();
  for (int j = 0; j < h; j++) {
    data.addByte(0);
    final y = j / h;
    for (int i = 0; i < w; i++) {
      final x = i / w;
      final r = sqrt(pow(x - .5, 2) + pow(y - .352, 2));
      final f = haze(x * 4 + 9, y * 5 + 90);
      final v = y + (f - .5) * .07;
      final fine = haze(8 * x + f, 14 * v);
      final cloud =
          pow((f * .45 + fine * .55 - .287).clamp(0, 1) * 2.35, 1.46) *
          (bell((v - .62 + .08 * sin(4 * x)) / .054) * .92 +
              bell((v - .788 - .09 * cos(5 * x)) / .044) * .84 +
              bell((v - .915 - .02 * cos(14 * x)) / .05) * .35 +
              bell((v - .31 - .22 * x) / .05) * .12);
      final a = y.clamp(0, 1).toDouble();
      double c(double top, double mid, double base) =>
          a < .68 ? mix(top, mid, a / .68) : mix(mid, base, (a - .68) / .32);
      final sky = [c(20, 110, 193), c(66, 174, 225), c(132, 224, 248)];
      final sun =
          .47 * bell(r / .145) +
          .36 * bell(r / .079) +
          .84 * bell(r / .033) +
          .40 * bell(r / .043);
      final d = bell((r - .257) / .036);
      final grain = (random.nextDouble() - .5) * 3.5;
      for (int k = 0; k < 3; k++) {
        var z = sky[k] + (f - .5) * 16;
        z = mix(z, [211.0, 235.0, 255.0][k], cloud.clamp(0, .9).toDouble());
        z += d * [12, 28, 24][k] + [21, 12, 7][k] * bell(r / .275);
        z = mix(z, 255, sun.clamp(0, 1).toDouble());
        data.addByte((z + grain).round().clamp(0, 255));
      }
    }
  }
  final png = BytesBuilder()..add([137, 80, 78, 71, 13, 10, 26, 10]);
  Uint8List u(int v) => (ByteData(4)..setUint32(0, v)).buffer.asUint8List();
  void chunk(String name, List<int> payload) {
    final bytes = [...name.codeUnits, ...payload];
    int crc = 0xffffffff;
    for (final byte in bytes) {
      crc ^= byte;
      for (int bit = 0; bit < 8; bit++) {
        crc = crc & 1 == 1 ? (crc >> 1) ^ 0xedb88320 : crc >> 1;
      }
    }
    png
      ..add(u(payload.length))
      ..add(bytes)
      ..add(u(crc ^ 0xffffffff));
  }

  chunk('IHDR', [...u(w), ...u(h), 8, 2, 0, 0, 0]);
  chunk('IDAT', zlib.encode(data.takeBytes()));
  chunk('IEND', []);
  File('assets/dawn.png').writeAsBytesSync(png.takeBytes());
}
