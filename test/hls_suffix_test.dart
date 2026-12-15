import 'package:flutter_test/flutter_test.dart';
import 'package:omnime/features/player/models/stream_models.dart';

void main() {
  test('HLS streams without a URL extension get .m3u8 for ExoPlayer', () {
    final parsed = EpisodeStreamData.fromJson(
      <String, dynamic>{
        'episode_id': 'demo-ep-1',
        'streams': <dynamic>[
          <String, dynamic>{
            'server': 'Server 1 (Primary)',
            'quality': '720p',
            'stream_url': 'https://anime.omnifylabs.sbs/proxy/stream/tokEN123',
            'format': 'hls',
          },
          <String, dynamic>{
            'server': 'Server 1 (Primary)',
            'quality': '360p',
            'stream_url': 'https://anime.omnifylabs.sbs/proxy/stream/tokEN456',
            'format': 'mp4',
          },
        ],
      },
      episodeId: 'demo-ep-1',
    );

    final hls = parsed.servers.firstWhere((s) => s.quality == '720p');
    final mp4 = parsed.servers.firstWhere((s) => s.quality == '360p');

    expect(hls.url, endsWith('/proxy/stream/tokEN123.m3u8'));
    expect(mp4.url, endsWith('/proxy/stream/tokEN456'));
    expect(mp4.url.contains('.m3u8'), isFalse);
  });

  test('withHlsUrlSuffix leaves other URLs untouched', () {
    const url = 'https://x.test/proxy/stream/abc';
    expect(EpisodeStreamData.withHlsUrlSuffix(url, mimeType: 'mp4'), url);
    expect(
      EpisodeStreamData.withHlsUrlSuffix(url, mimeType: 'application/hls'),
      '$url.m3u8',
    );
    expect(
      EpisodeStreamData.withHlsUrlSuffix('$url.m3u8', mimeType: 'hls'),
      '$url.m3u8',
    );
    expect(
      EpisodeStreamData.withHlsUrlSuffix('https://x.test/a.mp4', mimeType: 'hls'),
      'https://x.test/a.mp4',
    );
  });

  test('StreamUrlSecurity blocks cross-tenant sibling domains and strips unsafe headers', () {
    expect(
      StreamUrlSecurity.isSameOriginOrSubdomain('cdn.example.com', 'example.com'),
      isTrue,
    );
    expect(
      StreamUrlSecurity.isSameOriginOrSubdomain('evil.r2.dev', 'good.r2.dev'),
      isFalse,
    );
    expect(
      StreamUrlSecurity.isSameOriginOrSubdomain('attacker.cloudfront.net', 'app.cloudfront.net'),
      isFalse,
    );

    final parsed = EpisodeStreamData.fromJson(
      <String, dynamic>{
        'episode_id': 'hdr-ep-1',
        'streams': <dynamic>[
          <String, dynamic>{
            'server': 'Server 1',
            'quality': '720p',
            'stream_url': 'https://anime.omnifylabs.sbs/proxy/stream/tok1',
            'format': 'mp4',
            'headers': <String, dynamic>{
              'Referer': 'https://anime.omnifylabs.sbs/',
              'Cookie': 'session=stolen',
              'Authorization': 'Bearer leaked',
            },
          },
        ],
      },
      episodeId: 'hdr-ep-1',
    );
    final hdrs = parsed.servers.first.headers;
    expect(hdrs['Referer'], 'https://anime.omnifylabs.sbs/');
    expect(hdrs.containsKey('Cookie'), isFalse);
    expect(hdrs.containsKey('Authorization'), isFalse);
  });
}
