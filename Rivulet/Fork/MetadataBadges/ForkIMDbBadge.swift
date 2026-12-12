import UIKit

@MainActor
enum ForkIMDbBadge {
    static func makeView(for source: MediaRating.Source) -> UIView? {
        guard source == .imdb, let image = UIImage(named: "LabIMDbBadge") else { return nil }

        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.isAccessibilityElement = true
        view.accessibilityLabel = source.name
        view.accessibilityTraits = .image

        let logo = UIImageView(image: image.withRenderingMode(.alwaysOriginal))
        logo.translatesAutoresizingMaskIntoConstraints = false
        logo.contentMode = .scaleAspectFit
        view.addSubview(logo)

        let trailingSpaceReduction: CGFloat = 1
        NSLayoutConstraint.activate([
            view.heightAnchor.constraint(equalToConstant: 30),
            logo.topAnchor.constraint(equalTo: view.topAnchor),
            logo.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            logo.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            logo.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: trailingSpaceReduction),
            logo.widthAnchor.constraint(equalTo: logo.heightAnchor, multiplier: image.size.width / image.size.height),
        ])
        return view
    }
}
