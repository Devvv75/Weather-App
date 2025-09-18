import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Model Weather
class Weather {
  final String city;
  final String temp;
  final String aqi;

  Weather({required this.city, required this.temp, required this.aqi});
}

// Provider untuk daftar weather
class WeatherNotifier extends StateNotifier<List<Weather>> {
  WeatherNotifier()
      : super([
          Weather(city: "Jakarta", temp: "34°", aqi: "AQI 55   34° / 26°"),
          Weather(city: "Surabaya", temp: "33°", aqi: "AQI 60   33° / 25°"),
          Weather(city: "Bandung", temp: "28°", aqi: "AQI 45   28° / 22°"),
        ]);

  void updateWeather(int index, Weather newWeather) {
    final newState = [...state];
    newState[index] = newWeather;
    state = newState;
  }
}

// Provider untuk search text
final searchProvider = StateProvider<String>((ref) => "");

// StateNotifierProvider untuk weather list
final weatherProvider =
    StateNotifierProvider<WeatherNotifier, List<Weather>>((ref) {
  return WeatherNotifier();
});

void main() {
  runApp(const ProviderScope(child: WeatherApp()));
}

class WeatherApp extends StatelessWidget {
  const WeatherApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: WeatherHome(),
    );
  }
}

class WeatherHome extends StatefulWidget {
  const WeatherHome({super.key});

  @override
  State<WeatherHome> createState() => _WeatherHomeState();
}

class _WeatherHomeState extends State<WeatherHome>
    with TickerProviderStateMixin {
  late AnimationController _cloudController;
  late Animation<double> _cloudAnimation;

  late AnimationController _sunController;

  @override
  void initState() {
    super.initState();

    _cloudController =
        AnimationController(vsync: this, duration: const Duration(seconds: 3))
          ..repeat(reverse: true);

    _cloudAnimation = Tween<double>(begin: -10, end: 10).animate(
      CurvedAnimation(parent: _cloudController, curve: Curves.easeInOut),
    );

    _sunController =
        AnimationController(vsync: this, duration: const Duration(seconds: 25))
          ..repeat();
  }

  @override
  void dispose() {
    _cloudController.dispose();
    _sunController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF87CEFA), Color(0xFF4682B4)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Stack(
          children: [
            // Awan besar tengah
            Positioned(
              top: 100,
              left: 120,
              child: AnimatedBuilder(
                animation: _cloudAnimation,
                builder: (context, child) {
                  return Transform.translate(
                    offset: Offset(_cloudAnimation.value, 0),
                    child: Icon(
                      Icons.cloud,
                      size: 100,
                      color: Colors.white.withOpacity(0.85),
                    ),
                  );
                },
              ),
            ),

            // Awan kecil kiri
            Positioned(
              top: 160,
              left: 40,
              child: AnimatedBuilder(
                animation: _cloudAnimation,
                builder: (context, child) {
                  return Transform.translate(
                    offset: Offset(_cloudAnimation.value * 0.5, 0),
                    child: Icon(
                      Icons.cloud,
                      size: 60,
                      color: Colors.white.withOpacity(0.7),
                    ),
                  );
                },
              ),
            ),

            // Awan kecil kanan
            Positioned(
              top: 180,
              right: 40,
              child: AnimatedBuilder(
                animation: _cloudAnimation,
                builder: (context, child) {
                  return Transform.translate(
                    offset: Offset(-_cloudAnimation.value * 0.5, 0),
                    child: Icon(
                      Icons.cloud,
                      size: 70,
                      color: Colors.white.withOpacity(0.75),
                    ),
                  );
                },
              ),
            ),

            // Konten di tengah
            Center(
              child: Consumer(
                builder: (context, ref, child) {
                  final cities = ref.watch(weatherProvider);
                  final searchText = ref.watch(searchProvider).toLowerCase();

                  final filteredCities = cities
                      .where((city) =>
                          city.city.toLowerCase().contains(searchText))
                      .toList();

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Search bar
                      Container(
                        margin: const EdgeInsets.symmetric(
                            horizontal: 30, vertical: 20),
                        padding: const EdgeInsets.symmetric(horizontal: 15),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.25),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: TextField(
                          onChanged: (value) {
                            ref.read(searchProvider.notifier).state = value;
                          },
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            hintText: "Enter location",
                            hintStyle: TextStyle(color: Colors.white70),
                            icon: Icon(Icons.search, color: Colors.white),
                          ),
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),

                      // Weather cards
                      Column(
                        children: filteredCities.asMap().entries.map((entry) {
                          int idx = entry.key;
                          Weather city = entry.value;
                          return GestureDetector(
                            onTap: () {
                              ref.read(weatherProvider.notifier).updateWeather(
                                  idx,
                                  Weather(
                                      city: city.city,
                                      temp:
                                          "${Random().nextInt(10) + 25}°",
                                      aqi:
                                          "AQI ${Random().nextInt(100)}   ${Random().nextInt(10) + 25}° / ${Random().nextInt(10) + 20}°"));
                            },
                            child: Container(
                              margin: const EdgeInsets.symmetric(
                                  vertical: 8, horizontal: 30),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 15),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.25),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        city.city,
                                        style: const TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        city.aqi,
                                        style: const TextStyle(
                                            fontSize: 14,
                                            color: Colors.white70),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    city.temp,
                                    style: const TextStyle(
                                      fontSize: 32,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 50),

                      // Matahari muter + label
                      Column(
                        children: [
                          AnimatedBuilder(
                            animation: _sunController,
                            builder: (context, child) {
                              return Transform.rotate(
                                angle: _sunController.value * 2 * pi,
                                child: Icon(Icons.wb_sunny,
                                    size: 90,
                                    color: Colors.orangeAccent.shade200),
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            "Weather",
                            style: TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.bold,
                                color: Colors.white),
                          ),
                          const Text(
                            "#StaySafe",
                            style: TextStyle(fontSize: 14, color: Colors.white70),
                          ),
                        ],
                      )
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
