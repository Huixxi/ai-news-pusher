//
//  AI_News_PusherApp.swift
//  AI News Pusher
//
//  Created by Hu on 2025/11/23.
//

import SwiftUI
import SwiftData

@main
struct AI_News_PusherApp: App {
    private let newsService = NewsServiceFactory.make()
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            NewsArticle.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView(service: newsService)
        }
        .modelContainer(sharedModelContainer)
    }
}
