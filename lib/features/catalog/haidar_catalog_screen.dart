import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../core/network/omnify_api_client.dart';
import '../../core/theme/omnime_colors.dart';
import '../../core/widgets/omnime_artwork.dart';

const _glass = Color(0xff121a29);

enum HaidarContentKind { films, series, comics, live }

extension HaidarContentKindView on HaidarContentKind {
  String get title => switch (this) {
    HaidarContentKind.films => 'Film',
    HaidarContentKind.series => 'Series',
    HaidarContentKind.comics => 'Komik',
    HaidarContentKind.live => 'Live TV',
  };
  IconData get icon => switch (this) {
    HaidarContentKind.films => Icons.movie_outlined,
    HaidarContentKind.series => Icons.live_tv_outlined,
    HaidarContentKind.comics => Icons.menu_book_outlined,
    HaidarContentKind.live => Icons.tv_outlined,
  };
}

Map<String, dynamic> _asMap(dynamic value) => value is Map
    ? Map<String, dynamic>.from(value)
    : <String, dynamic>{};
String _text(dynamic value, [String fallback = '']) =>
    value == null ? fallback : '$value';
String _itemId(Map<String, dynamic> item) => _text(
  item['id'] ?? item['subjectId'] ?? item['channelId'] ?? item['slug'],
);
String _itemTitle(Map<String, dynamic> item) => _text(
  item['title'] ?? item['name'] ?? item['title_alt'],
  'Tanpa judul',
);
String _itemImage(Map<String, dynamic> item) {
  final raw = item['image_poster'] ?? item['thumbnail'] ?? item['poster'] ?? item['logo'];
  if (raw is String) return raw;
  final cover = item['cover'] ?? item['image_cover'] ?? item['logo'];
  if (cover is String) return cover;
  if (cover is Map) return _text(cover['url'] ?? cover['src']);
  return '';
}
dynamic _payload(dynamic raw) => raw is Map && raw['data'] != null ? raw['data'] : raw;
List<Map<String, dynamic>> _findRows(dynamic raw, List<String> keys) {
  final data = _payload(raw);
  if (data is List) return data.whereType<Map>().map(_asMap).toList();
  if (data is! Map) return <Map<String, dynamic>>[];
  for (final key in keys) {
    final value = data[key];
    if (value is List) return value.whereType<Map>().map(_asMap).toList();
  }
  return <Map<String, dynamic>>[];
}

class HaidarCatalogScreen extends ConsumerStatefulWidget {
  const HaidarCatalogScreen({super.key, required this.kind});
  final HaidarContentKind kind;

  @override
  ConsumerState<HaidarCatalogScreen> createState() => _HaidarCatalogScreenState();
}

class _HaidarCatalogScreenState extends ConsumerState<HaidarCatalogScreen> {
  final _search = TextEditingController();
  Future<dynamic>? _future;
  int _page = 1;
  String _country = 'ID';

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<dynamic> _load() async {
    final dio = ref.read(omnifyDioProvider);
    final query = _search.text.trim();
    final kind = widget.kind;
    if (kind == HaidarContentKind.films || kind == HaidarContentKind.series) {
      if (query.isNotEmpty) {
        return dio.get<dynamic>('/anime/search', queryParameters: {'q': query, 'sort': 'views', 'page': _page - 1});
      }
      return dio.get<dynamic>('/anime/type/${kind == HaidarContentKind.series ? 'SERIES' : 'MOVIE'}', queryParameters: {'page': _page - 1});
    }
    if (kind == HaidarContentKind.comics) {
      return dio.get<dynamic>(query.isEmpty ? '/komik/list' : '/komik/search',
          queryParameters: query.isEmpty ? {'page': _page} : {'q': query, 'page': _page});
    }
    return dio.get<dynamic>('/movie/live/channels', queryParameters: {
      'countryCode': _country,
      'page': _page,
    });
  }

  void _refresh() => setState(() {
    _page = 1;
    _future = _load();
  });

  Future<void> _chooseCountry() async {
    try {
      final dio = ref.read(omnifyDioProvider);
      final raw = await dio.get<dynamic>('/movie/live/countries');
      final rows = _findRows(raw, const ['items']);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: _glass,
        builder: (ctx) => SafeArea(
          child: ListView.builder(
            itemCount: rows.length,
            itemBuilder: (_, index) {
              final row = rows[index];
              return ListTile(
                leading: Text(_text(row['countryFlag'], '🌐'), style: const TextStyle(fontSize: 20)),
                title: Text(_text(row['countryName'], _text(row['countryCode']))),
                subtitle: Text('${_text(row['channelCount'], '0')} channel'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() { _country = _text(row['countryCode'], 'ID'); _page = 1; _future = _load(); });
                },
              );
            },
          ),
        ),
      );
    } catch (_) {
      if (mounted) _toast('Daftar negara tidak dapat dimuat.');
    }
  }

  List<Map<String, dynamic>> _rows(dynamic raw) {
    final kind = widget.kind;
    if (kind == HaidarContentKind.films || kind == HaidarContentKind.series) {
      final payload = _payload(raw);
      final data = _asMap(payload);
      final sourceData = data.isEmpty && payload is List ? {'items': payload} : data;
      final preferred = sourceData['ugcItems'];
      final source = preferred is List && preferred.isNotEmpty ? preferred : sourceData['items'];
      final wantedType = kind == HaidarContentKind.films ? 1 : 2;
      final found = <Map<String, dynamic>>[];
      final seen = <String>{};
      if (source is List) {
        for (final entry in source.whereType<Map>()) {
          if (entry['subjects'] is List) {
            for (final subject in (entry['subjects'] as List).whereType<Map>()) {
              final row = _asMap(subject);
              if (int.tryParse('${row['subjectType']}') != wantedType) continue;
              final key = _itemId(row);
              if (key.isNotEmpty && seen.add(key)) found.add(row);
            }
          } else {
            final row = _asMap(entry);
            if (int.tryParse('${row['subjectType']}') != wantedType) continue;
            final key = _itemId(row);
            if (key.isNotEmpty && seen.add(key)) found.add(row);
          }
        }
      }
      return found;
    }
    if (kind == HaidarContentKind.comics) return _findRows(raw, const ['series', 'items', 'results']);
    return _findRows(raw, const ['items', 'channels']);
  }

  bool _hasNext(dynamic raw) {
    final data = _asMap(_payload(raw));
    final pager = _asMap(data['pager']);
    if (pager['hasMore'] is bool) return pager['hasMore'] as bool;
    final pages = _asMap(data['pages']);
    final next = _text(pages['next_link']);
    return next.isNotEmpty && next != 'null';
  }

  void _toast(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    return Scaffold(
      backgroundColor: OmnimeColors.obsidian,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: OmnimeColors.obsidian,
            title: Text(kind.title, style: const TextStyle(fontWeight: FontWeight.w800)),
            actions: [
              if (kind == HaidarContentKind.live)
                IconButton(onPressed: _chooseCountry, icon: const Icon(Icons.public)),
              IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
              child: TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _refresh(),
                decoration: InputDecoration(
                  hintText: 'Cari ${kind.title}…',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: _glass,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                ),
              ),
            ),
          ),
          FutureBuilder<dynamic>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const SliverFillRemaining(child: Center(child: CircularProgressIndicator()));
              }
              if (snapshot.hasError) {
                return SliverFillRemaining(child: Center(child: Text('Katalog ${kind.title} gagal dimuat.')));
              }
              final rows = _rows(snapshot.data?.data ?? snapshot.data);
              if (rows.isEmpty) {
                return SliverFillRemaining(child: Center(child: Text('Belum ada ${kind.title.toLowerCase()} yang cocok.')));
              }
              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                sliver: SliverGrid.builder(
                  itemCount: rows.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2, childAspectRatio: .61, crossAxisSpacing: 12, mainAxisSpacing: 14,
                  ),
                  itemBuilder: (context, index) => _CatalogPoster(
                    item: rows[index],
                    kind: kind,
                    onTap: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
                      builder: (_) => HaidarDetailScreen(item: rows[index], kind: kind),
                    )),
                  ),
                ),
              );
            },
          ),
          FutureBuilder<dynamic>(
            future: _future,
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const SliverToBoxAdapter(child: SizedBox.shrink());
              final hasNext = _hasNext(snapshot.data?.data ?? snapshot.data);
              if (_page <= 1 && !hasNext) return const SliverToBoxAdapter(child: SizedBox.shrink());
              return SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 30),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (_page > 1) OutlinedButton(onPressed: () => setState(() { _page--; _future = _load(); }), child: const Text('Sebelumnya')),
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('Halaman $_page')),
                    if (hasNext) FilledButton.tonal(onPressed: () => setState(() { _page++; _future = _load(); }), child: const Text('Berikutnya')),
                  ]),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CatalogPoster extends StatelessWidget {
  const _CatalogPoster({required this.item, required this.kind, required this.onTap});
  final Map<String, dynamic> item;
  final HaidarContentKind kind;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(fit: StackFit.expand, children: [
          OmnimeArtwork(imageUrl: _itemImage(item)),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xcc000000)]))),
          Positioned(left: 9, bottom: 9, child: _MiniBadge(text: kind == HaidarContentKind.live ? 'LIVE' : _text(item['type'] ?? item['status'], kind.title.toUpperCase()))),
        ]),
      )),
      const SizedBox(height: 8),
      Text(_itemTitle(item), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      Text(_text(item['year'] ?? item['releaseDate'] ?? item['update_date'] ?? item['countryName'], ''), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: OmnimeColors.textMuted, fontSize: 11)),
    ]),
  );
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: OmnimeColors.primaryBlue.withValues(alpha: .9), borderRadius: BorderRadius.circular(9)),
    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), child: Text(text, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white))),
  );
}

class HaidarDetailScreen extends ConsumerStatefulWidget {
  const HaidarDetailScreen({super.key, required this.item, required this.kind});
  final Map<String, dynamic> item;
  final HaidarContentKind kind;
  @override
  ConsumerState<HaidarDetailScreen> createState() => _HaidarDetailScreenState();
}

class _HaidarDetailScreenState extends ConsumerState<HaidarDetailScreen> {
  late Future<dynamic> _detail;
  Future<dynamic>? _related;
  @override
  void initState() { super.initState(); _detail = _load(); }
  Future<dynamic> _load() async {
    final dio = ref.read(omnifyDioProvider); final id = Uri.encodeComponent(_itemId(widget.item));
    switch (widget.kind) {
      case HaidarContentKind.films:
      case HaidarContentKind.series:
        if (widget.kind == HaidarContentKind.series) _related = dio.get<dynamic>('/movie/seasons/$id');
        return dio.get<dynamic>('/movie/detail/$id');
      case HaidarContentKind.comics:
        _related = dio.get<dynamic>('/komik/chapters/$id');
        return dio.get<dynamic>('/komik/detail/$id');
      case HaidarContentKind.live:
        return widget.item;
    }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: OmnimeColors.obsidian,
    body: FutureBuilder<dynamic>(
      future: _detail,
      builder: (context, snapshot) {
        final data = _asMap(_payload(snapshot.data?.data ?? snapshot.data));
        final item = {...widget.item, ...data};
        final image = _itemImage(item);
        return CustomScrollView(slivers: [
          SliverAppBar(expandedHeight: 300, pinned: true, backgroundColor: OmnimeColors.obsidian, title: Text(_itemTitle(item), maxLines: 1, overflow: TextOverflow.ellipsis), flexibleSpace: FlexibleSpaceBar(background: Stack(fit: StackFit.expand, children: [OmnimeArtwork(imageUrl: image), const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x22000000), OmnimeColors.obsidian], stops: [.25, 1])))]))),
          SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_itemTitle(item), style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text([_text(item['year'] ?? item['releaseDate']), _text(item['type'] ?? item['status']), _text(item['genre'])].where((x) => x.isNotEmpty).join(' · '), style: TextStyle(color: OmnimeColors.textMuted)),
            const SizedBox(height: 14),
            if (widget.kind == HaidarContentKind.films) FilledButton.icon(onPressed: () => _playMovie(item), icon: const Icon(Icons.play_arrow), label: const Text('Tonton film')),
            if (widget.kind == HaidarContentKind.live) FilledButton.icon(onPressed: () => _playLive(item), icon: const Icon(Icons.play_arrow), label: const Text('Tonton Live')),
            if (widget.kind == HaidarContentKind.comics) Text(_text(item['synopsis'] ?? item['summary'], 'Pilih chapter untuk mulai membaca.'), style: TextStyle(color: OmnimeColors.textSecondary, height: 1.5)),
            if (widget.kind == HaidarContentKind.series) Text(_text(item['description'] ?? item['synopsis'], ''), style: TextStyle(color: OmnimeColors.textSecondary, height: 1.5)),
            const SizedBox(height: 20),
            if (widget.kind == HaidarContentKind.series || widget.kind == HaidarContentKind.comics) Text(widget.kind == HaidarContentKind.comics ? 'Chapter' : 'Season & episode', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            if (widget.kind == HaidarContentKind.series || widget.kind == HaidarContentKind.comics) _relatedList(item),
            if (snapshot.hasError) Text('Detail gagal dimuat dari API.', style: TextStyle(color: OmnimeColors.textMuted)),
          ]))),
        ]);
      },
    ),
  );

  Widget _relatedList(Map<String, dynamic> item) => FutureBuilder<dynamic>(
    future: _related,
    builder: (context, snapshot) {
      if (!snapshot.hasData) return const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()));
      final raw = _payload(snapshot.data?.data ?? snapshot.data);
      List<Map<String, dynamic>> rows;
      if (widget.kind == HaidarContentKind.comics) {
        rows = _findRows(raw, const ['chapters', 'items', 'data']);
      } else {
        final data = _asMap(raw); rows = _findRows(data, const ['episodes', 'items', 'seasons']);
        if (rows.isEmpty) rows = _findRows(raw, const ['episodes', 'items', 'seasons']);
      }
      if (rows.isEmpty) return Padding(padding: const EdgeInsets.all(12), child: Text('Belum ada daftar episode/chapter.', style: TextStyle(color: OmnimeColors.textMuted)));
      return Column(children: rows.map((entry) => ListTile(
        leading: CircleAvatar(backgroundColor: _glass, child: Icon(widget.kind == HaidarContentKind.comics ? Icons.menu_book : Icons.play_arrow, color: OmnimeColors.accentBlue)),
        title: Text(_itemTitle(entry), maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(_text(entry['date'] ?? entry['number'] ?? entry['ep'] ?? entry['chapter']), style: TextStyle(color: OmnimeColors.textMuted)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => widget.kind == HaidarContentKind.comics ? _readComic(item, entry) : _playMovie(item, entry),
      )).toList());
    },
  );

  Future<void> _playLive(Map<String, dynamic> item) async {
    try {
      final response = await ref.read(omnifyDioProvider).get<dynamic>('/movie/live/stream/${Uri.encodeComponent(_itemId(item))}');
      final data = _asMap(_payload(response.data)); final url = _text(data['stream_url']);
      if (url.isNotEmpty && mounted) _openVideo(url, _itemTitle(item));
    } catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sumber Live TV tidak tersedia.'))); }
  }

  Future<void> _playMovie(Map<String, dynamic> item, [Map<String, dynamic>? episode]) async {
    final quality = await showModalBottomSheet<String>(context: context, backgroundColor: _glass, builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Padding(padding: EdgeInsets.all(16), child: Text('Pilih kualitas', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
      for (final q in const ['480p', '720p', '1080p']) ListTile(title: Text(q), onTap: () => Navigator.pop(ctx, q)),
    ])));
    if (quality == null || !mounted) return;
    try {
      final id = Uri.encodeComponent(_itemId(item)); final query = <String, dynamic>{'res': quality};
      if (episode?['se'] != null) query['se'] = episode!['se'];
      if (episode?['ep'] != null) query['ep'] = episode!['ep'];
      final response = await ref.read(omnifyDioProvider).get<dynamic>('/movie/stream/$id', queryParameters: query);
      final data = _asMap(_payload(response.data)); final watch = _asMap(data['watch']);
      String url = _text(watch['mp4']);
      final list = watch['mp4_list'];
      if (url.isEmpty && list is List && list.isNotEmpty) {
        final first = list.first; url = first is String ? first : _text(_asMap(first)['url'] ?? _asMap(first)['stream_url']);
      }
      if (url.isNotEmpty && mounted) _openVideo(url, _itemTitle(item));
      else if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('API tidak menyediakan stream untuk judul ini.')));
    } catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Stream film/series gagal dimuat.'))); }
  }

  Future<void> _readComic(Map<String, dynamic> manga, Map<String, dynamic> chapter) async {
    try {
      final response = await ref.read(omnifyDioProvider).get<dynamic>('/komik/read/${Uri.encodeComponent(_itemId(manga))}/${Uri.encodeComponent(_itemId(chapter))}');
      final data = _asMap(_payload(response.data)); final rawImages = data['images'];
      final images = rawImages is List ? rawImages.map((x) => x is String ? x : _text(_asMap(x)['url'] ?? _asMap(x)['src'])).where((x) => x.isNotEmpty).toList() : <String>[];
      if (!mounted) return;
      await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => _ComicPages(title: _itemTitle(chapter), images: images)));
    } catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Chapter gagal dimuat.'))); }
  }

  void _openVideo(String url, String title) => Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => _NetworkVideo(url: url, title: title)));
}

class _ComicPages extends StatelessWidget {
  const _ComicPages({required this.title, required this.images});
  final String title; final List<String> images;
  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: Colors.black, appBar: AppBar(title: Text(title)), body: ListView.builder(itemCount: images.length, itemBuilder: (_, i) => Padding(padding: const EdgeInsets.only(bottom: 2), child: OmnimeArtwork(imageUrl: images[i], fit: BoxFit.fitWidth))));
}

class _NetworkVideo extends StatefulWidget {
  const _NetworkVideo({required this.url, required this.title});
  final String url; final String title;
  @override
  State<_NetworkVideo> createState() => _NetworkVideoState();
}
class _NetworkVideoState extends State<_NetworkVideo> {
  VideoPlayerController? _controller; String? _error;
  @override
  void initState() { super.initState(); _start(); }
  Future<void> _start() async { try { final c = VideoPlayerController.networkUrl(Uri.parse(widget.url)); _controller = c; await c.initialize(); await c.play(); if (mounted) setState(() {}); } catch (_) { if (mounted) setState(() => _error = 'Video tidak dapat diputar dari sumber ini.'); } }
  @override
  void dispose() { _controller?.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: Colors.black, appBar: AppBar(title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis)), body: Center(child: _error != null ? Text(_error!) : _controller == null || !_controller!.value.isInitialized ? const CircularProgressIndicator() : AspectRatio(aspectRatio: _controller!.value.aspectRatio, child: Stack(alignment: Alignment.bottomCenter, children: [VideoPlayer(_controller!), VideoProgressIndicator(_controller!, allowScrubbing: true), Center(child: IconButton(iconSize: 60, onPressed: () { final c = _controller!; c.value.isPlaying ? c.pause() : c.play(); setState(() {}); }, icon: Icon(_controller!.value.isPlaying ? Icons.pause_circle : Icons.play_circle, color: Colors.white)))]))));
}
