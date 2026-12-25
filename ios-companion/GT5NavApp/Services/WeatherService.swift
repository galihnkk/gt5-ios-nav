import Foundation

/// Zero-API-key live weather & rain probability alerts via Open-Meteo.
public enum WeatherService {
    public static func fetchWeather(at coord: GeoCoordinate) async -> WeatherInfo? {
        let urlStr = "https://api.open-meteo.com/v1/forecast?latitude=\(coord.latitude)&longitude=\(coord.longitude)&current=temperature_2m,weather_code,wind_speed_10m&hourly=precipitation_probability&forecast_days=1&timezone=auto"
        guard let url = URL(string: urlStr) else { return nil }
        var req = URLRequest(url: url, timeoutInterval: 8)
        req.setValue(SharedConstants.userAgent, forHTTPHeaderField: "User-Agent")

        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let current = root["current"] as? [String: Any] else {
            return nil
        }

        let temp = current["temperature_2m"] as? Double ?? 28
        let code = current["weather_code"] as? Int ?? 0
        let wind = current["wind_speed_10m"] as? Double ?? 0

        var rainProb = 0
        if let hourly = root["hourly"] as? [String: Any],
           let probs = hourly["precipitation_probability"] as? [Int], !probs.isEmpty {
            let hour = Calendar.current.component(.hour, from: Date())
            let sliceEnd = min(probs.count, hour + 2)
            let sliceStart = min(hour, max(0, probs.count - 1))
            if sliceStart < sliceEnd {
                rainProb = probs[sliceStart..<sliceEnd].max() ?? 0
            } else {
                rainProb = probs.first ?? 0
            }
        }

        return WeatherInfo(
            tempC: temp,
            rainProbPct: rainProb,
            windKmh: wind,
            weatherCode: code,
            updatedAt: Date()
        )
    }
}
