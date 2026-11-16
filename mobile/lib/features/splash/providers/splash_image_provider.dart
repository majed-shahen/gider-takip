import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The native splash image, decoded before runApp (see main.dart).
///
/// Image.asset decodes asynchronously, so the splash's first frame would be
/// empty green. A pre-decoded image can be drawn on the very first frame,
/// while the native splash is still covering the screen.
/// Null in tests: the splash then falls back to Image.asset.
final splashImageProvider = Provider<ui.Image?>((ref) => null);

const splashImageAsset = 'assets/splash/splash_android12.png';

Future<ui.Image> decodeSplashImage() async {
  final data = await rootBundle.load(splashImageAsset);
  return decodeImageFromList(data.buffer.asUint8List());
}
