import Foundation
import SwiftData

enum NewsCategory: String, CaseIterable, Identifiable, Codable {
    case flagship = "Flagship Labs"
    case openSource = "Open-Source Breakthroughs"
    case research = "SOTA Benchmarks"
    case hardware = "AI Hardware / Chips"
    case policy = "Ecosystem & Policy"

    var id: String { rawValue }
    
    var displayName: String { rawValue }

    var systemImage: String {
        switch self {
        case .flagship: return "bolt.fill"
        case .openSource: return "curlybraces"
        case .research: return "chart.bar.doc.horizontal"
        case .hardware: return "cpu"
        case .policy: return "globe.asia.australia.fill"
        }
    }
}

struct RemoteNewsArticle: Codable, Identifiable {
    struct Source: Codable, Hashable {
        let name: String
        let logoURL: URL?
        let link: URL?
    }

    let id: String
    let title: String
    let summary: String
    let publishedAt: Date
    let url: URL
    let category: NewsCategory
    let tags: [String]
    let source: Source
    let impactScore: Double

    func toManagedModel() -> NewsArticle {
        NewsArticle(
            id: id,
            title: title,
            summary: summary,
            detailURL: url,
            publishedAt: publishedAt,
            categoryRawValue: category.rawValue,
            tags: tags,
            sourceName: source.name,
            sourceLink: source.link,
            impactScore: impactScore
        )
    }
}

@Model
final class NewsArticle {
    @Attribute(.unique) var id: String
    var title: String
    var summary: String
    var detailURL: URL
    var publishedAt: Date
    private(set) var categoryRawValue: String
    var tags: [String]
    var sourceName: String
    var sourceLink: URL?
    var impactScore: Double
    var isRead: Bool

    var category: NewsCategory {
        get { NewsCategory(rawValue: categoryRawValue) ?? .flagship }
        set { categoryRawValue = newValue.rawValue }
    }

    init(
        id: String,
        title: String,
        summary: String,
        detailURL: URL,
        publishedAt: Date,
        categoryRawValue: String,
        tags: [String] = [],
        sourceName: String,
        sourceLink: URL?,
        impactScore: Double,
        isRead: Bool = false
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.detailURL = detailURL
        self.publishedAt = publishedAt
        self.categoryRawValue = categoryRawValue
        self.tags = tags
        self.sourceName = sourceName
        self.sourceLink = sourceLink
        self.impactScore = impactScore
        self.isRead = isRead
    }
}
