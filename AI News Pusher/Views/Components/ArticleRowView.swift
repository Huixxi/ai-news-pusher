import SwiftUI

struct ArticleRowView: View {
    let article: NewsArticle

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: article.category.systemImage)
                    .font(.title3)
                    .foregroundStyle(.primary)
                    .frame(width: 32, height: 32)
                    .padding(6)
                    .background(Color.accentColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 4) {
                    Text(article.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                    HStack {
                        Text(article.sourceName)
                        Text(article.publishedAt, style: .relative)
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                Spacer()
                if !article.isRead {
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 10, height: 10)
                }
            }

            Text(article.summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(3)

            if !article.tags.isEmpty {
                FlexibleTagView(tags: article.tags)
            }
        }
        .padding(.vertical, 12)
    }
}

private struct FlexibleTagView: View {
    let tags: [String]

    var body: some View {
        FlowLayout(alignment: .leading, spacing: 6) {
            ForEach(tags, id: \.self) { tag in
                Text(tag)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .foregroundStyle(Color.accentColor)
                    .background(Color.accentColor.opacity(0.12), in: Capsule())
            }
        }
    }
}

struct FlowLayout<Content: View>: View {
    let alignment: HorizontalAlignment
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    init(alignment: HorizontalAlignment = .leading, spacing: CGFloat = 8, @ViewBuilder content: @escaping () -> Content) {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        GeometryReader { geometry in
            self.generateContent(in: geometry)
        }
        .frame(minHeight: 10)
    }

    private func generateContent(in geometry: GeometryProxy) -> some View {
        var width = CGFloat.zero
        var height = CGFloat.zero
        let maxWidth = geometry.size.width

        return ZStack(alignment: Alignment(horizontal: alignment, vertical: .top)) {
            content()
                .alignmentGuide(.leading) { dimension in
                    if width + dimension.width > maxWidth {
                        width = 0
                        height -= dimension.height + spacing
                    }
                    let result = width
                    width += dimension.width + spacing
                    return result
                }
                .alignmentGuide(.top) { dimension in
                    let result = height
                    if dimension.height != 0 {
                        height -= dimension.height + spacing
                    }
                    return result
                }
        }
    }
}

#Preview {
    let article = NewsArticle(
        id: UUID().uuidString,
        title: "示例文章标题",
        summary: "这是一个用于预览的摘要，展示文本布局效果。",
        detailURL: URL(string: "https://example.com")!,
        publishedAt: .now,
        categoryRawValue: NewsCategory.flagship.rawValue,
        tags: ["OpenAI", "Agent"],
        sourceName: "示例来源",
        sourceLink: nil,
        impactScore: 0.8
    )
    return ArticleRowView(article: article)
        .padding()
}
