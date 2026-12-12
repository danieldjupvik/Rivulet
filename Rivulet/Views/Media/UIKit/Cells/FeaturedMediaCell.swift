// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright (C) 2025-2026 Bain Gurley

import UIKit

final class FeaturedMediaCell: UICollectionViewCell, PreviewSourceTile {
    static let reuseID = "FeaturedMediaCell"
    private static let cornerRadius: CGFloat = 20
    private static let squareArtworkHeadStart: Duration = .milliseconds(350)
    private static let footerColor = UIColor(white: 0.10, alpha: 1)
    private static let fadeAlphas: [CGFloat] = [0, 0.22, 0.70, 0.98, 1]
    private static let neutralFadeColors = fadeAlphas.map { footerColor.withAlphaComponent($0).cgColor }
    private static let titleSideInset: CGFloat = 40
    private static let logoMaxWidth: CGFloat = 312
    private static let wideLogoMaxHeight: CGFloat = 84
    private static let titleSlotHeight: CGFloat = 124
    private static let indicatorSideInset: CGFloat = 36
    private static let playbackCenterInset: CGFloat = 33
    private static let focusedArtworkTransform: CGAffineTransform = {
        let nativeSize = MediaRowMetrics.featured.hostSize
        let focusedSize = MediaRowMetrics.featuredFocusedArtworkSize
        return CGAffineTransform(scaleX: focusedSize.width / nativeSize.width, y: focusedSize.height / nativeSize.height)
    }()
    private static let focusedFooterTransform = focusedArtworkTransform.inverted()
    private static let placeholder = UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1),
                                                              format: .layeredArtwork(scale: 1)).image {
        UIColor(white: 0.16, alpha: 1).setFill()
        $0.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    private let artworkView = UIImageView()
    private let fade = GradientView(.axial, from: CGPoint(x: 0.5, y: 0), to: CGPoint(x: 0.5, y: 1),
                                    alphas: fadeAlphas, locations: [0.55, 0.65, 0.75, 0.90, 1])
    private let footerContent = UIView()
    private let logoView = UIImageView()
    private let titleLabel = UILabel()
    private let metadataLabel = UILabel()
    private let progressInfoBar = MediaProgressInfoBar(expandsProgressTrack: true)
    private let watchedGlyph = WatchedGlyphView()
    private let trailingBadges = ArtworkTrailingBadgesView()
    private lazy var logoWidth = logoView.widthAnchor.constraint(equalToConstant: 0)
    private lazy var logoHeight = logoView.heightAnchor.constraint(equalToConstant: 0)
    private var artworkTint: UIColor?
    private(set) var representedItem: MediaItemRef?
    private var displayedArtworkURL: URL?
    private var artworkTask: Task<Void, Never>?
    private var logoTask: Task<Void, Never>?
    private var nativeFocusTransition: UUID?
    private typealias ArtworkRequest = (url: URL, quality: ImageQuality)
    private typealias LoadedArtwork = (request: ArtworkRequest, image: UIImage)

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = false
        contentView.clipsToBounds = false
        isAccessibilityElement = true
        accessibilityTraits = .button

        artworkView.image = Self.placeholder
        artworkView.contentMode = .scaleAspectFill
        artworkView.adjustsImageWhenAncestorFocused = true
        artworkView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(artworkView)

        let overlay = artworkView.overlayContentView
        fade.gradientLayer.colors = Self.neutralFadeColors
        fade.layer.cornerRadius = Self.cornerRadius
        fade.layer.cornerCurve = .continuous
        titleLabel.font = UIFontMetrics(forTextStyle: .title2).scaledFont(
            for: .systemFont(ofSize: 46, weight: .semibold), maximumPointSize: 50)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .white
        titleLabel.numberOfLines = 2
        titleLabel.lineBreakMode = .byTruncatingTail
        logoView.contentMode = .scaleAspectFit
        metadataLabel.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(
            for: .systemFont(ofSize: 26, weight: .medium), maximumPointSize: 31)
        metadataLabel.adjustsFontForContentSizeCategory = true
        metadataLabel.textColor = UIColor.white.withAlphaComponent(0.84)
        metadataLabel.lineBreakMode = .byTruncatingTail
        progressInfoBar.isHidden = true
        watchedGlyph.isHidden = true
        trailingBadges.accessibilityElementsHidden = true
        for view in [fade, footerContent, trailingBadges] {
            view.translatesAutoresizingMaskIntoConstraints = false
            overlay.addSubview(view)
        }
        for view in [titleLabel, logoView, metadataLabel, progressInfoBar, watchedGlyph] {
            view.translatesAutoresizingMaskIntoConstraints = false
            footerContent.addSubview(view)
        }

        let art = MediaRowMetrics.featured.art
        NSLayoutConstraint.activate([
            artworkView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            artworkView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            artworkView.widthAnchor.constraint(equalToConstant: art.width),
            artworkView.heightAnchor.constraint(equalToConstant: art.height),
            fade.topAnchor.constraint(equalTo: overlay.topAnchor),
            fade.leadingAnchor.constraint(equalTo: overlay.leadingAnchor),
            fade.trailingAnchor.constraint(equalTo: overlay.trailingAnchor),
            fade.bottomAnchor.constraint(equalTo: overlay.bottomAnchor),
            footerContent.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
            footerContent.centerYAnchor.constraint(equalTo: overlay.centerYAnchor),
            footerContent.widthAnchor.constraint(equalTo: overlay.widthAnchor),
            footerContent.heightAnchor.constraint(equalTo: overlay.heightAnchor),
            metadataLabel.leadingAnchor.constraint(equalTo: footerContent.leadingAnchor, constant: Self.titleSideInset),
            metadataLabel.trailingAnchor.constraint(equalTo: footerContent.trailingAnchor, constant: -Self.titleSideInset),
            metadataLabel.bottomAnchor.constraint(equalTo: footerContent.bottomAnchor, constant: -52),
            titleLabel.leadingAnchor.constraint(equalTo: metadataLabel.leadingAnchor),
            titleLabel.trailingAnchor.constraint(equalTo: metadataLabel.trailingAnchor),
            titleLabel.bottomAnchor.constraint(equalTo: metadataLabel.topAnchor, constant: -12),
            titleLabel.heightAnchor.constraint(lessThanOrEqualToConstant: Self.titleSlotHeight),
            logoView.leadingAnchor.constraint(equalTo: metadataLabel.leadingAnchor),
            logoView.bottomAnchor.constraint(equalTo: titleLabel.bottomAnchor),
            logoWidth, logoHeight,
            progressInfoBar.leadingAnchor.constraint(equalTo: footerContent.leadingAnchor, constant: Self.indicatorSideInset),
            progressInfoBar.trailingAnchor.constraint(equalTo: footerContent.trailingAnchor, constant: -Self.indicatorSideInset),
            progressInfoBar.centerYAnchor.constraint(equalTo: footerContent.bottomAnchor, constant: -Self.playbackCenterInset),
            watchedGlyph.trailingAnchor.constraint(equalTo: progressInfoBar.trailingAnchor),
            watchedGlyph.centerYAnchor.constraint(equalTo: progressInfoBar.centerYAnchor),
            trailingBadges.topAnchor.constraint(equalTo: overlay.topAnchor, constant: 24),
            trailingBadges.trailingAnchor.constraint(equalTo: overlay.trailingAnchor, constant: -Self.indicatorSideInset),
            trailingBadges.leadingAnchor.constraint(greaterThanOrEqualTo: overlay.leadingAnchor, constant: Self.indicatorSideInset),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func configure(item: MediaItem, imageCache: ImageCacheManager = .shared) {
        artworkTask?.cancel()
        logoTask?.cancel()
        representedItem = item.ref
        titleLabel.text = item.title
        let genres = (item.genres ?? []).filter { !$0.isEmpty }.prefix(2)
        let metadata = ([item.kind.titleKindLabel] + genres)
            .filter { !$0.isEmpty }.joined(separator: " · ")
        metadataLabel.text = metadata
        accessibilityLabel = item.title
        progressInfoBar.configure(item: item)
        let showsProgress = progressInfoBar.showsProgress
        let showsWatched = item.userState.isPlayed && !showsProgress
        progressInfoBar.isHidden = !showsProgress
        watchedGlyph.isHidden = !showsWatched
        trailingBadges.setEdition(item.editionTitle)
        var announcement = metadata.isEmpty ? [] : [metadata]
        if trailingBadges.editionText != nil, let edition = item.editionTitle {
            announcement.append(edition)
        }
        if showsProgress {
            if let time = progressInfoBar.infoText, !time.isEmpty {
                announcement.append(String(localized: "\(time) left"))
            } else {
                announcement.append(String(localized: "featured.inProgress", defaultValue: "In progress"))
            }
        } else if showsWatched {
            announcement.append(String(localized: "Watched"))
        }
        accessibilityValue = announcement.joined(separator: ", ")
        loadArtwork(item.artwork, cache: imageCache)
        loadLogo(item.artwork.logo, cache: imageCache)
        UIView.performWithoutAnimation { applyFocus(isFocused) }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        artworkTask?.cancel()
        logoTask?.cancel()
        representedItem = nil
        nativeFocusTransition = nil
        artworkView.image = Self.placeholder
        displayedArtworkURL = nil
        setLogo(nil)
        setFooterColor(nil)
        progressInfoBar.reset()
        progressInfoBar.isHidden = true
        watchedGlyph.isHidden = true
        trailingBadges.setEdition(nil)
        accessibilityLabel = nil
        accessibilityValue = nil
        restoreRestingFocusAppearance()
    }

    override func didUpdateFocus(in context: UIFocusUpdateContext, with coordinator: UIFocusAnimationCoordinator) {
        super.didUpdateFocus(in: context, with: coordinator)
        let focused = context.nextFocusedItem === self
        guard focused || context.previouslyFocusedItem === self else { return }
        let transition = UUID()
        nativeFocusTransition = transition
        let finish: () -> Void = { [weak self] in
            guard let self, self.nativeFocusTransition == transition else { return }
            self.nativeFocusTransition = nil
        }
        if focused {
            let heading = context.focusHeading
            coordinator.addCoordinatedFocusingAnimations({ animation in
                self.applyFocusEntry(heading: heading,
                                     inheritedDuration: UIAccessibility.isReduceMotionEnabled ? 0 : animation.duration)
            }, completion: finish)
        } else {
            coordinator.addCoordinatedUnfocusingAnimations({ _ in
                self.applyFocus(false)
            }, completion: finish)
        }
    }

    func applyFocusEntry(heading: UIFocusHeading, inheritedDuration: TimeInterval) {
        // Calibrated from the projected card's 10–90% growth with UIKit's focus lift active.
        let multiplier: Double = switch heading {
        case .left, .right: 3.8
        case .up, .down: 2.7
        default: 0
        }
        applyFocus(true, transformDuration: inheritedDuration * multiplier)
    }

    func restoreRestingFocusAppearance() {
        UIView.performWithoutAnimation { applyFocus(false) }
    }

    private func applyFocus(_ focused: Bool, transformDuration: TimeInterval = 0) {
        let applyTransforms = {
            self.artworkView.transform = focused ? Self.focusedArtworkTransform : .identity
            // Cancel the extra artwork scale on the footer while keeping UIKit's native overlay lift.
            self.footerContent.transform = focused ? Self.focusedFooterTransform : .identity
        }
        if transformDuration > 0 {
            UIView.animate(withDuration: transformDuration, delay: 0,
                           options: [.overrideInheritedDuration, .beginFromCurrentState],
                           animations: applyTransforms)
        } else {
            applyTransforms()
        }
        progressInfoBar.setFocused(focused)
        layoutIfNeeded()
        trailingBadges.setFocused(focused)
    }

    var previewArtworkView: UIView { artworkView }
    var isPreviewArtworkLiftAnimating: Bool { nativeFocusTransition != nil }
    var previewArtworkBounds: CGRect {
        let focusedFrame = artworkView.focusedFrameGuide.layoutFrame
        return isFocused && !focusedFrame.isEmpty ? focusedFrame : artworkView.bounds
    }
    var previewArtworkPresentationLayer: CALayer? {
        guard artworkView.layer.animationKeys()?.isEmpty == false else { return nil }
        return artworkView.layer.presentation()
    }
    var previewCornerRadius: CGFloat { Self.cornerRadius }
    var previewArtworkLoaded: Bool { artworkView.image != nil && artworkView.image !== Self.placeholder }

    private func loadArtwork(_ artwork: MediaArtwork, cache: ImageCacheManager) {
        var seen = Set<URL>()
        let artworkRequests: [(URL?, ImageQuality)] = [
            (artwork.square, .featuredSquare), (artwork.backdrop, .featuredBackdrop), (artwork.poster, .featured),
        ]
        let requests = artworkRequests.compactMap { url, quality -> ArtworkRequest? in
            guard let url, seen.insert(url).inserted else { return nil }
            return (url, quality)
        }
        let currentURL = displayedArtworkURL
        let currentImage = artworkView.image
        let cached = requests.enumerated().lazy.compactMap { index, request in
            let image = cache.cachedImage(for: request.url, quality: request.quality)
                ?? (request.url == currentURL ? currentImage : nil)
                ?? (request.quality == .featured ? cache.cachedImage(for: request.url) : nil)
            return image.map { (index: index, url: request.url, image: $0) }
        }.first
        displayedArtworkURL = cached?.url
        let image = cached?.image ?? Self.placeholder
        if currentImage !== image { artworkView.image = image }
        let tint = cached.flatMap { ArtworkTint.cached(for: $0.image) }
        if currentImage !== image || tint != nil { setFooterColor(tint) }
        let pending = requests.prefix(cached.map { $0.index + 1 } ?? requests.count)
        guard let first = pending.first else { return }
        artworkTask = Task { [weak self] in
            guard !Task.isCancelled else { return }
            if tint == nil, let cached { await self?.updateFooterTint(for: cached.image) }
            if cached == nil, first.quality == .featuredSquare, pending.count > 1 {
                await withTaskGroup(of: LoadedArtwork?.self) { group in
                    group.addTask { await Self.firstAvailableArtwork(in: pending.prefix(1), cache: cache) }
                    group.addTask {
                        try? await Task.sleep(for: Self.squareArtworkHeadStart)
                        return nil
                    }
                    // Either a square miss or the deadline starts the same fallback, whichever comes first.
                    var startedFallback = false
                    for await result in group {
                        guard !Task.isCancelled else { return }
                        guard let result else {
                            if !startedFallback {
                                startedFallback = true
                                group.addTask { await Self.firstAvailableArtwork(in: pending.dropFirst(), cache: cache) }
                            }
                            continue
                        }
                        await self?.showArtwork(result.image, from: result.request.url)
                        if result.request.quality == .featuredSquare {
                            group.cancelAll()
                            break
                        }
                    }
                }
            } else if let result = await Self.firstAvailableArtwork(in: pending, cache: cache) {
                await self?.showArtwork(result.image, from: result.request.url)
            }
        }
    }

    nonisolated private static func firstAvailableArtwork(in requests: ArraySlice<ArtworkRequest>,
                                                          cache: ImageCacheManager) async -> LoadedArtwork? {
        for request in requests {
            guard !Task.isCancelled else { return nil }
            if let image = await cache.image(for: request.url, quality: request.quality) {
                return (request, image)
            }
        }
        return nil
    }

    private func showArtwork(_ image: UIImage, from url: URL) async {
        guard !Task.isCancelled else { return }
        guard displayedArtworkURL != url || artworkView.image !== image else { return }
        displayedArtworkURL = url
        artworkView.image = image
        let cachedTint = ArtworkTint.cached(for: image)
        setFooterColor(cachedTint)
        if cachedTint == nil { await updateFooterTint(for: image) }
    }

    private func updateFooterTint(for image: UIImage) async {
        let color = await ArtworkTint.color(for: image)
        guard !Task.isCancelled, artworkView.image === image else { return }
        setFooterColor(color)
    }

    private func loadLogo(_ url: URL?, cache: ImageCacheManager) {
        let cached = url.flatMap { cache.cachedImage(for: $0) }
        setLogo(cached)
        guard let url, cached == nil else { return }
        logoTask = Task { [weak self] in
            guard !Task.isCancelled else { return }
            let image = await cache.image(for: url)
            guard !Task.isCancelled, let self else { return }
            self.setLogo(image)
        }
    }

    private func setLogo(_ image: UIImage?) {
        logoView.image = image
        logoView.isHidden = image == nil
        titleLabel.isHidden = image != nil
        guard let size = image?.size, size.width > 0, size.height > 0 else {
            logoWidth.constant = 0
            logoHeight.constant = 0
            return
        }
        let aspectRatio = size.width / size.height
        let wideRatio: CGFloat = 2.5
        let compactRatio: CGFloat = 2
        let compactness = min(1, max(0, (wideRatio - aspectRatio) / (wideRatio - compactRatio)))
        let maxHeight = Self.wideLogoMaxHeight + compactness * (Self.titleSlotHeight - Self.wideLogoMaxHeight)
        let scale = min(Self.logoMaxWidth / size.width, maxHeight / size.height)
        logoWidth.constant = size.width * scale
        logoHeight.constant = size.height * scale
    }

    private func setFooterColor(_ tint: UIColor?) {
        guard tint != artworkTint else { return }
        artworkTint = tint
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        let colors: [CGColor]
        if tint?.getRed(&red, green: &green, blue: &blue, alpha: nil) == true {
            let color = UIColor(red: 0.04 + red * 0.42, green: 0.04 + green * 0.42,
                                blue: 0.04 + blue * 0.42, alpha: 1)
            colors = Self.fadeAlphas.map { color.withAlphaComponent($0).cgColor }
        } else {
            colors = Self.neutralFadeColors
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        fade.gradientLayer.colors = colors
        CATransaction.commit()
    }
}
