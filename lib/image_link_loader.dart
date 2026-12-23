import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

const _timeout = Duration(seconds: 15);
const _maxImageBytes = 25 * 1024 * 1024;
const _userAgent =
    'Mozilla/5.0 (compatible; FragranticaMerge/1.0; +https://flutter.dev)';

class LoadedImageLink {
  const LoadedImageLink({
    required this.bytes,
    required this.name,
    required this.sourceUrl,
  });

  final Uint8List bytes;
  final String name;
  final Uri sourceUrl;
}

class ImageLinkException implements Exception {
  const ImageLinkException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Mengekstrak URL http/https pertama dari teks (termasuk teks share Pinterest).
Uri? extractUrlFromText(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;

  final match =
      RegExp(r'https?://[^\s<>"]+', caseSensitive: false).firstMatch(trimmed);
  var candidate = match?.group(0) ?? trimmed;

  const trailing = '.,!?;:)]"\'';
  while (candidate.isNotEmpty &&
      trailing.contains(candidate[candidate.length - 1])) {
    candidate = candidate.substring(0, candidate.length - 1);
  }

  if (!candidate.contains('://') &&
      RegExp(r'^[a-z0-9-]+(\.[a-z0-9-]+)+/', caseSensitive: false)
          .hasMatch(candidate)) {
    candidate = 'https://$candidate';
  }

  final uri = Uri.tryParse(candidate);
  if (uri == null ||
      (uri.scheme != 'http' && uri.scheme != 'https') ||
      uri.host.isEmpty) {
    return null;
  }
  return uri;
}

bool isPinterestHost(String host) {
  final h = host.toLowerCase();
  return h == 'pinterest.com' ||
      h.endsWith('.pinterest.com') ||
      RegExp(r'(^|\.)pinterest\.[a-z]{2,3}(\.[a-z]{2})?$').hasMatch(h);
}

bool isPinterestShortHost(String host) {
  final h = host.toLowerCase();
  return h == 'pin.it' || h.endsWith('.pin.it');
}

/// Mengambil Pin ID dari URL Pinterest seperti:
/// - `https://www.pinterest.com/pin/123456789/`
/// - `https://id.pinterest.com/pin/123456789/sent/?...`
/// - `https://www.pinterest.com/pin/judul-pin--123456789/`
String? extractPinterestPinId(Uri uri) {
  if (!isPinterestHost(uri.host)) return null;
  final segments = uri.pathSegments;
  final pinIndex = segments.indexWhere((s) => s.toLowerCase() == 'pin');
  if (pinIndex == -1 || pinIndex + 1 >= segments.length) return null;

  final rawSegment = segments[pinIndex + 1];
  if (RegExp(r'^\d+$').hasMatch(rawSegment)) return rawSegment;

  final slugMatch = RegExp(r'--(\d+)$').firstMatch(rawSegment);
  if (slugMatch != null) return slugMatch.group(1);

  return null;
}

/// Menghasilkan daftar kandidat URL `i.pinimg.com` dari resolusi tertinggi
/// (`originals`, `736x`) hingga fallback ke URL aslinya.
List<Uri> pinterestImageCandidates(Uri imageUri) {
  if (imageUri.host.toLowerCase() != 'i.pinimg.com') {
    return [imageUri];
  }

  final segments = imageUri.pathSegments;
  if (segments.length < 2) return [imageUri];

  final bucket = segments.first;
  final isSizedBucket =
      bucket != 'originals' && RegExp(r'^\d+x(\d+.*)?$').hasMatch(bucket);
  if (!isSizedBucket) return [imageUri];

  final rest = segments.sublist(1);
  final candidates = <Uri>[];
  final seen = <String>{};

  void addCandidate(List<String> newSegments) {
    final candidate = imageUri.replace(pathSegments: newSegments);
    if (seen.add(candidate.toString())) {
      candidates.add(candidate);
    }
  }

  // 1. Coba resolusi asli (originals) dengan ekstensi yang sama.
  addCandidate(['originals', ...rest]);

  // 2. Thumbnail Pinterest biasanya .jpg meski file asli kadang .png.
  final last = rest.last;
  final lower = last.toLowerCase();
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
    final dotIndex = last.lastIndexOf('.');
    final pngLast = '${last.substring(0, dotIndex)}.png';
    addCandidate(['originals', ...rest.sublist(0, rest.length - 1), pngLast]);
  }

  // 3. Resolusi 736x sebagai cadangan HD.
  addCandidate(['736x', ...rest]);

  // 4. Fallback ke URL awal.
  if (seen.add(imageUri.toString())) {
    candidates.add(imageUri);
  }

  return candidates;
}

/// Mengunduh gambar dari link Pin Pinterest (`pin.it/...`, `pinterest.com/pin/...`)
/// melalui endpoint oEmbed resmi Pinterest, atau dari link gambar langsung
/// (`i.pinimg.com/...`, JPG/PNG/WEBP).
Future<LoadedImageLink> loadImageFromLink(
  String rawInput, {
  http.Client? client,
}) async {
  final initialUri = extractUrlFromText(rawInput);
  if (initialUri == null) {
    throw const ImageLinkException(
      'Link tidak valid. Tempel link Pin Pinterest atau URL gambar (http/https).',
    );
  }

  final ownedClient = client == null;
  final httpClient = client ?? http.Client();
  try {
    var uri = initialUri;
    if (isPinterestShortHost(uri.host)) {
      uri = await _resolvePinterestShortUrl(uri, httpClient);
    }

    if (isPinterestHost(uri.host) || isPinterestShortHost(uri.host)) {
      final pinId = extractPinterestPinId(uri);
      if (pinId == null) {
        throw const ImageLinkException(
          'Gunakan link langsung ke satu Pin Pinterest (pinterest.com/pin/… atau pin.it/…), bukan halaman board atau pencarian.',
        );
      }

      final oembed = await _fetchPinterestOembed(pinId, httpClient);
      final candidates = pinterestImageCandidates(oembed.thumbnailUrl);
      final downloaded = await _downloadFirstValidImage(candidates, httpClient);
      if (downloaded == null) {
        throw const ImageLinkException(
          'Gagal mengunduh gambar dari Pinterest. Coba unduh manual lalu upload.',
        );
      }
      return LoadedImageLink(
        bytes: downloaded.bytes,
        name: oembed.name,
        sourceUrl: downloaded.uri,
      );
    }

    final candidates = pinterestImageCandidates(uri);
    final downloaded = await _downloadFirstValidImage(candidates, httpClient);
    if (downloaded == null) {
      throw const ImageLinkException(
        'Link tidak mengarah ke file gambar. Gunakan link Pin Pinterest atau link gambar langsung (JPG/PNG/WEBP).',
      );
    }
    return LoadedImageLink(
      bytes: downloaded.bytes,
      name: _deriveName(downloaded.uri),
      sourceUrl: downloaded.uri,
    );
  } on ImageLinkException {
    rethrow;
  } on TimeoutException {
    throw const ImageLinkException(
      'Waktu habis saat mengunduh gambar. Cek koneksi internet kamu.',
    );
  } on http.ClientException {
    if (kIsWeb) {
      throw const ImageLinkException(
        'Browser memblokir pengambilan gambar dari link ini (CORS). Gunakan di Android/Desktop atau upload gambar secara manual.',
      );
    }
    throw const ImageLinkException(
      'Gagal terhubung ke server. Cek koneksi internet atau coba link lain.',
    );
  } catch (_) {
    throw const ImageLinkException(
      'Gagal mengambil gambar dari link. Cek koneksi internet atau coba link lain.',
    );
  } finally {
    if (ownedClient) {
      httpClient.close();
    }
  }
}

Future<Uri> _resolvePinterestShortUrl(Uri startUri, http.Client client) async {
  var current = startUri;
  for (var i = 0; i < 6; i++) {
    if (extractPinterestPinId(current) != null) {
      return current;
    }
    final request = http.Request('GET', current)
      ..followRedirects = false
      ..headers['User-Agent'] = _userAgent;
    final response = await client.send(request).timeout(_timeout);
    await response.stream.drain<void>();

    final status = response.statusCode;
    final location = response.headers['location'];
    if (status >= 300 &&
        status < 400 &&
        location != null &&
        location.isNotEmpty) {
      current = current.resolve(location);
      continue;
    }
    break;
  }
  return current;
}

class _OembedResult {
  const _OembedResult({required this.thumbnailUrl, required this.name});
  final Uri thumbnailUrl;
  final String name;
}

Future<_OembedResult> _fetchPinterestOembed(
  String pinId,
  http.Client client,
) async {
  final canonical = 'https://www.pinterest.com/pin/$pinId/';
  final oembedUri = Uri.https(
    'www.pinterest.com',
    '/oembed.json',
    {'url': canonical},
  );
  final response = await client
      .get(
        oembedUri,
        headers: const {
          'Accept': 'application/json',
          'User-Agent': _userAgent,
        },
      )
      .timeout(_timeout);

  if (response.statusCode != 200) {
    throw const ImageLinkException(
      'Pin tidak dapat diakses atau bersifat privat. Coba salin link gambar langsung atau unduh fotonya.',
    );
  }

  final Object? decoded;
  try {
    decoded = jsonDecode(response.body);
  } on FormatException {
    throw const ImageLinkException(
      'Respons Pinterest tidak valid. Coba salin link gambar langsung.',
    );
  }

  if (decoded is! Map<String, dynamic>) {
    throw const ImageLinkException(
      'Respons Pinterest tidak valid. Coba salin link gambar langsung.',
    );
  }

  final thumb = decoded['thumbnail_url'];
  if (thumb is! String || thumb.trim().isEmpty) {
    throw const ImageLinkException(
      'Gambar tidak ditemukan pada Pin ini (mungkin video atau Pin privat).',
    );
  }

  final thumbUri = Uri.tryParse(thumb.trim());
  if (thumbUri == null ||
      (thumbUri.scheme != 'http' && thumbUri.scheme != 'https')) {
    throw const ImageLinkException('URL gambar dari Pinterest tidak valid.');
  }

  final rawTitle = decoded['title'];
  final title = rawTitle is String ? rawTitle.trim() : '';
  return _OembedResult(
    thumbnailUrl: thumbUri,
    name: title.isNotEmpty ? title : 'pinterest_$pinId',
  );
}

class _DownloadedImage {
  const _DownloadedImage(this.bytes, this.uri);
  final Uint8List bytes;
  final Uri uri;
}

Future<_DownloadedImage?> _downloadFirstValidImage(
  List<Uri> candidates,
  http.Client client,
) async {
  for (final candidate in candidates) {
    final response = await client
        .get(
          candidate,
          headers: const {
            'Accept': 'image/*,*/*;q=0.8',
            'User-Agent': _userAgent,
          },
        )
        .timeout(_timeout);

    if (response.statusCode != 200) continue;

    final bytes = response.bodyBytes;
    if (bytes.isEmpty || bytes.length > _maxImageBytes) continue;
    // Hindari HTML/XML/JSON yang kadang dikembalikan dengan status 200.
    if (bytes[0] == 0x3C || bytes[0] == 0x7B) continue;

    final contentType = (response.headers['content-type'] ?? '').toLowerCase();
    if (contentType.contains('svg') || contentType.contains('text/html')) {
      continue;
    }

    final isRasterHeader =
        contentType.startsWith('image/') && !contentType.contains('svg');
    if (!isRasterHeader && !_looksLikeImage(bytes)) continue;

    return _DownloadedImage(bytes, candidate);
  }
  return null;
}

bool _looksLikeImage(Uint8List bytes) {
  if (bytes.length < 12) return false;
  // JPEG
  if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) return true;
  // PNG
  if (bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47) {
    return true;
  }
  // WEBP (RIFF....WEBP)
  if (bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return true;
  }
  // GIF
  if (bytes[0] == 0x47 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x38) {
    return true;
  }
  return false;
}

String _deriveName(Uri uri) {
  for (final segment in uri.pathSegments.reversed) {
    if (segment.isNotEmpty) {
      try {
        return Uri.decodeComponent(segment);
      } on ArgumentError {
        return segment;
      }
    }
  }
  return 'gambar_link';
}
