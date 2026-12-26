import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_fragrantica/footer_renderer.dart';
import 'package:flutter_fragrantica/image_merger.dart';
import 'package:flutter_fragrantica/main.dart';
import 'package:flutter_fragrantica/notes_catalog.dart';

void main() {
  testWidgets('shows upload header, notes footer search, and live green box',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.runAsync(() => NotesCatalog.load());

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Header'), findsOneWidget);
    expect(find.text('Footer'), findsOneWidget);
    expect(find.text('Tempel'), findsOneWidget);
    expect(find.text('Preview'), findsOneWidget);
    expect(find.text('Export PNG HD'), findsOneWidget);
    expect(find.text('0/5 notes dipilih'), findsOneWidget);

    // Search note "Grass" dan pilih.
    final searchField = find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          (w.decoration?.hintText?.contains('Cari') ?? false),
    );
    await tester.enterText(searchField, 'Grass');
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(GridView),
        matching: find.text('Grass'),
      ).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('1/5 notes dipilih'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(FragranticaFooterBox).first,
        matching: find.text('Grass'),
      ),
      findsOneWidget,
    );
  });

  test('HeaderTransform pans and zooms within cover bounds', () {
    // Wide 16:9 image (1920x1080): overflows horizontally at zoom 1.0
    final initial = HeaderTransform.initial(1920, 1080);
    expect(initial.zoom, 1.0);
    expect(initial.dy, 0.0);
    expect(initial.dx, lessThan(0.0));

    final pannedRight = initial.translated(500, 0, 1920, 1080);
    expect(pannedRight.dx, 0.0);

    final pannedLeft = initial.translated(-1000, 0, 1920, 1080);
    final drawW = initial.drawSize(1920, 1080).width;
    expect(pannedLeft.dx, closeTo(MergeLayout.width - drawW, 1e-6));

    // Zoom in around center, then pan vertically, then zoom back out to minZoom
    final zoomedIn = initial.zoomedAt(
      2.0,
      const Offset(MergeLayout.width / 2, MergeLayout.headerHeight / 2),
      1920,
      1080,
    );
    expect(zoomedIn.zoom, 2.0);

    final pannedUp = zoomedIn.translated(0, -100, 1920, 1080);
    expect(pannedUp.dy, lessThan(0.0));

    final zoomedOut = pannedUp.zoomedAt(
      0.5,
      const Offset(MergeLayout.width / 2, MergeLayout.headerHeight / 2),
      1920,
      1080,
    );
    expect(zoomedOut.zoom, HeaderTransform.minZoom);
    expect(zoomedOut.dy, 0.0);
  });
}
