// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright (C) 2025-2026 Bain Gurley

import SwiftUI
import Testing
@testable import Rivulet

private extension FeaturedShelfPages.Feed {
    init(_ hub: MediaHub, refresh: Int) {
        var updated = hub
        updated.featuredRefresh = refresh
        self.init(updated)
    }
}

extension FeaturedShelfTests {
    private func makeMovie(_ id: Int, title: String) -> MediaItem {
        mediaItem(PlexMetadata(ratingKey: String(id), type: "movie", title: title))
    }

    private func makeMovies(_ ids: some Sequence<Int>) -> [MediaItem] {
        ids.map { makeMovie($0, title: "Movie \($0)") }
    }

    private func makeHub(_ items: [MediaItem], pagingKey: String? = "/hubs/items") -> MediaHub {
        MediaHub(id: "curated", providerID: "plex:server", title: "Picks",
                 style: .featured, items: items, pagingKey: pagingKey)
    }

    @Test(arguments: [false, true])
    func refreshRechecksVisibleMoviesWhenPagingBecomesPossible(hadKey: Bool) {
        let movies = makeMovies(1...20)
        let promoted = Array(movies.prefix(10))
        let old = makeHub(hadKey ? movies : promoted, pagingKey: hadKey ? "/movies" : nil)
        let new = makeHub(promoted, pagingKey: "/movies")
        var pages = FeaturedShelfPages()
        let visible = movies[9]
        #expect(pages.page(for: old, approaching: visible) == nil)
        let initial = FeaturedShelfPages.Feed(old)
        let refreshed = FeaturedShelfPages.Feed(new, refresh: 1)
        let inactive = pages.reload(from: initial, to: refreshed, pending: nil, visible: [movies[0].id])
        #expect(inactive == nil)
        let page = pages.reload(from: initial, to: refreshed, pending: nil, visible: [visible.id])
        #expect(page?.offset == new.items.count)
        #expect(page == pages.page(for: new, approaching: visible))
    }

    @Test(ExclusiveKeyWindowTrait())
    func failedPageCanBeRetriedWithoutLeavingTheLastCard() async throws {
        let movie = makeMovie(1, title: "One")
        let hub = MediaHub(id: "curated", providerID: "missing-provider", title: "Picks",
                           style: .featured, items: [movie], pagingKey: "/movies")
        var appearances = 0
        var retries: [() -> Void] = []
        let shelf = FeaturedShelf(hub: hub) { _, _, retry, visibilityChanged in
            Color.clear
                .onAppear {
                    appearances += 1
                    visibilityChanged(movie, true)
                }
                .onChange(of: retry != nil) {
                    if let retry { retries.append(retry) }
                }
        }
        .environmentObject(BrowseStore())
        let window = try show(shelf)
        defer { window.restorePreviousWindow() }
        try await waitForPlayerCondition { retries.count == 1 }
        retries[0]()
        try await waitForPlayerCondition { retries.count == 2 }
        #expect(appearances == 1)
    }

    @Test
    func homeRefreshRetriesFailedPaginationWithoutAnotherAppearance() throws {
        let movie = makeMovie(1, title: "One")
        let other = makeMovie(2, title: "Two")
        let hub = makeHub([movie])
        let initial = FeaturedShelfPages.Feed(hub)
        let refreshed = FeaturedShelfPages.Feed(hub, refresh: 1)
        var pages = FeaturedShelfPages()
        let unvisited = pages.reload(from: initial, to: refreshed, pending: nil)
        #expect(unvisited == nil)
        let first = try #require(pages.page(for: hub, approaching: movie))
        let followUp = pages.apply(nil, request: first, hub: hub)
        #expect(followUp == nil)
        #expect(pages.failedPage == first)
        let retry = pages.reload(from: initial, to: refreshed, pending: nil)
        let request = try #require(retry)
        #expect(request == first)
        pages.apply(PagedResult(items: [other], total: 2, nextPage: nil), request: request, hub: hub)
        #expect(pages.failedPage == nil)
        #expect(pages.extra.map(\.id) == [other.id])
        #expect(pages.page(for: hub, approaching: other) == nil)
    }

    @Test
    func failedRefreshKeepsLoadedCardsAndRetriesTheWholeRequestedRange() throws {
        let items = makeMovies(1...3)
        let hub = makeHub([items[0]])
        var pages = FeaturedShelfPages()
        let first = try #require(pages.page(for: hub, approaching: items[0]))
        let next = Page(offset: 2, limit: first.limit)
        pages.apply(PagedResult(items: [items[1]], total: 3, nextPage: next), request: first, hub: hub)
        pages.apply(nil, request: next, hub: hub)
        let refresh = pages.reload(from: .init(hub), to: .init(hub, refresh: 1), pending: nil)
        let request = try #require(refresh)
        #expect(request.offset == first.offset)
        #expect(request.offset + request.limit == next.offset + next.limit)
        pages.apply(nil, request: request, hub: hub)
        #expect(pages.extra.map(\.id) == [items[1].id])
        #expect(pages.page(for: hub, approaching: items[1]) == request)
        let retry = pages.reload(from: .init(hub, refresh: 1), to: .init(hub, refresh: 2), pending: nil)
        #expect(retry == request)
        pages.apply(PagedResult(items: [items[2]], total: 2, nextPage: nil), request: request, hub: hub)
        #expect(pages.extra.map(\.id) == [items[2].id])
        #expect(pages.page(for: hub, approaching: items[2]) == nil)
    }

    @Test
    func partialRefreshKeepsLoadedCardsUntilTheWholeRangeArrives() throws {
        let movies = makeMovies(0..<12)
        let hub = makeHub([movies[0]])
        var pages = FeaturedShelfPages()
        let first = try #require(pages.page(for: hub, approaching: movies[0]))
        let original = Array(movies[1...8])
        pages.apply(PagedResult(items: original, total: 9, nextPage: nil), request: first, hub: hub)
        let reload = pages.reload(from: .init(hub), to: .init(hub, refresh: 1), pending: nil)
        let request = try #require(reload)
        let start = PagedResult(items: [movies[9], movies[2]], total: 12, nextPage: Page(offset: 3, limit: request.limit))
        let next = pages.apply(start, request: request, hub: hub, visible: [movies[8].id])
        #expect(pages.extra.map(\.id) == original.map(\.id))
        let middle = try #require(next)
        #expect(middle == Page(offset: 3, limit: 6))
        let duplicates = PagedResult(items: [movies[2], movies[0]], total: 12, nextPage: Page(offset: 5, limit: middle.limit))
        let followUp = pages.apply(duplicates, request: middle, hub: hub)
        #expect(pages.extra.map(\.id) == original.map(\.id))
        let last = try #require(followUp)
        #expect(last == Page(offset: 5, limit: 4))
        let end = PagedResult(items: Array(movies[5...8]), total: 12, nextPage: Page(offset: 9, limit: last.limit))
        let more = pages.apply(end, request: last, hub: hub, visible: [movies[8].id])
        #expect(pages.extra.map(\.id) == [9, 2, 5, 6, 7, 8].map { movies[$0].id })
        #expect(more == Page(offset: 9, limit: first.limit))
    }

    @Test(arguments: [false, true])
    func interruptedRefreshRestartsWithoutMixingResults(failed: Bool) throws {
        let movies = makeMovies(0..<6)
        let hub = makeHub([movies[0]])
        var pages = FeaturedShelfPages()
        let first = try #require(pages.page(for: hub, approaching: movies[0]))
        let original = Array(movies[1...3])
        pages.apply(PagedResult(items: original, total: 4, nextPage: nil), request: first, hub: hub)
        let reload = pages.reload(from: .init(hub), to: .init(hub, refresh: 1), pending: nil)
        let request = try #require(reload)
        let start = PagedResult(items: [movies[4]], total: 6, nextPage: Page(offset: 2, limit: 3))
        let partial = pages.apply(start, request: request, hub: hub)
        let next = try #require(partial)
        if failed {
            pages.apply(nil, request: next, hub: hub)
            #expect(pages.page(for: hub, approaching: movies[3]) == request)
        }
        let retry = pages.reload(from: .init(hub, refresh: 1), to: .init(hub, refresh: 2), pending: failed ? nil : next)
        #expect(retry == request)
        #expect(pages.extra.map(\.id) == original.map(\.id))
        pages.apply(PagedResult(items: [movies[5]], total: 2, nextPage: nil), request: request, hub: hub)
        #expect(pages.extra.map(\.id) == [movies[5].id])
        #expect(pages.page(for: hub, approaching: movies[5]) == nil)
    }

    @Test
    func duplicateOnlyBatchCanReachTheNextTitle() throws {
        let movie = makeMovie(1, title: "One")
        let hub = makeHub([movie])
        var pages = FeaturedShelfPages()
        let first = try #require(pages.page(for: hub, approaching: movie))
        let next = Page(offset: 3, limit: first.limit)
        let followUp = pages.apply(PagedResult(items: [movie, movie], total: 4, nextPage: next), request: first, hub: hub)
        let request = try #require(followUp)
        #expect(request == next)
        let other = makeMovie(2, title: "Two")
        pages.apply(PagedResult(items: [other], total: 4, nextPage: nil), request: request, hub: hub)
        #expect(pages.extra.map(\.id) == [other.id])
        #expect(pages.page(for: hub, approaching: other) == nil)
    }

    @Test
    func homeRefreshReplacesTheLoadedTailWhenPromotedIDsStayTheSame() throws {
        let items = makeMovies(1...3)
        var hub = makeHub([items[0]], pagingKey: "/original")
        let initial = FeaturedShelfPages.Feed(hub)
        let refreshed = FeaturedShelfPages.Feed(hub, refresh: 1)
        #expect(initial != refreshed)
        var pages = FeaturedShelfPages()
        let first = try #require(pages.page(for: hub, approaching: items[0]))
        pages.apply(PagedResult(items: [items[1]], total: 2, nextPage: nil), request: first, hub: hub)
        let reload = pages.reload(from: initial, to: refreshed, pending: nil)
        let request = try #require(reload)
        #expect(pages.extra.map(\.id) == [items[1].id])
        pages.apply(PagedResult(items: [items[2]], total: 2, nextPage: nil), request: request, hub: hub)
        #expect(pages.extra.map(\.id) == [items[2].id])

        hub.pagingKey = "/replacement"
        let changed = FeaturedShelfPages.Feed(hub, refresh: 1)
        #expect(changed != refreshed)
        let replacement = pages.reload(from: refreshed, to: changed, pending: nil)
        #expect(pages.extra.isEmpty)
        #expect(replacement?.offset == hub.items.count)
        hub.pagingKey = nil
        let removed = pages.reload(from: changed, to: .init(hub, refresh: 1), pending: replacement)
        #expect(removed == nil)
    }

    @Test(arguments: [2, 3, 4])
    func changingPromotedTitlesKeepsTheLoadedRangeAndPendingPage(promotedCount: Int) throws {
        let movies = makeMovies(0..<60)
        let original = makeHub(Array(movies.prefix(3)))
        let updated = makeHub(Array([movies[3], movies[1], movies[2], movies[0]].prefix(promotedCount)))
        var pages = FeaturedShelfPages()
        let first = try #require(pages.page(for: original, approaching: movies[2]))
        let next = Page(offset: first.offset + first.limit, limit: first.limit)
        pages.apply(PagedResult(items: Array(movies[first.offset..<next.offset]), total: movies.count, nextPage: next),
                    request: first, hub: original)
        let reload = pages.reload(from: .init(original), to: .init(updated, refresh: 1), pending: next)
        #expect(pages.extra.map(\.id) == movies[4..<next.offset].map(\.id))
        let request = try #require(reload)
        #expect(request.offset == updated.items.count)
        #expect(request.offset + request.limit == next.offset + next.limit)
        let replacement = Array(movies[5...12])
        pages.apply(PagedResult(items: replacement, total: updated.items.count + replacement.count, nextPage: nil),
                    request: request, hub: updated)
        #expect(pages.extra.map(\.id) == replacement.map(\.id))
    }

    @Test
    func refreshCanExtendAPreviouslyCompleteShelfWithoutAnotherAppearance() throws {
        let movies = makeMovies(0..<12)
        let hub = makeHub([movies[0]])
        var pages = FeaturedShelfPages()
        let first = try #require(pages.page(for: hub, approaching: movies[0]))
        let tail = Array(movies[1...10])
        pages.apply(PagedResult(items: tail, total: 11, nextPage: nil), request: first, hub: hub)
        #expect(pages.page(for: hub, approaching: movies[10]) == nil)
        let reload = pages.reload(from: .init(hub), to: .init(hub, refresh: 1), pending: nil)
        let request = try #require(reload)
        let result = PagedResult(items: tail, total: 12, nextPage: Page(offset: 11, limit: request.limit))
        var atStart = pages
        let paused = atStart.apply(result, request: request, hub: hub, visible: [movies[0].id])
        #expect(paused == nil)
        let next = pages.apply(result, request: request, hub: hub, visible: [movies[10].id])
        #expect(next == Page(offset: 11, limit: first.limit))
        let continuation = try #require(next)
        let end = pages.apply(PagedResult(items: [movies[11]], total: 12, nextPage: nil),
                              request: continuation, hub: hub, visible: [movies[10].id])
        #expect(end == nil)
        #expect(pages.extra.map(\.id) == movies.dropFirst().map(\.id))
    }

    @Test
    func duplicatePagesStopOnAnEmptyResponseOrAStalledCursor() throws {
        let movie = makeMovie(1, title: "One")
        let hub = makeHub([movie])
        for (items, offset) in [([movie], 1), ([movie], 4), ([], 2)] {
            var pages = FeaturedShelfPages()
            let first = try #require(pages.page(for: hub, approaching: movie))
            let result = PagedResult(items: items, total: 4, nextPage: Page(offset: offset, limit: first.limit))
            let followUp = pages.apply(result, request: first, hub: hub)
            #expect(followUp == nil)
            #expect(pages.page(for: hub, approaching: movie) == nil)
        }
    }

    @Test
    func hubGridKeepsTheFirstCopyOfEachTitleInServerOrder() {
        let first = makeMovie(1, title: "First")
        let duplicate = makeMovie(1, title: "Duplicate")
        let other = makeMovie(2, title: "Other")
        #expect([other, first, duplicate, other].uniqued().map(\.title) == ["Other", "First"])
    }

    @Test
    func featuredShelfContinuesPastThePromotedBatchInServerOrder() throws {
        let movies = makeMovies(1...27)
        var hub = makeHub(Array(movies.prefix(24)), pagingKey: nil)
        var pages = FeaturedShelfPages()
        #expect(pages.page(for: hub, approaching: movies[23]) == nil)
        hub.pagingKey = "/hubs/items?identifier=movie.curated"
        #expect(pages.page(for: hub, approaching: movies[0]) == nil)
        let first = try #require(pages.page(for: hub, approaching: movies[18]))
        #expect(first.offset == 24)
        let next = Page(offset: 27, limit: 24)
        pages.apply(PagedResult(items: [movies[23], movies[24], movies[24]], total: 28, nextPage: next),
                    request: first, hub: hub)
        #expect(pages.page(for: hub, approaching: movies[24]) == next)
        let refresh = pages.reload(from: .init(hub), to: .init(hub, refresh: 1), pending: nil)
        #expect(refresh == Page(offset: 24, limit: 3))
        pages.apply(PagedResult(items: Array(movies.suffix(2)), total: 29, nextPage: nil), request: next, hub: hub)
        #expect((hub.items + pages.extra).map(\.id) == movies.map(\.id))
        #expect(pages.page(for: hub, approaching: movies[26]) == nil)
        let neighbors = FeaturedShelfPages.neighbors(of: movies[22], in: hub.items + pages.extra)
        #expect(neighbors.artwork.map(\.id) == [23, 24, 25, 26, 21, 20].map { movies[$0].id })
    }

    @Test
    func refreshingSeveralFeaturedPagesKeepsTheNormalPageSize() throws {
        let movies = makeMovies(0..<100)
        let hub = makeHub(Array(movies.prefix(20)))
        var pages = FeaturedShelfPages()
        let first = try #require(pages.page(for: hub, approaching: movies[19]))
        for offset in [first.offset, first.offset + first.limit] {
            let end = offset + first.limit
            pages.apply(PagedResult(items: Array(movies[offset..<end]), total: movies.count,
                                    nextPage: Page(offset: end, limit: first.limit)),
                        request: Page(offset: offset, limit: first.limit), hub: hub)
        }
        let reload = pages.reload(from: .init(hub), to: .init(hub, refresh: 1), pending: nil)
        let refresh = try #require(reload)
        #expect(refresh.limit == first.limit * 2)
        let end = refresh.offset + refresh.limit
        let result = PagedResult(items: Array(movies[refresh.offset..<end]), total: movies.count,
                                 nextPage: Page(offset: end, limit: refresh.limit))
        pages.apply(result, request: refresh, hub: hub)
        let next = try #require(pages.page(for: hub, approaching: movies[end - 1]))
        #expect(next.offset == end)
        #expect(next.limit == first.limit)
    }

    @Test
    func featuredLogosWarmFartherInBothDirectionsAfterNearCards() {
        let items = makeMovies(0..<16)
        let neighbors = FeaturedShelfPages.neighbors(of: items[5], in: items)
        #expect(neighbors.logos.starts(with: neighbors.artwork, by: { $0.id == $1.id }))
        #expect(Set(neighbors.logos.map(\.id)) == Set((0...13).filter { $0 != 5 }.map { items[$0].id }))
        #expect(FeaturedShelfPages.neighbors(of: items[0], in: items).logos.map(\.id) == items[1...8].map(\.id))
        #expect(FeaturedShelfPages.neighbors(of: items[15], in: items).logos.map(\.id) == items[7...14].reversed().map(\.id))
    }
}
