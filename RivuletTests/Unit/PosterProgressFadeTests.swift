// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0

import Testing
import UIKit
@testable import Rivulet

@MainActor
struct PosterProgressFadeTests {
    private func homePoster() -> PosterCell {
        let cell = PosterCell(frame: CGRect(origin: .zero, size: MediaRowMetrics.poster.frame))
        let item = MediaItem(
            ref: .init(providerID: "test", itemID: "1"), kind: .movie, title: "Poster",
            sortTitle: nil, overview: nil, year: nil, runtime: 7200, parentRef: nil, grandparentRef: nil,
            episodeNumber: nil, seasonNumber: nil, childProgress: nil,
            userState: .init(isPlayed: false, viewOffset: 1800, isFavorite: false, lastViewedAt: nil),
            artwork: .init(poster: nil, backdrop: nil, thumbnail: nil, logo: nil),
            parentArtwork: nil, grandparentArtwork: nil
        )
        cell.configure(item: item, usesStaticProgressFade: true)
        cell.layoutIfNeeded()
        return cell
    }

    private func artwork(_ color: UIColor) -> UIImage {
        let bounds = CGRect(x: 0, y: 0, width: 16, height: 9)
        return UIGraphicsImageRenderer(size: bounds.size).image { context in
            color.setFill()
            context.fill(bounds)
        }
    }

    @Test(arguments: [false, true])
    func progressFadeCapsBrightTintsOnly(bright: Bool) async throws {
        let source = bright ? UIColor(red: 0.96, green: 0.86, blue: 0.18, alpha: 1)
                            : UIColor(red: 0.20, green: 0.18, blue: 0.13, alpha: 1)
        let image = artwork(source)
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

    enum Change: CaseIterable { case replace, clear, reuse }

    @Test(arguments: Change.allCases)
    func lateTintCannotRepaintPoster(_ change: Change) async throws {
        let cell = homePoster()
        let fade = try #require(cell.previewArtworkView.subviews.compactMap { $0 as? PosterProgressFadeView }.first)
        let gradient = try #require(fade.subviews.first as? GradientView)
        func colors() throws -> [CGColor] {
            try #require(gradient.gradientLayer.colors as? [CGColor])
        }
        let fallback = try colors()
        let replacement = artwork(.blue)
        let url = URL(fileURLWithPath: "/\(UUID())")
        var pending: CheckedContinuation<UIColor?, Never>?
        fade.setArtwork(artwork(.red), url: URL(fileURLWithPath: "/\(UUID())")) { _, _ in
            await withCheckedContinuation { pending = $0 }
        }
        let first = try #require(fade.tintTask)
        try await waitForPlayerCondition { pending != nil }
        let completion = try #require(pending)
        switch change {
        case .replace:
            #expect(ArtworkTint.cached(for: url) == nil)
            fade.setArtwork(replacement, url: url)
            await fade.tintTask?.value
        case .clear:
            fade.setArtwork(nil, url: nil)
        case .reuse:
            cell.prepareForReuse()
            #expect(fade.isHidden)
        }
        completion.resume(returning: .red)
        let current = try colors()
        await first.value
        #expect(first.isCancelled)
        #expect(try colors() == current)
        if change == .replace {
            #expect(ArtworkTint.cached(for: url) != nil)
            #expect(current != fallback)
            let rgb = try #require(current.last?.components)
            #expect(rgb[2] > rgb[0])
        } else {
            #expect(current == fallback)
        }
    }

    @Test func contrastAcrossProgressLabel() async throws {
        let cell = homePoster()
        let views = cell.previewArtworkView.subviews
        let fade = try #require(views.compactMap { $0 as? PosterProgressFadeView }.first)
        let bar = try #require(views.compactMap { $0 as? MediaProgressInfoBar }.first)
        let stack = try #require(bar.subviews.first as? UIStackView)
        let label = try #require(stack.arrangedSubviews.compactMap { $0 as? UILabel }.first)
        let rect = label.convert(label.bounds, to: fade)
        try #require(!rect.isEmpty && fade.bounds.contains(rect))
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(CGContext(data: nil, width: Int(fade.bounds.width), height: Int(fade.bounds.height),
                                             bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.translateBy(x: 0, y: CGFloat(context.height))
        context.scaleBy(x: 1, y: -1)
        let pixels = try #require(context.data?.assumingMemoryBound(to: UInt8.self))
        func luminance(_ offset: Int) -> Double {
            func linear(_ byte: UInt8) -> Double {
                let c = Double(byte) / 255
                return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(pixels[offset]) + 0.7152 * linear(pixels[offset + 1])
                + 0.0722 * linear(pixels[offset + 2])
        }
        for color in [UIColor.white, .yellow, UIColor(white: 0.1, alpha: 1), .darkGray] {
            let url = URL(fileURLWithPath: "/\(UUID())")
            let image = artwork(color)
            fade.setArtwork(image, url: url)
            await fade.tintTask?.value
            try #require(ArtworkTint.cached(for: url) != nil)
            context.setFillColor(color.cgColor)
            context.fill(fade.bounds)
            fade.layer.render(in: context)
            // Paint one column at full glyph coverage and compare it with the adjacent background.
            let x = Int(rect.midX)
            context.setFillColor(label.textColor.cgColor)
            context.fill(CGRect(x: x, y: 0, width: 1, height: context.height))
            func contrast(_ y: Int) -> Double {
                let offset = y * context.bytesPerRow + x * 4
                return (luminance(offset) + 0.05) / (luminance(offset + 4) + 0.05)
            }
            let rows = Int(rect.minY)..<Int(ceil(rect.maxY))
            let minimum = try #require(rows.map(contrast).min())
            #expect(minimum >= 3, "Minimum contrast on \(color) was \(minimum)")
        }
    }
}
