import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'footer_renderer.dart';
import 'image_link_loader.dart';
import 'image_merger.dart';
import 'image_saver.dart';
import 'notes_catalog.dart';
import 'notes_footer_card.dart';

/// Palet brand (sama dengan ikon aplikasi).
class Brand {
  const Brand._();

  static const green = Color(0xFF063D2F);
  static const greenSoft = Color(0xFF0E5240);
  static const orange = Color(0xFFEF8124);
  static const cream = Color(0xFFF0DFCA);
  static const paper = Color(0xFFF7F1E7); // latar halaman
  static const card = Color(0xFFFFFCF7); // permukaan kartu
  static const ink = Color(0xFF181818);
}

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: Brand.green,
      brightness: Brightness.light,
    ).copyWith(
      primary: Brand.green,
      onPrimary: const Color(0xFFFFF8EE),
      primaryContainer: Brand.cream,
      onPrimaryContainer: Brand.green,
      secondary: Brand.orange,
      onSecondary: Brand.ink,
      secondaryContainer: const Color(0xFFFFE2C8),
      onSecondaryContainer: const Color(0xFF5A2D00),
      surface: Brand.paper,
      onSurface: Brand.ink,
      onSurfaceVariant: const Color(0xFF5B635E),
      surfaceContainerLowest: Brand.card,
      surfaceContainerLow: Brand.card,
      surfaceContainer: const Color(0xFFF1E9DC),
      surfaceContainerHigh: const Color(0xFFEBE2D3),
      surfaceContainerHighest: const Color(0xFFE5DBCA),
      outlineVariant: const Color(0xFFE2D6C3),
    );

    return MaterialApp(
      title: 'Fragrantica Merge',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.light,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: Brand.paper,
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Brand.ink,
          contentTextStyle: const TextStyle(color: Colors.white),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(foregroundColor: Brand.green),
        ),
      ),
      home: const MergePage(),
    );
  }
}

class _Picked {
  const _Picked(this.bytes, this.name, this.width, this.height);
  final Uint8List bytes;
  final String name;
  final int width;
  final int height;
}

class MergePage extends StatefulWidget {
  const MergePage({super.key});

  @override
  State<MergePage> createState() => _MergePageState();
}

class _MergePageState extends State<MergePage> {
  _Picked? _header;
  _Picked? _footer;
  HeaderTransform _headerTransform = const HeaderTransform();
  bool _headerInteracting = false;
  bool _exporting = false;
  final TextEditingController _headerLinkController = TextEditingController();
  bool _loadingHeaderLink = false;
  int _headerLoadGeneration = 0;

  FooterMode _footerMode = FooterMode.notes;
  final TextEditingController _captionController = TextEditingController();
  NotesCatalog? _catalog;
  String? _catalogError;
  final List<NoteItem> _selectedNotes = [];

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  @override
  void dispose() {
    _headerLinkController.dispose();
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _loadCatalog() async {
    setState(() => _catalogError = null);
    try {
      final catalog = await NotesCatalog.load();
      if (!mounted) return;
      setState(() => _catalog = catalog);
    } catch (e) {
      if (!mounted) return;
      setState(() => _catalogError = 'Gagal memuat katalog notes: $e');
    }
  }

  void _toggleNote(NoteItem note) {
    final index = _selectedNotes.indexWhere((n) => n.id == note.id);
    if (index != -1) {
      setState(() => _selectedNotes.removeAt(index));
      return;
    }
    if (_selectedNotes.length >= FooterStyle.maxNotes) {
      _toast(
        'Maksimal ${FooterStyle.maxNotes} notes agar proporsi tetap rapi',
      );
      return;
    }
    setState(() => _selectedNotes.add(note));
  }

  void _clearNotes() {
    setState(() => _selectedNotes.clear());
  }

  Future<void> _pick({required bool isHeader}) async {
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'Gambar',
            extensions: ['jpg', 'jpeg', 'png', 'webp'],
            mimeTypes: ['image/*'],
            uniformTypeIdentifiers: ['public.image'],
          ),
        ],
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final size = await readImageSize(bytes);
      final picked = _Picked(bytes, file.name, size.width, size.height);
      if (!mounted) return;
      setState(() {
        if (isHeader) {
          _headerLoadGeneration++;
          _loadingHeaderLink = false;
          _header = picked;
          _headerTransform =
              HeaderTransform.initial(picked.width, picked.height);
        } else {
          _footer = picked;
        }
      });
    } catch (e) {
      _toast('Gagal membuka gambar: $e');
    }
  }

  Future<void> _loadHeaderFromLink([String? overrideUrl]) async {
    if (_loadingHeaderLink) return;
    final raw = (overrideUrl ?? _headerLinkController.text).trim();
    if (raw.isEmpty) {
      _toast('Tempel link Pinterest atau URL gambar terlebih dahulu');
      return;
    }

    final generation = ++_headerLoadGeneration;
    setState(() => _loadingHeaderLink = true);
    try {
      final loaded = await loadImageFromLink(raw);
      final size = await readImageSize(loaded.bytes);
      if (!mounted || generation != _headerLoadGeneration) return;
      final picked = _Picked(
        loaded.bytes,
        loaded.name,
        size.width,
        size.height,
      );
      setState(() {
        _header = picked;
        _headerTransform =
            HeaderTransform.initial(picked.width, picked.height);
        _loadingHeaderLink = false;
      });
      _headerLinkController.clear();
      FocusManager.instance.primaryFocus?.unfocus();
      _toast('Gambar header berhasil diambil');
    } on ImageLinkException catch (e) {
      if (!mounted || generation != _headerLoadGeneration) return;
      setState(() => _loadingHeaderLink = false);
      _toast(e.message);
    } catch (_) {
      if (!mounted || generation != _headerLoadGeneration) return;
      setState(() => _loadingHeaderLink = false);
      _toast('File dari link bukan gambar yang didukung');
    }
  }

  Future<void> _pasteHeaderLink() async {
    if (_loadingHeaderLink) return;
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (!mounted) return;
      final text = data?.text?.trim() ?? '';
      final uri = extractUrlFromText(text);
      if (uri == null) {
        _toast('Clipboard kosong atau tidak berisi link URL');
        return;
      }
      _headerLinkController.text = uri.toString();
      await _loadHeaderFromLink(uri.toString());
    } catch (e) {
      _toast('Gagal membaca clipboard: $e');
    }
  }

  void _clear({required bool isHeader}) {
    setState(() {
      if (isHeader) {
        _headerLoadGeneration++;
        _loadingHeaderLink = false;
        _header = null;
        _headerTransform = const HeaderTransform();
        _headerInteracting = false;
      } else {
        _footer = null;
      }
    });
  }

  Future<void> _export() async {
    final header = _header;
    if (header == null || _exporting) return;

    final Uint8List footerBytes;
    if (_footerMode == FooterMode.notes) {
      if (_selectedNotes.isEmpty && _captionController.text.trim().isEmpty) {
        return;
      }
      setState(() => _exporting = true);
      try {
        footerBytes = await renderFragranticaFooterPng(
          caption: _captionController.text,
          notes: _selectedNotes,
        );
      } catch (e) {
        if (mounted) setState(() => _exporting = false);
        _toast('Gagal merender footer: $e');
        return;
      }
    } else {
      final footer = _footer;
      if (footer == null) return;
      setState(() => _exporting = true);
      footerBytes = footer.bytes;
    }

    try {
      final merged = await mergeImages(
        header: header.bytes,
        footer: footerBytes,
        headerTransform: _headerTransform,
      );
      final name = 'fragrantica_${DateTime.now().millisecondsSinceEpoch}.png';
      final message = await savePng(merged, name);
      if (message != null) _toast(message);
    } catch (e) {
      _toast('Gagal export: $e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final inputs = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _UploadCard(
          step: 1,
          title: 'Header',
          subtitle: 'Foto utama, bagian atas',
          icon: Icons.add_photo_alternate_rounded,
          aspect: MergeLayout.headerAspect,
          picked: _header,
          onPick: () => _pick(isHeader: true),
          onClear: () => _clear(isHeader: true),
          extraBottom: _HeaderLinkBar(
            controller: _headerLinkController,
            loading: _loadingHeaderLink,
            onPaste: _pasteHeaderLink,
            onSubmit: _loadHeaderFromLink,
          ),
        ),
        const SizedBox(height: 16),
        NotesFooterCard(
          stepBadge: const _StepBadge(2),
          mode: _footerMode,
          onModeChanged: (mode) => setState(() => _footerMode = mode),
          captionController: _captionController,
          catalog: _catalog,
          catalogError: _catalogError,
          onRetryCatalog: _loadCatalog,
          selectedNotes: _selectedNotes,
          onToggleNote: _toggleNote,
          onClearNotes: _clearNotes,
          imageModeBuilder: (_) => _FooterImageUploadBody(
            picked: _footer,
            onPick: () => _pick(isHeader: false),
            onClear: () => _clear(isHeader: false),
          ),
        ),
      ],
    );

    final preview = _PreviewCard(
      header: _header,
      footer: _footer,
      footerMode: _footerMode,
      captionController: _captionController,
      selectedNotes: _selectedNotes,
      onRemoveNote: _toggleNote,
      headerTransform: _headerTransform,
      onHeaderTransformChanged: (t) => setState(() => _headerTransform = t),
      onHeaderInteractingChanged: (v) {
        if (_headerInteracting != v) {
          setState(() => _headerInteracting = v);
        }
      },
      exporting: _exporting,
      onExport: _export,
    );

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          physics: _headerInteracting
              ? const NeverScrollableScrollPhysics()
              : null,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _Header(),
                    const SizedBox(height: 20),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxWidth >= 820) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: inputs),
                              const SizedBox(width: 16),
                              Expanded(child: preview),
                            ],
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            inputs,
                            const SizedBox(height: 16),
                            preview,
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Image.asset(
            'assets/icon/icon_foreground.png',
            filterQuality: FilterQuality.medium,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Fragrantica Merge',
                style: text.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: Brand.green,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Gabung header + footer jadi satu gambar',
                style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StepBadge extends StatelessWidget {
  const _StepBadge(this.step);
  final int step;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Brand.green,
        shape: BoxShape.circle,
      ),
      child: Text(
        '$step',
        style: const TextStyle(
          color: Brand.orange,
          fontWeight: FontWeight.w800,
          fontSize: 15,
        ),
      ),
    );
  }
}

class _UploadCard extends StatelessWidget {
  const _UploadCard({
    required this.step,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.aspect,
    required this.picked,
    required this.onPick,
    required this.onClear,
    this.extraBottom,
  });

  final int step;
  final String title;
  final String subtitle;
  final IconData icon;
  final double aspect;
  final _Picked? picked;
  final VoidCallback onPick;
  final VoidCallback onClear;
  final Widget? extraBottom;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final picked = this.picked;
    final lowRes = picked != null && picked.width < MergeLayout.width;

    return Container(
      decoration: BoxDecoration(
        color: Brand.card,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: scheme.outlineVariant),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 0, 12),
            child: Row(
              children: [
                _StepBadge(step),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: text.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        subtitle,
                        style: text.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                if (picked != null) ...[
                  IconButton.filledTonal(
                    tooltip: 'Ganti',
                    onPressed: onPick,
                    style: IconButton.styleFrom(
                      backgroundColor: scheme.primaryContainer,
                      foregroundColor: Brand.green,
                    ),
                    icon: const Icon(Icons.swap_horiz_rounded),
                  ),
                  IconButton(
                    tooltip: 'Hapus',
                    onPressed: onClear,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ],
            ),
          ),
          // Slot rasio tetap = slot di hasil akhir. Thumbnail di-crop persis
          // seperti saat digabung (cover, rata atas).
          AspectRatio(
            aspectRatio: aspect,
            child: picked == null
                ? _DropZone(title: title, icon: icon, onTap: onPick)
                : ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.memory(
                      picked.bytes,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
          ),
          if (picked != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 12, 6, 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${picked.name}  ·  ${picked.width}×${picked.height}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                  if (lowRes) ...[
                    const SizedBox(width: 8),
                    Tooltip(
                      message:
                          'Lebar < ${MergeLayout.width.toInt()}px, akan di-upscale (agak buram)',
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 14,
                              color: scheme.onSecondaryContainer,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Resolusi kecil',
                              style: text.labelSmall?.copyWith(
                                color: scheme.onSecondaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          if (extraBottom != null) ...[
            const SizedBox(height: 12),
            extraBottom!,
          ],
        ],
      ),
    );
  }
}

class _HeaderLinkBar extends StatelessWidget {
  const _HeaderLinkBar({
    required this.controller,
    required this.loading,
    required this.onPaste,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final bool loading;
  final VoidCallback onPaste;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final hasText = value.text.trim().isNotEmpty;

        return Container(
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: scheme.outlineVariant),
          ),
          padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
          child: Row(
            children: [
              const Icon(
                Icons.link_rounded,
                size: 20,
                color: Brand.green,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: controller,
                  enabled: !loading,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.go,
                  maxLines: 1,
                  onSubmitted: (_) => onSubmit(),
                  style: text.bodyMedium?.copyWith(color: Brand.ink),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                    hintText: 'Link Pinterest / URL gambar',
                    hintStyle: text.bodyMedium
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
              ),
              if (hasText && !loading)
                IconButton(
                  tooltip: 'Bersihkan',
                  onPressed: controller.clear,
                  visualDensity: VisualDensity.compact,
                  iconSize: 18,
                  icon: const Icon(Icons.close_rounded),
                ),
              const SizedBox(width: 4),
              FilledButton.icon(
                onPressed: loading ? null : (hasText ? onSubmit : onPaste),
                style: FilledButton.styleFrom(
                  backgroundColor: Brand.green,
                  foregroundColor: Brand.cream,
                  disabledBackgroundColor: Brand.green.withValues(alpha: 0.7),
                  disabledForegroundColor: Brand.cream,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  minimumSize: const Size(0, 40),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: loading
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Brand.orange,
                        ),
                      )
                    : Icon(
                        hasText
                            ? Icons.arrow_forward_rounded
                            : Icons.content_paste_rounded,
                        size: 18,
                        color: Brand.orange,
                      ),
                label: Text(
                  loading ? 'Memuat' : (hasText ? 'Ambil' : 'Tempel'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DropZone extends StatelessWidget {
  const _DropZone({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return CustomPaint(
      foregroundPainter: _DashedBorderPainter(
        color: Brand.orange.withValues(alpha: 0.8),
        radius: 20,
      ),
      child: Material(
        color: scheme.secondaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        color: Brand.green,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, color: Brand.orange, size: 28),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Upload gambar $title',
                      style: text.titleSmall?.copyWith(
                        color: Brand.green,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'JPG · PNG · WEBP',
                      style: text.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(radius),
        ).deflate(1),
      );
    const dash = 9.0;
    const gap = 7.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(
          metric.extractPath(distance, distance + dash),
          paint,
        );
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) =>
      old.color != color || old.radius != radius;
}

class _FooterImageUploadBody extends StatelessWidget {
  const _FooterImageUploadBody({
    required this.picked,
    required this.onPick,
    required this.onClear,
  });

  final _Picked? picked;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final picked = this.picked;
    final lowRes = picked != null && picked.width < MergeLayout.width;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: MergeLayout.footerAspect,
          child: picked == null
              ? _DropZone(
                  title: 'Footer',
                  icon: Icons.add_photo_alternate_rounded,
                  onTap: onPick,
                )
              : ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Image.memory(
                    picked.bytes,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
        ),
        if (picked != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 12, 0, 2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${picked.name}  ·  ${picked.width}×${picked.height}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
                if (lowRes) ...[
                  const SizedBox(width: 8),
                  Tooltip(
                    message:
                        'Lebar < ${MergeLayout.width.toInt()}px, akan di-upscale (agak buram)',
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 14,
                            color: scheme.onSecondaryContainer,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Resolusi kecil',
                            style: text.labelSmall?.copyWith(
                              color: scheme.onSecondaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 4),
                IconButton.filledTonal(
                  tooltip: 'Ganti',
                  onPressed: onPick,
                  style: IconButton.styleFrom(
                    backgroundColor: scheme.primaryContainer,
                    foregroundColor: Brand.green,
                  ),
                  icon: const Icon(Icons.swap_horiz_rounded),
                ),
                IconButton(
                  tooltip: 'Hapus',
                  onPressed: onClear,
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    required this.header,
    required this.footer,
    required this.footerMode,
    required this.captionController,
    required this.selectedNotes,
    required this.onRemoveNote,
    required this.headerTransform,
    required this.onHeaderTransformChanged,
    required this.onHeaderInteractingChanged,
    required this.exporting,
    required this.onExport,
  });

  final _Picked? header;
  final _Picked? footer;
  final FooterMode footerMode;
  final TextEditingController captionController;
  final List<NoteItem> selectedNotes;
  final ValueChanged<NoteItem> onRemoveNote;
  final HeaderTransform headerTransform;
  final ValueChanged<HeaderTransform> onHeaderTransformChanged;
  final ValueChanged<bool> onHeaderInteractingChanged;
  final bool exporting;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final header = this.header;
    final footer = this.footer;

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: captionController,
      builder: (context, captionValue, _) {
        final caption = captionValue.text;
        final hasNotesFooter =
            selectedNotes.isNotEmpty || caption.trim().isNotEmpty;
        final hasFooter =
            footerMode == FooterMode.notes ? hasNotesFooter : footer != null;
        final canExport = header != null && hasFooter;
        final showCanvas = header != null || hasFooter;

        final Widget content;
        if (showCanvas) {
          content = DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: ColoredBox(
                color: Colors.white,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final viewW = constraints.maxWidth;
                    final widgetScale = viewW / MergeLayout.width;
                    final headerViewH = MergeLayout.headerHeight * widgetScale;
                    final footerViewH = constraints.maxHeight - headerViewH;

                    final Widget headerSlot = header != null
                        ? _AdjustableHeaderPreview(
                            header: header,
                            transform: headerTransform,
                            onTransformChanged: onHeaderTransformChanged,
                            onInteractingChanged: onHeaderInteractingChanged,
                          )
                        : Container(
                            color: Brand.greenSoft,
                            alignment: Alignment.center,
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              'Header · ${MergeLayout.headerHeight.toInt()}px\nUpload atau tempel link di langkah 1',
                              textAlign: TextAlign.center,
                              style: text.labelLarge?.copyWith(
                                color: Brand.cream.withValues(alpha: 0.75),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          );

                    final Widget footerSlot;
                    if (footerMode == FooterMode.notes) {
                      footerSlot = FragranticaFooterBox(
                        caption: caption,
                        notes: selectedNotes,
                        onRemoveNote: onRemoveNote,
                      );
                    } else if (footer != null) {
                      footerSlot = Image.memory(
                        footer.bytes,
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        filterQuality: FilterQuality.medium,
                        gaplessPlayback: true,
                      );
                    } else {
                      footerSlot = Container(
                        color: Brand.greenSoft,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Footer · ${MergeLayout.footerHeight.toInt()}px\nUpload gambar di langkah 2',
                          textAlign: TextAlign.center,
                          style: text.labelLarge?.copyWith(
                            color: Brand.cream.withValues(alpha: 0.75),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    }

                    return Column(
                      children: [
                        SizedBox(
                          width: viewW,
                          height: headerViewH,
                          child: headerSlot,
                        ),
                        SizedBox(
                          width: viewW,
                          height: footerViewH,
                          child: footerSlot,
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          );
        } else {
          content = const _GhostLayout();
        }

        return Container(
          decoration: BoxDecoration(
            color: Brand.green,
            borderRadius: BorderRadius.circular(28),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 2, 0, 12),
                child: Row(
                  children: [
                    const _PreviewBadge(),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Preview',
                        style: text.titleMedium?.copyWith(
                          color: Brand.cream,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.lock_rounded,
                            size: 13,
                            color: Brand.orange,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${MergeLayout.width.toInt()}×${MergeLayout.height.toInt()}',
                            style: text.labelMedium?.copyWith(
                              color: Brand.cream,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              AspectRatio(
                aspectRatio: MergeLayout.canvasAspect,
                child: content,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: canExport && !exporting ? onExport : null,
                style: FilledButton.styleFrom(
                  backgroundColor: Brand.orange,
                  foregroundColor: Brand.ink,
                  disabledBackgroundColor: Colors.white.withValues(alpha: 0.12),
                  disabledForegroundColor: Colors.white.withValues(alpha: 0.4),
                  minimumSize: const Size.fromHeight(56),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: exporting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Brand.ink,
                        ),
                      )
                    : const Icon(Icons.download_rounded),
                label: const Text('Export PNG HD'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AdjustableHeaderPreview extends StatefulWidget {
  const _AdjustableHeaderPreview({
    required this.header,
    required this.transform,
    required this.onTransformChanged,
    required this.onInteractingChanged,
  });

  final _Picked header;
  final HeaderTransform transform;
  final ValueChanged<HeaderTransform> onTransformChanged;
  final ValueChanged<bool> onInteractingChanged;

  @override
  State<_AdjustableHeaderPreview> createState() =>
      _AdjustableHeaderPreviewState();
}

class _AdjustableHeaderPreviewState extends State<_AdjustableHeaderPreview> {
  double _startZoom = 1.0;
  Offset _lastFocal = Offset.zero;
  int _activePointers = 0;
  bool _dragging = false;

  void _setPointerCount(int next) {
    final clamped = math.max(0, next);
    if (clamped == _activePointers) return;
    final wasActive = _activePointers > 0;
    final isActive = clamped > 0;
    _activePointers = clamped;
    if (wasActive != isActive) {
      widget.onInteractingChanged(isActive);
    }
  }

  @override
  void dispose() {
    if (_activePointers > 0) {
      widget.onInteractingChanged(false);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final header = widget.header;
    final drawSize = widget.transform.drawSize(header.width, header.height);

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewW = constraints.maxWidth;
        if (viewW <= 0) return const SizedBox.shrink();
        final widgetScale = viewW / MergeLayout.width;
        final slotPerPixel = MergeLayout.width / viewW;

        return MouseRegion(
          cursor:
              _dragging ? SystemMouseCursors.grabbing : SystemMouseCursors.grab,
          child: Listener(
            onPointerDown: (_) => _setPointerCount(_activePointers + 1),
            onPointerUp: (_) => _setPointerCount(_activePointers - 1),
            onPointerCancel: (_) => _setPointerCount(_activePointers - 1),
            onPointerSignal: (event) {
              if (event is PointerScrollEvent) {
                GestureBinding.instance.pointerSignalResolver.register(
                  event,
                  (PointerSignalEvent resolved) {
                    final scroll = resolved as PointerScrollEvent;
                    final factor = math.exp(-scroll.scrollDelta.dy * 0.002);
                    final focalSlot = Offset(
                      scroll.localPosition.dx * slotPerPixel,
                      scroll.localPosition.dy * slotPerPixel,
                    );
                    widget.onTransformChanged(
                      widget.transform.zoomedAt(
                        widget.transform.zoom * factor,
                        focalSlot,
                        header.width,
                        header.height,
                      ),
                    );
                  },
                );
              }
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onScaleStart: (details) {
                _startZoom = widget.transform.zoom;
                _lastFocal = details.localFocalPoint;
                setState(() => _dragging = true);
              },
              onScaleUpdate: (details) {
                final delta = details.localFocalPoint - _lastFocal;
                _lastFocal = details.localFocalPoint;

                var next = widget.transform.translated(
                  delta.dx * slotPerPixel,
                  delta.dy * slotPerPixel,
                  header.width,
                  header.height,
                );
                if (details.scale != 1.0) {
                  final focalSlot = Offset(
                    details.localFocalPoint.dx * slotPerPixel,
                    details.localFocalPoint.dy * slotPerPixel,
                  );
                  next = next.zoomedAt(
                    _startZoom * details.scale,
                    focalSlot,
                    header.width,
                    header.height,
                  );
                }
                widget.onTransformChanged(next);
              },
              onScaleEnd: (_) => setState(() => _dragging = false),
              onDoubleTap: () {
                widget.onTransformChanged(
                  HeaderTransform.initial(header.width, header.height),
                );
              },
              child: ClipRect(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned(
                      left: widget.transform.dx * widgetScale,
                      top: widget.transform.dy * widgetScale,
                      width: drawSize.width * widgetScale,
                      height: drawSize.height * widgetScale,
                      child: Image.memory(
                        header.bytes,
                        fit: BoxFit.fill,
                        filterQuality: FilterQuality.medium,
                        gaplessPlayback: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PreviewBadge extends StatelessWidget {
  const _PreviewBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: const BoxDecoration(
        color: Brand.orange,
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.visibility_rounded, size: 18, color: Brand.green),
    );
  }
}

/// Placeholder preview: menampilkan proporsi header & footer yang dikunci.
class _GhostLayout extends StatelessWidget {
  const _GhostLayout();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final fill = Colors.white.withValues(alpha: 0.07);
    final line = Colors.white.withValues(alpha: 0.22);

    Widget block(String label, double flex, {required bool top}) {
      return Expanded(
        flex: flex.toInt(),
        child: Container(
          decoration: BoxDecoration(
            color: fill,
            border: Border.all(color: line),
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(top ? 20 : 0),
              bottom: Radius.circular(top ? 0 : 20),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: text.labelLarge?.copyWith(
              color: Brand.cream.withValues(alpha: 0.7),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        Column(
          children: [
            block('Header · ${MergeLayout.headerHeight.toInt()}px',
                MergeLayout.headerHeight,
                top: true),
            block('Footer · ${MergeLayout.footerHeight.toInt()}px',
                MergeLayout.footerHeight,
                top: false),
          ],
        ),
        // Center(
        //   child: Container(
        //     padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        //     decoration: BoxDecoration(
        //       color: Brand.green.withValues(alpha: 0.92),
        //       borderRadius: BorderRadius.circular(20),
        //     ),
        //     child: merging
        //         ? const SizedBox(
        //             width: 26,
        //             height: 26,
        //             child: CircularProgressIndicator(
        //               strokeWidth: 3,
        //               color: Brand.orange,
        //             ),
        //           )
        //         : Text(
        //             'Upload header & footer\nuntuk melihat hasil',
        //             textAlign: TextAlign.center,
        //             style: text.bodyMedium?.copyWith(color: Brand.cream),
        //           ),
        //   ),
        // ),
      ],
    );
  }
}
