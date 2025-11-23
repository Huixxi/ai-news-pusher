import Foundation

struct NewsServiceFactory {
    static func make() -> AINewsService {
        guard let configuration = loadConfiguration() else {
            return MockNewsService()
        }
        return RESTNewsService(configuration: configuration)
    }

    private static func loadConfiguration() -> NewsAPIConfiguration? {
        guard let url = Bundle.main.url(forResource: "NewsServiceConfig", withExtension: "plist"),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        do {
            let decoder = PropertyListDecoder()
            let payload = try decoder.decode(ConfigurationPayload.self, from: data)
            return NewsAPIConfiguration(baseURL: payload.baseURL, apiKey: payload.apiKey, locale: payload.locale)
        } catch {
            print("Failed to decode NewsServiceConfig.plist: \(error)")
            return nil
        }
    }

    private struct ConfigurationPayload: Codable {
        let baseURL: URL
        let apiKey: String
        let locale: String
    }
}
