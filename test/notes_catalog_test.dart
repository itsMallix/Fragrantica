import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_fragrantica/notes_catalog.dart';

void main() {
  final json = jsonDecode(File('assets/notes/notes.json').readAsStringSync())
      as Map<String, dynamic>;
  final catalog = NotesCatalog.fromJson(json);

  test('catalog contains groups and notes from Fragrantica export', () {
    expect(catalog.groups.length, 13);
    expect(catalog.all.length, greaterThan(1900));
  });

  test('every note has a bundled image file', () {
    final missing = catalog.all
        .where((n) => !File(n.image).existsSync())
        .map((n) => n.name)
        .toList();
    expect(missing, isEmpty);
  });

  test('search ranks prefix matches first', () {
    final result = catalog.search('grass');
    expect(result.first.name, 'Grass');
    expect(catalog.search('RAIN').map((n) => n.name), contains('Rain Notes'));
  });

  test('search can be scoped to a group', () {
    final citrus = catalog.groups.first;
    final result = catalog.search('', groupId: citrus.id);
    expect(result.every((n) => n.groupId == citrus.id), isTrue);
  });
}
