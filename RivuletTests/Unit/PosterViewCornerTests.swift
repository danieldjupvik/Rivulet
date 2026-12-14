// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright (C) 2025-2026 Bain Gurley

import Testing
import TVUIKit
import UIKit
@testable import Rivulet

@MainActor
struct PosterViewCornerTests {
    @Test func legacyAppleTVsMaskTheFocusEffect() {
        #expect(RoundedPoster.needsFocusMask(model: "AppleTV5,3"))
        #expect(RoundedPoster.needsFocusMask(model: "AppleTV6,2"))
        #expect(!RoundedPoster.needsFocusMask(model: "AppleTV11,1"))
        #expect(!RoundedPoster.needsFocusMask(model: "AppleTV14,1"))
        #expect(!RoundedPoster.needsFocusMask(model: "AppleTV18,1"))
    }

    @Test(arguments: [false, true])
    func onlyMaskedPostersRefreshAfterArtworkArrives(masked: Bool) throws {
        let poster = MaskTrackingPoster()
        poster.image = PosterCell.blankArtwork
        poster.imageView.masksFocusEffectToContents = masked
        var maskSource: UIImage?
        poster.tracker.onMaskEnabled = { [weak poster] in
            maskSource = poster?.image
        }
        let artwork = try makeArtwork(for: MediaRowMetrics.poster)

        poster.setPosterArtwork(artwork)

        #expect(poster.image === artwork)
        #expect(poster.imageView.masksFocusEffectToContents == masked)
        #expect(maskSource === (masked ? artwork : nil))
    }

    @Test func watchlistKeepsTheFocusPolicyOnReuse() throws {
        let cell = WatchlistPosterCell(frame: CGRect(origin: .zero, size: MediaRowMetrics.poster.frame))
        cell.prepareForReuse()
        let imageView = try #require(cell.previewArtworkView as? UIImageView)
        #expect(imageView.masksFocusEffectToContents == RoundedPoster.masksFocusEffectToContents)
    }

    @Test(arguments: [false, true], [false, true])
    func nativeOverlayAndCornersSurviveArtworkReplacementAndReuse(isMusic: Bool, masked: Bool) throws {
        let tile = isMusic ? MediaRowMetrics.music : MediaRowMetrics.poster
        let cell = PosterCell(frame: CGRect(origin: .zero, size: tile.frame))
        var item = PlexMetadata()
        item.type = isMusic ? "album" : "movie"
        item.title = "Corner check"
        item.duration = 7_200_000
        item.viewOffset = 1_800_000
        cell.configure(item: item)
        let poster = try #require(cell.contentView.subviews.compactMap { $0 as? TVPosterView }.first)
        #expect(poster.imageView.masksFocusEffectToContents == RoundedPoster.masksFocusEffectToContents)
        poster.imageView.masksFocusEffectToContents = masked
        let overlay = cell.previewArtworkView
        let originalClipping = poster.imageView.clipsToBounds
        let artwork = try makeArtwork(for: tile)
        for reuse in [false, true] {
            if reuse {
                cell.prepareForReuse()
                cell.configure(item: item)
            }
            poster.setPosterArtwork(artwork)
            cell.setNeedsLayout()
            cell.layoutIfNeeded()
            let host = poster.imageView.overlayContentView
            #expect(overlay.superview === host)
            #expect(abs(overlay.frame.minX - host.bounds.minX) < 0.01)
            #expect(abs(overlay.frame.minY - host.bounds.minY) < 0.01)
            #expect(abs(overlay.frame.width - host.bounds.width) < 0.01)
            #expect(abs(overlay.frame.height - host.bounds.height) < 0.01)
            #expect(poster.imageView.clipsToBounds == originalClipping)
            if !isMusic {
                let band = try #require(overlay.subviews.compactMap { $0 as? BottomInfoBlurView }.first)
                #expect(band.isHidden == false)
                #expect(abs(band.frame.width - overlay.bounds.width) < 0.01)
                #expect(abs(band.frame.maxY - overlay.bounds.maxY) < 0.01)
            }
            #expect(poster.imageView.masksFocusEffectToContents == masked)
            for corner in [UIRectCorner.topLeft, .topRight, .bottomLeft, .bottomRight] {
                #expect(abs(overlay.effectiveRadius(corner: corner) - RoundedPoster.cornerRadius) < 0.01)
            }
        }
    }

    @Test(arguments: [false, true])
    func unfocusCleanupResetsHostsWithoutWalkingOverlayEffects(isContinueWatching: Bool) throws {
        let cell: any PreviewSourceTile
        let resetFocus: @MainActor () -> Void
        if isContinueWatching {
            let card = ContinueWatchingCell(frame: CGRect(origin: .zero, size: MediaRowMetrics.continueWatching.frame))
            cell = card
            resetFocus = card.resetStaleFocusAppearance
        } else {
            let card = PosterCell(frame: CGRect(origin: .zero, size: MediaRowMetrics.poster.frame))
            cell = card
            resetFocus = card.resetStaleFocusAppearance
        }
        let poster = try #require(cell.contentView.subviews.compactMap { $0 as? TVPosterView }.first)
        let host = poster.imageView.overlayContentView
        let content = UIView()
        cell.previewArtworkView.addSubview(content)
        let hostTransform = CGAffineTransform(translationX: 3, y: 2)
        let contentTransform = CGAffineTransform(scaleX: 0.9, y: 0.9)
        host.transform = hostTransform
        cell.previewArtworkView.transform = CGAffineTransform(scaleX: 1.1, y: 1.1)
        content.transform = contentTransform
        poster.transform = CGAffineTransform(scaleX: 1.1, y: 1.1)

        resetFocus()

        #expect(poster.transform.isIdentity)
        #expect(host.transform.isIdentity)
        #expect(cell.previewArtworkView.transform.isIdentity)
        #expect(content.transform == contentTransform)
    }

    @Test(arguments: [false, true])
    func progressFadeCapsBrightTintsOnly(bright: Bool) async throws {
        let source = bright ? UIColor(red: 0.96, green: 0.86, blue: 0.18, alpha: 1)
                            : UIColor(red: 0.20, green: 0.18, blue: 0.13, alpha: 1)
        let bounds = CGRect(x: 0, y: 0, width: 16, height: 9)
        let image = UIGraphicsImageRenderer(size: bounds.size).image { context in
            source.setFill()
            context.fill(bounds)
        }
        let url = URL(fileURLWithPath: "/poster-progress-fade-test-\(UUID())")
        let tint = try #require(await ArtworkTint.color(for: url, image: image))
        let fade = PosterProgressFadeView()
        fade.setArtwork(image, url: url)
        let gradient = try #require(fade.subviews.first as? GradientView)
        let colors = try #require(gradient.gradientLayer.colors as? [CGColor])
        let stop = try #require(colors.last)
        if bright {
            let space = try #require(CGColorSpace(name: CGColorSpace.linearSRGB))
            let rgb = try #require(stop.converted(to: space, intent: .defaultIntent, options: nil)?.components)
            #expect(abs(0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2] - 0.10) < 0.001)
        } else {
            let sampled = try #require(tint.cgColor.components)
            let rgb = try #require(stop.components)
            for channel in 0..<3 {
                #expect(abs(rgb[channel] - (0.9 * sampled[channel] + 0.1)) < 0.001)
            }
        }
    }

    private func makeArtwork(for tile: MediaRowMetrics.Tile) throws -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: tile.art, format: .layeredArtwork(scale: 1))
        let source = renderer.image { context in
            UIColor.red.setFill()
            context.fill(CGRect(origin: .zero, size: tile.art))
        }
        return RoundedPoster.render(try #require(source.cgImage), shape: .init(tile: tile, scale: 2))
    }
}

private final class MaskTrackingPoster: TVPosterView {
    let tracker = MaskTrackingImageView()
    override var imageView: UIImageView { tracker }
}

private final class MaskTrackingImageView: UIImageView {
    var onMaskEnabled: (() -> Void)?

    override var masksFocusEffectToContents: Bool {
        didSet {
            if !oldValue && masksFocusEffectToContents { onMaskEnabled?() }
        }
    }
}
