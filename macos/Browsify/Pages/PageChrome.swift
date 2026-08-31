import SwiftUI
import BrowsifyKernel

struct PageShell<Content: View>: View {
    var eyebrow: String
    var title: String
    var intro: String
    var metrics: [(String, String, String)]
    @ViewBuilder var content: Content
    @Environment(\.browsifyPalette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .top, spacing: 24) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(eyebrow.uppercased())
                            .font(.system(size: 12, weight: .semibold))
                            .tracking(1.1)
                            .foregroundStyle(palette.accent)
                        Text(title)
                            .font(.system(size: 34, weight: .semibold, design: .serif))
                            .foregroundStyle(palette.text)
                        Text(intro)
                            .font(.system(size: 15))
                            .foregroundStyle(palette.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(spacing: 10) {
                        ForEach(metrics, id: \.0) { item in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.0)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(palette.muted)
                                Text(item.1)
                                    .font(.system(size: 18, weight: .semibold))
                                Text(item.2)
                                    .font(.system(size: 12))
                                    .foregroundStyle(palette.muted)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(palette.panel)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                    }
                    .frame(width: 280)
                }

                content
            }
            .padding(28)
        }
        .background(palette.bg)
    }
}

struct InsightCard: View {
    var eyebrow: String
    var title: String
    var bodyText: String
    var actionTitle: String?
    var action: (() -> Void)?
    @Environment(\.browsifyPalette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(eyebrow.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(palette.accent)
            Text(title)
                .font(.system(size: 16, weight: .semibold))
            Text(bodyText)
                .font(.system(size: 13))
                .foregroundStyle(palette.muted)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(BrowsifyButtonStyle(kind: .secondary))
                    .padding(.top, 6)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.panel)
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(palette.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct BrowsifyButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, ghost }
    var kind: Kind = .primary
    @Environment(\.browsifyPalette) private var palette

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 14)
            .frame(height: 36)
            .foregroundStyle(kind == .primary ? palette.accentContrast : palette.text)
            .background(background)
            .clipShape(Capsule())
            .opacity(configuration.isPressed ? 0.85 : 1)
    }

    private var background: Color {
        switch kind {
        case .primary: return palette.accent
        case .secondary: return palette.surface
        case .ghost: return .clear
        }
    }
}
