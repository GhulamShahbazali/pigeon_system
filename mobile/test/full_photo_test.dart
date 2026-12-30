import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pigeon_system/features/posts/presentation/widgets/full_photo.dart';

void main() {
  for (final (name, w, h, expected) in [('portrait', 60, 80, 480.0), ('wide', 160, 90, 202.5), ('square', 50, 50, 360.0)]) {
    testWidgets('a $name photo is shown whole, not cut', (tester) async {
      final image = await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        Canvas(recorder).drawPaint(Paint());
        final png = await (await recorder.endRecording().toImage(w, h)).toByteData(format: ui.ImageByteFormat.png);
        return MemoryImage(png!.buffer.asUint8List());
      });
      await tester.pumpWidget(MaterialApp(
        home: SingleChildScrollView(
          child: Center(child: SizedBox(width: 360, child: FullPhoto(image: image!, name: name))),
        ),
      ));
      await tester.runAsync(() => precacheImage(image, tester.element(find.byType(FullPhoto))));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(Image)), Size(360, expected));
    });
  }
}
