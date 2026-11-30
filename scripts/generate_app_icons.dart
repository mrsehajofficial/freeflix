import 'dart:io';
import 'dart:typed_data';

Uint8List createPng(int width, int height, Uint8List rgbaPixels) {
  final header = [137, 80, 78, 71, 13, 10, 26, 10];
  
  final ihdrData = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8)
    ..setUint8(9, 6)
    ..setUint8(10, 0)
    ..setUint8(11, 0)
    ..setUint8(12, 0);
  
  final ihdrChunk = makeChunk('IHDR', ihdrData.buffer.asUint8List());

  final rawData = Uint8List(height * (width * 4 + 1));
  int srcIdx = 0;
  int dstIdx = 0;
  for (int y = 0; y < height; y++) {
    rawData[dstIdx++] = 0;
    for (int x = 0; x < width; x++) {
      rawData[dstIdx++] = rgbaPixels[srcIdx++];
      rawData[dstIdx++] = rgbaPixels[srcIdx++];
      rawData[dstIdx++] = rgbaPixels[srcIdx++];
      rawData[dstIdx++] = rgbaPixels[srcIdx++];
    }
  }

  final compressed = zlib.encode(rawData);
  final idatChunk = makeChunk('IDAT', Uint8List.fromList(compressed));
  final iendChunk = makeChunk('IEND', Uint8List(0));

  final builder = BytesBuilder()
    ..add(header)
    ..add(ihdrChunk)
    ..add(idatChunk)
    ..add(iendChunk);

  return builder.toBytes();
}

Uint8List makeChunk(String type, Uint8List data) {
  final length = data.length;
  final chunk = ByteData(12 + length)..setUint32(0, length);
  final typeBytes = type.codeUnits;
  for (int i = 0; i < 4; i++) {
    chunk.setUint8(4 + i, typeBytes[i]);
  }
  for (int i = 0; i < length; i++) {
    chunk.setUint8(8 + i, data[i]);
  }
  final crc = crc32(Uint8List.view(chunk.buffer, 4, 4 + length));
  chunk.setUint32(8 + length, crc);
  return chunk.buffer.asUint8List();
}

int crc32(Uint8List data) {
  int crc = 0xFFFFFFFF;
  for (int byte in data) {
    crc ^= byte;
    for (int i = 0; i < 8; i++) {
      if ((crc & 1) != 0) {
        crc = (crc >>> 1) ^ 0xEDB88320;
      } else {
        crc = crc >>> 1;
      }
    }
  }
  return crc ^ 0xFFFFFFFF;
}

/// Checks if point (x, y) in [0, 1] x [0, 1] is inside the bold "F" letterform.
/// Centered and scaled with comfortable margin for adaptive icon masks.
bool isInsideF(double nx, double ny) {
  // Stem: x in [0.35, 0.45], y in [0.28, 0.72]
  if (nx >= 0.35 && nx <= 0.45 && ny >= 0.28 && ny <= 0.72) return true;
  // Top bar: x in [0.35, 0.65], y in [0.28, 0.38]
  if (nx >= 0.35 && nx <= 0.65 && ny >= 0.28 && ny <= 0.38) return true;
  // Middle bar: x in [0.35, 0.58], y in [0.45, 0.55]
  if (nx >= 0.35 && nx <= 0.58 && ny >= 0.45 && ny <= 0.55) return true;
  return false;
}

Uint8List renderForeground(int size, {bool monochrome = false}) {
  final pixels = Uint8List(size * size * 4);
  int idx = 0;
  for (int y = 0; y < size; y++) {
    final ny = y / size;
    for (int x = 0; x < size; x++) {
      final nx = x / size;
      if (isInsideF(nx, ny)) {
        if (monochrome) {
          pixels[idx++] = 255;
          pixels[idx++] = 255;
          pixels[idx++] = 255;
          pixels[idx++] = 255;
        } else {
          pixels[idx++] = 229; // Netflix Red #E50914
          pixels[idx++] = 9;
          pixels[idx++] = 20;
          pixels[idx++] = 255;
        }
      } else {
        pixels[idx++] = 0;
        pixels[idx++] = 0;
        pixels[idx++] = 0;
        pixels[idx++] = 0; // Transparent
      }
    }
  }
  return createPng(size, size, pixels);
}

Uint8List renderBackground(int size) {
  final pixels = Uint8List(size * size * 4);
  int idx = 0;
  for (int i = 0; i < size * size; i++) {
    pixels[idx++] = 0; // Pure AMOLED Black #000000
    pixels[idx++] = 0;
    pixels[idx++] = 0;
    pixels[idx++] = 255;
  }
  return createPng(size, size, pixels);
}

Uint8List renderComposite(int size) {
  final pixels = Uint8List(size * size * 4);
  int idx = 0;
  for (int y = 0; y < size; y++) {
    final ny = y / size;
    for (int x = 0; x < size; x++) {
      final nx = x / size;
      if (isInsideF(nx, ny)) {
        pixels[idx++] = 229; // Red #E50914
        pixels[idx++] = 9;
        pixels[idx++] = 20;
        pixels[idx++] = 255;
      } else {
        pixels[idx++] = 0; // Pure AMOLED Black #000000
        pixels[idx++] = 0;
        pixels[idx++] = 0;
        pixels[idx++] = 255;
      }
    }
  }
  return createPng(size, size, pixels);
}

void main() {
  final map = {
    'mdpi': (48, 108),
    'hdpi': (72, 162),
    'xhdpi': (96, 216),
    'xxhdpi': (144, 324),
    'xxxhdpi': (192, 432),
  };

  for (final entry in map.entries) {
    final density = entry.key;
    final (iconSize, fgSize) = entry.value;
    final dir = 'android/app/src/main/res/mipmap-$density';
    
    File('$dir/ic_launcher.png').writeAsBytesSync(renderComposite(iconSize));
    File('$dir/ic_launcher_background.png').writeAsBytesSync(renderBackground(fgSize));
    File('$dir/ic_launcher_foreground.png').writeAsBytesSync(renderForeground(fgSize));
    File('$dir/ic_launcher_monochrome.png').writeAsBytesSync(renderForeground(fgSize, monochrome: true));
    print('Generated icons for $density');
  }

  // Also assets/images/ic_launcher_foreground.png
  File('assets/images/ic_launcher_foreground.png').writeAsBytesSync(renderForeground(432));
  print('Generated assets/images/ic_launcher_foreground.png');
}
