import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'weather_model.dart';

class WeatherNotifier extends StateNotifier<List<Weather>> {
  WeatherNotifier() : super([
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
final weatherProvider = StateNotifierProvider<WeatherNotifier, List<Weather>>((ref) => WeatherNotifier());
