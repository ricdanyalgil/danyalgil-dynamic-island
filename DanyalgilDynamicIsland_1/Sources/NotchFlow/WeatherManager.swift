import Foundation

/// Busca a temperatura atual sem precisar de permissão de localização:
/// localização aproximada por IP (ipapi.co) + previsão do Open-Meteo
/// (ambos gratuitos, sem chave de API).
final class WeatherManager {
    var onUpdate: ((WeatherInfo) -> Void)?

    private var timer: Timer?

    func start() {
        fetch()
        // Atualiza a cada 20 minutos
        timer = Timer.scheduledTimer(withTimeInterval: 1200, repeats: true) { [weak self] _ in
            self?.fetch()
        }
    }

    private func fetch() {
        guard let geoURL = URL(string: "https://ipapi.co/json/") else { return }
        URLSession.shared.dataTask(with: geoURL) { [weak self] data, _, _ in
            guard let self, let data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let lat = json["latitude"] as? Double,
                  let lon = json["longitude"] as? Double
            else { return }
            let city = json["city"] as? String ?? ""
            self.fetchWeather(lat: lat, lon: lon, city: city)
        }.resume()
    }

    private func fetchWeather(lat: Double, lon: Double, city: String) {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(lat)),
            URLQueryItem(name: "longitude", value: String(lon)),
            URLQueryItem(name: "current", value: "temperature_2m,weather_code"),
        ]
        guard let url = components.url else { return }

        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let self, let data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let currentBlock = json["current"] as? [String: Any],
                  let temp = currentBlock["temperature_2m"] as? Double
            else { return }
            let code = currentBlock["weather_code"] as? Int ?? 0
            let info = WeatherInfo(
                temperatureC: temp,
                symbol: Self.symbol(for: code),
                city: city
            )
            DispatchQueue.main.async { self.onUpdate?(info) }
        }.resume()
    }

    /// Mapeia o weather_code (WMO) do Open-Meteo para um SF Symbol.
    private static func symbol(for code: Int) -> String {
        switch code {
        case 0: return "sun.max.fill"
        case 1, 2: return "cloud.sun.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51...57: return "cloud.drizzle.fill"
        case 61...67: return "cloud.rain.fill"
        case 71...77: return "cloud.snow.fill"
        case 80...82: return "cloud.heavyrain.fill"
        case 85, 86: return "cloud.snow.fill"
        case 95...99: return "cloud.bolt.rain.fill"
        default: return "cloud.fill"
        }
    }
}
