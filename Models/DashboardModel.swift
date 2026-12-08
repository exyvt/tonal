import Foundation
import SwiftUI
import Combine
import Charts

// MARK: - Dashboard Data Models

struct DashboardModel {
    struct StatsPeriod {
        var scrobbles: Int
        var dailyAverage: Double
        var longestStreak: Int
        var busiestDayName: String?
        var busiestHour: Int?
        var totalHours: Int
    }

    struct TopItem: Identifiable, Hashable {
        let id = UUID()
        let name: String
        let subtitle: String?
        let playcount: Int
        let imageURL: URL?
        let globalListeners: Int?

        init(name: String, subtitle: String? = nil, playcount: Int, imageURL: URL? = nil, globalListeners: Int? = nil) {
            self.name = name
            self.subtitle = subtitle
            self.playcount = playcount
            self.imageURL = imageURL
            self.globalListeners = globalListeners
        }
    }

    struct GenreStats: Identifiable, Hashable {
        let id = UUID()
        let genre: String
        let count: Int
        let percentage: Double
    }

    struct Personality: Hashable {
        let title: String
        let icon: String
        let description: String
    }

    struct CoolFact: Identifiable, Hashable {
        let id = UUID()
        let icon: String
        let title: String
        let subtitle: String
        let category: String
    }

    struct Milestone: Hashable {
        let target: Int
        let current: Int
        var percentage: Double { min(max((Double(current) / Double(target)) * 100.0, 0), 100) }
        var remaining: Int { max(target - current, 0) }
    }

    struct TimeOfDaySpectrum: Hashable {
        var morning: Double = 0   // 6 AM - 12 PM
        var afternoon: Double = 0 // 12 PM - 6 PM
        var evening: Double = 0   // 6 PM - 12 AM
        var night: Double = 0     // 12 AM - 6 AM
    }

    struct DayTypeSplit: Hashable {
        var weekdayPct: Double = 0
        var weekendPct: Double = 0
    }

    var username: String = ""
    var country: String?
    var memberSince: Date?
    var totalScrobbles: Int = 0
    var avatarURL: URL?

    var lifetimeStats = StatsPeriod(scrobbles: 0, dailyAverage: 0, longestStreak: 0, busiestDayName: nil, busiestHour: nil, totalHours: 0)
    var last30DaysStats = StatsPeriod(scrobbles: 0, dailyAverage: 0, longestStreak: 0, busiestDayName: nil, busiestHour: nil, totalHours: 0)

    var topArtistsLifetime: [TopItem] = []
    var topAlbumsLifetime: [TopItem] = []
    var topTracksLifetime: [TopItem] = []

    var topArtists30Days: [TopItem] = []
    var topAlbums30Days: [TopItem] = []
    var topTracks30Days: [TopItem] = []

    var genreStats: [GenreStats] = []
    var personality: Personality?
    var coolFacts: [CoolFact] = []
    var milestone: Milestone?
    var timeOfDaySpectrum = TimeOfDaySpectrum()
    var dayTypeSplit = DayTypeSplit()
}
