import AppKit

@MainActor @Observable
final class WidgetPlayback {
    private(set) var title = ""
    private(set) var artist = ""
    private(set) var playing = false
    @ObservationIgnored private var observers: [NotificationToken] = []

    func observe() {
        let center = DistributedNotificationCenter.default()
        for name in ["com.apple.Music.playerInfo", "com.spotify.client.PlaybackStateChanged"] {
            let observer = center.addObserver(forName: .init(name), object: nil, queue: .main) { [weak self] note in
                let title = note.userInfo?["Name"] as? String
                let artist = note.userInfo?["Artist"] as? String
                let state = note.userInfo?["Player State"] as? String
                MainActor.assumeIsolated {
                    self?.playing = state == "Playing"
                    self?.title = state == "Stopped" ? "" : title ?? ""
                    self?.artist = artist ?? ""
                }
            }
            observers.append(NotificationToken(observer, center: center))
        }
    }
}
