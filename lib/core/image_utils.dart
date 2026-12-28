import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

const int maxProductThumbnailSide = 240;
const int maxProductThumbnailBytes = 40 * 1024;

String compressImageBytesToBase64(
  Uint8List rawBytes, {
  int maxSide = maxProductThumbnailSide,
  int initialQuality = 70,
  int maxBytes = maxProductThumbnailBytes,
}) {
  final decoded = img.decodeImage(rawBytes);
  if (decoded == null) {
    throw const FormatException('Format gambar tidak didukung.');
  }

  var working = img.bakeOrientation(decoded);
  working = _resizeWithin(working, maxSide);

  final qualities = <int>[initialQuality, 60, 50, 40, 30, 22];
  Uint8List encoded = Uint8List.fromList(
    img.encodeJpg(working, quality: initialQuality),
  );
  if (encoded.length <= maxBytes) {
    return base64Encode(encoded);
  }

  for (final quality in qualities.skip(1)) {
    encoded = Uint8List.fromList(img.encodeJpg(working, quality: quality));
    if (encoded.length <= maxBytes) {
      return base64Encode(encoded);
    }
  }

  for (final side in const <int>[192, 160, 128, 96]) {
    if (side >= maxSide) continue;
    final smaller = _resizeWithin(working, side);
    for (final quality in const <int>[55, 42, 30, 20]) {
      encoded = Uint8List.fromList(img.encodeJpg(smaller, quality: quality));
      if (encoded.length <= maxBytes) {
        return base64Encode(encoded);
      }
    }
  }

  return base64Encode(encoded);
}

Future<String> compressImageBytesToBase64InBackground(
  Uint8List rawBytes,
) async {
  return compute(_compressInIsolate, rawBytes);
}

String _compressInIsolate(Uint8List rawBytes) =>
    compressImageBytesToBase64(rawBytes);

img.Image _resizeWithin(img.Image image, int maxSide) {
  if (image.width <= maxSide && image.height <= maxSide) {
    return image;
  }
  if (image.width >= image.height) {
    return img.copyResize(image, width: maxSide);
  }
  return img.copyResize(image, height: maxSide);
}

Uint8List? tryDecodeBase64Image(String? base64String) {
  if (base64String == null) return null;
  final trimmed = base64String.trim();
  if (trimmed.isEmpty) return null;
  try {
    return base64Decode(trimmed);
  } on FormatException {
    return null;
  }
}
