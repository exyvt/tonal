import Foundation
import SwiftUI
import Combine
import Charts

// MARK: - DashboardView (Stats Tab)

struct DashboardView: View {
    @EnvironmentObject private var app: AppModel
    @StateObject private var vm = DashboardViewModel()
    @State private var periodSelection = 0 // 0: Lifetime, 1: Past 30 Days
    @State private var itemsPeriodSelection = 0 // 0: Past 30 Days, 1: Lifetime
    @State private var selectedFactCategory = "All"

    var body: some View {
        NavigationStack {
            ScrollView {
                if vm.loading && vm.dashboard.totalScrobbles == 0 {
                    VStack(spacing: 16) {
                        ProgressView()
                            .scaleEffect(1.3)
                        Text("Gathering stats, facts, and Last.fm artwork...")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 300)
                    .padding(.top, 60)
                } else if let error = vm.error, vm.dashboard.totalScrobbles == 0 {
                    VStack(spacing: 16) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 48))
                            .foregroundColor(.red)
                        Text("Failed to load dashboard")
                            .font(.title2.bold())
                        Text(error)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                        Button("Retry") {
                            Task { await vm.loadAll(username: app.username, bypassCache: true) }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(24)
                    .glass(22)
                    .padding(20)
                } else {
                    VStack(spacing: 24) {
                        profileHeaderSection()
                        if let milestone = vm.dashboard.milestone {
                            milestoneCard(milestone)
                        }
                        statsOverviewSection()
                        timeOfDaySpectrumSection()
                        if let personality = vm.dashboard.personality {
                            personalitySection(personality)
                        }
                        genreBreakdownSection()
                        topMusicSection()
                        coolFactsSection()
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 40)
                }
            }
            .background(Backdrop())
            .navigationTitle("Stats & Facts")
            .refreshable {
                await vm.loadAll(username: app.username, bypassCache: true)
            }
            .task(id: app.username) {
                await vm.loadAll(username: app.username)
            }
            .tonalDestinations()
        }
    }

    // MARK: - Sections

    @ViewBuilder
    private func profileHeaderSection() -> some View {
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                UserAvatarView(url: vm.dashboard.avatarURL, username: vm.dashboard.username, size: 72)

                VStack(alignment: .leading, spacing: 4) {
                    Text(vm.dashboard.username)
                        .font(.title2.weight(.bold))

                    HStack(spacing: 8) {
                        if let country = vm.dashboard.country, !country.isEmpty {
                            Label(country, systemImage: "globe")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        if let memberSince = vm.dashboard.memberSince {
                            Text("• Joined \(memberSince.formatted(.dateTime.year().month(.abbreviated)))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack(spacing: 12) {
                        Label("\(vm.dashboard.totalScrobbles.full) scrobbles", systemImage: "play.fill")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.accent)

                        let hrs = vm.dashboard.lifetimeStats.totalHours
                        Label("~\(hrs.full) hrs", systemImage: "clock.fill")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 2)
                }

                Spacer()
            }
        }
        .padding(18)
        .glass(22)
    }

    @ViewBuilder
    private func milestoneCard(_ milestone: DashboardModel.Milestone) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Next Scrobble Milestone", systemImage: "flag.checkered.circle.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Theme.gradient)

                Spacer()

                Text("\(milestone.current.full) / \(milestone.target.full)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                        .frame(height: 10)
                    Capsule()
                        .fill(Theme.gradient)
                        .frame(width: max(0, proxy.size.width * CGFloat(milestone.percentage / 100.0)), height: 10)
                }
            }
            .frame(height: 10)

            HStack {
                Text("\(String(format: "%.1f", milestone.percentage))% complete")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Theme.accent)
                Spacer()
                Text("\(milestone.remaining.full) scrobbles remaining")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .glass(20)
    }

    @ViewBuilder
    private func timeOfDaySpectrumSection() -> some View {
        let s = vm.dashboard.timeOfDaySpectrum
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("Time of Day Energy Spectrum", "When your scrobbles happen")

            HStack(spacing: 12) {
                timeSegmentTile(icon: "sun.rise.fill", title: "Morning", pct: s.morning)
                timeSegmentTile(icon: "sun.max.fill", title: "Afternoon", pct: s.afternoon)
                timeSegmentTile(icon: "sunset.fill", title: "Evening", pct: s.evening)
                timeSegmentTile(icon: "moon.stars.fill", title: "Night", pct: s.night)
            }
        }
    }

    @ViewBuilder
    private func timeSegmentTile(icon: String, title: String, pct: Double) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.headline)
                .foregroundStyle(Theme.accent)

            Text("\(String(format: "%.0f", pct))%")
                .font(.subheadline.weight(.bold))

            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .glass(16)
    }

    @ViewBuilder
    private func statsOverviewSection() -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionTitle("Activity Overview", "Lifetime vs Past Month")
                Spacer()
                Picker("Period", selection: $periodSelection) {
                    Text("Lifetime").tag(0)
                    Text("30 Days").tag(1)
                }
                .pickerStyle(.segmented)
                .frame(width: 150)
                .onChange(of: periodSelection) { _ in Haptics.selection() }
            }

            let stats = periodSelection == 0 ? vm.dashboard.lifetimeStats : vm.dashboard.last30DaysStats

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                StatTile(
                    icon: "music.note.list",
                    label: periodSelection == 0 ? "Total Scrobbles" : "30-Day Scrobbles",
                    value: stats.scrobbles.full
                )
                StatTile(
                    icon: "chart.line.uptrend.xyaxis",
                    label: "Daily Average",
                    value: String(format: "%.1f", stats.dailyAverage)
                )
                StatTile(
                    icon: "flame.fill",
                    label: "Longest Streak",
                    value: "\(stats.longestStreak) day\(stats.longestStreak == 1 ? "" : "s")"
                )
                StatTile(
                    icon: "clock.fill",
                    label: "Peak Hour",
                    value: stats.busiestHour.map(hourFormatted) ?? "—"
                )
                StatTile(
                    icon: "calendar.badge.clock",
                    label: "Busiest Day",
                    value: stats.busiestDayName ?? "—"
                )
                StatTile(
                    icon: "hourglass",
                    label: "Listening Time",
                    value: "~\(stats.totalHours) hrs"
                )
            }
        }
    }

    @ViewBuilder
    private func personalitySection(_ p: DashboardModel.Personality) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("Listening Taste & Persona")

            HStack(spacing: 16) {
                Image(systemName: p.icon)
                    .font(.system(size: 36))
                    .foregroundStyle(Theme.gradient)
                    .frame(width: 60, height: 60)
                    .background(Theme.gradient.opacity(0.15))
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 4) {
                    Text(p.title)
                        .font(.headline.weight(.bold))
                    Text(p.description)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(16)
            .glass(22)
        }
    }

    @ViewBuilder
    private func genreBreakdownSection() -> some View {
        if !vm.dashboard.genreStats.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle("Top Music Genres", "Based on your top artists and tags")

                VStack(spacing: 12) {
                    ForEach(vm.dashboard.genreStats) { g in
                        VStack(spacing: 6) {
                            HStack {
                                Text(g.genre.capitalized)
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Text("\(String(format: "%.1f", g.percentage))%")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.secondary)
                            }

                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(Color.primary.opacity(0.08))
                                        .frame(height: 8)
                                    Capsule()
                                        .fill(Theme.gradient)
                                        .frame(width: max(0, proxy.size.width * CGFloat(g.percentage / 100.0)), height: 8)
                                }
                            }
                            .frame(height: 8)
                        }
                    }
                }
                .padding(18)
                .glass(22)
            }
        }
    }

    @ViewBuilder
    private func topMusicSection() -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                SectionTitle("Top Music Showcase")
                Spacer()
                Picker("Timeframe", selection: $itemsPeriodSelection) {
                    Text("30 Days").tag(0)
                    Text("Lifetime").tag(1)
                }
                .pickerStyle(.segmented)
                .frame(width: 160)
                .onChange(of: itemsPeriodSelection) { _ in Haptics.selection() }
            }

            let artists = itemsPeriodSelection == 0 ? vm.dashboard.topArtists30Days : vm.dashboard.topArtistsLifetime
            let albums = itemsPeriodSelection == 0 ? vm.dashboard.topAlbums30Days : vm.dashboard.topAlbumsLifetime
            let tracks = itemsPeriodSelection == 0 ? vm.dashboard.topTracks30Days : vm.dashboard.topTracksLifetime

            if !artists.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Top Artists")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.secondary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 14) {
                            ForEach(Array(artists.prefix(12).enumerated()), id: \.element.id) { index, item in
                                NavigationLink(value: ArtistRoute(name: item.name)) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        ZStack(alignment: .topLeading) {
                                            ArtistArtwork(name: item.name, fallback: item.imageURL)
                                                .frame(width: 100, height: 100)
                                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                                            Text("#\(index + 1)")
                                                .font(.caption2.weight(.bold))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 3)
                                                .background(.ultraThinMaterial, in: Capsule())
                                                .padding(6)
                                        }

                                        Text(item.name)
                                            .font(.footnote.weight(.semibold))
                                            .lineLimit(1)
                                        Text("\(item.playcount.full) plays")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    .frame(width: 100)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }

            if !albums.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Top Albums")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.secondary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 14) {
                            ForEach(Array(albums.prefix(12).enumerated()), id: \.element.id) { index, item in
                                NavigationLink(value: AlbumRoute(artist: item.subtitle ?? "", name: item.name)) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        ZStack(alignment: .topLeading) {
                                            Artwork(url: item.imageURL)
                                                .frame(width: 100, height: 100)
                                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                                            Text("#\(index + 1)")
                                                .font(.caption2.weight(.bold))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 3)
                                                .background(.ultraThinMaterial, in: Capsule())
                                                .padding(6)
                                        }

                                        Text(item.name)
                                            .font(.footnote.weight(.semibold))
                                            .lineLimit(1)
                                        Text(item.subtitle ?? "")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    .frame(width: 100)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }

            if !tracks.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Top Tracks")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.secondary)

                    VStack(spacing: 6) {
                        ForEach(Array(tracks.prefix(6).enumerated()), id: \.element.id) { index, track in
                            NavigationLink(value: ArtistRoute(name: track.subtitle ?? "")) {
                                HStack(spacing: 12) {
                                    Text("\(index + 1)")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(Theme.accent)
                                        .frame(width: 20)

                                    Artwork(url: track.imageURL)
                                        .frame(width: 44, height: 44)
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(track.name)
                                            .font(.subheadline.weight(.semibold))
                                            .lineLimit(1)
                                        Text(track.subtitle ?? "")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }

                                    Spacer()

                                    Text("\(track.playcount.full) plays")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(.secondary)
                                }
                                .padding(10)
                                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(10)
                    .glass(20)
                }
            }
        }
    }

    @ViewBuilder
    private func coolFactsSection() -> some View {
        if !vm.dashboard.coolFacts.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle("Cool Facts & Music Trivia", "Deep insights from your Last.fm profile")

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(["All", "Milestones", "Habits", "Taste"], id: \.self) { category in
                            Button {
                                Haptics.selection()
                                selectedFactCategory = category
                            } label: {
                                Chip(text: category, selected: selectedFactCategory == category)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                let filteredFacts = vm.dashboard.coolFacts.filter {
                    selectedFactCategory == "All" || $0.category == selectedFactCategory
                }

                VStack(spacing: 12) {
                    ForEach(filteredFacts) { fact in
                        funFactTile(
                            icon: fact.icon,
                            title: fact.title,
                            subtitle: fact.subtitle,
                            category: fact.category
                        )
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func funFactTile(icon: String, title: String, subtitle: String, category: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(Theme.gradient)
                .frame(width: 46, height: 46)
                .background(Theme.gradient.opacity(0.15))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                    Spacer()
                    Text(category)
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Theme.gradient.opacity(0.12), in: Capsule())
                        .foregroundStyle(Theme.accent)
                }
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
        .padding(14)
        .glass(18)
    }

    private func hourFormatted(_ h: Int) -> String {
        let ampm = h < 12 ? "AM" : "PM"
        let displayHour = h % 12 == 0 ? 12 : h % 12
        return "\(displayHour):00 \(ampm)"
    }
}
