import UIKit

@MainActor
enum ForkDolbyBadge {
    static func makeView(for badge: String, alpha: CGFloat) -> UIView? {
        let name: String
        let accessibilityLabel: String
        switch badge {
        case "DV", "Dolby Vision":
            name = "LabDolbyVisionBadge"
            accessibilityLabel = "Dolby Vision"
        case "Atmos":
            name = "LabDolbyAtmosBadge"
            accessibilityLabel = "Dolby Atmos"
        default:
            return nil
        }

        guard let image = UIImage(named: name) else { return nil }
        let view = UIImageView(image: image.withRenderingMode(.alwaysTemplate))
        view.translatesAutoresizingMaskIntoConstraints = false
        view.contentMode = .scaleAspectFit
        view.tintColor = .white.withAlphaComponent(alpha)
        view.isAccessibilityElement = true
        view.accessibilityLabel = accessibilityLabel
        NSLayoutConstraint.activate([
            view.heightAnchor.constraint(equalToConstant: 22),
            view.widthAnchor.constraint(equalTo: view.heightAnchor, multiplier: image.size.width / image.size.height),
        ])
        return view
    }
}
