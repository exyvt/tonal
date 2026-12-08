import Foundation
import SwiftUI
import Combine
import Charts

// MARK: - Dashboard ViewModel

@MainActor
final class DashboardViewModel: ObservableObject {
    @Published var dashboard = DashboardModel()
    @Published var loading = false
    @Published var error: String?

    func loadAll(username: String, bypassCache: Bool = false) async {
        guard !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let cleanUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        loading = true
        error = nil

        do {
            async let userInfoTask = LastFM.shared.userInfo(cleanUsername, bypassCache: bypassCache)
            async let topArtistsLifetimeTask = LastFM.shared.topArtists(cleanUsername, period: "overall", limit: 50, bypassCache: bypassCache)
            async let topAlbumsLifetimeTask = LastFM.shared.topAlbums(cleanUsername, period: "overall", limit: 50, bypassCache: bypassCache)
            async let topTracksLifetimeTask = LastFM.shared.topTracks(cleanUsername, period: "overall", limit: 50, bypassCache: bypassCache)
            async let topArtists30DaysTask = LastFM.shared.topArtists(cleanUsername, period: "1month", limit: 50, bypassCache: bypassCache)
            async let topAlbums30DaysTask = LastFM.shared.topAlbums(cleanUsername, period: "1month", limit: 50, bypassCache: bypassCache)
            async let topTracks30DaysTask = LastFM.shared.topTracks(cleanUsername, period: "1month", limit: 50, bypassCache: bypassCache)
            async let userTagsTask = (try? await LastFM.shared.userTopTags(cleanUsername, limit: 30, bypassCache: bypassCache)) ?? []
            async let recentTracksTask = (try? await LastFM.shared.recent(cleanUsername, limit: 200, bypassCache: bypassCache)) ?? []

            let userInfo = try await userInfoTask
            let topArtistsLifetimeRaw = try await topArtistsLifetimeTask
            let topAlbumsLifetimeRaw = try await topAlbumsLifetimeTask
            let topTracksLifetimeRaw = try await topTracksLifetimeTask
            let topArtists30DaysRaw = try await topArtists30DaysTask
            let topAlbums30DaysRaw = try await topAlbums30DaysTask
            let topTracks30DaysRaw = try await topTracks30DaysTask
            let userTags = await userTagsTask
            let recentTracks = await recentTracksTask

            // Parallel artist mapping
            let topArtistsLifetime = await mapArtists(topArtistsLifetimeRaw)
            let topAlbumsLifetime = topAlbumsLifetimeRaw.map {
                DashboardModel.TopItem(name: $0.name, subtitle: $0.artistName, playcount: $0.plays, imageURL: $0.artworkURL)
            }
            let topTracksLifetime = topTracksLifetimeRaw.map {
                DashboardModel.TopItem(name: $0.name, subtitle: $0.artistName, playcount: $0.plays, imageURL: $0.artworkURL)
            }

            let topArtists30Days = await mapArtists(topArtists30DaysRaw)
            let topAlbums30Days = topAlbums30DaysRaw.map {
                DashboardModel.TopItem(name: $0.name, subtitle: $0.artistName, playcount: $0.plays, imageURL: $0.artworkURL)
            }
            let topTracks30Days = topTracks30DaysRaw.map {
                DashboardModel.TopItem(name: $0.name, subtitle: $0.artistName, playcount: $0.plays, imageURL: $0.artworkURL)
            }

            // Calculate scrobble & time stats
            let totalScrobbles = userInfo.playcount.int
            let registeredDate = userInfo.since
            let daysSinceRegistered = max(1, Calendar.current.dateComponents([.day], from: registeredDate, to: Date()).day ?? 1)
            let lifetimeDailyAverage = Double(totalScrobbles) / Double(daysSinceRegistered)
            let lifetimeHours = (totalScrobbles * 210) / 3600

            // 30 Days stats calculation
            let scrobbles30Days = topTracks30Days.reduce(0) { $0 + $1.playcount }
            let scrobbles30DaysAdjusted = max(scrobbles30Days, topArtists30Days.reduce(0) { $0 + $1.playcount })
            let dailyAverage30Days = Double(scrobbles30DaysAdjusted) / 30.0
            let hours30Days = (scrobbles30DaysAdjusted * 210) / 3600

            // Activity timings from recent tracks
            let (longestStreak, busiestHour, busiestDayName, timeSpectrum, daySplit) = analyzeRecentTracksDetailed(recentTracks)

            let lifetimeStats = DashboardModel.StatsPeriod(
                scrobbles: totalScrobbles,
                dailyAverage: lifetimeDailyAverage,
                longestStreak: longestStreak,
                busiestDayName: busiestDayName,
                busiestHour: busiestHour,
                totalHours: lifetimeHours
            )

            let last30DaysStats = DashboardModel.StatsPeriod(
                scrobbles: scrobbles30DaysAdjusted,
                dailyAverage: dailyAverage30Days,
                longestStreak: min(longestStreak, 30),
                busiestDayName: busiestDayName,
                busiestHour: busiestHour,
                totalHours: hours30Days
            )

            // Milestone calculation
            let nextMilestoneTarget = computeNextMilestone(totalScrobbles)
            let milestone = DashboardModel.Milestone(target: nextMilestoneTarget, current: totalScrobbles)

            // Compute genres & personality
            let genres = await computeGenres(userTags: userTags, topArtists: topArtistsLifetimeRaw)
            let personality = computePersonality(busiestHour: busiestHour, topArtists: topArtistsLifetime, topTracks: topTracks30Days)

            // Compute Expanded Facts & Trivia
            let coolFacts = computeExpandedFacts(
                userInfo: userInfo,
                topArtistsLifetime: topArtistsLifetime,
                topAlbumsLifetime: topAlbumsLifetime,
                topTracksLifetime: topTracksLifetime,
                topArtists30Days: topArtists30Days,
                topAlbums30Days: topAlbums30Days,
                topTracks30Days: topTracks30Days,
                lifetimeStats: lifetimeStats,
                last30DaysStats: last30DaysStats,
                daysSinceRegistered: daysSinceRegistered,
                milestone: milestone,
                daySplit: daySplit
            )

            dashboard = DashboardModel(
                username: cleanUsername,
                country: userInfo.country,
                memberSince: registeredDate,
                totalScrobbles: totalScrobbles,
                avatarURL: userInfo.avatarURL,
                lifetimeStats: lifetimeStats,
                last30DaysStats: last30DaysStats,
                topArtistsLifetime: topArtistsLifetime,
                topAlbumsLifetime: topAlbumsLifetime,
                topTracksLifetime: topTracksLifetime,
                topArtists30Days: topArtists30Days,
                topAlbums30Days: topAlbums30Days,
                topTracks30Days: topTracks30Days,
                genreStats: genres,
                personality: personality,
                coolFacts: coolFacts,
                milestone: milestone,
                timeOfDaySpectrum: timeSpectrum,
                dayTypeSplit: daySplit
            )

        } catch {
            self.error = error.localizedDescription
        }
        loading = false
    }

    private func mapArtists(_ raw: [LFItem]) async -> [DashboardModel.TopItem] {
        await withTaskGroup(of: (Int, DashboardModel.TopItem).self) { group in
            for (index, item) in raw.enumerated() {
                group.addTask {
                    var url = item.artworkURL
                    if url == nil {
                        url = await LastFMArtworkResolver.shared.artistImage(item.name)
                    }
                    return (index, DashboardModel.TopItem(name: item.name, playcount: item.plays, imageURL: url, globalListeners: item.listenerCount))
                }
            }

            var results = [(Int, DashboardModel.TopItem)]()
            for await item in group {
                results.append(item)
            }
            return results.sorted(by: { $0.0 < $1.0 }).map(\.1)
        }
    }

    private func analyzeRecentTracksDetailed(_ tracks: [LFItem]) -> (streak: Int, peakHour: Int?, busiestDay: String?, spectrum: DashboardModel.TimeOfDaySpectrum, daySplit: DashboardModel.DayTypeSplit) {
        let calendar = Calendar.current
        var dayCounts: [String: Int] = [:]
        var hourCounts: [Int: Int] = [:]
        var datesSet = Set<Date>()

        var morningCount = 0
        var afternoonCount = 0
        var eveningCount = 0
        var nightCount = 0

        var weekdayCount = 0
        var weekendCount = 0

        let dayFormatter = DateFormatter()
        dayFormatter.dateFormat = "EEEE"

        for track in tracks {
            if let date = track.playedAt {
                let dayStart = calendar.startOfDay(for: date)
                datesSet.insert(dayStart)

                let hour = calendar.component(.hour, from: date)
                hourCounts[hour, default: 0] += 1

                let dayName = dayFormatter.string(from: date)
                dayCounts[dayName, default: 0] += 1

                switch hour {
                case 6..<12: morningCount += 1
                case 12..<18: afternoonCount += 1
                case 18..<24: eveningCount += 1
                default: nightCount += 1
                }

                let weekday = calendar.component(.weekday, from: date)
                if weekday == 1 || weekday == 7 {
                    weekendCount += 1
                } else {
                    weekdayCount += 1
                }
            }
        }

        let sortedDays = datesSet.sorted()
        var longestStreak = 0
        var currentStreak = 0
        var previousDate: Date?

        for day in sortedDays {
            if let prev = previousDate, calendar.date(byAdding: .day, value: 1, to: prev) == day {
                currentStreak += 1
            } else {
                currentStreak = 1
            }
            longestStreak = max(longestStreak, currentStreak)
            previousDate = day
        }

        let peakHour = hourCounts.max(by: { $0.value < $1.value })?.key
        let busiestDay = dayCounts.max(by: { $0.value < $1.value })?.key

        let totalTimeCount = Double(max(morningCount + afternoonCount + eveningCount + nightCount, 1))
        let spectrum = DashboardModel.TimeOfDaySpectrum(
            morning: (Double(morningCount) / totalTimeCount) * 100.0,
            afternoon: (Double(afternoonCount) / totalTimeCount) * 100.0,
            evening: (Double(eveningCount) / totalTimeCount) * 100.0,
            night: (Double(nightCount) / totalTimeCount) * 100.0
        )

        let totalDayCount = Double(max(weekdayCount + weekendCount, 1))
        let daySplit = DashboardModel.DayTypeSplit(
            weekdayPct: (Double(weekdayCount) / totalDayCount) * 100.0,
            weekendPct: (Double(weekendCount) / totalDayCount) * 100.0
        )

        return (longestStreak, peakHour, busiestDay, spectrum, daySplit)
    }

    private func computeNextMilestone(_ current: Int) -> Int {
        if current < 1_000 { return 1_000 }
        if current < 5_000 { return 5_000 }
        if current < 10_000 { return 10_000 }
        if current < 25_000 { return 25_000 }
        if current < 50_000 { return 50_000 }
        if current < 100_000 { return 100_000 }
        if current < 250_000 { return 250_000 }
        return ((current / 100_000) + 1) * 100_000
    }

    private func computeGenres(userTags: [Tag], topArtists: [LFItem]) async -> [DashboardModel.GenreStats] {
        var rawCounts: [String: Int] = [:]

        for tag in userTags {
            let name = cleanTag(tag.name)
            if isValidGenre(name) {
                rawCounts[name, default: 0] += max(tag.playCount, 10)
            }
        }

        let top5 = Array(topArtists.prefix(5))
        for artist in top5 {
            if let detail = try? await LastFM.shared.artistInfo(artist.name, user: "") {
                if let tags = detail.tags?.items {
                    for t in tags {
                        let name = cleanTag(t.name)
                        if isValidGenre(name) {
                            rawCounts[name, default: 0] += max(artist.plays / 2, 5)
                        }
                    }
                }
            }
        }

        let total = Double(max(rawCounts.values.reduce(0, +), 1))
        let sorted = rawCounts.sorted { $0.value > $1.value }.prefix(6)

        return sorted.map { (genre, count) in
            DashboardModel.GenreStats(
                genre: genre,
                count: count,
                percentage: (Double(count) / total) * 100.0
            )
        }
    }

    private func cleanTag(_ s: String) -> String {
        s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private func isValidGenre(_ tag: String) -> Bool {
        let ignored: Set<String> = ["seen live", "favorites", "favourites", "awesome", "loved", "my favorite", "spotify", "american", "british", "female vocalists", "male vocalists"]
        return !tag.isEmpty && tag.count > 2 && !ignored.contains(tag)
    }

    private func computePersonality(busiestHour: Int?, topArtists: [DashboardModel.TopItem], topTracks: [DashboardModel.TopItem]) -> DashboardModel.Personality {
        if let hour = busiestHour {
            if (22...23).contains(hour) || (0...4).contains(hour) {
                return DashboardModel.Personality(
                    title: "Night Owl Connoisseur",
                    icon: "moon.stars.fill",
                    description: "Your peak listening hours are late into the night. Music keeps you company when the rest of the world is asleep."
                )
            } else if (5...9).contains(hour) {
                return DashboardModel.Personality(
                    title: "Early Bird Listener",
                    icon: "sun.max.fill",
                    description: "You jumpstart your mornings with music. Songs fuel your early hours and set the tone for your day."
                )
            } else if (10...16).contains(hour) {
                return DashboardModel.Personality(
                    title: "Midday Power Listener",
                    icon: "bolt.fill",
                    description: "Music powers your daily workflow and focus. You stream heavily throughout daytime hours."
                )
            }
        }

        if let topTrack = topTracks.first, topTrack.playcount > 30 {
            return DashboardModel.Personality(
                title: "Obsessive Repeater",
                icon: "repeat.circle.fill",
                description: "When a song hits, you put it on repeat until every note is etched into your soul."
            )
        }

        if topArtists.count >= 20 {
            return DashboardModel.Personality(
                title: "Eclectic Explorer",
                icon: "sparkles",
                description: "You have a broad, adventurous music palette, constantly discovering diverse artists and sounds."
            )
        }

        return DashboardModel.Personality(
            title: "Music Devotee",
            icon: "headphones",
            description: "A dedicated listener with deep appreciation for your favorite records and artists."
        )
    }

    private func computeExpandedFacts(
        userInfo: UserInfo,
        topArtistsLifetime: [DashboardModel.TopItem],
        topAlbumsLifetime: [DashboardModel.TopItem],
        topTracksLifetime: [DashboardModel.TopItem],
        topArtists30Days: [DashboardModel.TopItem],
        topAlbums30Days: [DashboardModel.TopItem],
        topTracks30Days: [DashboardModel.TopItem],
        lifetimeStats: DashboardModel.StatsPeriod,
        last30DaysStats: DashboardModel.StatsPeriod,
        daysSinceRegistered: Int,
        milestone: DashboardModel.Milestone,
        daySplit: DashboardModel.DayTypeSplit
    ) -> [DashboardModel.CoolFact] {
        var facts: [DashboardModel.CoolFact] = []

        facts.append(DashboardModel.CoolFact(
            icon: "flag.checkered.circle.fill",
            title: "Milestone Target",
            subtitle: "You are \(String(format: "%.1f", milestone.percentage))% of the way to \(milestone.target.full) scrobbles! Only \(milestone.remaining.full) more to go.",
            category: "Milestones"
        ))

        if let rarest = topArtistsLifetime.filter({ ($0.globalListeners ?? 0) > 0 }).min(by: { ($0.globalListeners ?? 0) < ($1.globalListeners ?? 0) }),
           let listeners = rarest.globalListeners {
            facts.append(DashboardModel.CoolFact(
                icon: "star.fill",
                title: "Hidden Gem Discovery",
                subtitle: "\(rarest.name) is your rarest top artist, with only \(listeners.compact) global listeners on Last.fm!",
                category: "Taste"
            ))
        }

        if let topArtist = topArtistsLifetime.first, lifetimeStats.scrobbles > 0 {
            let pct = (Double(topArtist.playcount) / Double(lifetimeStats.scrobbles)) * 100.0
            facts.append(DashboardModel.CoolFact(
                icon: "heart.fill",
                title: "Top Artist Loyalty",
                subtitle: "\(topArtist.name) accounts for \(String(format: "%.1f", pct))% of all your lifetime scrobbles (\(topArtist.playcount.full) plays).",
                category: "Taste"
            ))
        }

        if daySplit.weekdayPct > 0 || daySplit.weekendPct > 0 {
            let pref = daySplit.weekdayPct > daySplit.weekendPct ? "Monday–Friday" : "Weekends"
            facts.append(DashboardModel.CoolFact(
                icon: "calendar",
                title: "Weekly Listening Habits",
                subtitle: "You listen to music primarily on \(pref) (\(String(format: "%.0f", max(daySplit.weekdayPct, daySplit.weekendPct)))% of your scrobbles).",
                category: "Habits"
            ))
        }

        let daysMusic = lifetimeStats.totalHours / 24
        facts.append(DashboardModel.CoolFact(
            icon: "hourglass",
            title: "Music Marathon Milestone",
            subtitle: "You've listened to ~\(lifetimeStats.totalHours.full) hours of music. That's over \(daysMusic) full days of continuous sound!",
            category: "Milestones"
        ))

        if lifetimeStats.dailyAverage > 0 {
            let minutesPerTrack = (24.0 * 60.0) / lifetimeStats.dailyAverage
            facts.append(DashboardModel.CoolFact(
                icon: "speedometer",
                title: "Scrobble Pace",
                subtitle: "You scrobble an average of \(String(format: "%.1f", lifetimeStats.dailyAverage)) tracks per day — about 1 song every \(Int(minutesPerTrack)) minutes!",
                category: "Habits"
            ))
        }

        if let topAlbum = topAlbums30Days.first ?? topAlbumsLifetime.first, last30DaysStats.scrobbles > 0 {
            let pct = (Double(topAlbum.playcount) / Double(max(last30DaysStats.scrobbles, 1))) * 100.0
            facts.append(DashboardModel.CoolFact(
                icon: "opticaldisc.fill",
                title: "Album Focus",
                subtitle: "'\(topAlbum.name)' by \(topAlbum.subtitle ?? "Artist") represents \(String(format: "%.1f", pct))% of your recent album listens.",
                category: "Taste"
            ))
        }

        let uniqueArtistsCount = Set(topArtists30Days.map(\.name)).count
        if uniqueArtistsCount > 0 {
            facts.append(DashboardModel.CoolFact(
                icon: "music.quaver.fill",
                title: "30-Day Music Variety",
                subtitle: "You listened to \(uniqueArtistsCount) distinct top artists in the past month alone.",
                category: "Exploration"
            ))
        }

        if let peak = lifetimeStats.busiestHour {
            let ampm = peak < 12 ? "AM" : "PM"
            let h = peak % 12 == 0 ? 12 : peak % 12
            facts.append(DashboardModel.CoolFact(
                icon: "clock.badge.checkmark.fill",
                title: "Peak Vibe Hour",
                subtitle: "Your scrobble activity spikes around \(h):00 \(ampm). That's your primary soundtrack window.",
                category: "Habits"
            ))
        }

        let years = max(1, daysSinceRegistered / 365)
        let scrobblesPerYear = lifetimeStats.scrobbles / years
        facts.append(DashboardModel.CoolFact(
            icon: "sparkles.tv.fill",
            title: "Last.fm Legacy",
            subtitle: "You've been scrobbling for \(daysSinceRegistered) days (~\(years) year\(years == 1 ? "" : "s")), averaging \(scrobblesPerYear.full) scrobbles per year!",
            category: "Milestones"
        ))

        return facts
    }
}
