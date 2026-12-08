import Foundation
import SwiftUI
import Combine
import Charts

// MARK: - MeView (Settings & Customization Hub)

struct MeView: View {
    @EnvironmentObject private var app: AppModel
    @StateObject private var profileLoader = UserProfileLoader()
    @State private var showingResetAlert = false
    @State private var showingCacheAlert = false
    @State private var showingDefaultsAlert = false

    var body: some View {
        NavigationStack {
            Form {
                profileSection()
                appearanceSection()
                accentColorSection()
                layoutSection()
                scrobbleSettingsSection()
                startupSection()
                performanceSection()
                aboutSection()
                dangerSection()
            }
            .navigationTitle("Me")
            .alert("Clear Cache?", isPresented: $showingCacheAlert) {
                Button("Cancel", role: .cancel) {}
                Button("Clear", role: .destructive) {
                    Task {
                        await LastFM.shared.clearCache()
                        await LastFMArtworkResolver.shared.clearCache()
                        profileLoader.load(username: app.username)
                    }
                }
            } message: {
                Text("This will purge stored artwork and API responses, reloading fresh data from Last.fm.")
            }
            .alert("Reset All Settings?", isPresented: $showingDefaultsAlert) {
                Button("Cancel", role: .cancel) {}
                Button("Reset to Defaults", role: .destructive) {
                    app.appearanceMode = .system
                    app.accentOption = .purple
                    app.fontStyle = .rounded
                    app.glassStyle = .vibrant
                    app.cornerRadiusStyle = .extraRounded
                    app.hapticsEnabled = true
                    app.dataSaverEnabled = false
                    app.autoTimestampScrobble = true
                    app.showGlobalListeners = true
                    Haptics.notification(.success)
                }
            } message: {
                Text("This will restore default font, theme, glass style, and performance settings.")
            }
            .alert("Reset Onboarding?", isPresented: $showingResetAlert) {
                Button("Cancel", role: .cancel) {}
                Button("Reset", role: .destructive) {
                    app.onboarded = false
                }
            } message: {
                Text("This will return you to the profile setup screen.")
            }
            .onAppear {
                profileLoader.load(username: app.username)
            }
        }
    }

    @ViewBuilder
    private func profileSection() -> some View {
        Section("Profile") {
            HStack(spacing: 14) {
                UserAvatarView(url: profileLoader.userInfo?.avatarURL, username: app.username, size: 54)

                VStack(alignment: .leading, spacing: 2) {
                    Text(app.username)
                        .font(.headline)

                    if let info = profileLoader.userInfo {
                        Text("\(info.playcount.int.full) lifetime scrobbles")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else if profileLoader.loading {
                        Text("Loading profile stats...")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.vertical, 4)

            if let info = profileLoader.userInfo {
                if let country = info.country, !country.isEmpty {
                    LabeledContent("Country", value: country)
                }
                LabeledContent("Member Since", value: info.since.formatted(.dateTime.year().month().day()))
            }
        }
    }

    @ViewBuilder
    private func appearanceSection() -> some View {
        Section("Appearance & Typography") {
            Picker("Theme Mode", selection: $app.appearanceMode) {
                ForEach(AppearanceMode.allCases) { mode in
                    Label(mode.rawValue, systemImage: mode.icon).tag(mode)
                }
            }
            .pickerStyle(.menu)
            .onChange(of: app.appearanceMode) { _ in Haptics.trigger(.medium) }

            Picker("Glass & Card Style", selection: $app.glassStyle) {
                ForEach(GlassStyleOption.allCases) { style in
                    Text(style.rawValue).tag(style)
                }
            }
            .pickerStyle(.menu)
            .onChange(of: app.glassStyle) { _ in Haptics.trigger(.medium) }

            Picker("Font Design", selection: $app.fontStyle) {
                ForEach(FontStyleOption.allCases) { fontOption in
                    Text(fontOption.rawValue).tag(fontOption)
                }
            }
            .pickerStyle(.menu)
            .onChange(of: app.fontStyle) { _ in Haptics.trigger(.medium) }

            Picker("Corner Radius Style", selection: $app.cornerRadiusStyle) {
                ForEach(CornerRadiusStyle.allCases) { cornerOption in
                    Text(cornerOption.rawValue).tag(cornerOption)
                }
            }
            .pickerStyle(.menu)
            .onChange(of: app.cornerRadiusStyle) { _ in Haptics.trigger(.medium) }
        }
    }

    @ViewBuilder
    private func accentColorSection() -> some View {
        Section(header: Text("App Accent Color"), footer: Text("Choose your favorite accent color and gradient to customize all buttons, highlights, and charts across Tonal.")) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(AccentColorOption.allCases) { option in
                        Button {
                            Haptics.trigger(.medium)
                            withAnimation(.easeInOut(duration: 0.2)) {
                                app.accentOption = option
                            }
                        } label: {
                            VStack(spacing: 8) {
                                ZStack {
                                    if option == .custom {
                                        Circle()
                                            .fill(AppModel.hexToColor(app.customHex))
                                            .frame(width: 44, height: 44)
                                    } else {
                                        Circle()
                                            .fill(option.gradient)
                                            .frame(width: 44, height: 44)
                                    }

                                    if app.accentOption == option {
                                        Image(systemName: "checkmark")
                                            .font(.headline.weight(.bold))
                                            .foregroundColor(.white)
                                    }
                                }
                                .overlay(
                                    Circle()
                                        .stroke(app.accentOption == option ? Color.primary : Color.clear, lineWidth: 2)
                                )

                                Text(option.rawValue)
                                    .font(.caption2.weight(app.accentOption == option ? .bold : .medium))
                                    .foregroundStyle(app.accentOption == option ? Color.primary : Color.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 6)
            }

            if app.accentOption == .custom {
                ColorPicker("Custom Accent Color", selection: Binding(
                    get: { AppModel.hexToColor(app.customHex) },
                    set: { newColor in
                        let hex = AppModel.colorToHex(newColor)
                        app.customHex = hex
                        Haptics.selection()
                    }
                ))
            }
        }
    }

    @ViewBuilder
    private func layoutSection() -> some View {
        Section("Display & UI Details") {
            Toggle("Show Global Listeners Count", isOn: $app.showGlobalListeners)
                .onChange(of: app.showGlobalListeners) { _ in Haptics.trigger(.light) }
        }
    }

    @ViewBuilder
    private func scrobbleSettingsSection() -> some View {
        Section("Scrobble Engine") {
            Toggle("Auto-Timestamp Current Time", isOn: $app.autoTimestampScrobble)
                .onChange(of: app.autoTimestampScrobble) { _ in Haptics.trigger(.light) }
        }
    }

    @ViewBuilder
    private func startupSection() -> some View {
        Section("Startup & Navigation") {
            Picker("Default Landing Tab", selection: $app.defaultTab) {
                ForEach(DefaultTabOption.allCases) { tabOption in
                    Text(tabOption.rawValue).tag(tabOption)
                }
            }
            .pickerStyle(.menu)
            .onChange(of: app.defaultTab) { _ in Haptics.trigger(.medium) }
        }
    }

    @ViewBuilder
    private func performanceSection() -> some View {
        Section("Performance & Cache") {
            Toggle("Haptic Feedback", isOn: $app.hapticsEnabled)
                .onChange(of: app.hapticsEnabled) { enabled in
                    if enabled { Haptics.trigger(.light) }
                }

            Toggle("Data Saver (Optimized Imagery)", isOn: $app.dataSaverEnabled)
                .onChange(of: app.dataSaverEnabled) { _ in Haptics.trigger(.light) }

            Button("Clear Image & API Cache") {
                Haptics.notification(.warning)
                showingCacheAlert = true
            }

            Button("Restore Default Settings") {
                Haptics.trigger(.medium)
                showingDefaultsAlert = true
            }
        }
    }

    @ViewBuilder
    private func aboutSection() -> some View {
        Section("About Tonal") {
            LabeledContent("App Version", value: "1.0.0 (Top 1 Build)")
            Text("Designed & Built by Lilith 'exyvt' Tuczai")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func dangerSection() -> some View {
        Section {
            Button("Reset Onboarding Profile", role: .destructive) {
                Haptics.notification(.warning)
                showingResetAlert = true
            }
        }
    }
}
