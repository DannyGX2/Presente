import SwiftUI

struct LeagueView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let now = context.date
            let weekStart = DateUtil.weekStart(now)
            let tier = store.state.leagueTier
            let table = League.standings(weekStart: weekStart, tier: tier,
                                         userXP: store.weeklyXP(weekStart: weekStart),
                                         userName: store.state.userName, now: now)
            let daysLeft = Int(ceil(DateUtil.addDays(7, to: weekStart).timeIntervalSince(now) / 86400))

            ScrollView {
                VStack(spacing: 20) {
                    header(tier: tier, daysLeft: daysLeft)
                    Card {
                        VStack(spacing: 0) {
                            ForEach(Array(table.enumerated()), id: \.element.id) { index, entry in
                                if index == League.promoteCount && tier < League.tiers.count - 1 {
                                    zoneLine("▲ I primi \(League.promoteCount) salgono in \(League.tiers[tier + 1])", color: Theme.green)
                                }
                                if index == table.count - League.demoteCount && tier > 0 {
                                    zoneLine("▼ Gli ultimi \(League.demoteCount) scendono in \(League.tiers[tier - 1])", color: .red)
                                }
                                LeagueRow(rank: index + 1, entry: entry)
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
            .background(alignment: .top) { HeaderBackground(height: 320, gradient: Theme.leagueHeader) }
            .background(Theme.bg)
        }
    }

    private func header(tier: Int, daysLeft: Int) -> some View {
        Card {
            VStack(spacing: 12) {
                HStack(spacing: 10) {
                    ForEach(max(0, tier - 2)...min(League.tiers.count - 1, tier + 2), id: \.self) { t in
                        Text(League.tierEmoji[t])
                            .font(.system(size: t == tier ? 56 : 32))
                            .opacity(t == tier ? 1 : (t < tier ? 0.6 : 0.25))
                            .grayscale(t > tier ? 1 : 0)
                    }
                }
                Text("Lega \(League.tiers[tier])")
                    .font(.largeTitle.bold())
                    .foregroundStyle(Theme.orange)
                Text("I primi \(League.promoteCount) salgono alla lega successiva")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Text(daysLeft == 1 ? "Ultimo giorno" : "\(daysLeft) giorni rimasti")
                    .font(.subheadline.bold())
                    .foregroundStyle(Theme.blue)
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(Capsule().fill(Theme.blue.opacity(0.1)))
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.top, 16)
    }

    private func zoneLine(_ text: String, color: Color) -> some View {
        HStack {
            Rectangle().fill(color.opacity(0.4)).frame(height: 1)
            Text(text).font(.caption.bold()).foregroundStyle(color).fixedSize()
            Rectangle().fill(color.opacity(0.4)).frame(height: 1)
        }
        .padding(.vertical, 8)
    }
}

struct LeagueRow: View {
    let rank: Int
    let entry: LeagueEntry

    private var medal: String? {
        switch rank {
        case 1: return "🥇"
        case 2: return "🥈"
        case 3: return "🥉"
        default: return nil
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            Group {
                if let medal {
                    Text(medal).font(.title2)
                } else {
                    Text("\(rank)").font(.headline).foregroundStyle(Theme.green)
                }
            }
            .frame(width: 32)
            AvatarCircle(name: entry.name)
            Text(entry.isUser ? "\(entry.name) (tu)" : entry.name)
                .font(.headline)
                .lineLimit(1)
            Spacer()
            Text("\(entry.xp) XP")
                .font(.headline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 8)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(entry.isUser ? Theme.sky.opacity(0.18) : Color.clear)
        )
    }
}
