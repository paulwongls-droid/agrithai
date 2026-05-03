// Run from repo root after copying source to tool/buffalo_silhouette_src.png:
//   dart run tool/strip_silhouette_white.dart
//
// Writes assets/images/agrithai_buffalo_silhouette.png (RGBA, white → transparent).

import 'dart:io';

import 'package:image/image.dart' as img;

void main() {
  final String root = Directory.current.path;
  final File src = File('$root/tool/buffalo_silhouette_src.png');
  final File dst = File('$root/assets/images/agrithai_buffalo_silhouette.png');
  if (!src.existsSync()) {
    stderr.writeln('Missing ${src.path}. Copy AT_Logo_04_Silhoutte there first.');
    exitCode = 1;
    return;
  }

  final img.Image? decoded = img.decodeImage(src.readAsBytesSync());
  if (decoded == null) {
    stderr.writeln('decodeImage failed');
    exitCode = 1;
    return;
  }

  img.Image image = decoded;
  if (image.numChannels < 4) {
    image = image.convert(numChannels: 4, alpha: 255);
  }

  const int threshold = 245;
  for (int y = 0; y < image.height; y++) {
    for (int x = 0; x < image.width; x++) {
      final img.Pixel p = image.getPixel(x, y);
      final int r = p.r.toInt();
      final int g = p.g.toInt();
      final int b = p.b.toInt();
      if (r >= threshold && g >= threshold && b >= threshold) {
        image.setPixel(x, y, img.ColorRgba8(0, 0, 0, 0));
      }
    }
  }

  dst.parent.createSync(recursive: true);
  dst.writeAsBytesSync(img.encodePng(image));
  stdout.writeln('Wrote ${dst.path} (${image.width}x${image.height})');
}
