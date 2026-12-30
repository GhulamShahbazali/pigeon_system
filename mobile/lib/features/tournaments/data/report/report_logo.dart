import 'dart:ui' as ui;
import 'package:flutter/services.dart';

/// The app's logo, small enough for a file that is sent around.
Future<ui.Image> reportLogo() async {
  final data = await rootBundle.load('assets/icons/app_icon.png');
  final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(), targetWidth: 192);
  return (await codec.getNextFrame()).image;
}

/// [image] as a PNG file; [image] cannot be used afterwards.
Future<Uint8List> toPng(ui.Image image) async {
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}
