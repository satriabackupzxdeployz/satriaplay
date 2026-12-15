import 'package:flutter/material.dart';
typedef Json = Map<String, dynamic>;
String _s(dynamic value, [String fallback = '']) => value == null ? fallback : '$value';
List<dynamic> _list(dynamic value) => value is List ? value : <dynamic>[];
Json _obj(dynamic value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

class AnimeFiltersSheet extends StatefulWidget {
  const AnimeFiltersSheet({super.key, required this.groups});
  final List<Json> groups;
  @override
  State<AnimeFiltersSheet> createState() => _AnimeFiltersSheetState();
}

class _AnimeFiltersSheetState extends State<AnimeFiltersSheet> {
  String group = '';
  Json? choice;

  String pathFor(String key, Json item) {
    final value = _s(item['id'], _s(item['name']));
    final name = _s(item['name'], value);
    return switch (key) {
      'Genre' => '/api/anime/genre/$value',
      'Studio' => '/api/anime/studio?name=${Uri.encodeComponent(name)}',
      'Year' => '/api/anime/year/$name',
      'Type' => '/api/anime/type/$value',
      _ => '/api/anime/search?genre=$value',
    };
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .76,
          child: Column(
            children: [
              const SizedBox(height: 10),
              const Text('Filter anime', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text('Pilih satu filter dari data katalog API.', style: TextStyle(color: Colors.white60)),
              ),
              Expanded(
                child: ListView(
                  children: [
                    for (final section in widget.groups)
                      ExpansionTile(
                        title: Text(_s(section['title'])),
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                for (final raw in _list(section['options']))
                                  Builder(builder: (context) {
                                    final item = _obj(raw);
                                    final id = _s(item['id'], _s(item['name']));
                                    final name = _s(item['name'], id);
                                    final selected = group == _s(section['key']) && _s(choice?['id'], _s(choice?['name'])) == id;
                                    return ChoiceChip(
                                      label: Text(name),
                                      selected: selected,
                                      onSelected: (_) => setState(() {
                                        group = _s(section['key']);
                                        choice = item;
                                      }),
                                    );
                                  }),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Row(
                  children: [
                    TextButton(onPressed: () => Navigator.pop(context, <String, String>{'path': '', 'label': ''}), child: const Text('Hapus')),
                    const Spacer(),
                    FilledButton(
                      onPressed: choice == null ? null : () {
                        final item = choice!;
                        final name = _s(item['name'], _s(item['id']));
                        Navigator.pop(context, <String, String>{'path': pathFor(group, item), 'label': '$group · $name'});
                      },
                      child: const Text('Terapkan'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class MovieFiltersSheet extends StatefulWidget {
  const MovieFiltersSheet({super.key, required this.groups, required this.initial});
  final List<Json> groups;
  final Map<String, String> initial;
  @override
  State<MovieFiltersSheet> createState() => _MovieFiltersSheetState();
}

class _MovieFiltersSheetState extends State<MovieFiltersSheet> {
  late final Map<String, String> values = Map<String, String>.from(widget.initial);

  String _currentValue(Json section) {
    final key = _s(section['filterType']);
    if (values[key] != null) return values[key]!;
    final options = _list(section['filterVals']).map(_obj).toList();
    for (final option in options) { if (_s(option['id']) == 'All') return 'All'; }
    return options.isEmpty ? '' : _s(options.first['id'], _s(options.first['name']));
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .76,
          child: Column(
            children: [
              const SizedBox(height: 12),
              const Text('Filter film & series', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text('Opsi dimuat dari /api/movie/filter/items', style: TextStyle(color: Colors.white54, fontSize: 12)),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(18),
                  children: [
                    for (final section in widget.groups)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: DropdownButtonFormField<String>(
                          value: _currentValue(section),
                          decoration: InputDecoration(
                            labelText: _s(section['title'], _s(section['filterType'])),
                            filled: true,
                            fillColor: const Color(0xff171c29),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          items: [
                            for (final raw in _list(section['filterVals']))
                              DropdownMenuItem<String>(
                                value: _s(_obj(raw)['id'], _s(_obj(raw)['name'])),
                                child: Text(_s(_obj(raw)['name']), overflow: TextOverflow.ellipsis),
                              ),
                          ],
                          onChanged: (value) => setState(() {
                            final key = _s(section['filterType']);
                            if (value == null || value == 'All') {
                              values.remove(key);
                            } else {
                              values[key] = value;
                            }
                          }),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Row(
                  children: [
                    TextButton(onPressed: () => setState(values.clear), child: const Text('Hapus')),
                    const Spacer(),
                    FilledButton(onPressed: () => Navigator.pop(context, values), child: const Text('Terapkan')),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}
