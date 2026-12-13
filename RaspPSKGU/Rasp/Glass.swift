import SwiftUI

// MARK: - Фон

/// Тёмный фон с мягкими цветными пятнами — сквозь него «преломляется» стекло.
struct AuroraBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Theme.deep, Color(red: 0.02, green: 0.02, blue: 0.04)],
                startPoint: .top,
                endPoint: .bottom
            )

            Circle()
                .fill(
                    RadialGradient(
                        colors: [Theme.accent.opacity(0.55), Theme.accent.opacity(0)],
                        center: .center,
                        startRadius: 0,
                        endRadius: 280
                    )
                )
                .frame(width: 560, height: 560)
                .blur(radius: 60)
                .offset(x: -150, y: -260)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [Theme.violet.opacity(0.45), Theme.violet.opacity(0)],
                        center: .center,
                        startRadius: 0,
                        endRadius: 260
                    )
                )
                .frame(width: 520, height: 520)
                .blur(radius: 80)
                .offset(x: 170, y: 60)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [Theme.accentLight.opacity(0.22), Theme.accentLight.opacity(0)],
                        center: .center,
                        startRadius: 0,
                        endRadius: 220
                    )
                )
                .frame(width: 440, height: 440)
                .blur(radius: 70)
                .offset(x: -60, y: 430)
        }
        .ignoresSafeArea()
    }
}

// MARK: - Стеклянная карточка

struct GlassCard<Content: View>: View {
    var cornerRadius: CGFloat
    var tint: Color
    var interactive: Bool
    let content: Content

    init(
        cornerRadius: CGFloat = Theme.corner,
        tint: Color = .clear,
        interactive: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.cornerRadius = cornerRadius
        self.tint = tint
        self.interactive = interactive
        self.content = content()
    }

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(glass, in: .rect(cornerRadius: cornerRadius))
    }

    private var glass: Glass {
        var effect = Glass.regular.tint(tint)
        if interactive { effect = effect.interactive() }
        return effect
    }
}

// MARK: - Мелкие элементы

struct Chip: View {
    let text: String
    var icon: String?
    var tint: Color = .white.opacity(0.1)

    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon).font(.system(size: 10, weight: .semibold))
            }
            Text(text).font(.system(size: 12, weight: .semibold, design: .rounded))
        }
        .foregroundStyle(.white.opacity(0.85))
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(tint, in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.08), lineWidth: 1))
    }
}

struct SectionTitle: View {
    let title: String

    var body: some View {
        Text(title.uppercased())
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .tracking(1.2)
            .foregroundStyle(.white.opacity(0.45))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 6)
    }
}

/// Полупрозрачная строка «ключ — значение» для настроек.
struct InfoRow: View {
    let title: String
    let value: String
    var icon: String?

    var body: some View {
        HStack(spacing: 12) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.accentLight)
                    .frame(width: 22)
            }
            Text(title)
                .font(.system(size: 15, weight: .medium, design: .rounded))
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 14, design: .rounded))
                .foregroundStyle(.white.opacity(0.55))
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 9)
    }
}
