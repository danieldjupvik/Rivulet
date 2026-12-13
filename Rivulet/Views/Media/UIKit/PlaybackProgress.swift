// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright (C) 2025-2026 Bain Gurley

import UIKit

enum MediaDurationFormatter {
    static func formatSeconds(_ seconds: TimeInterval) -> String? {
        guard let totalMinutes = Int(exactly: (seconds / 60).rounded(.down)), totalMinutes > 0 else { return nil }
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours > 0 {
            return String(localized: "\(hours)h \(minutes)m")
        } else {
            return String(localized: "\(minutes)m")
        }
    }
}

@MainActor
struct MovieResumeDisplay {
    let fraction: Double
    let timeLeft: String?
    var accessibilityValue: String? { timeLeft.map { String(localized: "\($0) left") } }

    init?(movie: MediaItem) {
        guard movie.kind == .movie, !movie.isMetadataOnly, movie.isInProgress,
              let fraction = movie.watchProgress, let runtime = movie.runtime else { return nil }
        self.init(fraction: fraction, remainingSeconds: runtime - movie.userState.viewOffset)
    }

    init?(movie: PlexMetadata) {
        guard movie.type == "movie", movie.isInProgress, let fraction = movie.watchProgress,
              let runtime = movie.duration, let offset = movie.viewOffset else { return nil }
        self.init(fraction: fraction, remainingSeconds: Double(runtime - offset) / 1000)
    }

    private init(fraction: Double, remainingSeconds: TimeInterval) {
        self.fraction = fraction
        timeLeft = MediaDurationFormatter.formatSeconds(remainingSeconds)
    }
}

final class PlaybackPillProgressView: UIView {
    static let trackWidth: CGFloat = 50
    static let trackHeight: CGFloat = 8
    let fill = UIView()
    private lazy var fillWidth = fill.widthAnchor.constraint(equalToConstant: 0)

    init(roundedFill: Bool) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = UIColor.white.withAlphaComponent(0.5)
        layer.cornerRadius = Self.trackHeight / 2
        clipsToBounds = true
        fill.translatesAutoresizingMaskIntoConstraints = false
        fill.backgroundColor = .white
        if roundedFill { fill.layer.cornerRadius = Self.trackHeight / 2 }
        addSubview(fill)
        let trackWidth = widthAnchor.constraint(equalToConstant: Self.trackWidth)
        trackWidth.priority = .defaultHigh
        NSLayoutConstraint.activate([
            trackWidth,
            heightAnchor.constraint(equalToConstant: Self.trackHeight),
            fill.leadingAnchor.constraint(equalTo: leadingAnchor),
            fill.topAnchor.constraint(equalTo: topAnchor),
            fill.bottomAnchor.constraint(equalTo: bottomAnchor),
            fillWidth
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    func setProgress(_ fraction: Double?) {
        isHidden = fraction == nil
        fillWidth.constant = Self.trackWidth * CGFloat(fraction ?? 0)
    }
}
