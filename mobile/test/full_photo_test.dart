import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pigeon_system/features/posts/presentation/widgets/full_photo.dart';

void main() {
  for (final (name, w, h, expected) in [
    ('wide', 160, 90, 202.5),
    ('square', 50, 50, 360.0),
    ('tall', 90, 200, 440.0), // half of the screen, not 800
  ]) {
    testWidgets('a $name photo is whole, and at most half the screen high', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 880);
      addTearDown(tester.view.reset);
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
      expect(tester.getSize(find.byType(FullPhoto)), Size(360, expected));
      final photo = tester.widget<Image>(find.byType(Image).last);
      expect(photo.fit, BoxFit.contain);
    });
  }
}
