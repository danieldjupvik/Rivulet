// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright (C) 2025-2026 Bain Gurley

import Testing
import UIKit
@testable import Rivulet

@MainActor
struct HeroReconfigurationTests {
    @Test(arguments: [72, 73, 3239, 3240])
    func movieResumeCutoffsMatchAcrossTimeUnits(offset: Int) {
        let media = item("Movie", offset: Double(offset))
        let plex = PlexMetadata(type: "movie", title: "Movie", duration: 3_600_000, viewOffset: offset * 1000)
        let expected = offset == 73 || offset == 3239
        #expect((MovieResumeDisplay(movie: media) != nil) == expected)
        #expect((MovieResumeDisplay(movie: plex) != nil) == expected)
    }

    @Test
    func movieResumeShowsOnlyWholeMinutesAcrossTimeUnits() throws {
        let cases: [(runtime: Int, offset: Int, expected: String?)] = [
            (300, 241, nil),
            (300, 240, String(localized: "\(1)m")),
            (7200, 3601, String(localized: "\(59)m")),
            (7200, 3600, String(localized: "\(1)h \(0)m"))
        ]
        for (runtime, offset, expected) in cases {
            let media = item("Movie", offset: Double(offset), runtime: Double(runtime))
            let plex = PlexMetadata(type: "movie", title: "Movie", duration: runtime * 1000, viewOffset: offset * 1000)
            let mediaResume = try #require(MovieResumeDisplay(movie: media))
            let plexResume = try #require(MovieResumeDisplay(movie: plex))
            #expect(mediaResume.timeLeft == expected)
            #expect(plexResume.timeLeft == expected)
        }
    }

    @Test
    func roundedResumeTrackUsesTheActualProgress() throws {
        let pill = HeroPillButton()
        pill.setResumeProgress(MovieResumeDisplay(movie: item("In progress", offset: 108)))
        let stack = try #require(pill.subviews.compactMap { $0 as? UIStackView }.first)
        let track = try #require(stack.arrangedSubviews.compactMap { $0 as? PlaybackPillProgressView }.first)
        let width = try #require(track.fill.constraints.first { $0.firstAttribute == .width })
        #expect(width.constant == 1.5)
    }

    @Test
    func movieResumePillChangesAtTheSlideSwap() async throws {
        let overlay = HeroOverlayView()
        let items = [
            PlexMetadata(ratingKey: "1", type: "movie", title: "At the cutoff", duration: 5_400_650, viewOffset: 108_013),
            PlexMetadata(ratingKey: "2", type: "movie", title: "In progress", duration: 3_600_000, viewOffset: 1_800_000),
            PlexMetadata(ratingKey: "3", type: "episode", title: "Episode", duration: 3_600_000, viewOffset: 1_800_000)
        ]
        var playedTitles: [String] = []
        overlay.onPlay = { playedTitles.append($0.title ?? "") }
        overlay.configure(items: items, serverURL: "", authToken: "", initialIndex: 0)
        let row = try buttonRow(in: overlay)
        #expect(row.playButton.title == String(localized: "Play"))

        row.nextButton.sendActions(for: .primaryActionTriggered)
        #expect(row.playButton.title == String(localized: "Play"))
        row.playButton.sendActions(for: .primaryActionTriggered)
        #expect(playedTitles.isEmpty)
        await finishPendingSwap()
        #expect(row.playButton.title == String(localized: "\(30)m"))
        #expect(row.playButton.accessibilityLabel == String(localized: "Resume"))
        row.playButton.sendActions(for: .primaryActionTriggered)
        #expect(playedTitles == ["In progress"])

        row.nextButton.sendActions(for: .primaryActionTriggered)
        row.onPrevious?()
        row.playButton.sendActions(for: .primaryActionTriggered)
        #expect(playedTitles == ["In progress", "In progress"])

        row.nextButton.sendActions(for: .primaryActionTriggered)
        #expect(row.playButton.accessibilityLabel == String(localized: "Resume"))
        row.playButton.sendActions(for: .primaryActionTriggered)
        #expect(playedTitles == ["In progress", "In progress"])
        await finishPendingSwap()
        #expect(row.playButton.title == String(localized: "Play"))
        #expect(row.playButton.accessibilityValue == nil)

        row.nextButton.sendActions(for: .primaryActionTriggered)
        row.playButton.sendActions(for: .primaryActionTriggered)
        #expect(playedTitles == ["In progress", "In progress"])
        await finishPendingSwap()
        row.playButton.sendActions(for: .primaryActionTriggered)
        #expect(playedTitles == ["In progress", "In progress", "At the cutoff"])
    }

    @Test
    func mediaHeroSelectWaitsForTheResumePillToSwap() async throws {
        let overlay = MediaItemHeroOverlayView()
        var playedTitles: [String] = []
        overlay.configure(items: [item("In progress", offset: 1800), item("Unstarted"), item("Next title")], initialIndex: 0,
                          onIndexChanged: { _, _, _ in }, onPlay: { playedTitles.append($0.title) }, onInfo: { _ in })
        let row = try buttonRow(in: overlay)
        #expect(row.playButton.accessibilityLabel == String(localized: "Resume"))
        overlay.advance()
        row.playButton.sendActions(for: .primaryActionTriggered)
        #expect(playedTitles.isEmpty)
        await finishPendingSwap()
        row.playButton.sendActions(for: .primaryActionTriggered)
        #expect(playedTitles == ["Unstarted"])

        overlay.advance()
        row.playButton.sendActions(for: .primaryActionTriggered)
        #expect(playedTitles == ["Unstarted"])
        await finishPendingSwap()
        row.playButton.sendActions(for: .primaryActionTriggered)
        #expect(playedTitles == ["Unstarted", "Next title"])
    }

    @Test
    func pagingThroughWatchlistDoesNotReuseThePreviousMoviesResumePill() async throws {
        let overlay = MediaItemHeroOverlayView()
        overlay.configure(
            items: [item("First movie", offset: 1800), item("Catalog title"), item("Next movie", offset: 2400)],
            initialIndex: 0,
            onIndexChanged: { [weak overlay] index, _, _ in
                overlay?.setPrimaryAction(matchedInLibrary: index != 1, isOnWatchlist: false)
            },
            onPlay: { _ in }, onInfo: { _ in }
        )
        let row = try buttonRow(in: overlay)
        #expect(row.playButton.title == String(localized: "\(30)m"))

        overlay.advance()
        #expect(row.playButton.title == String(localized: "Watchlist"))
        overlay.advance()
        #expect(row.playButton.title == String(localized: "Play"))
        #expect(row.playButton.accessibilityValue == nil)
        overlay.advance()
        #expect(row.playButton.title == String(localized: "\(30)m"))

        overlay.advance()
        overlay.advance()
        await finishPendingSwap()
        #expect(row.playButton.title == String(localized: "\(20)m"))
    }

    @Test(arguments: [false, true])
    func selectWorksAsSoonAsWatchlistSwitchesToPlay(allowsPlayDuringPaging: Bool) throws {
        let cell = HeroOverlayCell()
        let overlay = cell.overlay
        var playedTitles: [String] = []
        cell.configure(withMediaItems: .init(
            items: [item("Catalog title"), item("Library match", offset: 1800), item("Another catalog title"), item("Next title")],
            initialIndex: 0,
            allowsPlayDuringPaging: allowsPlayDuringPaging,
            onIndexChanged: { [weak overlay] index, _, _ in
                overlay?.setMediaItemPrimaryAction(matchedInLibrary: index == 1 || index == 3, isOnWatchlist: false)
            },
            onPlay: { playedTitles.append($0.title) }, onInfo: { _ in }
        ))
        overlay.setMediaItemPrimaryAction(matchedInLibrary: false, isOnWatchlist: false)
        let mediaOverlay = try #require(overlay.subviews.compactMap { $0 as? MediaItemHeroOverlayView }.first)
        let row = try buttonRow(in: mediaOverlay)
        #expect(row.playButton.title == String(localized: "Watchlist"))
        row.nextButton.sendActions(for: .primaryActionTriggered)
        #expect(row.playButton.title == String(localized: "\(30)m"))
        #expect(row.playButton.accessibilityLabel == String(localized: "Resume"))
        row.playButton.sendActions(for: .primaryActionTriggered)
        #expect(playedTitles == ["Library match"])

        row.nextButton.sendActions(for: .primaryActionTriggered)
        row.nextButton.sendActions(for: .primaryActionTriggered)
        row.playButton.sendActions(for: .primaryActionTriggered)
        let expectedTitles = allowsPlayDuringPaging ? ["Library match", "Next title"] : ["Library match"]
        #expect(playedTitles == expectedTitles)
    }

    @Test(arguments: [0, 2])
    func plexRefreshDuringPagingKeepsNewSlideVisible(initialIndex: Int) async throws {
        let overlay = HeroOverlayView()
        let oldItems = (0..<3).map { PlexMetadata(type: "movie", title: "Old \($0)") }
        let newItems = (0..<3).map { PlexMetadata(type: "movie", title: "New \($0)") }
        overlay.configure(items: oldItems, serverURL: "", authToken: "", initialIndex: 0)
        let row = try buttonRow(in: overlay)
        row.nextButton.sendActions(for: .primaryActionTriggered)
        try #require(overlay.currentIndex == 1)

        overlay.configure(items: newItems, serverURL: "", authToken: "", initialIndex: initialIndex)
        await finishPendingSwap()

        #expect(overlay.currentIndex == initialIndex)
        try expectVisibleTitle("New \(initialIndex)", in: overlay)
        #expect(labels(in: overlay).contains { $0.text == "New 1" } == false)
    }

    @Test(arguments: [0, 2])
    func mediaRefreshDuringPagingKeepsNewSlideVisible(initialIndex: Int) async throws {
        let overlay = MediaItemHeroOverlayView()
        overlay.configure(items: (0..<3).map { item("Old \($0)") }, initialIndex: 0,
                          onIndexChanged: { _, _, _ in }, onPlay: { _ in }, onInfo: { _ in })
        overlay.advance()
        try #require(overlay.currentIndex == 1)

        overlay.configure(items: (0..<3).map { item("New \($0)") }, initialIndex: initialIndex,
                          onIndexChanged: { _, _, _ in }, onPlay: { _ in }, onInfo: { _ in })
        await finishPendingSwap()

        #expect(overlay.currentIndex == initialIndex)
        try expectVisibleTitle("New \(initialIndex)", in: overlay)
        #expect(labels(in: overlay).contains { $0.text == "New 1" } == false)
    }

    private func finishPendingSwap() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.asyncAfter(deadline: .now() + HeroPageMotion.metadataDelay + 0.1) {
                continuation.resume()
            }
        }
    }

    private func buttonRow(in overlay: UIView, sourceLocation: SourceLocation = #_sourceLocation) throws -> HeroButtonRowView {
        try #require(overlay.subviews.compactMap { $0 as? HeroButtonRowView }.first, sourceLocation: sourceLocation)
    }

    private func expectVisibleTitle(_ title: String, in overlay: UIView,
                                    sourceLocation: SourceLocation = #_sourceLocation) throws {
        let label = try #require(labels(in: overlay).first { $0.text == title }, sourceLocation: sourceLocation)
        var view: UIView? = label
        while let current = view {
            #expect(current.alpha == 1, sourceLocation: sourceLocation)
            #expect(current.isHidden == false, sourceLocation: sourceLocation)
            view = current.superview
        }
    }

    private func labels(in view: UIView) -> [UILabel] {
        (view as? UILabel).map { [$0] } ?? view.subviews.flatMap { labels(in: $0) }
    }

    private func item(_ title: String, offset: TimeInterval = 0, runtime: TimeInterval = 3600) -> MediaItem {
        MediaItem(ref: MediaItemRef(providerID: "test", itemID: title), kind: .movie,
                  title: title, sortTitle: nil, overview: nil, year: nil, runtime: offset > 0 ? runtime : nil,
                  parentRef: nil, grandparentRef: nil, episodeNumber: nil, seasonNumber: nil,
                  childProgress: nil,
                  userState: MediaUserState(isPlayed: false, viewOffset: offset, isFavorite: false, lastViewedAt: nil),
                  artwork: MediaArtwork(poster: nil, backdrop: nil, thumbnail: nil, logo: nil),
                  parentArtwork: nil, grandparentArtwork: nil)
    }
}
