import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:flutter_fragrantica/image_link_loader.dart';

void main() {
  final fakeJpeg = Uint8List.fromList(
    const [0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01],
  );
  final fakePng = Uint8List.fromList(
    const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D],
  );

  test('extractUrlFromText handles share messages and trailing punctuation', () {
    expect(
      extractUrlFromText('Lihat pin ini: https://pin.it/5AbCdEf!'),
      Uri.parse('https://pin.it/5AbCdEf'),
    );
    expect(
      extractUrlFromText('pin.it/5AbCdEf'),
      Uri.parse('https://pin.it/5AbCdEf'),
    );
    expect(extractUrlFromText('bukan link'), isNull);
    expect(extractUrlFromText('   '), isNull);
  });

  test('extractPinterestPinId supports regional domains and slug URLs', () {
    expect(
      extractPinterestPinId(Uri.parse('https://www.pinterest.com/pin/123456789/')),
      '123456789',
    );
    expect(
      extractPinterestPinId(
        Uri.parse('https://id.pinterest.com/pin/987654321/sent/?invite_code=abc'),
      ),
      '987654321',
    );
    expect(
      extractPinterestPinId(
        Uri.parse('https://www.pinterest.com/pin/retro-summer-park--555444333/'),
      ),
      '555444333',
    );
    expect(
      extractPinterestPinId(Uri.parse('https://www.pinterest.com/user/board/')),
      isNull,
    );
  });

  test('pinterestImageCandidates upgrades sized thumbnails to HD candidates', () {
    final candidates = pinterestImageCandidates(
      Uri.parse('https://i.pinimg.com/474x/aa/bb/cc/photo.jpg'),
    );
    expect(
      candidates.map((u) => u.toString()).toList(),
      [
        'https://i.pinimg.com/originals/aa/bb/cc/photo.jpg',
        'https://i.pinimg.com/originals/aa/bb/cc/photo.png',
        'https://i.pinimg.com/736x/aa/bb/cc/photo.jpg',
        'https://i.pinimg.com/474x/aa/bb/cc/photo.jpg',
      ],
    );
  });

  test('loadImageFromLink resolves pin.it via oEmbed and falls back to 736x', () async {
    final client = MockClient((request) async {
      final url = request.url.toString();
      if (url == 'https://pin.it/abc123') {
        return http.Response(
          '',
          302,
          headers: {
            'location': 'https://id.pinterest.com/pin/11223344/sent/?x=1',
          },
        );
      }
      if (request.url.host == 'www.pinterest.com' &&
          request.url.path == '/oembed.json') {
        expect(
          request.url.queryParameters['url'],
          'https://www.pinterest.com/pin/11223344/',
        );
        return http.Response(
          jsonEncode({
            'title': '2000s nostalgia',
            'thumbnail_url': 'https://i.pinimg.com/474x/aa/bb/cc/nostalgia.jpg',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (url == 'https://i.pinimg.com/originals/aa/bb/cc/nostalgia.jpg' ||
          url == 'https://i.pinimg.com/originals/aa/bb/cc/nostalgia.png') {
        return http.Response('Not Found', 404);
      }
      if (url == 'https://i.pinimg.com/736x/aa/bb/cc/nostalgia.jpg') {
        return http.Response.bytes(
          fakeJpeg,
          200,
          headers: {'content-type': 'image/jpeg'},
        );
      }
      return http.Response('Unexpected $url', 500);
    });

    final loaded = await loadImageFromLink(
      'Check out https://pin.it/abc123',
      client: client,
    );

    expect(loaded.name, '2000s nostalgia');
    expect(
      loaded.sourceUrl.toString(),
      'https://i.pinimg.com/736x/aa/bb/cc/nostalgia.jpg',
    );
    expect(loaded.bytes, fakeJpeg);
  });

  test('loadImageFromLink downloads direct image URL', () async {
    final client = MockClient((request) async {
      if (request.url.toString() == 'https://example.com/images/park.png') {
        return http.Response.bytes(
          fakePng,
          200,
          headers: {'content-type': 'image/png'},
        );
      }
      return http.Response('Not Found', 404);
    });

    final loaded = await loadImageFromLink(
      'https://example.com/images/park.png',
      client: client,
    );

    expect(loaded.name, 'park.png');
    expect(loaded.bytes, fakePng);
  });

  test('loadImageFromLink rejects non-image HTML pages cleanly', () async {
    final client = MockClient((request) async {
      return http.Response(
        '<html><body>Not an image</body></html>',
        200,
        headers: {'content-type': 'text/html; charset=utf-8'},
      );
    });

    await expectLater(
      () => loadImageFromLink('https://example.com/article', client: client),
      throwsA(isA<ImageLinkException>()),
    );
  });
}
