import Foundation

struct HighScoreEntry: Codable, Equatable {
    var initials: String
    var score: Int
    var level: Int
    var date: Date
}

/// Local top-10 ranking stored in `UserDefaults`.
final class HighScoreTable {
    static let capacity = 10
    static let storageKey = "garimpo.highScores.v1"

    private let defaults: UserDefaults
    private(set) var entries: [HighScoreEntry] = []

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        load()
    }

    var topScore: Int { entries.first?.score ?? 0 }

    func qualifies(_ score: Int) -> Bool {
        guard score > 0 else { return false }
        if entries.count < Self.capacity { return true }
        return score > (entries.last?.score ?? 0)
    }

    /// Inserts the entry if it qualifies and returns its rank (0-based).
    @discardableResult
    func record(_ entry: HighScoreEntry) -> Int? {
        guard qualifies(entry.score) else { return nil }
        var clean = entry
        clean.initials = Self.sanitizeInitials(entry.initials)
        // Ties keep the older entry ahead.
        let index = entries.firstIndex { $0.score < clean.score } ?? entries.count
        entries.insert(clean, at: index)
        if entries.count > Self.capacity {
            entries.removeLast(entries.count - Self.capacity)
        }
        save()
        return index < Self.capacity ? index : nil
    }

    func reset() {
        entries = []
        save()
    }

    static func sanitizeInitials(_ text: String) -> String {
        let allowed = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
        let letters = text.uppercased().filter { allowed.contains($0) }
        let trimmed = String(letters.prefix(3))
        return trimmed.isEmpty ? "???" : trimmed.padding(toLength: 3, withPad: "-", startingAt: 0)
    }

    private func load() {
        guard let data = defaults.data(forKey: Self.storageKey),
              let decoded = try? JSONDecoder().decode([HighScoreEntry].self, from: data) else {
            entries = []
            return
        }
        entries = Array(decoded.sorted { $0.score > $1.score }.prefix(Self.capacity))
    }

    private func save() {
        if let data = try? JSONEncoder().encode(entries) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}

struct GamePreferences: Codable, Equatable {
    var isMuted = false
    var masterVolume = 0.8
    var musicEnabled = true
    var musicVolume = 0.55
    var effectsVolume = 0.9

    static let volumeStep = 0.1

    mutating func adjustMasterVolume(by delta: Double) {
        masterVolume = min(1, max(0, ((masterVolume + delta) * 10).rounded() / 10))
    }
}

/// Persists audio preferences in `UserDefaults`.
final class PreferencesStore {
    static let storageKey = "garimpo.preferences.v1"

    private let defaults: UserDefaults

    var preferences: GamePreferences {
        didSet { save() }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode(GamePreferences.self, from: data) {
            preferences = decoded
        } else {
            preferences = GamePreferences()
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(preferences) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
