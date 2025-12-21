import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';


const String kBaseApi = '';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);
  runApp(const ProviderScope(child: WeatherApp()));
}

class WeatherApp extends StatelessWidget {
  const WeatherApp({super.key});
  @override
  Widget build(BuildContext context) {
    return const MaterialApp(debugShowCheckedModeBanner: false, home: WeatherHome());
  }
}

// ===== THEME & UTIL =====
class WeatherTheme {
  final List<Color> gradient;
  final bool isRain;
  final String bgAsset;
  const WeatherTheme(this.gradient, this.isRain, this.bgAsset);
}

// shadow konstan
const kSoftShadow = <Shadow>[
  Shadow(color: Color(0x59000000), blurRadius: 6, offset: Offset(0, 2))
];

bool _isRainingCode(int code) =>
    {61, 63, 65, 66, 67, 80, 81, 82, 95, 96, 99}.contains(code);

WeatherTheme themeForCode(int code, {bool isNight = false}) {
  if (isNight) {
    return const WeatherTheme(
      [Color(0xFF1E183C), Color(0xFF0F0C23)],
      false,
      'assets/images/night.jpg',
    );
  }
  if (_isRainingCode(code)) {
    return const WeatherTheme(
      [Color(0xFF4A81C5), Color(0xFF274B7A)],
      true,
      'assets/images/rain.jpg',
    );
  }
  if ({0, 1}.contains(code)) {
    return const WeatherTheme(
      [Color(0xFF7EC9FF), Color(0xFF3BA9F0)],
      false,
      'assets/images/sunny.jpg',
    );
  }
  return const WeatherTheme(
    [Color(0xFF87CEFA), Color(0xFF4682B4)],
    false,
    'assets/images/sunny.jpg',
  );
}

enum ThemeOverride { auto, sunny, rain, night }

class WeatherHome extends StatefulWidget {
  const WeatherHome({super.key});
  @override
  State<WeatherHome> createState() => _WeatherHomeState();
}

class _WeatherHomeState extends State<WeatherHome> with TickerProviderStateMixin {
  late AnimationController cloudCtrl;
  late Animation<double> cloudAnim;
  late AnimationController sunCtrl;

  bool _compactMode = false;
  ThemeOverride _override = ThemeOverride.auto;

  @override
  void initState() {
    super.initState();
    cloudCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 3))
      ..repeat(reverse: true);
    cloudAnim = Tween<double>(begin: -10, end: 10)
        .animate(CurvedAnimation(parent: cloudCtrl, curve: Curves.easeInOut));
    sunCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 25))
      ..repeat();
  }

  @override
  void dispose() {
    cloudCtrl.dispose();
    sunCtrl.dispose();
    super.dispose();
  }

  bool _isNightNow() {
    final h = DateTime.now().hour;
    return h >= 19 || h < 5;
  }

  WeatherTheme _applyOverride(WeatherTheme base) {
    switch (_override) {
      case ThemeOverride.sunny:
        return const WeatherTheme(
          [Color(0xFF7EC9FF), Color(0xFF3BA9F0)], false, 'assets/images/sunny.jpg');
      case ThemeOverride.rain:
        return const WeatherTheme(
          [Color(0xFF4A81C5), Color(0xFF274B7A)], true, 'assets/images/rain.jpg');
      case ThemeOverride.night:
        return const WeatherTheme(
          [Color(0xFF1E183C), Color(0xFF0F0C23)], false, 'assets/images/night.jpg');
      case ThemeOverride.auto:
      default:
        return base;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Consumer(builder: (context, ref, _) {
        final focus = ref.watch(focusCityProvider);
        final cities = ref.watch(cityListProvider);
        final activeCity = focus ?? (cities.isNotEmpty ? cities.first : null);

        WeatherTheme theme = themeForCode(1, isNight: _isNightNow());
        if (activeCity != null) {
          final av = ref.watch(weatherByCityProvider(activeCity));
          av.whenData((d) {
            theme = themeForCode(d.weatherCode, isNight: _isNightNow());
          });
        }
        theme = _applyOverride(theme);

        return Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(theme.bgAsset, fit: BoxFit.cover),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: theme.gradient.map((c) => c.withOpacity(0.75)).toList(),
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
            if (theme.isRain) const _RainBackground(),

            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    // ===== BAR ATAS =====
                    Row(
                      children: [
                        Expanded(
                          child: _SearchBarOverlay(
                            onSubmitFocus: (city) async {
                              ref.read(focusCityProvider.notifier).state = city;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Fokus ke "$city"')),
                              );
                            },
                            onClearFocus: () =>
                                ref.read(focusCityProvider.notifier).state = null,
                            onAddToDashboard: (city) async {
                              final added = await _confirmAddCity(context, city);
                              if (added == true) {
                                ref.read(cityListProvider.notifier).addCity(city);
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Kota "$city" ditambahkan')),
                                  );
                                }
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),

                        // MODE RINGKAS
                        Tooltip(
                          message:
                              _compactMode ? 'Mode Ringkas' : 'Mode Detail',
                          child: IconButton(
                            onPressed: () =>
                                setState(() => _compactMode = !_compactMode),
                            icon: Icon(
                              _compactMode
                                  ? Icons.view_agenda_rounded
                                  : Icons.view_day_rounded,
                              color: Colors.white,
                            ),
                          ),
                        ),

                        // THEME OPTIONS
                        PopupMenuButton<ThemeOverride>(
                          icon: const Icon(Icons.tune, color: Colors.white),
                          onSelected: (v) => setState(() => _override = v),
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                                value: ThemeOverride.auto,
                                child: Text('Tema: Otomatis')),
                            PopupMenuItem(
                                value: ThemeOverride.sunny,
                                child: Text('Tema: Cerah')),
                            PopupMenuItem(
                                value: ThemeOverride.rain,
                                child: Text('Tema: Hujan')),
                            PopupMenuItem(
                                value: ThemeOverride.night,
                                child: Text('Tema: Malam')),
                          ],
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    if (focus != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () =>
                              ref.read(focusCityProvider.notifier).state = null,
                          icon: const Icon(Icons.arrow_back_ios_new,
                              color: Colors.white),
                          label: const Text(
                            'Kembali',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ),

                    Expanded(
                      child: focus == null
                          ? _DashboardList(
                              sunCtrl: sunCtrl,
                              compact: _compactMode,
                              onDeleteAsk: (i, name) async {
                                final ok =
                                    await _confirmDelete(context, name);
                                if (ok == true) {
                                  ref
                                      .read(cityListProvider.notifier)
                                      .removeCity(name);
                                }
                              },
                            )
                          : _CityPanel(
                              city: focus,
                              sunCtrl: sunCtrl,
                              canRemove: false,
                              index: -1,
                              compact: _compactMode,
                            ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  // ======  HAPUS KOTA ======
  Future<bool?> _confirmDelete(BuildContext context, String city) {
    return showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus Kota'),
        content: Text('Yakin ingin menghapus "$city" dari dashboard?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  // ====== DIALOG TAMBAH KOTA ======
  Future<bool?> _confirmAddCity(BuildContext context, String city) {
    return showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Tambah Kota'),
        content: Text('Tambah "$city" ke dashboard?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Nanti'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Tambah'),
          ),
        ],
      ),
    );
  }
}

/* =========================  STATE & PROVIDER ========================= */

final focusCityProvider = StateProvider<String?>((ref) => null);

final cityListProvider =
    StateNotifierProvider<_CityList, List<String>>((ref) => _CityList([
          'Tangerang Selatan',
          'Jakarta',
          'Bandung',
          'Surabaya',
        ]));

class _CityList extends StateNotifier<List<String>> {
  _CityList(List<String> initial) : super(initial) {
    _load();
  }

  static const _key = 'cities_list';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_key);

    print("================ LOAD PREFS ================");
    print("Saved list dari SharedPreferences: $saved");
    print("============================================");

    if (saved != null && saved.isNotEmpty) {
      state = saved;
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, state);

    print("================ SAVE PREFS ================");
    print("State yang disimpan ke SharedPreferences: $state");
    print("============================================");
  }

  void addCity(String c) {
    if (c.isEmpty) return;
    if (state.any((e) => e.toLowerCase() == c.toLowerCase())) return;

    state = [c, ...state];

    print("ADD CITY: $c");
    print("STATE SESUDAH ADD: $state");

    _save();
  }

  void removeCity(String name) {
    state = [
      for (final c in state)
        if (c.toLowerCase() != name.toLowerCase()) c
    ];

    print("REMOVE CITY: $name");
    print("STATE SESUDAH REMOVE: $state");

    _save();
  }

  void removeAt(int i) {
    if (i < 0 || i >= state.length) return;

    final removed = state[i];
    final newState = [...state]..removeAt(i);
    state = newState;

    print("REMOVE AT INDEX: $i (city: $removed)");
    print("STATE SESUDAH REMOVE AT: $state");

    _save();
  }
}

class WeatherRepo {
  Future<WeatherBundle> fetchByCity(String cityName) async {
    final encoded = Uri.encodeQueryComponent(cityName);

    final geoUrl = Uri.parse('$kBaseApi/geocode?name=$encoded');
    final geoRes = await http.get(geoUrl);
    if (geoRes.statusCode != 200) throw Exception('Geocoding gagal');

    final geo = json.decode(geoRes.body);
    if (geo['results'] == null || (geo['results'] as List).isEmpty) {
      throw Exception('Kota tidak ditemukan');
    }

    final r = geo['results'][0];
    final lat = r['latitude'];
    final lon = r['longitude'];
    final resolvedName = r['name'];

    final wUrl = Uri.parse('$kBaseApi/forecast?lat=$lat&lon=$lon');
    final wRes = await http.get(wUrl);
    if (wRes.statusCode != 200) throw Exception('Fetch cuaca gagal');

    final data = json.decode(wRes.body);

    final nowTemp = (data['current']['temperature_2m'] as num).toDouble();
    final nowCode = (data['current']['weather_code'] as num).toInt();
    final desc = _codeToDesc(nowCode);

    final dailyTimes = (data['daily']['time'] as List)
        .map((e) => DateTime.parse(e))
        .toList();
    final tMax = (data['daily']['temperature_2m_max'] as List)
        .map((e) => (e as num).toDouble())
        .toList();
    final tMin = (data['daily']['temperature_2m_min'] as List)
        .map((e) => (e as num).toDouble())
        .toList();
    final dCode = (data['daily']['weather_code'] as List)
        .map((e) => (e as num).toInt())
        .toList();
    final dPop = (data['daily']['precipitation_probability_max'] as List?)
            ?.map((e) => (e as num).toInt())
            .toList() ??
        List.filled(dailyTimes.length, 0);

    final daily = <DayItem>[];
    for (int i = 0; i < min(10, dailyTimes.length); i++) {
      daily.add(
        DayItem(dailyTimes[i], tMin[i], tMax[i], dCode[i], dPop[i]),
      );
    }

    final hTimes = (data['hourly']['time'] as List)
        .map((e) => DateTime.parse(e))
        .toList();
    final hTemp = (data['hourly']['temperature_2m'] as List)
        .map((e) => (e as num).toDouble())
        .toList();
    final hCode = (data['hourly']['weather_code'] as List)
        .map((e) => (e as num).toInt())
        .toList();

    final now = DateTime.now().toUtc();
    int startIdx = 0;

    for (int i = 0; i < hTimes.length; i++) {
      if (!hTimes[i].isBefore(now)) {
        startIdx = i;
        break;
      }
    }

    final upTo = min(startIdx + 12, hTimes.length);
    final hourly = <HourItem>[];

    for (int i = startIdx; i < upTo; i++) {
      hourly.add(
        HourItem(
          hTimes[i].toLocal(),
          hTemp[i],
          hCode[i],
        ),
      );
    }

    return WeatherBundle(
      city: resolvedName,
      currentTemp: nowTemp,
      description: desc,
      weatherCode: nowCode,
      todayMax: tMax.first,
      todayMin: tMin.first,
      hourly: hourly,
      daily: daily,
    );
  }

  Future<List<String>> suggestCities(String q) async {
    if (q.trim().isEmpty) return [];
    final encoded = Uri.encodeQueryComponent(q.trim());

    final url = Uri.parse('$kBaseApi/suggest?q=$encoded');
    final res = await http.get(url);

    if (res.statusCode != 200) return [];
    final data = json.decode(res.body);
    final list = (data['results'] as List?) ?? [];

    return list.map((e) => e['name'] as String).toSet().toList();
  }
}

final repoProvider = Provider((ref) => WeatherRepo());

final weatherByCityProvider =
    FutureProvider.autoDispose.family<WeatherBundle, String>((ref, city) async {
  return ref.read(repoProvider).fetchByCity(city);
});

final suggestProvider =
    FutureProvider.autoDispose.family<List<String>, String>((ref, q) async {
  return ref.read(repoProvider).suggestCities(q);
});


class WeatherBundle {
  final String city;
  final double currentTemp;
  final String description;
  final int weatherCode;
  final double todayMax;
  final double todayMin;
  final List<HourItem> hourly;
  final List<DayItem> daily;

  WeatherBundle({
    required this.city,
    required this.currentTemp,
    required this.description,
    required this.weatherCode,
    required this.todayMax,
    required this.todayMin,
    required this.hourly,
    required this.daily,
  });
}

class HourItem {
  final DateTime time;
  final double temp;
  final int code;
  HourItem(this.time, this.temp, this.code);
}

class DayItem {
  final DateTime date;
  final double tMin;
  final double tMax;
  final int code;
  final int pop;
  DayItem(this.date, this.tMin, this.tMax, this.code, this.pop);
}

String _codeToDesc(int code) {
  if ({0}.contains(code)) return 'Cerah';
  if ({1, 2}.contains(code)) return 'Sebagian Berawan';
  if ({3}.contains(code)) return 'Berawan';
  if ({45, 48}.contains(code)) return 'Berkabut';
  if ({51, 53, 55}.contains(code)) return 'Gerimis';
  if ({61, 63, 65}.contains(code)) return 'Hujan';
  if ({66, 67}.contains(code)) return 'Hujan Beku';
  if ({71, 73, 75, 77}.contains(code)) return 'Salju';
  if ({80, 81, 82}.contains(code)) return 'Hujan Lokal';
  if ({95, 96, 99}.contains(code)) return 'Badai Petir';
  return 'Berawan';
}

IconData _codeToIcon(int code) {
  if ({0}.contains(code)) return Icons.wb_sunny;
  if ({1, 2}.contains(code)) return Icons.wb_cloudy;
  if ({3}.contains(code)) return Icons.cloud;
  if ({45, 48}.contains(code)) return Icons.deblur;
  if ({51, 53, 55}.contains(code)) return Icons.grain;
  if ({61, 63, 65, 80, 81, 82}.contains(code)) return Icons.umbrella;
  if ({95, 96, 99}.contains(code)) return Icons.thunderstorm;
  return Icons.cloud;
}

/* ========================= WIDGET: DASHBOARD LIST ========================= */

class _DashboardList extends ConsumerWidget {
  final AnimationController sunCtrl;
  final bool compact;
  final Future<void> Function(int index, String name) onDeleteAsk;

  const _DashboardList({
    required this.sunCtrl,
    required this.compact,
    required this.onDeleteAsk,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cities = ref.watch(cityListProvider);
    final isWide = MediaQuery.of(context).size.width > 900;

    return ListView.separated(
      padding: EdgeInsets.symmetric(horizontal: isWide ? 8 : 0, vertical: 8),
      itemCount: cities.length,
      separatorBuilder: (_, __) => const SizedBox(height: 18),
      itemBuilder: (context, i) => _CityPanel(
        city: cities[i],
        sunCtrl: sunCtrl,
        canRemove: true,
        index: i,
        compact: compact,
        onDeleteAsk: () => onDeleteAsk(i, cities[i]),
      ),
    );
  }
}

/* ========================= SEARCH BAR ========================= */

class _SearchBarOverlay extends ConsumerStatefulWidget {
  final void Function(String city) onSubmitFocus;
  final VoidCallback onClearFocus;
  final void Function(String city) onAddToDashboard;

  const _SearchBarOverlay({
    super.key,
    required this.onSubmitFocus,
    required this.onClearFocus,
    required this.onAddToDashboard,
  });

  @override
  ConsumerState<_SearchBarOverlay> createState() => _SearchBarOverlayState();
}

class _SearchBarOverlayState extends ConsumerState<_SearchBarOverlay> {
  final TextEditingController c = TextEditingController();
  final FocusNode f = FocusNode();
  String q = '';

  @override
  void dispose() {
    c.dispose();
    f.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final show = f.hasFocus && q.isNotEmpty;
    final suggest = ref.watch(suggestProvider(q));

    return Stack(
      children: [
        Container(
          margin: const EdgeInsets.only(top: 8, bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.25),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              const Icon(Icons.search, color: Colors.white),
              const SizedBox(width: 8),

              Expanded(
                child: TextField(
                  controller: c,
                  focusNode: f,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    hintText: 'Cari kota...',
                    hintStyle: TextStyle(color: Colors.white70),
                  ),
                  onChanged: (v) => setState(() => q = v),
                  onSubmitted: (v) {
                    final city = v.trim();
                    if (city.isEmpty) return;

                    widget.onSubmitFocus(city);
                    c.clear();
                    setState(() => q = '');
                    f.unfocus();
                  },
                ),
              ),

              TextButton(
                onPressed: () {
                  final city = c.text.trim();
                  if (city.isEmpty) return;

                  widget.onAddToDashboard(city);
                  widget.onClearFocus();

                  c.clear();
                  setState(() => q = '');
                  f.unfocus();
                },
                child: const Text('Tambah', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),

        if (show)
          Positioned(
            top: 54,
            left: 0,
            right: 0,
            child: Material(
              color: Colors.transparent,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(blurRadius: 12, color: Colors.black26),
                  ],
                ),
                constraints: const BoxConstraints(maxHeight: 240),
                child: suggest.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, __) => const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Gagal memuat saran'),
                  ),
                  data: (items) => items.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('Tidak ada hasil'),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: items.length,
                          separatorBuilder: (_, __) =>
                              const Divider(height: 1),
                          itemBuilder: (ctx, i) => ListTile(
                            title: Text(items[i]),
                            onTap: () {
                              widget.onSubmitFocus(items[i]);
                              widget.onClearFocus();

                              c.clear();
                              setState(() => q = '');
                              f.unfocus();
                            },
                          ),
                        ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/* ========================= CITY PANEL ========================= */

class _CityPanel extends ConsumerWidget {
  final String city;
  final AnimationController sunCtrl;
  final bool canRemove;
  final int index;
  final bool compact;
  final Future<void> Function()? onDeleteAsk;

  const _CityPanel({
    required this.city,
    required this.sunCtrl,
    required this.canRemove,
    required this.index,
    required this.compact,
    this.onDeleteAsk,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isWide = MediaQuery.of(context).size.width > 900;
    final w = ref.watch(weatherByCityProvider(city));

    return _CardWrap(
      child: w.when(
        loading: () => _LoadingShimmer(height: 120),

        error: (e, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(city,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    shadows: kSoftShadow)),
            const SizedBox(height: 8),
            Text('$e', style: const TextStyle(color: Colors.white70)),
            if (canRemove)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: onDeleteAsk,
                  child: const Text('Hapus',
                      style: TextStyle(color: Colors.white)),
                ),
              )
          ],
        ),

        data: (d) {
          final tBig = '${d.currentTemp.round()}°';
          final detail =
              'T:${d.todayMax.round()}°  R:${d.todayMin.round()}°';

          final mainInfo = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      d.city,
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        shadows: kSoftShadow,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (canRemove)
                    IconButton(
                      onPressed: onDeleteAsk,
                      icon: const Icon(Icons.delete_outline,
                          color: Colors.white),
                    ),
                ],
              ),

              const SizedBox(height: 6),

              Text(
                tBig,
                style: const TextStyle(
                  fontSize: 86,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  shadows: kSoftShadow,
                ),
              ),

              Text(
                d.description,
                style: const TextStyle(
                    fontSize: 16,
                    color: Colors.white,
                    shadows: kSoftShadow),
              ),

              Text(
                detail,
                style: const TextStyle(
                    fontSize: 14,
                    color: Colors.white70,
                    shadows: kSoftShadow),
              ),

              if (!compact) ...[
                const SizedBox(height: 10),
                _HourlyStrip(items: d.hourly),
                const SizedBox(height: 12),
                _DailyList(items: d.daily),
              ],
            ],
          );

          if (isWide) {
            return Row(
              children: [
                Expanded(child: mainInfo),
                const SizedBox(width: 16),
              ],
            );
          }

          return mainInfo;
        },
      ),
    );
  }
}

/* ========================= HOURLY STRIP ========================= */

class _HourlyStrip extends StatelessWidget {
  final List<HourItem> items;
  const _HourlyStrip({required this.items});

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('HH');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.30),
          borderRadius: BorderRadius.circular(16)),
      height: 116,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 16),
        itemBuilder: (context, i) => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(df.format(items[i].time),
                style: const TextStyle(
                    color: Colors.white70, shadows: kSoftShadow)),
            const SizedBox(height: 6),
            Icon(_codeToIcon(items[i].code),
                color: Colors.white, size: 22),
            const SizedBox(height: 6),
            Text('${items[i].temp.round()}°',
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    shadows: kSoftShadow)),
          ],
        ),
      ),
    );
  }
}

/* ========================= DAILY LIST ========================= */

class _DailyList extends StatelessWidget {
  final List<DayItem> items;
  const _DailyList({required this.items});

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('EEE', 'id_ID');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.30),
          borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: items.map((e) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                    child: Text(df.format(e.date),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            shadows: kSoftShadow))),
                Icon(_codeToIcon(e.code),
                    color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Text('${e.pop}%',
                    style: const TextStyle(
                        color: Colors.white70,
                        shadows: kSoftShadow)),
                const SizedBox(width: 16),

                SizedBox(
                  width: 120,
                  child: Stack(
                    children: [
                      Container(
                        height: 6,
                        decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(3)),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor:
                              ((e.tMax - e.tMin).clamp(0, 20)) / 20,
                          child: Container(
                              height: 6,
                              decoration: BoxDecoration(
                                  color: Colors.orangeAccent,
                                  borderRadius:
                                      BorderRadius.circular(3))),
                        ),
                      )
                    ],
                  ),
                ),

                const SizedBox(width: 12),
                Text('${e.tMin.round()}°',
                    style: const TextStyle(
                        color: Colors.white70, shadows: kSoftShadow)),
                const SizedBox(width: 6),
                Text('${e.tMax.round()}°',
                    style: const TextStyle(
                        color: Colors.white, shadows: kSoftShadow)),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

/* ========================= CARD WRAPPER ========================= */

class _CardWrap extends StatelessWidget {
  final Widget child;
  const _CardWrap({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.16),
          borderRadius: BorderRadius.circular(20)),
      child: child,
    );
  }
}

/* ========================= LOADING SHIMMER ========================= */

class _LoadingShimmer extends StatefulWidget {
  final double height;
  const _LoadingShimmer({required this.height});

  @override
  State<_LoadingShimmer> createState() => _LoadingShimmerState();
}

class _LoadingShimmerState extends State<_LoadingShimmer>
    with SingleTickerProviderStateMixin {
  late AnimationController a;

  @override
  void initState() {
    super.initState();
    a = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1200))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: a,
      builder: (_, __) {
        final v = 0.10 + (a.value * 0.12);
        return Container(
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              colors: [
                Colors.white.withOpacity(v),
                Colors.white.withOpacity(v + 0.08),
                Colors.white.withOpacity(v)
              ],
              stops: const [0.1, 0.5, 0.9],
            ),
          ),
        );
      },
    );
  }
}

/* ========================= RAIN BACKGROUND ========================= */

class _RainBackground extends StatefulWidget {
  const _RainBackground();

  @override
  State<_RainBackground> createState() => _RainBackgroundState();
}

class _RainBackgroundState extends State<_RainBackground>
    with SingleTickerProviderStateMixin {
  late AnimationController a;
  final rnd = Random();
  List<_Drop> drops = [];

  @override
  void initState() {
    super.initState();
    a = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1200))
      ..addListener(() => setState(() {}))
      ..repeat();
  }

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    if (drops.isEmpty) {
      final n = (size.width / 8).clamp(40, 140).toInt();
      drops = List.generate(
        n,
        (_) => _Drop(
          rnd.nextDouble() * size.width,
          rnd.nextDouble() * size.height,
          8 + rnd.nextDouble() * 14,
          300 + rnd.nextDouble() * 400,
        ),
      );
    }

    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _RainPainter(drops: drops, t: a.value),
      ),
    );
  }
}

class _Drop {
  double x, y, len, speed;
  _Drop(this.x, this.y, this.len, this.speed);
}

class _RainPainter extends CustomPainter {
  final List<_Drop> drops;
  final double t;

  _RainPainter({required this.drops, required this.t});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x1AFFFFFF)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;

    for (final d in drops) {
      final dy = (t * d.speed) % (size.height + 50);
      final y = (d.y + dy) % (size.height + 50);
      canvas.drawLine(Offset(d.x, y), Offset(d.x, y + d.len), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RainPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.drops != drops;
}
