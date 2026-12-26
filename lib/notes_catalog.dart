import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

/// Satu note parfum (mis. "Grass") beserta gambar lokalnya.
class NoteItem {
  const NoteItem({
    required this.id,
    required this.name,
    required this.image,
    required this.groupId,
    required this.groupName,
  });

  final int id;
  final String name;

  /// Path aset lokal, mis. `assets/notes/img/95.jpg`.
  final String image;
  final int groupId;
  final String groupName;

  @override
  bool operator ==(Object other) => other is NoteItem && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'NoteItem($id, $name)';
}

class NoteGroup {
  const NoteGroup({required this.id, required this.name, required this.notes});

  final int id;
  final String name;
  final List<NoteItem> notes;
}

/// Katalog notes offline dari `assets/notes/notes.json`
/// (dibuat oleh `tool/notes/parse_notes.py`).
class NotesCatalog {
  NotesCatalog._(this.groups)
      : all = [for (final g in groups) ...g.notes],
        _byId = {
          for (final g in groups)
            for (final n in g.notes) n.id: n,
        };

  static const assetPath = 'assets/notes/notes.json';

  final List<NoteGroup> groups;
  final List<NoteItem> all;
  final Map<int, NoteItem> _byId;

  static Future<NotesCatalog>? _cached;

  /// Memuat katalog sekali, lalu memakai cache.
  static Future<NotesCatalog> load({AssetBundle? bundle}) {
    if (bundle != null) return _load(bundle);
    return _cached ??= _load(rootBundle);
  }

  static Future<NotesCatalog> _load(AssetBundle bundle) async {
    final raw = await bundle.loadString(assetPath);
    return NotesCatalog.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  factory NotesCatalog.fromJson(Map<String, dynamic> json) {
    final groups = <NoteGroup>[];
    for (final g in (json['groups'] as List).cast<Map<String, dynamic>>()) {
      final groupId = g['id'] as int;
      final groupName = g['name'] as String;
      groups.add(
        NoteGroup(
          id: groupId,
          name: groupName,
          notes: [
            for (final n in (g['notes'] as List).cast<Map<String, dynamic>>())
              NoteItem(
                id: n['id'] as int,
                name: n['name'] as String,
                image: n['image'] as String,
                groupId: groupId,
                groupName: groupName,
              ),
          ],
        ),
      );
    }
    return NotesCatalog._(groups);
  }

  NoteItem? byId(int id) => _byId[id];

  /// Cari note berdasarkan nama (tidak peka huruf besar/kecil).
  /// Hasil yang diawali kata kunci ditaruh paling atas.
  List<NoteItem> search(String query, {int? groupId, int limit = 200}) {
    final q = query.trim().toLowerCase();
    final pool = groupId == null
        ? all
        : groups.firstWhere((g) => g.id == groupId).notes;
    if (q.isEmpty) return pool.take(limit).toList();

    final starts = <NoteItem>[];
    final contains = <NoteItem>[];
    for (final n in pool) {
      final name = n.name.toLowerCase();
      if (name.startsWith(q)) {
        starts.add(n);
      } else if (name.contains(q)) {
        contains.add(n);
      }
    }
    return [...starts, ...contains].take(limit).toList();
  }
}
