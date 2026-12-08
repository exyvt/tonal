import Foundation
import SwiftUI
import Combine
import Charts

// MARK: - User Profile Loader

@MainActor
final class UserProfileLoader: ObservableObject {
    @Published var userInfo: UserInfo?
    @Published var loading = false
    @Published var error: String?

    func load(username: String) {
        guard !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let clean = username.trimmingCharacters(in: .whitespacesAndNewlines)
        loading = true
        error = nil
        Task {
            do {
                let info = try await LastFM.shared.userInfo(clean)
                self.userInfo = info
            } catch {
                self.error = error.localizedDescription
            }
            loading = false
        }
    }
}
