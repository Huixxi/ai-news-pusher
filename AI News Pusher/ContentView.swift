//
//  ContentView.swift
//  AI News Pusher
//
//  Created by Hu on 2025/11/23.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Query(sort: \NewsArticle.publishedAt, order: .reverse) private var storedArticles: [NewsArticle]

    @StateObject private var viewModel: NewsFeedViewModel
    @State private var selectedCategory: NewsCategory?
    @State private var searchText: String = ""
    @State private var showingNotificationsTip = false

    private let notificationScheduler = NotificationScheduler()

    init(service: AINewsService = MockNewsService()) {
        _viewModel = StateObject(wrappedValue: NewsFeedViewModel(service: service))
    }

    var body: some View {
        NavigationStack {
            contentBody
                .navigationTitle("AI News Digest")
                .toolbar { toolbarContent }
                .alert("开启提醒", isPresented: $showingNotificationsTip) {
                    Button("允许") {
                        Task { await scheduleNotifications() }
                    }
                    Button("取消", role: .cancel) { showingNotificationsTip = false }
                } message: {
                    Text("每天上午为你推送一条最前沿 AI 资讯速览")
                }
        }
        .searchable(text: $searchText, prompt: "搜索模型、公司或芯片…")
        .refreshable { await refresh() }
        .task { await viewModel.refreshIfNeeded(context: modelContext) }
    }

    @ViewBuilder
    private var contentBody: some View {
        if storedArticles.isEmpty && isLoading {
            ProgressView("正在刷新最新资讯…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if storedArticles.isEmpty {
            EmptyStateView(refreshAction: { await refresh() })
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            List {
                categoryFilter

                ForEach(groupedArticles) { group in
                    Section(header: sectionHeader(for: group.category)) {
                        ForEach(group.articles) { article in
                            ArticleRowView(article: article)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    openURL(article.detailURL)
                                    markAsRead(article)
                                }
                        }
                    }
                }
            }
            .adaptiveListStyle()
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button {
                Task { await refresh() }
            } label: {
                Label("刷新", systemImage: "arrow.clockwise")
            }
            .disabled(isLoading)
        }

        ToolbarItem(placement: .automatic) {
            Button {
                showingNotificationsTip = true
            } label: {
                Label("提醒设置", systemImage: "bell")
            }
        }
    }
    
    private var isLoading: Bool {
        if case .loading = viewModel.state {
            return true
        }
        return false
    }

    @ViewBuilder
    private var categoryFilter: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                categoryChip(for: nil, label: "全部")

                ForEach(NewsCategory.allCases, id: \.self) { category in
                    categoryChip(for: category, label: category.displayName)
                }
            }
            .padding(.horizontal)
        }
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
    }

    private func categoryChip(for category: NewsCategory?, label: String) -> some View {
        Button {
            withAnimation {
                selectedCategory = category
            }
        } label: {
            Text(label)
                .font(.subheadline)
                .fontWeight(selectedCategory == category ? .semibold : .regular)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(
                    selectedCategory == category
                        ? Color(nsColor: .controlAccentColor)
                        : Color(nsColor: .controlBackgroundColor)
                )
                .foregroundColor(
                    selectedCategory == category
                        ? .white
                        : Color(nsColor: .labelColor)
                )
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
                        .opacity(selectedCategory == category ? 0 : 1)
                )
        }
        .buttonStyle(.plain)
    }

    private func sectionHeader(for category: NewsCategory) -> some View {
        HStack {
            Text(category.displayName)
                .font(.headline)

            Spacer()

            if let score = averageImpactScore(for: category) {
                Text(String(format: "%.1f", score))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(nsColor: .controlBackgroundColor))
                    .clipShape(Capsule())
            }
        }
    }

    // MARK: - Computed Properties

    private var filteredArticles: [NewsArticle] {
        var articles = storedArticles

        if let category = selectedCategory {
            articles = articles.filter { $0.category == category }
        }

        if !searchText.isEmpty {
            articles = articles.filter { article in
                article.title.localizedCaseInsensitiveContains(searchText) ||
                article.summary.localizedCaseInsensitiveContains(searchText) ||
                article.tags.contains { $0.localizedCaseInsensitiveContains(searchText) }
            }
        }

        return articles
    }

    private var groupedArticles: [ArticleGroup] {
        let grouped = Dictionary(grouping: filteredArticles) { $0.category }
        return grouped.map { ArticleGroup(category: $0.key, articles: $0.value) }
            .sorted { $0.category.rawValue < $1.category.rawValue }
    }

    // MARK: - Helper Methods

    private func averageImpactScore(for category: NewsCategory) -> Double? {
        let articles = filteredArticles.filter { $0.category == category }
        guard !articles.isEmpty else { return nil }
        let sum = articles.reduce(0) { $0 + $1.impactScore }
        return sum / Double(articles.count)
    }

    private func markAsRead(_ article: NewsArticle) {
        article.isRead = true
        try? modelContext.save()
    }

    private func refresh() async {
        await viewModel.refresh(context: modelContext)
    }

    private func scheduleNotifications() async {
        await notificationScheduler.scheduleDailyDigest(at: 9, minute: 0)
    }
}

// MARK: - Supporting Types

struct ArticleGroup: Identifiable {
    var id: String { category.rawValue }
    let category: NewsCategory
    let articles: [NewsArticle]
}

struct EmptyStateView: View {
    let refreshAction: () async -> Void

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "newspaper")
                .font(.system(size: 60))
                .foregroundStyle(.secondary)

            Text("暂无资讯")
                .font(.title2)
                .fontWeight(.semibold)

            Text("下拉刷新获取最新 AI 资讯")
                .font(.body)
                .foregroundStyle(.secondary)

            Button {
                Task { await refreshAction() }
            } label: {
                Text("立即刷新")
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}

// MARK: - View Extensions

extension View {
    @ViewBuilder
    func adaptiveListStyle() -> some View {
        if #available(macOS 15, *) {
            self.listStyle(.inset)
        } else {
            self.listStyle(.sidebar)
        }
    }
}

#Preview("Main Content") {
    ContentView(service: MockNewsService())
        .modelContainer(for: NewsArticle.self, inMemory: true)
}
