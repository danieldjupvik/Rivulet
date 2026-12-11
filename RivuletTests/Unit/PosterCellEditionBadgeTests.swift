// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright (C) 2025-2026 Bain Gurley

import XCTest
@testable import Rivulet

/// #413: a Plex edition is named on its poster so two editions sharing artwork tell apart.
@MainActor
final class PosterCellEditionBadgeTests: XCTestCase {
    private func movie(edition: String?) -> PlexMetadata {
        var meta = PlexMetadata()
        meta.type = "movie"
        meta.title = "The Return of the King"
        meta.editionTitle = edition
        return meta
    }

    /// #504: TVPosterView keeps geometry derived from a same-aspect stand-in, so it must be tile-sized.
    func test_blankArtwork_isTileSized() {
        XCTAssertEqual(PosterCell.blankArtwork.size, MediaRowMetrics.poster.art)
        XCTAssertEqual(PosterCell.blank(for: MediaRowMetrics.music).size, MediaRowMetrics.music.art)
    }

    func test_edition_showsAndClearsOnReuse() {
        let cell = PosterCell(frame: CGRect(x: 0, y: 0, width: 220, height: 400))
        cell.configure(item: movie(edition: "Extended Edition"))
        XCTAssertEqual(cell.editionBadgeText, "Extended")
        cell.prepareForReuse()
        XCTAssertNil(cell.editionBadgeText)
        cell.configure(item: movie(edition: nil))
        XCTAssertNil(cell.editionBadgeText)
        cell.configure(item: movie(edition: ""))
        XCTAssertNil(cell.editionBadgeText, "an empty edition is no edition")
    }

    func test_rankIsClearedOnReconfigureAndReuse() {
        let cell = PosterCell(frame: CGRect(x: 0, y: 0, width: 220, height: 400))
        let meta = movie(edition: nil)
        let item = PlexMediaMapper.item(meta, providerID: "plex:abc", serverURL: "http://plex.test", authToken: "t")

        cell.configure(item: item, rank: 12)
        XCTAssertEqual(cell.accessibilityLabel, String(localized: "Rank \(12), \(item.title)"))
        cell.configure(item: item)
        XCTAssertNil(cell.accessibilityLabel)
        XCTAssertTrue(cell.previewSnapshotSourceView === cell)

        cell.configure(item: item, rank: 2)
        cell.prepareForReuse()
        XCTAssertNil(cell.accessibilityLabel)
    }

    func test_longEditionBadgeFitsBesideRankAndRegainsWidthWhenUnranked() throws {
        let cell = PosterCell(frame: CGRect(origin: .zero, size: MediaRowMetrics.poster.frame))
        let edition = "Extended Director's Cut Anniversary Edition"
        let item = PlexMediaMapper.item(movie(edition: edition), providerID: "plex:abc",
                                        serverURL: "http://plex.test", authToken: "t")
        cell.configure(item: item, rank: 123)
        cell.layoutIfNeeded()

        let artwork = cell.previewArtworkView
        let host = try XCTUnwrap(artwork.superview)
        let rank = try XCTUnwrap(host.subviews.compactMap { $0 as? PosterRankView }.first)
        let stack = try XCTUnwrap(artwork.subviews.compactMap { $0 as? UIStackView }.first { stack in
            stack.arrangedSubviews.contains { ($0 as? SourceBadgeView)?.text == edition }
        })
        let badge = try XCTUnwrap(stack.arrangedSubviews.compactMap { $0 as? SourceBadgeView }.first { $0.text == edition })
        stack.transform = .identity
        XCTAssertEqual(rank.bounds.width, rank.intrinsicContentSize.width, accuracy: 0.5)
        XCTAssertGreaterThanOrEqual(badge.convert(badge.bounds, to: host).minX, rank.frame.maxX)
        let rankedWidth = badge.bounds.width

        cell.configure(item: item)
        cell.layoutIfNeeded()
        XCTAssertGreaterThan(badge.bounds.width, rankedWidth)
        XCTAssertEqual(badge.accessibilityLabel, edition)
    }

    func test_rankedPreviewSourceIncludesIndicatorsAndExcludesRank() throws {
        let cell = PosterCell(frame: CGRect(x: 0, y: 0, width: 220, height: 400))
        let artwork = cell.previewArtworkView
        let host = try XCTUnwrap(artwork.superview)
        var meta = movie(edition: "Director's Cut")
        meta.duration = 7_200_000
        meta.viewOffset = 1_800_000
        let item = PlexMediaMapper.item(meta, providerID: "plex:abc", serverURL: "http://plex.test", authToken: "t")

        cell.configure(item: item, rank: 2)
        cell.setSourceBadge("Plex")

        let source = cell.previewSnapshotSourceView
        let rank = try XCTUnwrap(host.subviews.first { $0 is PosterRankView })
        XCTAssertTrue(source === artwork)
        XCTAssertFalse(rank.isDescendant(of: source))
        let progress = try XCTUnwrap(source.subviews.compactMap { $0 as? MediaProgressInfoBar }.first)
        XCTAssertFalse(progress.isHidden)
        let badges = source.subviews.compactMap { $0 as? UIStackView }.flatMap(\.arrangedSubviews)
        XCTAssertTrue(badges.contains { ($0 as? SourceBadgeView)?.text == "Plex" && !$0.isHidden })
        XCTAssertTrue(cell.showsTrailingDot)
    }

    /// #666: trailing badges wait for focus; a dot stands in for them at rest.
    func test_trailingBadges_restAsADot() {
        let cell = PosterCell(frame: CGRect(x: 0, y: 0, width: 220, height: 400))
        var show = PlexMetadata()
        show.type = "show"
        show.leafCount = 10
        show.viewedLeafCount = 3
        cell.configure(item: show)
        XCTAssertEqual(cell.unwatchedBadgeText, "7")
        XCTAssertTrue(cell.showsTrailingDot)
        cell.configure(item: movie(edition: "Director's Cut"))
        XCTAssertNil(cell.unwatchedBadgeText)
        XCTAssertTrue(cell.showsTrailingDot, "an edition alone gets the dot")
        cell.configure(item: movie(edition: nil))
        XCTAssertFalse(cell.showsTrailingDot, "nothing to reveal, no dot")
    }
}
