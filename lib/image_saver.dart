import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';

/// Menyimpan PNG.
///  - Android / iOS : langsung ke galeri (album "Fragrantica").
///  - Desktop       : dialog "Save as".
///  - Web           : download.
///
/// Mengembalikan teks lokasi/keterangan, atau null jika dibatalkan.
Future<String?> savePng(Uint8List bytes, String fileName) async {
  if (kIsWeb) {
    await XFile.fromData(bytes, mimeType: 'image/png', name: fileName)
        .saveTo(fileName);
    return 'Diunduh: $fileName';
  }

  switch (defaultTargetPlatform) {
    case TargetPlatform.android:
    case TargetPlatform.iOS:
      await Gal.putImageBytes(bytes, album: 'Fragrantica', name: fileName);
      return 'Tersimpan di galeri (album Fragrantica)';
    case TargetPlatform.linux:
    case TargetPlatform.windows:
    case TargetPlatform.macOS:
    case TargetPlatform.fuchsia:
      final location = await getSaveLocation(
        suggestedName: fileName,
        acceptedTypeGroups: const [
          XTypeGroup(label: 'PNG', extensions: ['png']),
        ],
      );
      if (location == null) return null;
      await XFile.fromData(bytes, mimeType: 'image/png', name: fileName)
          .saveTo(location.path);
      return 'Tersimpan: ${location.path}';
  }
}
