import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:material_ui/material_ui.dart';

import 'image_merger.dart';
import 'notes_catalog.dart';

/// Spesifikasi visual box hijau Fragrantica (1080×544 px) berdasarkan
/// `assets/example/footer.png` dan `assets/example/rules.png`.
///
/// Dipakai bersama oleh live preview ([FragranticaFooterBox]) dan exporter PNG
/// ([paintFragranticaFooter]) agar preview dan hasil export identik.
class FooterStyle {
  const FooterStyle._();

  static const int maxNotes = 5;

  static const Color backgroundColor = Color(0xFFCFFACF);
  static const Color inputFillColor = Color(0xFFFFFFFF);
  static const Color inputBorderColor = Color(0xFFD0DFD5);
  static const Color cardBorderColor = Color(0xFFFFFFFF);
  static const Color textColor = Color(0xFF111111);
  static const Color placeholderColor = Color(0xFF8AA88C);

  static const Rect inputRect = Rect.fromLTWH(48, 42, 984, 100);
  static const double inputRadius = 10;
  static const double inputHorizontalPadding = 24;

  static const double cardsTop = 196;
  static const double cardWidth = 182;
  static const double cardHeight = 312;
  static const double cardGap = 18;
  static const double cardBorderWidth = 2.5;

  static const double noteImageSize = 116;
  static const double noteImageTop = 3;
  static const double noteLabelTop = 135;
  static const double noteLabelHorizontalPadding = 10;

  static const double closeDiameter = 40;
  static const double closeRightInset = 14;
  static const double closeBottomInset = 14;
  static const double closeGapBelowLabel = 22;

  /// Posisi tiap kartu note pada kanvas 1080×544 (rata tengah horizontal).
  static List<Rect> cardRects(int count) {
    if (count <= 0) return const [];
    final n = math.min(count, maxNotes);
    final totalW = n * cardWidth + (n - 1) * cardGap;
    final startX = (MergeLayout.width - totalW) / 2;
    return [
      for (var i = 0; i < n; i++)
        Rect.fromLTWH(
          startX + i * (cardWidth + cardGap),
          cardsTop,
          cardWidth,
          cardHeight,
        ),
    ];
  }
}

({double fontSize, int maxLines, double height}) _measureCaption(String text) {
  final maxWidth =
      FooterStyle.inputRect.width - FooterStyle.inputHorizontalPadding * 2;
  for (final size in const [40.0, 35.0, 30.0]) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: FooterStyle.textColor,
          fontSize: size,
          fontWeight: FontWeight.w400,
          height: 1.2,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: maxWidth);
    final fits = !painter.didExceedMaxLines;
    final h = painter.height;
    painter.dispose();
    if (fits) {
      return (fontSize: size, maxLines: 1, height: h);
    }
  }
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: const TextStyle(
        color: FooterStyle.textColor,
        fontSize: 28,
        fontWeight: FontWeight.w400,
        height: 1.18,
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 2,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth);
  final h = painter.height;
  painter.dispose();
  return (fontSize: 28, maxLines: 2, height: h);
}

({double fontSize, int maxLines, double height}) _measureNoteLabel(
  String name,
) {
  final maxWidth =
      FooterStyle.cardWidth - FooterStyle.noteLabelHorizontalPadding * 2;
  for (final size in const [30.0, 26.0]) {
    final painter = TextPainter(
      text: TextSpan(
        text: name,
        style: TextStyle(
          color: FooterStyle.textColor,
          fontSize: size,
          fontWeight: FontWeight.w400,
          height: 1.3,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 2,
    )..layout(maxWidth: maxWidth);
    final fits = !painter.didExceedMaxLines;
    final h = painter.height;
    painter.dispose();
    if (fits) {
      return (fontSize: size, maxLines: 2, height: h);
    }
  }
  final painter = TextPainter(
    text: TextSpan(
      text: name,
      style: const TextStyle(
        color: FooterStyle.textColor,
        fontSize: 22,
        fontWeight: FontWeight.w400,
        height: 1.22,
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
    maxLines: 3,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth);
  final h = painter.height;
  painter.dispose();
  return (fontSize: 22, maxLines: 3, height: h);
}

double _closeBadgeTop(double labelHeight) {
  final ideal =
      FooterStyle.noteLabelTop + labelHeight + FooterStyle.closeGapBelowLabel;
  final maxTop = FooterStyle.cardHeight -
      FooterStyle.closeBottomInset -
      FooterStyle.closeDiameter;
  return math.min(ideal, maxTop);
}

void _drawCloseBadge(Canvas canvas, Offset center, double radius) {
  final stroke = Paint()
    ..color = FooterStyle.textColor
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.5
    ..strokeCap = StrokeCap.round
    ..isAntiAlias = true;
  canvas.drawCircle(center, radius - 1.75, stroke);
  final arm = radius * 0.42;
  canvas.drawLine(
    Offset(center.dx - arm, center.dy - arm),
    Offset(center.dx + arm, center.dy + arm),
    stroke,
  );
  canvas.drawLine(
    Offset(center.dx + arm, center.dy - arm),
    Offset(center.dx - arm, center.dy + arm),
    stroke,
  );
}

void _drawImageCover(Canvas canvas, ui.Image image, Rect dest) {
  final iw = image.width.toDouble();
  final ih = image.height.toDouble();
  final scale = math.max(dest.width / iw, dest.height / ih);
  final srcW = dest.width / scale;
  final srcH = dest.height / scale;
  final src = Rect.fromLTWH((iw - srcW) / 2, (ih - srcH) / 2, srcW, srcH);
  canvas.drawImageRect(
    image,
    src,
    dest,
    Paint()
      ..filterQuality = FilterQuality.high
      ..isAntiAlias = true,
  );
}

/// Menggambar panel footer Fragrantica ke kanvas 1080×544 px.
void paintFragranticaFooter(
  Canvas canvas, {
  required String caption,
  required List<NoteItem> notes,
  required Map<int, ui.Image> noteImages,
}) {
  // 1. Latar hijau mint.
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, MergeLayout.width, MergeLayout.footerHeight),
    Paint()..color = FooterStyle.backgroundColor,
  );

  // 2. Kotak teks putih di atas.
  final inputRRect = RRect.fromRectAndRadius(
    FooterStyle.inputRect,
    const Radius.circular(FooterStyle.inputRadius),
  );
  canvas.drawRRect(inputRRect, Paint()..color = FooterStyle.inputFillColor);
  canvas.drawRRect(
    inputRRect,
    Paint()
      ..color = FooterStyle.inputBorderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2,
  );

  final trimmedCaption = caption.trim();
  if (trimmedCaption.isNotEmpty) {
    final metrics = _measureCaption(trimmedCaption);
    final maxWidth =
        FooterStyle.inputRect.width - FooterStyle.inputHorizontalPadding * 2;
    final captionPainter = TextPainter(
      text: TextSpan(
        text: trimmedCaption,
        style: TextStyle(
          color: FooterStyle.textColor,
          fontSize: metrics.fontSize,
          fontWeight: FontWeight.w400,
          height: metrics.maxLines == 1 ? 1.2 : 1.18,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: metrics.maxLines,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
    final dy = FooterStyle.inputRect.top +
        (FooterStyle.inputRect.height - captionPainter.height) / 2;
    captionPainter.paint(
      canvas,
      Offset(
        FooterStyle.inputRect.left + FooterStyle.inputHorizontalPadding,
        dy,
      ),
    );
    captionPainter.dispose();
  }

  // 3. Deretan kartu notes.
  final selected = notes.take(FooterStyle.maxNotes).toList();
  final rects = FooterStyle.cardRects(selected.length);
  final borderPaint = Paint()
    ..color = FooterStyle.cardBorderColor
    ..style = PaintingStyle.stroke
    ..strokeWidth = FooterStyle.cardBorderWidth;

  for (var i = 0; i < selected.length; i++) {
    final note = selected[i];
    final rect = rects[i];

    // Border putih kartu.
    canvas.drawRect(rect.deflate(FooterStyle.cardBorderWidth / 2), borderPaint);

    // Gambar note di tengah atas kartu.
    final img = noteImages[note.id];
    if (img != null) {
      final imgRect = Rect.fromLTWH(
        rect.left + (rect.width - FooterStyle.noteImageSize) / 2,
        rect.top + FooterStyle.noteImageTop,
        FooterStyle.noteImageSize,
        FooterStyle.noteImageSize,
      );
      _drawImageCover(canvas, img, imgRect);
    }

    // Label nama note.
    final labelMetrics = _measureNoteLabel(note.name);
    final labelMaxWidth =
        rect.width - FooterStyle.noteLabelHorizontalPadding * 2;
    final labelPainter = TextPainter(
      text: TextSpan(
        text: note.name,
        style: TextStyle(
          color: FooterStyle.textColor,
          fontSize: labelMetrics.fontSize,
          fontWeight: FontWeight.w400,
          height: labelMetrics.maxLines == 3 ? 1.22 : 1.3,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: labelMetrics.maxLines,
      ellipsis: '…',
    )..layout(minWidth: labelMaxWidth, maxWidth: labelMaxWidth);
    labelPainter.paint(
      canvas,
      Offset(
        rect.left + FooterStyle.noteLabelHorizontalPadding,
        rect.top + FooterStyle.noteLabelTop,
      ),
    );
    final labelHeight = labelPainter.height;
    labelPainter.dispose();

    // Ikon lingkaran (×) khas Fragrantica.
    final radius = FooterStyle.closeDiameter / 2;
    final closeCenter = Offset(
      rect.right - FooterStyle.closeRightInset - radius,
      rect.top + _closeBadgeTop(labelHeight) + radius,
    );
    _drawCloseBadge(canvas, closeCenter, radius);
  }
}

/// Merender panel footer Fragrantica menjadi PNG resolusi HD (1080×544 px).
Future<Uint8List> renderFragranticaFooterPng({
  required String caption,
  required List<NoteItem> notes,
  AssetBundle? bundle,
}) async {
  final assetBundle = bundle ?? rootBundle;
  final selected = notes.take(FooterStyle.maxNotes).toList();
  final images = <int, ui.Image>{};
  try {
    for (final note in selected) {
      if (images.containsKey(note.id)) continue;
      final data = await assetBundle.load(note.image);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        final frame = await codec.getNextFrame();
        images[note.id] = frame.image;
      } finally {
        codec.dispose();
      }
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      const Rect.fromLTWH(0, 0, MergeLayout.width, MergeLayout.footerHeight),
    );
    paintFragranticaFooter(
      canvas,
      caption: caption,
      notes: selected,
      noteImages: images,
    );

    final picture = recorder.endRecording();
    final rendered = await picture.toImage(
      MergeLayout.width.toInt(),
      MergeLayout.footerHeight.toInt(),
    );
    try {
      final byteData =
          await rendered.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('Gagal merender footer PNG');
      }
      return byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
    } finally {
      picture.dispose();
      rendered.dispose();
    }
  } finally {
    for (final img in images.values) {
      img.dispose();
    }
  }
}

/// Widget live-preview box hijau Fragrantica yang diskalakan proporsional dari
/// kanvas 1080×544 px agar tampilan preview persis dengan hasil export PNG.
class FragranticaFooterBox extends StatelessWidget {
  const FragranticaFooterBox({
    super.key,
    required this.caption,
    required this.notes,
    this.onRemoveNote,
    this.showPlaceholders = true,
  });

  final String caption;
  final List<NoteItem> notes;
  final ValueChanged<NoteItem>? onRemoveNote;
  final bool showPlaceholders;

  @override
  Widget build(BuildContext context) {
    final selected = notes.take(FooterStyle.maxNotes).toList();
    final rects = FooterStyle.cardRects(selected.length);
    final trimmedCaption = caption.trim();
    final captionMetrics =
        trimmedCaption.isNotEmpty ? _measureCaption(trimmedCaption) : null;

    return FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: MergeLayout.width,
        height: MergeLayout.footerHeight,
        child: ColoredBox(
          color: FooterStyle.backgroundColor,
          child: Stack(
            children: [
              // Kotak teks putih di atas.
              Positioned.fromRect(
                rect: FooterStyle.inputRect,
                child: Container(
                  decoration: BoxDecoration(
                    color: FooterStyle.inputFillColor,
                    borderRadius:
                        BorderRadius.circular(FooterStyle.inputRadius),
                    border: Border.all(
                      color: FooterStyle.inputBorderColor,
                      width: 2,
                    ),
                  ),
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(
                    horizontal: FooterStyle.inputHorizontalPadding,
                  ),
                  child: trimmedCaption.isNotEmpty
                      ? Text(
                          trimmedCaption,
                          maxLines: captionMetrics!.maxLines,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: FooterStyle.textColor,
                            fontSize: captionMetrics.fontSize,
                            fontWeight: FontWeight.w400,
                            height: captionMetrics.maxLines == 1 ? 1.2 : 1.18,
                          ),
                        )
                      : showPlaceholders
                          ? const Text(
                              'Tulis teks kotak putih…',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: FooterStyle.placeholderColor,
                                fontSize: 36,
                                fontWeight: FontWeight.w400,
                              ),
                            )
                          : const SizedBox.shrink(),
                ),
              ),

              // Kartu notes atau petunjuk jika belum ada note dipilih.
              if (selected.isEmpty && showPlaceholders)
                const Positioned(
                  left: 48,
                  right: 48,
                  top: FooterStyle.cardsTop,
                  height: FooterStyle.cardHeight,
                  child: Center(
                    child: Text(
                      'Cari & pilih hingga 5 notes untuk mengisi box hijau',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: FooterStyle.placeholderColor,
                        fontSize: 32,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                )
              else
                for (var i = 0; i < selected.length; i++)
                  Positioned.fromRect(
                    rect: rects[i],
                    child: _FragranticaNoteCard(
                      note: selected[i],
                      onRemove: onRemoveNote == null
                          ? null
                          : () => onRemoveNote!(selected[i]),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FragranticaNoteCard extends StatelessWidget {
  const _FragranticaNoteCard({
    required this.note,
    this.onRemove,
  });

  final NoteItem note;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final labelMetrics = _measureNoteLabel(note.name);
    final badgeTop = _closeBadgeTop(labelMetrics.height);

    final badge = CustomPaint(
      size: const Size.square(FooterStyle.closeDiameter),
      painter: const _CloseBadgePainter(),
    );

    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(
                  color: FooterStyle.cardBorderColor,
                  width: FooterStyle.cardBorderWidth,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: FooterStyle.noteImageTop,
          left: (FooterStyle.cardWidth - FooterStyle.noteImageSize) / 2,
          width: FooterStyle.noteImageSize,
          height: FooterStyle.noteImageSize,
          child: Image.asset(
            note.image,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
          ),
        ),
        Positioned(
          top: FooterStyle.noteLabelTop,
          left: FooterStyle.noteLabelHorizontalPadding,
          right: FooterStyle.noteLabelHorizontalPadding,
          child: Text(
            note.name,
            textAlign: TextAlign.center,
            maxLines: labelMetrics.maxLines,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: FooterStyle.textColor,
              fontSize: labelMetrics.fontSize,
              fontWeight: FontWeight.w400,
              height: labelMetrics.maxLines == 3 ? 1.22 : 1.3,
            ),
          ),
        ),
        Positioned(
          top: badgeTop,
          right: FooterStyle.closeRightInset,
          width: FooterStyle.closeDiameter,
          height: FooterStyle.closeDiameter,
          child: onRemove == null
              ? badge
              : MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onRemove,
                    child: badge,
                  ),
                ),
        ),
      ],
    );
  }
}

class _CloseBadgePainter extends CustomPainter {
  const _CloseBadgePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2;
    _drawCloseBadge(canvas, Offset(size.width / 2, size.height / 2), radius);
  }

  @override
  bool shouldRepaint(_CloseBadgePainter oldDelegate) => false;
}
