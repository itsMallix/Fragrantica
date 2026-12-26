import 'package:material_ui/material_ui.dart';

import 'footer_renderer.dart';
import 'image_merger.dart';
import 'notes_catalog.dart';

enum FooterMode { notes, image }

/// Kartu langkah 2 (Footer): mendukung pemilih notes lokal (default) yang
/// langsung tertata di box hijau Fragrantica, serta opsi upload gambar manual.
class NotesFooterCard extends StatefulWidget {
  const NotesFooterCard({
    super.key,
    required this.stepBadge,
    required this.mode,
    required this.onModeChanged,
    required this.captionController,
    required this.catalog,
    required this.catalogError,
    required this.onRetryCatalog,
    required this.selectedNotes,
    required this.onToggleNote,
    required this.onClearNotes,
    required this.imageModeBuilder,
  });

  final Widget stepBadge;
  final FooterMode mode;
  final ValueChanged<FooterMode> onModeChanged;
  final TextEditingController captionController;
  final NotesCatalog? catalog;
  final String? catalogError;
  final VoidCallback onRetryCatalog;
  final List<NoteItem> selectedNotes;
  final ValueChanged<NoteItem> onToggleNote;
  final VoidCallback onClearNotes;
  final WidgetBuilder imageModeBuilder;

  @override
  State<NotesFooterCard> createState() => _NotesFooterCardState();
}

class _NotesFooterCardState extends State<NotesFooterCard> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _gridScrollController = ScrollController();
  int? _selectedGroupId;

  @override
  void dispose() {
    _searchController.dispose();
    _gridScrollController.dispose();
    super.dispose();
  }

  void _resetGridScroll() {
    if (_gridScrollController.hasClients) {
      _gridScrollController.jumpTo(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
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
                widget.stepBadge,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Footer',
                        style: text.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        widget.mode == FooterMode.notes
                            ? 'Teks & notes di box hijau'
                            : 'Upload gambar footer',
                        style: text.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                _FooterModeToggle(
                  mode: widget.mode,
                  onChanged: widget.onModeChanged,
                ),
              ],
            ),
          ),
          if (widget.mode == FooterMode.image)
            widget.imageModeBuilder(context)
          else
            _buildNotesBuilder(context),
        ],
      ),
    );
  }

  Widget _buildNotesBuilder(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final selected = widget.selectedNotes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Input teks kotak putih.
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: widget.captionController,
          builder: (context, value, _) {
            final hasCaption = value.text.isNotEmpty;
            return Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: scheme.outlineVariant),
              ),
              padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
              child: Row(
                children: [
                  Icon(
                    Icons.edit_note_rounded,
                    size: 22,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: widget.captionController,
                      maxLines: 1,
                      textInputAction: TextInputAction.done,
                      style: text.bodyMedium?.copyWith(color: scheme.onSurface),
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 10),
                        hintText: 'Teks di kotak putih (opsional)',
                        hintStyle: text.bodyMedium
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  ),
                  if (hasCaption)
                    IconButton(
                      tooltip: 'Hapus teks',
                      onPressed: widget.captionController.clear,
                      visualDensity: VisualDensity.compact,
                      iconSize: 18,
                      icon: const Icon(Icons.close_rounded),
                    ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 12),

        // 2. Live box hijau Fragrantica (tap × di kartu untuk hapus note).
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: widget.captionController,
          builder: (context, value, _) {
            return AspectRatio(
              aspectRatio: MergeLayout.footerAspect,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: FragranticaFooterBox(
                  caption: value.text,
                  notes: selected,
                  onRemoveNote: widget.onToggleNote,
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 10),

        // 3. Status jumlah notes terpilih + tombol reset.
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: selected.isEmpty
                    ? scheme.surfaceContainer
                    : scheme.primaryContainer,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                '${selected.length}/${FooterStyle.maxNotes} notes dipilih',
                style: text.labelMedium?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Spacer(),
            if (selected.isNotEmpty)
              TextButton.icon(
                onPressed: widget.onClearNotes,
                style: TextButton.styleFrom(
                  foregroundColor: scheme.onSurfaceVariant,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Reset notes'),
              ),
          ],
        ),
        const SizedBox(height: 10),

        // 4. Kolom search notes + filter kategori + grid hasil.
        _buildSearchSection(context),
      ],
    );
  }

  Widget _buildSearchSection(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final catalog = widget.catalog;

    if (catalog == null) {
      if (widget.catalogError != null) {
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              Text(
                widget.catalogError!,
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              FilledButton.tonal(
                onPressed: widget.onRetryCatalog,
                child: const Text('Muat ulang katalog'),
              ),
            ],
          ),
        );
      }
      return Container(
        height: 140,
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(20),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: scheme.primary,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Memuat katalog notes…',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      );
    }

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _searchController,
      builder: (context, searchValue, _) {
        final query = searchValue.text;
        final results = catalog.search(
          query,
          groupId: _selectedGroupId,
          limit: catalog.all.length,
        );
        final selectedIndexById = <int, int>{
          for (var i = 0; i < widget.selectedNotes.length; i++)
            widget.selectedNotes[i].id: i + 1,
        };

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Search bar.
            Container(
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: scheme.outlineVariant),
              ),
              padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
              child: Row(
                children: [
                  Icon(
                    Icons.search_rounded,
                    size: 20,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      maxLines: 1,
                      textInputAction: TextInputAction.search,
                      onChanged: (_) => _resetGridScroll(),
                      style: text.bodyMedium?.copyWith(color: scheme.onSurface),
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 10),
                        hintText:
                            'Cari ${catalog.all.length} notes (grass, rain, vanilla…)',
                        hintStyle: text.bodyMedium
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  ),
                  if (query.isNotEmpty)
                    IconButton(
                      tooltip: 'Bersihkan pencarian',
                      onPressed: () {
                        _searchController.clear();
                        _resetGridScroll();
                      },
                      visualDensity: VisualDensity.compact,
                      iconSize: 18,
                      icon: const Icon(Icons.close_rounded),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Filter kategori grup.
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: catalog.groups.length + 1,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final isAll = index == 0;
                  final group = isAll ? null : catalog.groups[index - 1];
                  final active = _selectedGroupId == group?.id;
                  return _GroupPill(
                    label: isAll ? 'Semua' : group!.name,
                    selected: active,
                    onTap: () {
                      setState(() => _selectedGroupId = group?.id);
                      _resetGridScroll();
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 10),

            // Grid notes hasil pencarian.
            Container(
              height: 276,
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: scheme.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: results.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          'Note "$query" tidak ditemukan',
                          textAlign: TextAlign.center,
                          style: text.bodyMedium
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final columns = constraints.maxWidth >= 460 ? 4 : 3;
                        return Scrollbar(
                          controller: _gridScrollController,
                          child: GridView.builder(
                            controller: _gridScrollController,
                            padding: const EdgeInsets.all(10),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: columns,
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                              mainAxisExtent: 112,
                            ),
                            itemCount: results.length,
                            itemBuilder: (context, index) {
                              final note = results[index];
                              return _NoteGridTile(
                                note: note,
                                orderNumber: selectedIndexById[note.id],
                                onTap: () => widget.onToggleNote(note),
                              );
                            },
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _FooterModeToggle extends StatelessWidget {
  const _FooterModeToggle({
    required this.mode,
    required this.onChanged,
  });

  final FooterMode mode;
  final ValueChanged<FooterMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    Widget tab({
      required FooterMode value,
      required IconData icon,
      required String label,
    }) {
      final active = mode == value;
      return Material(
        color: active ? scheme.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(99),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: active ? null : () => onChanged(value),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: active ? scheme.secondary : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: text.labelMedium?.copyWith(
                    color: active ? scheme.onPrimary : scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          tab(
            value: FooterMode.notes,
            icon: Icons.auto_awesome_mosaic_rounded,
            label: 'Notes',
          ),
          tab(
            value: FooterMode.image,
            icon: Icons.image_outlined,
            label: 'Gambar',
          ),
        ],
      ),
    );
  }
}

class _GroupPill extends StatelessWidget {
  const _GroupPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Material(
      color: selected ? scheme.primary : scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(99),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: selected
              ? null
              : BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: scheme.outlineVariant),
                ),
          child: Text(
            label,
            style: text.labelMedium?.copyWith(
              color: selected ? scheme.onPrimary : scheme.onSurface,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _NoteGridTile extends StatelessWidget {
  const _NoteGridTile({
    required this.note,
    required this.orderNumber,
    required this.onTap,
  });

  final NoteItem note;
  final int? orderNumber;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final selected = orderNumber != null;

    return Material(
      color: selected ? scheme.primaryContainer : scheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
          child: Stack(
            children: [
              Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset(
                        note.image,
                        width: 46,
                        height: 46,
                        cacheWidth: 120,
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      note.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: text.labelSmall?.copyWith(
                        color: scheme.onSurface,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        height: 1.15,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    width: 20,
                    height: 20,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$orderNumber',
                      style: TextStyle(
                        color: scheme.secondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
