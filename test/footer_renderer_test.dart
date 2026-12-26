import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_fragrantica/footer_renderer.dart';
import 'package:flutter_fragrantica/image_merger.dart';
import 'package:flutter_fragrantica/notes_catalog.dart';

class _DiskAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final bytes = await File(key).readAsBytes();
    return ByteData.sublistView(bytes);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('FooterStyle.cardRects centers 1..5 cards within 1080x544 canvas', () {
    expect(FooterStyle.cardRects(0), isEmpty);

    final one = FooterStyle.cardRects(1);
    expect(one, hasLength(1));
    expect(one.first.left, closeTo((MergeLayout.width - FooterStyle.cardWidth) / 2, 1e-6));

    final five = FooterStyle.cardRects(5);
    expect(five, hasLength(5));
    expect(five.first.left, closeTo(49.0, 1e-6));
    expect(five.last.right, closeTo(MergeLayout.width - 49.0, 1e-6));
    expect(five.first.top, FooterStyle.cardsTop);
    expect(five.first.bottom, lessThan(MergeLayout.footerHeight));

    // Lebih dari 5 dibatasi tetap 5 agar proporsi konsisten.
    expect(FooterStyle.cardRects(8), hasLength(FooterStyle.maxNotes));
  });

  test('renderFragranticaFooterPng outputs exact 1080x544 PNG', () async {
    final raw = File('assets/notes/notes.json').readAsStringSync();
    final catalog = NotesCatalog.fromJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );
    final grass = catalog.search('grass').first;
    final rain = catalog.search('rain notes').first;

    final png = await renderFragranticaFooterPng(
      caption: 'before smartphone take over most of your life',
      notes: [grass, rain],
      bundle: _DiskAssetBundle(),
    );

    // Valid PNG header
    expect(png.take(4).toList(), [0x89, 0x50, 0x4E, 0x47]);

    final codec = await ui.instantiateImageCodec(png);
    final frame = await codec.getNextFrame();
    expect(frame.image.width, MergeLayout.width.toInt());
    expect(frame.image.height, MergeLayout.footerHeight.toInt());
    frame.image.dispose();
    codec.dispose();
  });

  testWidgets('FragranticaFooterBox displays caption and notes', (tester) async {
    const sampleNote = NoteItem(
      id: 277,
      name: 'Grass',
      image: 'assets/notes/img/277.jpg',
      groupId: 5,
      groupName: 'Greens, Herbs And Fougeres',
    );
    NoteItem? removed;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 540,
            height: 272,
            child: FragranticaFooterBox(
              caption: 'nostalgia sore hari',
              notes: const [sampleNote],
              onRemoveNote: (n) => removed = n,
            ),
          ),
        ),
      ),
    );

    expect(find.text('nostalgia sore hari'), findsOneWidget);
    expect(find.text('Grass'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(FragranticaFooterBox),
        matching: find.byType(GestureDetector),
      ),
    );
    expect(removed, sampleNote);
  });
}
