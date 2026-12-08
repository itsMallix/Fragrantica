import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Aturan layout (diambil dari assets/example/result.png & rules.png).
///
/// Semua hasil punya ukuran & proporsi yang SAMA, jadi header tidak akan
/// terlalu ke bawah dan footer tidak akan terlalu ke atas:
///  - kanvas  : 1080 x 1248 px
///  - header  : 1080 x 704 px  (bagian atas)
///  - footer  : 1080 x 544 px  (bagian bawah)
///
/// Gambar apa pun di-"cover" ke slotnya (diskalakan sampai menutup penuh lalu
/// dipotong), rata tengah horizontal dan rata atas vertikal — sama persis
/// dengan contoh result.png.
class MergeLayout {
  const MergeLayout._();

  static const double width = 1080;
  static const double headerHeight = 704;
  static const double footerHeight = 544;
  static const double height = headerHeight + footerHeight;

  static const double headerAspect = width / headerHeight;
  static const double footerAspect = width / footerHeight;
  static const double canvasAspect = width / height;
}

class PixelSize {
  const PixelSize(this.width, this.height);
  final int width;
  final int height;
}

/// Transformasi pan & zoom untuk slot header (dalam koordinat kanvas 1080×704).
class HeaderTransform {
  const HeaderTransform({
    this.zoom = 1.0,
    this.dx = 0.0,
    this.dy = 0.0,
  });

  static const double minZoom = 1.0;
  static const double maxZoom = 6.0;

  final double zoom;
  final double dx;
  final double dy;

  static double baseScale(int imageWidth, int imageHeight) {
    return math.max(
      MergeLayout.width / imageWidth,
      MergeLayout.headerHeight / imageHeight,
    );
  }

  /// Posisi awal: cover rata tengah horizontal, rata atas vertikal.
  factory HeaderTransform.initial(int imageWidth, int imageHeight) {
    final scale = baseScale(imageWidth, imageHeight);
    final drawW = imageWidth * scale;
    return HeaderTransform(
      zoom: 1.0,
      dx: (MergeLayout.width - drawW) / 2,
      dy: 0.0,
    );
  }

  /// Ukuran gambar saat digambar ke slot header (1080×704).
  ui.Size drawSize(int imageWidth, int imageHeight) {
    final scale = baseScale(imageWidth, imageHeight) * zoom;
    return ui.Size(imageWidth * scale, imageHeight * scale);
  }

  /// Membatasi [zoom], [dx], dan [dy] agar gambar selalu menutup penuh slot.
  HeaderTransform clamped(int imageWidth, int imageHeight) {
    final z = zoom.clamp(minZoom, maxZoom);
    final scale = baseScale(imageWidth, imageHeight) * z;
    final drawW = imageWidth * scale;
    final drawH = imageHeight * scale;
    final minDx = math.min(0.0, MergeLayout.width - drawW);
    final minDy = math.min(0.0, MergeLayout.headerHeight - drawH);
    return HeaderTransform(
      zoom: z,
      dx: dx.clamp(minDx, 0.0),
      dy: dy.clamp(minDy, 0.0),
    );
  }

  /// Menggeser gambar berdasarkan delta dalam koordinat slot (1080×704).
  HeaderTransform translated(
    double deltaSlotX,
    double deltaSlotY,
    int imageWidth,
    int imageHeight,
  ) {
    return HeaderTransform(
      zoom: zoom,
      dx: dx + deltaSlotX,
      dy: dy + deltaSlotY,
    ).clamped(imageWidth, imageHeight);
  }

  /// Melakukan zoom ke [targetZoom] berpusat di [focalSlot] (koordinat slot).
  HeaderTransform zoomedAt(
    double targetZoom,
    ui.Offset focalSlot,
    int imageWidth,
    int imageHeight,
  ) {
    final nextZoom = targetZoom.clamp(minZoom, maxZoom);
    final ratio = nextZoom / zoom;
    final nextDx = focalSlot.dx - (focalSlot.dx - dx) * ratio;
    final nextDy = focalSlot.dy - (focalSlot.dy - dy) * ratio;
    return HeaderTransform(
      zoom: nextZoom,
      dx: nextDx,
      dy: nextDy,
    ).clamped(imageWidth, imageHeight);
  }

  @override
  bool operator ==(Object other) =>
      other is HeaderTransform &&
      other.zoom == zoom &&
      other.dx == dx &&
      other.dy == dy;

  @override
  int get hashCode => Object.hash(zoom, dx, dy);
}

Future<ui.Image> _decode(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  try {
    final frame = await codec.getNextFrame();
    return frame.image;
  } finally {
    codec.dispose();
  }
}

/// Membaca ukuran gambar (untuk peringatan resolusi rendah).
Future<PixelSize> readImageSize(Uint8List bytes) async {
  final image = await _decode(bytes);
  final info = PixelSize(image.width, image.height);
  image.dispose();
  return info;
}

void _paintCover(ui.Canvas canvas, ui.Image image, ui.Rect dest) {
  final iw = image.width.toDouble();
  final ih = image.height.toDouble();
  final scale = math.max(dest.width / iw, dest.height / ih);
  final srcW = dest.width / scale;
  final srcH = dest.height / scale;
  final src = ui.Rect.fromLTWH((iw - srcW) / 2, 0, srcW, srcH);
  final paint = ui.Paint()
    ..filterQuality = ui.FilterQuality.high
    ..isAntiAlias = true;
  canvas.drawImageRect(image, src, dest, paint);
}

/// Menggabungkan header (atas) dan footer (bawah) menjadi satu PNG 1080x1248.
Future<Uint8List> mergeImages({
  required Uint8List header,
  required Uint8List footer,
  HeaderTransform? headerTransform,
}) async {
  final headerImage = await _decode(header);
  final footerImage = await _decode(footer);

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(
    recorder,
    const ui.Rect.fromLTWH(0, 0, MergeLayout.width, MergeLayout.height),
  );
  canvas.drawRect(
    const ui.Rect.fromLTWH(0, 0, MergeLayout.width, MergeLayout.height),
    ui.Paint()..color = const ui.Color(0xFFFFFFFF),
  );
  const headerDest =
      ui.Rect.fromLTWH(0, 0, MergeLayout.width, MergeLayout.headerHeight);
  final transform = (headerTransform ??
          HeaderTransform.initial(headerImage.width, headerImage.height))
      .clamped(headerImage.width, headerImage.height);
  final headerDrawSize =
      transform.drawSize(headerImage.width, headerImage.height);
  canvas.save();
  canvas.clipRect(headerDest);
  canvas.drawImageRect(
    headerImage,
    ui.Rect.fromLTWH(
      0,
      0,
      headerImage.width.toDouble(),
      headerImage.height.toDouble(),
    ),
    ui.Rect.fromLTWH(
      transform.dx,
      transform.dy,
      headerDrawSize.width,
      headerDrawSize.height,
    ),
    ui.Paint()
      ..filterQuality = ui.FilterQuality.high
      ..isAntiAlias = true,
  );
  canvas.restore();
  _paintCover(
    canvas,
    footerImage,
    const ui.Rect.fromLTWH(
      0,
      MergeLayout.headerHeight,
      MergeLayout.width,
      MergeLayout.footerHeight,
    ),
  );

  final picture = recorder.endRecording();
  final merged = await picture.toImage(
    MergeLayout.width.toInt(),
    MergeLayout.height.toInt(),
  );
  final data = await merged.toByteData(format: ui.ImageByteFormat.png);

  headerImage.dispose();
  footerImage.dispose();
  picture.dispose();
  merged.dispose();

  if (data == null) {
    throw StateError('Gagal meng-encode PNG');
  }
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}
