import SwiftUI

enum Theme {
    static let blue = Color(red: 0.09, green: 0.23, blue: 0.95)
    static let sky = Color(red: 0.38, green: 0.62, blue: 1.0)
    static let green = Color(red: 0.30, green: 0.64, blue: 0.20)
    static let orange = Color(red: 0.95, green: 0.62, blue: 0.30)
    static let bg = Color(.systemGroupedBackground)
    static var header: LinearGradient {
        LinearGradient(colors: [blue, sky], startPoint: .top, endPoint: .bottom)
    }
    static var leagueHeader: LinearGradient {
        LinearGradient(colors: [orange, Color(red: 0.99, green: 0.85, blue: 0.62)], startPoint: .top, endPoint: .bottom)
    }
}

struct HeaderBackground: View {
    var height: CGFloat
    var gradient: LinearGradient = Theme.header

    var body: some View {
        gradient
            .frame(height: height)
            .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 48, bottomTrailingRadius: 48))
            .ignoresSafeArea(edges: .top)
    }
}

struct Card<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        content
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
            .shadow(color: .black.opacity(0.07), radius: 10, y: 4)
    }
}

struct BigButtonStyle: ButtonStyle {
    var color: Color = Theme.blue

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title3.bold())
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous).fill(color)
            )
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.black.opacity(0.25))
                    .offset(y: configuration.isPressed ? 0 : 4)
            )
            .offset(y: configuration.isPressed ? 4 : 0)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct StreakPill: View {
    let value: Int
    var body: some View {
        HStack(spacing: 6) {
            Text("🔥")
            Text("\(value)").font(.title3.bold())
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(Capsule().fill(Color(red: 1, green: 0.93, blue: 0.88)))
        .foregroundStyle(.black)
    }
}

struct XPPill: View {
    let value: Int
    var body: some View {
        HStack(spacing: 6) {
            Text("⚡️")
            Text("\(value) XP").font(.title3.bold())
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(Capsule().fill(Color(red: 1, green: 0.97, blue: 0.87)))
        .foregroundStyle(.black)
    }
}

struct XPBadge: View {
    let xp: Int
    var body: some View {
        Text("⚡️ +\(xp) XP")
            .font(.subheadline.bold())
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Capsule().fill(Color(red: 1, green: 0.96, blue: 0.84)))
            .foregroundStyle(.black)
    }
}

struct FlipDigits: View {
    let seconds: Int

    var body: some View {
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        HStack(alignment: .top, spacing: 6) {
            box(h, "Ore")
            colon
            box(m, "Minuti")
            colon
            box(s, "Secondi")
        }
    }

    private var colon: some View {
        Text(":")
            .font(.system(size: 40, weight: .black, design: .rounded))
            .foregroundStyle(.secondary)
            .padding(.top, 12)
    }

    private func box(_ v: Int, _ label: String) -> some View {
        VStack(spacing: 6) {
            Text(String(format: "%02d", v))
                .font(.system(size: 50, weight: .black, design: .rounded))
                .monospacedDigit()
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(.systemGray6)))
                .overlay(Rectangle().fill(Color.black.opacity(0.06)).frame(height: 1))
            Text(label).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
        }
    }
}

struct WeekStrip: View {
    @EnvironmentObject var store: Store

    var body: some View {
        let today = DateUtil.startOfDay(Date())
        HStack(spacing: 6) {
            ForEach(-3...3, id: \.self) { off in
                let d = DateUtil.addDays(off, to: today)
                DayBubble(date: d, status: store.status(for: d), isToday: off == 0)
            }
        }
    }
}

struct DayBubble: View {
    let date: Date
    let status: DayStatus
    let isToday: Bool

    private var color: Color {
        switch status {
        case .success, .inProgress: return Theme.green
        case .failed: return .red
        case .future, .before: return Color(.systemGray3)
        }
    }

    private var symbol: String {
        switch status {
        case .success, .inProgress: return "checkmark"
        case .failed: return "xmark"
        case .future: return "checkmark"
        case .before: return "minus"
        }
    }

    var body: some View {
        VStack(spacing: 4) {
            Text(date.formatted(.dateTime.weekday(.abbreviated).locale(DateUtil.it)))
                .font(.caption2.weight(.semibold))
            Text(date.formatted(.dateTime.day()))
                .font(.subheadline.bold())
            ZStack {
                Circle().fill(color)
                Image(systemName: symbol)
                    .font(.system(size: isToday ? 18 : 13, weight: .black))
                    .foregroundStyle(.white)
            }
            .frame(width: isToday ? 40 : 30, height: isToday ? 40 : 30)
        }
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(Capsule().fill(isToday ? Color.white : Color.white.opacity(0.22)))
        .foregroundStyle(isToday ? Theme.blue : Color.white)
    }
}

struct AvatarCircle: View {
    let name: String
    var size: CGFloat = 44

    private var color: Color {
        let palette: [Color] = [.pink, .green, .blue, .orange, .purple, .teal, .indigo, .mint]
        let sum = name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return palette[sum % palette.count].opacity(0.45)
    }

    var body: some View {
        Text(String(name.prefix(1)).uppercased())
            .font(.system(size: size * 0.45, weight: .bold, design: .rounded))
            .frame(width: size, height: size)
            .background(Circle().fill(color))
            .foregroundStyle(.black)
    }
}
