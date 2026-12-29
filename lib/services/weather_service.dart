import 'dart:convert';
import 'package:http/http.dart' as http;

import '../l10n/l10n_helper.dart';
import 'storage_helper.dart' as storage;

class DailyForecast {
  final DateTime date;
  final double maxTempC;
  final double minTempC;
  final int weatherCode;
  final String conditionText;
  final bool isRainy;

  const DailyForecast({
    required this.date,
    required this.maxTempC,
    required this.minTempC,
    required this.weatherCode,
    required this.conditionText,
    required this.isRainy,
  });
}

class WeatherSnapshot {
  final String city;
  final double tempC;
  final double maxTempC;
  final double minTempC;
  final int weatherCode;
  final String conditionText;
  final bool isRainy;
  final String recommendedSeason;
  final bool needsOuterwear;

  const WeatherSnapshot({
    required this.city,
    required this.tempC,
    required this.maxTempC,
    required this.minTempC,
    required this.weatherCode,
    required this.conditionText,
    required this.isRainy,
    required this.recommendedSeason,
    required this.needsOuterwear,
  });

  /// Warm, natural stylist note suited to current weather.
  String get stylistNote {
    if (isRainy && tempC < 13) {
      return AppLocale.pick(
        'Yağmurlu ve serin bir gün — suya dayanıklı bot ve uzun bir dış giyim iyi gider',
        'Rainy and cool out — waterproof boots and a long coat will treat you well',
      );
    }
    if (isRainy) {
      return AppLocale.pick(
        'Yağışlı bir gün, süetlerden kaçınıp trençkot veya ceketle çıkmak en rahatı',
        'Wet weather today — skip the suede and reach for a trench or light jacket',
      );
    }
    if (tempC < 10) {
      return AppLocale.pick(
        'Hava oldukça soğuk, sıcak katmanlar ve kalın bir kaban günü',
        'Quite chilly out — a great day for warm layers and a substantial coat',
      );
    }
    if (tempC < 17) {
      return AppLocale.pick(
        'Biraz serin bir gün, ceket veya trençkotluk tam katman havası',
        'A little crisp today — ideal layering weather for a blazer or trench',
      );
    }
    if (tempC < 24) {
      return AppLocale.pick(
        'Ilık ve ferah bir gün, hafif parçalar öne çıksın',
        'Mild and breezy today — let your lighter pieces take the lead',
      );
    }
    return AppLocale.pick(
      'Sıcak bir gün, nefes alan hafif kumaşlar seni rahat ettirir',
      'Warm day ahead — breathable, airy fabrics will keep you comfortable',
    );
  }

  Map<String, dynamic> toJson() => {
        'city': city,
        'tempC': tempC,
        'condition': conditionText,
        'isRainy': isRainy,
      };
}

/// Open-Meteo tabanlı ücretsiz hava durumu servisi (#12).
class WeatherService {
  static const _cityStorageKey = 'gardrop_weather_city';
  static const defaultCity = 'Istanbul';

  static String getSavedCity() {
    final saved = storage.readLocalValue(_cityStorageKey);
    if (saved == null || saved.trim().isEmpty) return defaultCity;
    return saved.trim();
  }

  static void setSavedCity(String city) {
    final trimmed = city.trim();
    if (trimmed.isNotEmpty) {
      storage.writeLocalValue(_cityStorageKey, trimmed);
    }
  }

  /// Translates a WMO weather code to a localized description and rain flag.
  static ({String text, bool isRainy}) describeWmoCode(int code) {
    if (code == 0) {
      return (
        text: AppLocale.pick('Açık ve güneşli', 'Clear and sunny'),
        isRainy: false,
      );
    }
    if (code <= 3) {
      return (
        text: AppLocale.pick('Parçalı bulutlu', 'Partly cloudy'),
        isRainy: false,
      );
    }
    if (code == 45 || code == 48) {
      return (text: AppLocale.pick('Sisli', 'Foggy'), isRainy: false);
    }
    if (code >= 51 && code <= 67) {
      return (text: AppLocale.pick('Yağmurlu', 'Rainy'), isRainy: true);
    }
    if (code >= 71 && code <= 77) {
      return (text: AppLocale.pick('Karlı', 'Snowy'), isRainy: true);
    }
    if (code >= 80 && code <= 82) {
      return (
        text: AppLocale.pick('Sağanak yağışlı', 'Rain showers'),
        isRainy: true,
      );
    }
    if (code >= 85 && code <= 86) {
      return (
        text: AppLocale.pick('Kar yağışlı', 'Snow showers'),
        isRainy: true,
      );
    }
    if (code >= 95) {
      return (text: AppLocale.pick('Fırtınalı', 'Stormy'), isRainy: true);
    }
    return (text: AppLocale.pick('Bulutlu', 'Cloudy'), isRainy: false);
  }

  static String recommendSeasonForTemp(double tempC) {
    if (tempC >= 24) return 'Yaz';
    if (tempC >= 16) return 'İlkbahar';
    if (tempC >= 9) return 'Sonbahar';
    return 'Kış';
  }

  static Future<WeatherSnapshot?> fetchCurrentWeather({String? city}) async {
    final targetCity = (city ?? getSavedCity()).trim();
    if (targetCity.isEmpty) return null;

    try {
      final geoUri = Uri.parse(
        'https://geocoding-api.open-meteo.com/v1/search?name=${Uri.encodeComponent(targetCity)}&count=1&language=${AppLocale.languageCode}&format=json',
      );
      final geoResp = await http
          .get(geoUri)
          .timeout(const Duration(seconds: 6));
      if (geoResp.statusCode != 200) return null;

      final geoData = json.decode(geoResp.body) as Map<String, dynamic>;
      final results = geoData['results'] as List<dynamic>?;
      if (results == null || results.isEmpty) return null;

      final first = results.first as Map<String, dynamic>;
      final lat = (first['latitude'] as num).toDouble();
      final lon = (first['longitude'] as num).toDouble();
      final resolvedName = (first['name'] as String?) ?? targetCity;

      final wxUri = Uri.parse(
        'https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&current=temperature_2m,weather_code&daily=temperature_2m_max,temperature_2m_min,precipitation_probability_max&timezone=auto&forecast_days=1',
      );
      final wxResp = await http
          .get(wxUri)
          .timeout(const Duration(seconds: 6));
      if (wxResp.statusCode != 200) return null;

      final wxData = json.decode(wxResp.body) as Map<String, dynamic>;
      final current = wxData['current'] as Map<String, dynamic>;
      final daily = wxData['daily'] as Map<String, dynamic>;

      final tempC = (current['temperature_2m'] as num).toDouble();
      final code = (current['weather_code'] as num).toInt();
      final maxTemp =
          ((daily['temperature_2m_max'] as List).first as num).toDouble();
      final minTemp =
          ((daily['temperature_2m_min'] as List).first as num).toDouble();
      final precipProb =
          ((daily['precipitation_probability_max'] as List).first as num?)
              ?.toInt() ??
          0;

      final desc = describeWmoCode(code);
      final isRainy = desc.isRainy || precipProb >= 55;

      return WeatherSnapshot(
        city: resolvedName,
        tempC: tempC,
        maxTempC: maxTemp,
        minTempC: minTemp,
        weatherCode: code,
        conditionText: desc.text,
        isRainy: isRainy,
        recommendedSeason: recommendSeasonForTemp(tempC),
        needsOuterwear: tempC < 19 || isRainy,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<List<DailyForecast>> fetchWeeklyForecast({String? city}) async {
    final targetCity = (city ?? getSavedCity()).trim();
    if (targetCity.isEmpty) return const [];

    try {
      final geoUri = Uri.parse(
        'https://geocoding-api.open-meteo.com/v1/search?name=${Uri.encodeComponent(targetCity)}&count=1&language=${AppLocale.languageCode}&format=json',
      );
      final geoResp = await http
          .get(geoUri)
          .timeout(const Duration(seconds: 6));
      if (geoResp.statusCode != 200) return const [];

      final geoData = json.decode(geoResp.body) as Map<String, dynamic>;
      final results = geoData['results'] as List<dynamic>?;
      if (results == null || results.isEmpty) return const [];

      final first = results.first as Map<String, dynamic>;
      final lat = (first['latitude'] as num).toDouble();
      final lon = (first['longitude'] as num).toDouble();

      final wxUri = Uri.parse(
        'https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max&timezone=auto&forecast_days=7',
      );
      final wxResp = await http
          .get(wxUri)
          .timeout(const Duration(seconds: 6));
      if (wxResp.statusCode != 200) return const [];

      final wxData = json.decode(wxResp.body) as Map<String, dynamic>;
      final daily = wxData['daily'] as Map<String, dynamic>;
      final times = (daily['time'] as List).cast<String>();
      final codes = (daily['weather_code'] as List);
      final maxs = (daily['temperature_2m_max'] as List);
      final mins = (daily['temperature_2m_min'] as List);
      final precips = (daily['precipitation_probability_max'] as List?);

      final out = <DailyForecast>[];
      for (int i = 0; i < times.length; i++) {
        final date = DateTime.tryParse(times[i]);
        if (date == null) continue;
        final code = (codes[i] as num).toInt();
        final desc = describeWmoCode(code);
        final prob = (precips != null && i < precips.length && precips[i] != null)
            ? (precips[i] as num).toInt()
            : 0;
        out.add(
          DailyForecast(
            date: date,
            maxTempC: (maxs[i] as num).toDouble(),
            minTempC: (mins[i] as num).toDouble(),
            weatherCode: code,
            conditionText: desc.text,
            isRainy: desc.isRainy || prob >= 55,
          ),
        );
      }
      return out;
    } catch (_) {
      return const [];
    }
  }
}
