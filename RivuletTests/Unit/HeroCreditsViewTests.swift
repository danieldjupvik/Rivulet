import UIKit
import XCTest
@testable import Rivulet

@MainActor
final class HeroCreditsViewTests: XCTestCase {
    func testCastAndDirectorCreditsWrapAboveTheActionRow() throws {
        let host = UIView(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))
        let credits = HeroCreditsView(frame: .zero)
        host.addSubview(credits)
        NSLayoutConstraint.activate([
            credits.trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: -80),
            credits.bottomAnchor.constraint(equalTo: host.bottomAnchor, constant: -115)
        ])

        let shortCredit = person("Tom Hanks")
        credits.setCredits(cast: [shortCredit], directors: [shortCredit])
        host.layoutIfNeeded()
        let cast = try XCTUnwrap(credits.arrangedSubviews.first as? UILabel)
        let director = try XCTUnwrap(credits.arrangedSubviews.last as? UILabel)
        let singleCastLine = cast.bounds.height
        let singleDirectorLine = director.bounds.height

        credits.setCredits(
            cast: [person("Ryan Reynolds"), person("Kenneth Branagh"), person("Maria Bakalova")],
            directors: [person("John Francis Daley"), person("Jonathan Goldstein")]
        )
        host.setNeedsLayout()
        host.layoutIfNeeded()

        XCTAssertEqual(cast.bounds.width, 410, accuracy: 0.5)
        XCTAssertEqual(director.bounds.width, 410, accuracy: 0.5)
        XCTAssertGreaterThan(cast.bounds.height, singleCastLine * 1.5)
        XCTAssertGreaterThan(director.bounds.height, singleDirectorLine * 1.5)
        XCTAssertEqual(cast.lineBreakMode, .byTruncatingTail)
        XCTAssertEqual(credits.frame.maxY, host.bounds.height - 115, accuracy: 0.5)

        let twoDirectorLines = director.bounds.height
        credits.setCredits(directors: [
            person("John Francis Daley"), person("Jonathan Goldstein"),
            person("Greta Gerwig"), person("Christopher Nolan"), person("Ava DuVernay")
        ])
        host.setNeedsLayout()
        host.layoutIfNeeded()

        XCTAssertEqual(director.bounds.height, twoDirectorLines, accuracy: 0.5)
        XCTAssertEqual(director.lineBreakMode, .byTruncatingTail)
    }

    func testBlankDirectorNamesAreOmitted() throws {
        let credits = HeroCreditsView(frame: .zero)
        let director = try XCTUnwrap(credits.arrangedSubviews.last as? UILabel)
        let emptyName = person("")
        let whitespaceName = person(" \t\n")

        credits.setCredits(directors: [
            emptyName, person(" John Francis Daley "), whitespaceName, person("Jonathan Goldstein")
        ])
        XCTAssertFalse(director.isHidden)
        XCTAssertEqual(director.text, String(localized: "Director") + " John Francis Daley, Jonathan Goldstein")

        credits.setCredits(directors: [emptyName, whitespaceName])
        XCTAssertTrue(director.isHidden)
        XCTAssertNil(director.text)
    }

    func testSharedEpisodeHeroShowsDirector() async throws {
        let provider = StubMediaProvider(id: UUID().uuidString)
        let item = MediaItem(
            ref: MediaItemRef(providerID: provider.id, itemID: "episode"), kind: .episode, title: "Episode",
            sortTitle: nil, overview: nil, year: nil, runtime: nil,
            parentRef: nil, grandparentRef: nil, episodeNumber: 1, seasonNumber: 1, childProgress: nil,
            userState: MediaUserState(isPlayed: false, viewOffset: 0, isFavorite: false, lastViewedAt: nil),
            artwork: MediaArtwork(poster: nil, backdrop: nil, thumbnail: nil, logo: nil),
            parentArtwork: nil, grandparentArtwork: nil)
        let director = person("Jane Campion")
        let rating = try XCTUnwrap(MediaRating(8, source: MediaRating.detailSource))
        provider.detailResult = MediaItemDetail(
            item: item, tagline: nil, genres: [], studios: [], cast: [], directors: [director], writers: [],
            chapters: [], mediaSources: [], trailerURL: nil, contentRating: nil, ratings: [rating],
            nextEpisode: nil, collections: [])
        MediaProviderRegistry.shared.register(provider)
        defer { MediaProviderRegistry.shared.unregister(providerID: provider.id) }

        let chrome = MediaDetailChromeView()
        chrome.item = item
        let ready = expectation(description: "Episode hero detail loaded")
        chrome.whenContentReady { ready.fulfill() }
        await fulfillment(of: [ready], timeout: 3)

        let stack = try XCTUnwrap(chrome.subviews.compactMap { $0 as? UIStackView }.first)
        let credits = try XCTUnwrap(stack.arrangedSubviews.last?.subviews.compactMap { $0 as? HeroCreditsView }.first)
        let label = try XCTUnwrap(credits.arrangedSubviews.last as? UILabel)
        XCTAssertFalse(label.isHidden)
        XCTAssertEqual(label.text, String(localized: "Director") + " Jane Campion")
    }

    private func person(_ name: String) -> MediaPerson {
        MediaPerson(id: name, name: name, role: nil, imageURL: nil)
    }
}
