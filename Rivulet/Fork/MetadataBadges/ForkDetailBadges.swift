import UIKit

enum ForkDetailBadges {
    @MainActor
    static func append(_ badges: [String], to row: UIStackView, alpha: CGFloat, fallback: (String, Bool) -> UIView) {
        for badge in labels(for: badges) {
            let logo = ForkDolbyBadge.makeView(for: badge, alpha: alpha)
            row.addArrangedSubview(logo ?? fallback(badge, MediaSource.filledBadges.contains(badge)))
        }
    }

    @MainActor
    static func append(_ badges: [String], to row: UIStackView, alpha: CGFloat, fallback: (String, CGFloat, Bool) -> UIView) {
        append(badges, to: row, alpha: alpha) { badge, filled in
            fallback(badge, alpha, filled)
        }
    }

    nonisolated static func labels(for badges: [String]) -> [String] {
        // The fork intentionally simplifies the hero and episode detail rows to one HDR format badge.
        // More Details still shows the original format labels, including HDR10+.
        let hdr10PlusReplacement: String? = badges.contains("DV") || badges.contains("HDR") ? nil : "HDR"
        return badges.compactMap { badge in
            badge == "HDR10+" ? hdr10PlusReplacement : badge
        }
    }
}
