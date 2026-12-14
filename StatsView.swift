import SwiftUI
import Charts

struct DayPoint: Identifiable {
    let id: String
    let label: String
    let opens: Int
    let focusMinutes: Double
    let resisted: Int
}

struct StatsView: View {
    @EnvironmentObject var store: Store

    private var lastWeek: [DayPoint] {
        let today = DateUtil.startOfDay(Date())
        return (0..<7).reversed().map { back in
            let d = DateUtil.addDays(-back, to: today)
            let s = store.stats(for: d)
            let label = back == 0 ? "Oggi" : d.formatted(.dateTime.weekday(.abbreviated).locale(DateUtil.it))
            return DayPoint(id: DateUtil.key(d), label: label, opens: s.totalOpens,
                            focusMinutes: s.focusSeconds / 60, resisted: s.resisted)
        }
    }

    var body: some View {
        let points = lastWeek
        let today = store.today
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Statistiche")
                        .font(.largeTitle.bold())
                        .foregroundStyle(.white)
                        .padding(.top, 8)

                    Card {
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            VStack(spacing: 14) {
                                Text("Tempo in focus oggi").font(.title2.bold())
                                Text("Il tuo record: \(DateUtil.durationText(store.bestFocusSeconds(now: context.date)))")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(Theme.blue)
                                    .padding(.horizontal, 14).padding(.vertical, 6)
                                    .background(Capsule().fill(Theme.blue.opacity(0.1)))
                                FlipDigits(seconds: Int(store.liveFocusToday(now: context.date)))
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }

                    Card {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Aperture di oggi").font(.title2.bold())
                            Text("\(today.totalOpens) aperture · \(today.resisted) volte hai resistito")
                                .foregroundStyle(.secondary)
                            ForEach(store.state.trackedApps) { app in
                                let opens = store.opensToday(app.name)
                                HStack(spacing: 12) {
                                    Text(app.emoji).font(.title)
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack {
                                            Text(app.name).font(.headline)
                                            Spacer()
                                            Text("\(opens)/\(app.dailyLimit)")
                                                .font(.headline)
                                                .foregroundStyle(opens > app.dailyLimit ? Color.red : Color.primary)
                                        }
                                        ProgressView(value: Double(min(opens, app.dailyLimit)), total: Double(max(app.dailyLimit, 1)))
                                            .tint(opens >= app.dailyLimit ? Color.orange : Theme.sky)
                                    }
                                }
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 16).fill(Color(.systemGray6)))
                            }
                        }
                    }

                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Minuti in focus").font(.title2.bold())
                            Chart(points) { p in
                                BarMark(x: .value("Giorno", p.label), y: .value("Minuti", p.focusMinutes))
                                    .foregroundStyle(Theme.green)
                                    .cornerRadius(6)
                            }
                            .frame(height: 170)
                        }
                    }

                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Aperture concesse").font(.title2.bold())
                            Chart(points) { p in
                                BarMark(x: .value("Giorno", p.label), y: .value("Aperture", p.opens))
                                    .foregroundStyle(Theme.blue)
                                    .cornerRadius(6)
                            }
                            .frame(height: 170)
                        }
                    }

                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Ultimi 7 giorni").font(.title2.bold())
                            LabeledContent("Tempo in focus", value: DateUtil.durationText(points.reduce(0) { $0 + $1.focusMinutes } * 60))
                            LabeledContent("Volte che hai resistito", value: "\(points.reduce(0) { $0 + $1.resisted })")
                            LabeledContent("Aperture concesse", value: "\(points.reduce(0) { $0 + $1.opens })")
                            LabeledContent("Streak attuale", value: "\(store.streak) 🔥")
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
            .background(alignment: .top) { HeaderBackground(height: 300) }
            .background(Theme.bg)
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}
