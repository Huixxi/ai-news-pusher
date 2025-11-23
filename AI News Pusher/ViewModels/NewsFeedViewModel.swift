import Foundation
import SwiftData

@MainActor
final class NewsFeedViewModel: ObservableObject {
    enum LoadState {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    @Published private(set) var state: LoadState = .idle
    @Published private(set) var lastSyncedAt: Date?

    private let service: AINewsService
    private let cacheTTL: TimeInterval

    init(service: AINewsService = MockNewsService(), cacheTTL: TimeInterval = 60 * 20) {
        self.service = service
        self.cacheTTL = cacheTTL
    }

    func refreshIfNeeded(context: ModelContext) async {
        if let lastSyncedAt, Date().timeIntervalSince(lastSyncedAt) < cacheTTL {
            return
        }
        await refresh(context: context)
    }

    func refresh(context: ModelContext) async {
        state = .loading
        do {
            let payload = try await service.fetchLatestDigest(for: Date())
            try persist(payload, context: context)
            lastSyncedAt = Date()
            state = .loaded
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    private func persist(_ articles: [RemoteNewsArticle], context: ModelContext) throws {
        let descriptor = FetchDescriptor<NewsArticle>()
        let existing = try context.fetch(descriptor)
        let existingSet = Dictionary(uniqueKeysWithValues: existing.map { ($0.id, $0) })

        // Delete articles older than 7 days to keep cache small
        let cutoff = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? .distantPast
        for article in existing where article.publishedAt < cutoff {
            context.delete(article)
        }

        for remote in articles {
            if let cached = existingSet[remote.id] {
                cached.title = remote.title
                cached.summary = remote.summary
                cached.category = remote.category
                cached.detailURL = remote.url
                cached.publishedAt = remote.publishedAt
                cached.tags = remote.tags
                cached.sourceName = remote.source.name
                cached.sourceLink = remote.source.link
                cached.impactScore = remote.impactScore
            } else {
                context.insert(remote.toManagedModel())
            }
        }

        try context.save()
    }
}
