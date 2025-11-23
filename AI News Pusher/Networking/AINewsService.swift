import Foundation

protocol AINewsService {
    func fetchLatestDigest(for date: Date) async throws -> [RemoteNewsArticle]
}

struct NewsAPIConfiguration {
    let baseURL: URL
    let apiKey: String
    let locale: String

    init(baseURL: URL, apiKey: String, locale: String = "global") {
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.locale = locale
    }
}

enum NewsServiceError: LocalizedError {
    case invalidURL
    case decodingFailed
    case emptyPayload
    case underlying(Error)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "无法构建资讯接口 URL"
        case .decodingFailed:
            return "解析资讯数据失败"
        case .emptyPayload:
            return "今日暂未抓取到新的资讯"
        case .underlying(let error):
            return error.localizedDescription
        }
    }
}

struct RESTNewsService: AINewsService {
    private let configuration: NewsAPIConfiguration
    private let urlSession: URLSession
    private let decoder: JSONDecoder

    init(configuration: NewsAPIConfiguration, session: URLSession = .shared) {
        self.configuration = configuration
        self.urlSession = session
        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601
    }

    func fetchLatestDigest(for date: Date) async throws -> [RemoteNewsArticle] {
        guard var components = URLComponents(url: configuration.baseURL, resolvingAgainstBaseURL: false) else {
            throw NewsServiceError.invalidURL
        }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        components.path = "/v1/digest"
        components.queryItems = [
            URLQueryItem(name: "date", value: formatter.string(from: date)),
            URLQueryItem(name: "locale", value: configuration.locale)
        ]
        guard let url = components.url else {
            throw NewsServiceError.invalidURL
        }
        var request = URLRequest(url: url)
        request.addValue("Bearer \(configuration.apiKey)", forHTTPHeaderField: "Authorization")
        request.addValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await urlSession.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
                throw NewsServiceError.underlying(URLError(.badServerResponse))
            }
            let payload = try decoder.decode([RemoteNewsArticle].self, from: data)
            guard !payload.isEmpty else { throw NewsServiceError.emptyPayload }
            return payload
        } catch let decodingError as DecodingError {
            throw NewsServiceError.underlying(decodingError)
        } catch {
            throw NewsServiceError.underlying(error)
        }
    }
}

struct MockNewsService: AINewsService {
    func fetchLatestDigest(for date: Date) async throws -> [RemoteNewsArticle] {
        let now = Date()
        return [
            RemoteNewsArticle(
                id: "openai-o4-mini",
                title: "OpenAI 推出 O4 Mini，专为移动端 Agent 调度优化",
                summary: "新的 O4 Mini 模型支持 20+ Top-1 代码基准，延迟降低 35% 并内置 ReAct 规划能力。",
                publishedAt: now.addingTimeInterval(-6 * 60 * 60),
                url: URL(string: "https://openai.com/blog/o4-mini")!,
                category: .flagship,
                tags: ["OpenAI", "Agent", "生产部署"],
                source: .init(name: "OpenAI Research", logoURL: nil, link: URL(string: "https://openai.com/blog")),
                impactScore: 0.92
            ),
            RemoteNewsArticle(
                id: "hf-mamba-v3",
                title: "Hugging Face 发布 Mamba-V3 12B 并开源训练流水线",
                summary: "新增 8K/16K context 配置，配套 Optimum-FlashAttention 自动加速，训练日志和权重同步上架。",
                publishedAt: now.addingTimeInterval(-4 * 60 * 60),
                url: URL(string: "https://huggingface.co/blog/mamba-v3")!,
                category: .openSource,
                tags: ["Hugging Face", "Mamba", "FlashAttention"],
                source: .init(name: "Hugging Face", logoURL: nil, link: URL(string: "https://huggingface.co/blog")),
                impactScore: 0.87
            ),
            RemoteNewsArticle(
                id: "nvidia-blackwell-2",
                title: "NVIDIA Blackwell 2 GPU 正式交付，配套 NVSwitch 6",
                summary: "第二代 Blackwell 采用 3nm 工艺，FP8 吞吐翻倍并首次开放原生光互连。",
                publishedAt: now.addingTimeInterval(-2 * 60 * 60),
                url: URL(string: "https://developer.nvidia.com/blog/blackwell-2")!,
                category: .hardware,
                tags: ["NVIDIA", "GPU", "Blackwell"],
                source: .init(name: "NVIDIA Developer", logoURL: nil, link: URL(string: "https://developer.nvidia.com/blog")),
                impactScore: 0.95
            )
        ]
    }
}
