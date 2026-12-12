// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright (C) 2025-2026 Bain Gurley

import Foundation
import Synchronization
import Testing
import UIKit
@testable import Rivulet

@MainActor
struct FeaturedShelfTests {
    private let movieLabel = String(localized: "Movie")

    private func footerContent(in artwork: UIImageView) throws -> UIView {
        try #require(artwork.overlayContentView.subviews.first { view in
            view.subviews.contains { $0 is MediaProgressInfoBar }
        })
    }

    @Test(arguments: ["movie.curated", "movie.curated.1.1"])
    func usesFeaturedPresentationForCuratedPlexHubs(identifier: String) {
        #expect(PlexHub.isFeaturedHomeHub(identifier, isContinueWatching: false, provider: .plex))
        #expect(!PlexHub.isFeaturedHomeHub(identifier, isContinueWatching: true, provider: .plex))
        #expect(!PlexHub.isFeaturedHomeHub(identifier, isContinueWatching: false, provider: .jellyfin))
        #expect(!PlexHub.isFeaturedHomeHub(identifier, isContinueWatching: false, provider: .emby))
    }

    @Test(arguments: ["movie.curatedSpecial", "show.curated.1.1", "movie.recentlyAdded", ""])
    func keepsOtherPlexHubsInTheirUsualLayout(identifier: String) {
        #expect(!PlexHub.isFeaturedHomeHub(identifier, isContinueWatching: false, provider: .plex))
    }

    @Test
    func roundTripsFeaturedArtworkAndServerTitleInCachedHub() throws {
        let json = #"""
        {
          "ratingKey": "7", "type": "movie", "title": "Movie Title", "art": "/backdrop",
          "Image": [{"type":"backgroundSquare","url":"/square"}, {"type":"clearLogo","url":"/logo"}],
          "Genre": [{"tag":"Comedy"}]
        }
        """#
        let metadata = try JSONDecoder().decode(PlexMetadata.self, from: Data(json.utf8))
        let item = PlexMediaMapper.item(metadata, providerID: "plex:server", serverURL: "https://example.com",
                                        authToken: "token")
        let hub = CachedHomeHub(id: "hub", title: "Julefilmer", isContinueWatching: false, hubKey: nil,
                                hubIdentifier: "movie.curated.1.1", totalSize: nil, items: [item])
        let cached = try JSONDecoder().decode(CachedHomeHub.self, from: JSONEncoder().encode(hub))
        let art = try #require(cached.items.first?.artwork)
        #expect(art.square?.absoluteString == "https://example.com/square?X-Plex-Token=token")
        #expect(art.backdrop?.path == "/backdrop")
        #expect(art.logo?.path == "/logo")
        #expect(cached.items.first?.genres == ["Comedy"])
        #expect(cached.title == "Julefilmer")
        #expect(PlexHub.isFeaturedHomeHub(cached.hubIdentifier, isContinueWatching: cached.isContinueWatching,
                                         provider: .plex))
    }

    @Test
    func decodesArtworkCachedBeforeSquareArtWasAvailable() throws {
        let json = #"{"backdrop":"https://example.com/backdrop","logo":"https://example.com/logo"}"#
        let art = try JSONDecoder().decode(MediaArtwork.self, from: Data(json.utf8))
        #expect(art.square == nil)
        #expect(art.backdrop?.path == "/backdrop")
    }

    @Test(arguments: [false, true])
    func ignoresSquareArtworkOnStandardShelves(isContinueWatching: Bool) {
        func token(for movie: PlexMetadata) -> Int {
            let item = PlexMediaMapper.item(movie, providerID: "plex:server", serverURL: "https://example.com",
                                            authToken: "token")
            let section = HomeSectionData.hub(id: .hub("test"), title: "Movies", items: [item],
                                              isContinueWatching: isContinueWatching, hubKey: nil, hubIdentifier: nil)
            return PlexHomeViewController.shelfContentToken(section)
        }

        var movie = PlexMetadata(ratingKey: "7", type: "movie", title: "Movie Title")
        let original = token(for: movie)
        movie.Image = [PlexImage(type: "backgroundSquare", url: "/square")]
        #expect(token(for: movie) == original)
        movie.Image = [PlexImage(type: "backgroundSquare", url: "/updated-square")]
        #expect(token(for: movie) == original)
        movie.thumb = "/updated-poster"
        #expect(token(for: movie) != original)
    }

    @Test
    func featuredArtworkAndFooterChangesInvalidateTheShelf() {
        func token(for movie: PlexMetadata) -> Int {
            let item = PlexMediaMapper.item(movie, providerID: "plex:server", serverURL: "https://example.com",
                                            authToken: "token")
            var section = HomeSectionData.hub(id: .hub("curated"), title: "Julefilmer", items: [item],
                                              isContinueWatching: false, hubKey: nil, hubIdentifier: "movie.curated")
            section.isFeatured = true
            return PlexHomeViewController.shelfContentToken(section)
        }
        var movie = PlexMetadata(ratingKey: "7", type: "movie", title: "Movie Title", duration: 7_200_000)
        movie.viewOffset = 1_200_000
        let original = token(for: movie)
        movie.duration = 8_400_000
        let runtimeChanged = token(for: movie)
        #expect(runtimeChanged != original)
        movie.editionTitle = "Director's Cut"
        let editionChanged = token(for: movie)
        #expect(editionChanged != runtimeChanged)
        movie.Image = [PlexImage(type: "backgroundSquare", url: "/new-square")]
        let squareChanged = token(for: movie)
        #expect(squareChanged != editionChanged)
        movie.thumb = "/new-poster"
        #expect(token(for: movie) != squareChanged)
    }

    @Test
    func showsATwoLineTitleAndSingleLineMetadataWithoutALogo() throws {
        let metadata = PlexMetadata(ratingKey: "7", type: "movie", title: "A Movie With a Long Title",
                                    Genre: [PlexTag(tag: ""), PlexTag(tag: "Comedy"), PlexTag(tag: "Adventure"),
                                            PlexTag(tag: "Drama")])
        let item = PlexMediaMapper.item(metadata, providerID: "plex:server", serverURL: "https://example.com",
                                        authToken: "token")
        let cell = FeaturedMediaCell(frame: CGRect(x: 0, y: 0, width: 600, height: 760))
        cell.configure(item: item)

        let artwork = try #require(cell.previewArtworkView as? UIImageView)
        let labels = try footerContent(in: artwork).subviews.compactMap { $0 as? UILabel }
        let title = try #require(labels.first { $0.text == item.title })
        let caption = try #require(labels.first { $0.text == "\(movieLabel) · Comedy · Adventure" })
        #expect(title.isHidden == false)
        #expect(title.numberOfLines == 2)
        #expect(caption.numberOfLines == 1)
        #expect(cell.accessibilityValue == caption.text)
        #expect(cell.previewArtworkLoaded == false)
        #expect(artwork.image?.cgImage?.bitsPerComponent == 8)
    }

    @Test
    func labelsAFeaturedCollectionUsingItsMediaKind() throws {
        let metadata = PlexMetadata(ratingKey: "8", type: "collection", title: "Holiday Movies")
        let item = PlexMediaMapper.item(metadata, providerID: "plex:server", serverURL: "https://example.com",
                                        authToken: "token")
        let cell = FeaturedMediaCell(frame: CGRect(x: 0, y: 0, width: 600, height: 760))
        cell.configure(item: item)

        let artwork = try #require(cell.previewArtworkView as? UIImageView)
        let labels = try footerContent(in: artwork).subviews.compactMap { $0 as? UILabel }
        let expected = String(localized: "Collection")
        #expect(labels.contains { $0.text == expected })
        #expect(cell.accessibilityValue == expected)
    }

    @Test
    func featuredArtworkTierCanFillTheFocusedCardAtDoubleScale() {
        let focused = MediaRowMetrics.featuredFocusedArtworkSize
        let tier = ImageQuality.featured.maxPixelSize
        #expect(tier >= focused.height * 2)
        #expect(tier * 2 / 3 >= focused.width * 2)
    }

    @Test
    func featuredSquareUsesPlexSquareArtTranscoding() throws {
        let url = try #require(URL(string: "http://localhost:32400/library/metadata/7/squareArt/123?X-Plex-Token=test"))
        let quality = ImageQuality.featuredSquare
        let request = quality.requestURL(for: url)
        let items = try #require(URLComponents(url: request, resolvingAgainstBaseURL: false)?.queryItems)
        #expect(request.path == "/photo/:/transcode")
        #expect(items.first { $0.name == "url" }?.value == url.path)
        #expect(items.first { $0.name == "width" }?.value == String(Int(quality.maxPixelSize)))
        #expect(quality.maxPixelSize >= MediaRowMetrics.featuredFocusedArtworkSize.height * 2)
        #expect(quality.maxPixelSize < ImageQuality.featured.maxPixelSize)
    }

    @Test
    func featuredBackdropRequestsOnlyThePixelsNeededForTheCrop() throws {
        let url = try #require(URL(string: "http://localhost:32400/library/metadata/7/art?X-Plex-Token=test"))
        let quality = ImageQuality.featuredBackdrop
        let request = quality.requestURL(for: url)
        let queryItems = try #require(URLComponents(url: request, resolvingAgainstBaseURL: false)?.queryItems)
        let width = try #require(queryItems.first { $0.name == "width" }.flatMap(\.value).flatMap(Int.init))
        let height = try #require(queryItems.first { $0.name == "height" }.flatMap(\.value).flatMap(Int.init))
        let focused = MediaRowMetrics.featuredFocusedArtworkSize

        #expect(request.path == "/photo/:/transcode")
        #expect(CGFloat(height) >= focused.height * 2)
        #expect(width == (height * 16 + 8) / 9)
        #expect(quality.maxPixelSize == CGFloat(width))
        #expect(quality.maxPixelSize < ImageQuality.full.maxPixelSize)
    }

    @Test(arguments: [false, true])
    func updatesFooterTintWhenArtworkChangesAtTheSameURL(warmReplacement: Bool) async throws {
        var metadata = PlexMetadata(ratingKey: "7", type: "movie", title: "North Point")
        metadata.thumb = "/library/metadata/7/thumb"
        let item = PlexMediaMapper.item(metadata, providerID: "plex:server", serverURL: "https://example.com",
                                        authToken: "test")
        let poster = try #require(item.artwork.poster)
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent(ImageQuality.featured.requestURL(for: poster).absoluteString.sha256Hash())
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 16, height: 20), format: .layeredArtwork(scale: 1))
        func writePoster(_ color: UIColor) throws {
            let data = renderer.pngData { context in
                color.setFill()
                context.fill(renderer.format.bounds)
            }
            try data.write(to: file, options: .atomic)
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FeaturedArtworkProtocol.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }

        let cell = FeaturedMediaCell(frame: CGRect(x: 0, y: 0, width: 600, height: 760))
        defer { cell.prepareForReuse() }
        let artwork = try #require(cell.previewArtworkView as? UIImageView)
        let fade = try #require(artwork.overlayContentView.subviews.compactMap { $0 as? GradientView }.first)
        func footerRedMinusBlue() -> CGFloat {
            guard let bottom = (fade.gradientLayer.colors as? [CGColor])?.last else { return 0 }
            var red: CGFloat = 0
            var blue: CGFloat = 0
            UIColor(cgColor: bottom).getRed(&red, green: nil, blue: &blue, alpha: nil)
            return red - blue
        }

        try writePoster(.red)
        cell.configure(item: item, imageCache: ImageCacheManager(cacheDirectory: directory, session: session))
        try await waitForPlayerCondition { footerRedMinusBlue() > 0.2 }
        let original = try #require(artwork.image)

        try writePoster(.blue)
        let refreshedCache = ImageCacheManager(cacheDirectory: directory, session: session)
        if warmReplacement { try #require(await refreshedCache.image(for: poster, quality: .featured) != nil) }
        cell.configure(item: item, imageCache: refreshedCache)
        #expect((artwork.image !== original) == warmReplacement)
        try await waitForPlayerCondition { footerRedMinusBlue() < -0.2 }
        #expect(artwork.image !== original)
    }

    @Test(arguments: [true, false], [true, false])
    func fallsBackWhenPreferredArtworkIsUnavailable(hasBackdrop: Bool, delayedSquare: Bool) async throws {
        let key = delayedSquare ? "delayed-\(UUID().uuidString)" : "7"
        let path = "/library/metadata/\(key)"
        var metadata = PlexMetadata(ratingKey: key, type: "movie", title: "North Point")
        metadata.Image = [PlexImage(type: "backgroundSquare", url: "\(path)/squareArt")]
        metadata.art = hasBackdrop ? "\(path)/art" : nil
        metadata.thumb = "\(path)/thumb"
        let item = PlexMediaMapper.item(metadata, providerID: "plex:server", serverURL: "https://example.com",
                                        authToken: "test")
        let square = try #require(item.artwork.square)
        let fallback = try #require(hasBackdrop ? item.artwork.backdrop : item.artwork.poster)
        let quality: ImageQuality = hasBackdrop ? .featuredBackdrop : .featured
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FeaturedArtworkProtocol.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let cache = ImageCacheManager(cacheDirectory: directory, session: session)
        let cell = FeaturedMediaCell(frame: CGRect(x: 0, y: 0, width: 600, height: 760))
        defer { cell.prepareForReuse() }

        cell.configure(item: item, imageCache: cache)
        // A local 404 should bypass the square artwork's 350 ms head start.
        let timeout: Duration = delayedSquare ? .seconds(2) : .milliseconds(300)
        try await waitForPlayerCondition(timeout: timeout) { cell.previewArtworkLoaded }
        let artwork = try #require(cell.previewArtworkView as? UIImageView)
        let decoded = try #require(cache.cachedImage(for: fallback, quality: quality))
        #expect(artwork.image === decoded)
        if delayedSquare {
            let sizedSquare = ImageQuality.featuredSquare.requestURL(for: square)
            try #require(FeaturedArtworkProtocol.finishDelayedSquare(at: sizedSquare))
            try await waitForPlayerCondition {
                guard let preferred = cache.cachedImage(for: square, quality: .featuredSquare) else { return false }
                return artwork.image === preferred
            }
        }
    }

    @Test(arguments: [false, true])
    func cropsCachedFeaturedBackdropAtTheDisplaySize(isSVG: Bool) async throws {
        let url = try #require(URL(string: "http://127.0.0.1:9/library/metadata/\(UUID())/art?X-Plex-Token=test"))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let quality = ImageQuality.featuredBackdrop
        let sized = quality.requestURL(for: url)
        let file = directory.appendingPathComponent(sized.absoluteString.sha256Hash())
        let bytes: Data
        if isSVG {
            bytes = Data("""
            <svg xmlns="http://www.w3.org/2000/svg" width="3840" height="2160">
              <rect width="3840" height="2160" fill="blue"/>
            </svg>
            """.utf8)
        } else {
            let renderer = UIGraphicsImageRenderer(size: CGSize(width: 3840, height: 2160),
                                                    format: .layeredArtwork(scale: 1))
            bytes = renderer.jpegData(withCompressionQuality: 0.8) {
                UIColor.systemBlue.setFill()
                $0.fill(CGRect(x: 0, y: 0, width: 3840, height: 2160))
            }
        }
        try bytes.write(to: file)

        let cache = ImageCacheManager(cacheDirectory: directory)
        let image = try #require(await cache.image(for: url, quality: quality))
        let bitmap = try #require(image.cgImage)
        let focused = MediaRowMetrics.featuredFocusedArtworkSize
        #expect(bitmap.width == Int(focused.width * 2))
        #expect(bitmap.height == Int(focused.height * 2))
        #expect(bitmap.alphaInfo == (isSVG ? .premultipliedLast : .noneSkipLast))
        #expect(cache.cachedImage(for: url, quality: quality) === image)
    }

    @Test
    func heroBackdropCompletesItsShowcaseAtTheFeaturedRest() {
        let height: CGFloat = 1080
        let shelfTop: CGFloat = 796
        let featuredRest: CGFloat = 400
        let standard = HeroBackdropView.scrollAppearance(featuredRest, shelfTop: shelfTop, height: height)
        let featured = HeroBackdropView.scrollAppearance(featuredRest, shelfTop: shelfTop, height: height,
                                                         showcaseTravel: featuredRest)
        #expect(standard.showcase > 0)
        #expect(featured.showcase == 0)
        #expect(height - featured.lift == shelfTop - featuredRest)
    }

    @Test
    func fitsClearLogosToTheirAspectRatioAtTheBottomOfTheTitleSlot() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let cache = ImageCacheManager(cacheDirectory: directory)
        defer { try? FileManager.default.removeItem(at: directory) }
        let cell = FeaturedMediaCell(frame: CGRect(x: 0, y: 0, width: 600, height: 760))
        let artwork = try #require(cell.previewArtworkView as? UIImageView)
        let footerViews = try footerContent(in: artwork).subviews
        let logo = try #require(footerViews.compactMap { $0 as? UIImageView }.first { !($0 is WatchedGlyphView) })
        let caption = try #require(footerViews.compactMap { $0 as? UILabel }.first { $0.numberOfLines == 1 })

        for (source, expected) in [
            (CGSize(width: 600, height: 100), CGSize(width: 312, height: 52)),
            (CGSize(width: 500, height: 200), CGSize(width: 210, height: 84)),
            (CGSize(width: 450, height: 200), CGSize(width: 234, height: 104)),
            (CGSize(width: 200, height: 200), CGSize(width: 124, height: 124))
        ] {
            var metadata = PlexMetadata(ratingKey: "7", type: "movie", title: "North Point")
            metadata.Image = [PlexImage(type: "clearLogo", url: "/logo-\(Int(source.width)).png")]
            let item = PlexMediaMapper.item(metadata, providerID: "plex:server", serverURL: "https://example.com",
                                            authToken: "token")
            let url = try #require(item.artwork.logo)
            let key = ImageQuality.thumb.requestURL(for: url).absoluteString.sha256Hash()
            let renderer = UIGraphicsImageRenderer(size: source, format: .layeredArtwork(scale: 1))
            try renderer.pngData {
                UIColor.white.setFill()
                $0.fill(renderer.format.bounds)
            }.write(to: directory.appendingPathComponent(key))
            try #require(await cache.image(for: url) != nil)

            cell.configure(item: item, imageCache: cache)
            cell.layoutIfNeeded()
            #expect(!logo.isHidden)
            #expect(logo.bounds.size == expected)
            #expect(caption.frame.minY - logo.frame.maxY == 12)
        }
    }

    @Test
    func fitsPlaybackStateBelowAnUnchangingTitleAndMetadata() throws {
        var metadata = PlexMetadata(ratingKey: "7", type: "movie", title: "North Point",
                                    Genre: [PlexTag(tag: "Drama")], duration: 7_200_000)
        let cell = FeaturedMediaCell(frame: CGRect(x: 0, y: 0, width: 600, height: 760))
        func configure() {
            let item = PlexMediaMapper.item(metadata, providerID: "plex:server", serverURL: "https://example.com",
                                            authToken: "token")
            cell.configure(item: item)
            cell.layoutIfNeeded()
        }
        configure()
        let artwork = try #require(cell.previewArtworkView as? UIImageView)
        let footer = try footerContent(in: artwork)
        let labels = footer.subviews.compactMap { $0 as? UILabel }
        let title = try #require(labels.first { $0.text == metadata.title })
        let caption = try #require(labels.first { $0.text == "\(movieLabel) · Drama" })
        let logo = try #require(footer.subviews.compactMap { $0 as? UIImageView }.first { !($0 is WatchedGlyphView) })
        let progress = try #require(footer.subviews.compactMap { $0 as? MediaProgressInfoBar }.first)
        let watched = try #require(footer.subviews.compactMap { $0 as? WatchedGlyphView }.first)
        let restingTitle = title.frame
        let restingLogoY = logo.frame.maxY
        let restingCaption = caption.frame
        #expect(caption.frame.maxY > 0)
        #expect(progress.isHidden)
        #expect(watched.isHidden)
        #expect(cell.accessibilityValue == "\(movieLabel) · Drama")

        metadata.viewCount = 1
        metadata.viewOffset = 1_200_000
        configure()
        #expect(!progress.isHidden)
        #expect(watched.isHidden)
        #expect(title.frame == restingTitle)
        #expect(logo.frame.maxY == restingLogoY)
        #expect(caption.frame == restingCaption)

        #expect(progress.frame.minY > caption.frame.maxY)
        #expect(footer.bounds.maxY - progress.frame.maxY >= 20)
        #expect(progress.frame.width >= caption.frame.width)
        #expect(progress.frame.midX == caption.frame.midX)
        let stack = try #require(progress.subviews.compactMap { $0 as? UIStackView }.first)
        let track = try #require(stack.arrangedSubviews.dropFirst().first)
        #expect(track.bounds.width > progress.bounds.width / 2)
        let remaining = try #require(stack.arrangedSubviews.compactMap { $0 as? UILabel }.first)
        let time = try #require(remaining.text)
        #expect(time == String(localized: "\(1)h \(40)m"))
        #expect(cell.accessibilityValue == "\(movieLabel) · Drama, \(String(localized: "\(time) left"))")
        let fill = try #require(track.subviews.first?.subviews.first)
        #expect(abs(fill.bounds.width - track.bounds.width / 6) < 1)

        metadata.viewOffset = nil
        configure()
        #expect(progress.isHidden)
        #expect(!watched.isHidden)
        #expect(cell.accessibilityValue == "\(movieLabel) · Drama, \(String(localized: "Watched"))")
        #expect(watched.alpha == 1)
        #expect(footer.bounds.maxY - watched.frame.maxY >= 20)
        #expect(watched.alignmentRect(forFrame: watched.frame).midY == progress.frame.midY)
        #expect(watched.frame.maxX == progress.frame.maxX)
        #expect(logo.frame.maxY == restingLogoY)
        #expect(caption.frame == restingCaption)

        metadata.duration = 45_000
        metadata.viewOffset = 30_000
        configure()
        let inProgress = String(localized: "featured.inProgress", defaultValue: "In progress")
        #expect(!progress.isHidden)
        #expect(cell.accessibilityValue == "\(movieLabel) · Drama, \(inProgress)")
    }

    @Test
    func laysOutThreeAcrossAndRestoresAnItemAtTheSavedOffset() throws {
        let row = ShelfRowCell(frame: CGRect(x: 0, y: 0, width: 1920, height: 808))
        let inner = try #require(row.rowCollectionView)
        var tileTitle = "Before refresh"
        row.cellProvider = { collection, path in
            let cell = collection.dequeueReusableCell(withReuseIdentifier: FeaturedMediaCell.reuseID, for: path)
            cell.accessibilityLabel = tileTitle
            return cell
        }
        row.configure(kind: .featured, realCount: 4, hasSkeleton: false, contentToken: 1, initialOffset: 600)
        row.layoutIfNeeded()
        inner.layoutIfNeeded()

        let first = try #require(inner.layoutAttributesForItem(at: IndexPath(item: 0, section: 0)))
        let fourthPath = IndexPath(item: 3, section: 0)
        let fourth = try #require(inner.layoutAttributesForItem(at: fourthPath))
        #expect(inner.isScrollEnabled)
        #expect(first.frame.midX - MediaRowMetrics.featured.art.width / 2 == 80)
        #expect(first.frame.midX - MediaRowMetrics.featuredFocusedArtworkSize.width / 2 == 56)
        #expect(first.frame.size == CGSize(width: 600, height: 760))
        #expect(fourth.frame.minX - first.frame.minX == 1800)
        #expect(inner.contentSize.width - inner.bounds.width == 600)
        #expect(inner.contentOffset.x == 600)

        row.armFocusRestore(on: 3)
        let fourthCell = try #require(inner.cellForItem(at: fourthPath))
        #expect(row.preferredFocusEnvironments.first === fourthCell)
        #expect(inner.contentOffset.x == 600)

        inner.contentOffset.x = 0
        row.prepareFocusRestoreLayout(on: 2, savedOffset: 600)
        #expect(inner.contentOffset.x == 600)

        row.configure(kind: .featured, realCount: 6, hasSkeleton: false, contentToken: 2, initialOffset: 600)
        inner.contentOffset.x = 750
        #expect(inner.contentOffset.x == 750)
        inner.layoutIfNeeded()
        let visibleCell = try #require(inner.cellForItem(at: fourthPath))
        tileTitle = "After refresh"
        row.configure(kind: .featured, realCount: 6, hasSkeleton: false, contentToken: 3, initialOffset: 600)
        inner.layoutIfNeeded()
        #expect(inner.contentOffset.x == 750)
        #expect(inner.cellForItem(at: fourthPath) === visibleCell)
        #expect(visibleCell.accessibilityLabel == "After refresh")
        row.updateCounts(realCount: 5, hasSkeleton: false)
        #expect(inner.contentOffset.x == 600)

        var savedOffset: CGFloat?
        row.onOffsetChanged = { savedOffset = $0 }
        inner.contentOffset.x = 1200
        row.scrollViewDidEndDragging(inner, willDecelerate: true)
        #expect(savedOffset == nil)
        row.scrollViewDidEndDecelerating(inner)
        #expect(savedOffset == 1200)
        inner.contentOffset.x = 600
        row.scrollViewDidEndDragging(inner, willDecelerate: false)
        #expect(savedOffset == 600)

        row.prepareForReuse()
        row.configure(kind: .poster, realCount: 4, hasSkeleton: false, contentToken: 4, initialOffset: 0)
        #expect(inner.isScrollEnabled == false)
    }

    @Test(ExclusiveKeyWindowTrait())
    func firstFeaturedCardStaysAlignedWhenPreparedRowEntersWindow() throws {
        let host = UIViewController()
        let window = try TestKeyWindow(rootViewController: host)
        let row = ShelfRowCell(frame: CGRect(x: 0, y: 160, width: 1920, height: 808))
        let inner = try #require(row.rowCollectionView)
        row.cellProvider = { collection, path in
            collection.dequeueReusableCell(withReuseIdentifier: FeaturedMediaCell.reuseID, for: path)
        }
        row.configure(kind: .featured, realCount: 6, hasSkeleton: false, contentToken: 1, initialOffset: 0)

        host.additionalSafeAreaInsets.left = 80
        host.view.addSubview(row)
        window.makeKeyAndVisible()
        defer { window.restorePreviousWindow() }
        host.view.layoutIfNeeded()
        row.layoutIfNeeded()
        inner.layoutIfNeeded()

        try #require(inner.safeAreaInsets.left > 0)
        let first = try #require(inner.layoutAttributesForItem(at: IndexPath(item: 0, section: 0)))
        let firstArtX = inner.convert(first.frame, to: row).midX - MediaRowMetrics.featured.art.width / 2
        #expect(firstArtX == MediaRowMetrics.rowLeading)
        #expect(inner.contentOffset.x == 0)
    }

    @Test
    func featuredPreviewWithoutSourceFrameLeavesMorphCardUnconfigured() throws {
        let metadata = PlexMetadata(ratingKey: "7", type: "movie", title: "North Point")
        let item = PlexMediaMapper.item(metadata, providerID: "plex:server", serverURL: "https://example.com",
                                        authToken: "token")
        let controller = PreviewCarouselViewController(
            items: [item], selectedIndex: 0, sourceFrame: .zero,
            sourceTarget: PreviewSourceTarget(rowID: "featured", itemID: "7"), onDismiss: { _ in })
        controller.view.frame = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        controller.view.layoutIfNeeded()
        let standIn = try #require(controller.view.subviews.compactMap { $0 as? PreviewCardView }.first)
        #expect(standIn.isHidden)
        #expect(standIn.item == nil)
    }

    @Test(ExclusiveKeyWindowTrait())
    func featuredPreviewSnapshotsPreserveBothShelfAndCarouselIndices() throws {
        let host = UIViewController()
        let window = try TestKeyWindow(rootViewController: host)
        let row = ShelfRowCell(frame: CGRect(x: 0, y: 100, width: 1920, height: 808))
        let inner = try #require(row.rowCollectionView)
        row.cellProvider = { collection, path in
            collection.dequeueReusableCell(withReuseIdentifier: FeaturedMediaCell.reuseID, for: path)
        }
        row.configure(kind: .featured, realCount: 3, hasSkeleton: false, contentToken: 1, initialOffset: 0)
        host.view.addSubview(row)
        window.makeKeyAndVisible()
        defer { window.restorePreviousWindow() }
        host.view.layoutIfNeeded()
        inner.layoutIfNeeded()

        let cells = try (0..<3).map { index in
            try #require(inner.cellForItem(at: IndexPath(item: index, section: 0)) as? FeaturedMediaCell)
        }
        let artwork = try cells.map { try #require($0.previewArtworkView as? UIImageView) }
        let loaded = UIGraphicsImageRenderer(size: CGSize(width: 16, height: 20), format: .layeredArtwork(scale: 1))
            .image { context in
                UIColor.blue.setFill()
                context.fill(context.format.bounds)
            }
        let placeholder = artwork[2].image
        artwork[0].image = loaded
        artwork[2].image = loaded
        let indexMap = [1: 0, 2: 1]
        let entry = row.visibleEntrySnapshots(itemIndexMap: indexMap, afterScreenUpdates: true)
        #expect(entry.map(\.itemIndex) == [1])
        #expect(entry.compactMap(\.sourceRowIndex) == [2])

        artwork[1].image = loaded
        artwork[2].image = placeholder
        let exit = row.visibleEntrySnapshots(itemIndexMap: indexMap, afterScreenUpdates: true)
        #expect(exit.map(\.itemIndex) == [0])
        row.previewHiding = .items(Set(exit.compactMap(\.sourceRowIndex)))
        #expect(cells.map(\.contentView.isHidden) == [false, true, false])
        row.previewHiding = .all
        #expect(cells.allSatisfy { $0.contentView.isHidden })
        row.previewHiding = .none
        #expect(cells.allSatisfy { !$0.contentView.isHidden })
    }

    @Test(ExclusiveKeyWindowTrait(), arguments: [1, 4], [false, true])
    func keepsFocusedMovieWhenFeaturedRowReorders(destination: Int, grows: Bool) async throws {
        try await checkFeaturedReorder(destination: destination, grows: grows, reuse: false)
    }

    @Test(ExclusiveKeyWindowTrait(), arguments: [false, true])
    func keepsFocusedMovieAfterRebindingIdenticalFeaturedContent(grows: Bool) async throws {
        try await checkFeaturedReorder(destination: 1, grows: grows, reuse: true)
    }

    private func checkFeaturedReorder(destination: Int, grows: Bool, reuse: Bool) async throws {
        let host = UIViewController()
        let window = try TestKeyWindow(rootViewController: host)
        let row = ShelfRowCell(frame: CGRect(x: 0, y: 100, width: 1920, height: 808))
        let inner = try #require(row.rowCollectionView)
        host.view.addSubview(row)
        var items = (0..<5).map { index in
            let metadata = PlexMetadata(ratingKey: String(index), type: "movie", title: "Movie \(index)")
            return PlexMediaMapper.item(metadata, providerID: "plex:server", serverURL: "https://example.com",
                                        authToken: "token")
        }
        row.cellProvider = { collection, path in
            let cell = collection.dequeueReusableCell(withReuseIdentifier: FeaturedMediaCell.reuseID,
                                                      for: path) as! FeaturedMediaCell
            cell.configure(item: items[path.item])
            return cell
        }
        row.tileIdentity = { items[safe: $0]?.ref.itemID }
        row.liveIdentity = { items[safe: $0]?.ref.itemID }
        if reuse {
            row.configure(kind: .featured, realCount: items.count, hasSkeleton: false, contentToken: 1, initialOffset: 600)
            row.prepareForReuse()
        }
        row.configure(kind: .featured, realCount: items.count, hasSkeleton: false, contentToken: 1, initialOffset: 0)
        #expect(inner.contentOffset.x == 0)
        window.makeKeyAndVisible()
        defer { window.restorePreviousWindow() }
        host.view.layoutIfNeeded()
        row.layoutIfNeeded()
        inner.layoutIfNeeded()
        let system = try #require(UIFocusSystem.focusSystem(for: row))
        let original = try #require(inner.cellForItem(at: IndexPath(item: 0, section: 0)))
        system.requestFocusUpdate(to: original)
        system.updateFocusIfNeeded()
        try await waitForPlayerCondition { system.focusedItem === original }

        let movie = items.removeFirst()
        if grows {
            let metadata = PlexMetadata(ratingKey: "new", type: "movie", title: "New Movie")
            items.insert(PlexMediaMapper.item(metadata, providerID: "plex:server", serverURL: "https://example.com",
                                              authToken: "token"), at: 0)
        }
        items.insert(movie, at: destination)
        row.configure(kind: .featured, realCount: items.count, hasSkeleton: false, contentToken: 2, initialOffset: 0,
                      featuredIndexOfItem: { ref in items.firstIndex { $0.ref == ref } })
        try await waitForPlayerCondition { row.focusedItemIndex() == destination }
        #expect((system.focusedItem as? FeaturedMediaCell)?.representedItem == movie.ref)
        var selected: MediaItemRef?
        row.onSelect = { selected = items[$0].ref }
        let focusedIndex = try #require(row.focusedItemIndex())
        row.collectionView(inner, didSelectItemAt: IndexPath(item: focusedIndex, section: 0))
        #expect(selected == movie.ref)
    }

    @Test(ExclusiveKeyWindowTrait(), arguments: [UIFocusHeading.left, .right, .up, .down])
    func directionalFocusEntryKeepsFooterCounterScaleInSync(heading: UIFocusHeading) async throws {
        let host = UIViewController()
        let window = try TestKeyWindow(rootViewController: host)
        let cell = FeaturedMediaCell(frame: CGRect(x: 80, y: 100, width: 600, height: 760))
        host.view.addSubview(cell)
        window.makeKeyAndVisible()
        defer { window.restorePreviousWindow() }
        cell.layoutIfNeeded()

        let art = try #require(cell.previewArtworkView as? UIImageView)
        let footer = try footerContent(in: art)
        try await waitForPlayerCondition { art.layer.presentation()?.affineTransform() == .identity }

        let inheritedDuration: TimeInterval = 0.12
        UIView.animate(withDuration: inheritedDuration) {
            cell.applyFocusEntry(heading: heading, inheritedDuration: inheritedDuration)
        }
        var transforms: (art: CGAffineTransform, footer: CGAffineTransform)?
        try await waitForPlayerCondition {
            guard let artLayer = art.layer.presentation(), let footerLayer = footer.layer.presentation() else {
                return false
            }
            let currentArt = artLayer.affineTransform()
            let progress = (currentArt.a - 1) / (art.transform.a - 1)
            guard (0.40...0.75).contains(progress) else { return false }
            transforms = (currentArt, footerLayer.affineTransform())
            return true
        }
        let live = try #require(transforms)
        #expect(abs(live.art.a * live.footer.a - 1) < 0.003)
        #expect(abs(live.art.d * live.footer.d - 1) < 0.003)
    }

    @Test(ExclusiveKeyWindowTrait(), arguments: [false, true])
    func featuredFooterStaysOnArtworkDuringFocus(isWatched: Bool) async throws {
        final class Host: UIViewController {
            var target: UIView?

            override var preferredFocusEnvironments: [UIFocusEnvironment] {
                target.map { [$0] } ?? super.preferredFocusEnvironments
            }
        }
        let host = Host()
        let window = try TestKeyWindow(rootViewController: host)
        let row = ShelfRowCell(frame: CGRect(x: 0, y: 100, width: 1920, height: 808))
        let inner = try #require(row.rowCollectionView)
        host.view.addSubview(row)
        row.cellProvider = { collection, path in
            let cell = collection.dequeueReusableCell(withReuseIdentifier: FeaturedMediaCell.reuseID,
                                                      for: path) as! FeaturedMediaCell
            var metadata = PlexMetadata(ratingKey: String(path.item), type: "movie", title: "North Point",
                                        duration: 7_200_000)
            metadata.editionTitle = path.item == 0 ? "Extended Edition" : "Theatrical Cut"
            if isWatched {
                metadata.viewCount = 1
            } else {
                metadata.viewOffset = 1_200_000
            }
            let item = PlexMediaMapper.item(metadata, providerID: "plex:server", serverURL: "https://example.com",
                                            authToken: "token")
            cell.configure(item: item)
            return cell
        }
        row.configure(kind: .featured, realCount: 2, hasSkeleton: false, contentToken: 1, initialOffset: 0)
        window.makeKeyAndVisible()
        defer { window.restorePreviousWindow() }
        host.view.layoutIfNeeded()
        row.layoutIfNeeded()
        inner.layoutIfNeeded()
        let first = try #require(inner.cellForItem(at: IndexPath(item: 0, section: 0)) as? FeaturedMediaCell)
        let second = try #require(inner.cellForItem(at: IndexPath(item: 1, section: 0)))
        let focus = try #require(UIFocusSystem.focusSystem(for: row))
        let art = try #require(first.previewArtworkView as? UIImageView)
        let overlay = art.overlayContentView
        let fade = try #require(overlay.subviews.compactMap { $0 as? GradientView }.first)
        let badges = try #require(overlay.subviews.compactMap { $0 as? ArtworkTrailingBadgesView }.first)
        #expect(first.accessibilityLabel == second.accessibilityLabel)
        #expect(first.accessibilityValue?.contains("Extended Edition") == true)
        #expect(second.accessibilityValue?.contains("Theatrical Cut") == true)
        let originalArtwork = UIGraphicsImageRenderer(size: CGSize(width: 16, height: 16)).image {
            UIColor.systemBlue.setFill()
            $0.fill(CGRect(x: 0, y: 0, width: 16, height: 16))
        }
        art.image = originalArtwork
        let footer = try footerContent(in: art)
        let metadata = try #require(footer.subviews.compactMap { $0 as? UILabel }.first { $0.text == movieLabel })
        let indicator = try #require(footer.subviews.first {
            isWatched ? $0 is WatchedGlyphView : $0 is MediaProgressInfoBar
        })
        #expect(!indicator.isHidden)
        func frames() -> (image: CGRect, metadata: CGRect, indicator: CGRect) {
            first.layoutIfNeeded()
            return (art.convert(first.isFocused ? art.focusedFrameGuide.layoutFrame : art.bounds, to: first),
                    metadata.convert(metadata.bounds, to: first), indicator.convert(indicator.bounds, to: first))
        }
        func move(to target: UICollectionViewCell) async throws {
            host.target = target
            host.setNeedsFocusUpdate()
            host.updateFocusIfNeeded()
            focus.requestFocusUpdate(to: target)
            focus.updateFocusIfNeeded()
            try await waitForPlayerCondition {
                focus.focusedItem === target && art.transform.isIdentity == (target !== first)
            }
        }
        try await move(to: second)
        let resting = frames()
        let restingMetadataFrame = metadata.frame
        let restingIndicatorFrame = indicator.frame
        let restingBadgeFrame = badges.frame
        #expect(badges.showsDot)
        #expect(!badges.showsBadges)
        #expect(first.previewArtworkBounds == art.bounds)
        try await move(to: first)
        let sourceWindow = try #require(first.window)
        #expect(first.isPreviewArtworkLiftAnimating)
        #expect(PreviewEntrySnapshot.capture(first, itemIndex: 0, in: sourceWindow, afterScreenUpdates: false) == nil)
        #expect(PreviewEntrySnapshot.capture(first, itemIndex: 0, in: sourceWindow, afterScreenUpdates: true) == nil)
        _ = frames()
        let metadataAtFocusUpdate = metadata.frame
        let indicatorAtFocusUpdate = indicator.frame
        try await waitForPlayerCondition {
            !first.isPreviewArtworkLiftAnimating && first.previewArtworkPresentationLayer == nil
        }
        let focused = frames()
        let badgeFrame = badges.convert(badges.bounds, to: first)
        #expect(badges.editionText == "Extended")
        #expect(badges.showsBadges)
        #expect(!badges.showsDot)
        #expect(focused.image.maxX - badgeFrame.maxX >= 32)
        #expect(badgeFrame.minY - focused.image.minY >= 20)
        #expect(badges.transform.isIdentity)
        #expect(art.image === originalArtwork)
        #expect(fade.gradientLayer.superlayer === overlay.layer)
        let visibleArtwork = art.convert(art.focusedFrameGuide.layoutFrame, to: sourceWindow)
        let snapshot = try #require(PreviewEntrySnapshot.capture(first, itemIndex: 0, in: sourceWindow,
                                                                 afterScreenUpdates: false))
        #expect(abs(snapshot.sourceFrame.minX - visibleArtwork.minX) < 1)
        #expect(abs(snapshot.sourceFrame.minY - visibleArtwork.minY) < 1)
        #expect(abs(snapshot.sourceFrame.width - visibleArtwork.width) < 1)
        #expect(abs(snapshot.sourceFrame.height - visibleArtwork.height) < 1)
        #expect(snapshot.sourceFrame.width > art.convert(art.bounds, to: sourceWindow).width)
        #expect(abs(snapshot.snapshotView.bounds.width - snapshot.sourceFrame.width) < 1)
        #expect(abs(snapshot.snapshotView.bounds.height - snapshot.sourceFrame.height) < 1)

        do {
            let growth = CABasicAnimation(keyPath: "transform")
            growth.fromValue = NSValue(caTransform3D: CATransform3DIdentity)
            growth.toValue = NSValue(caTransform3D: art.layer.transform)
            growth.duration = 1
            growth.speed = 0
            growth.timeOffset = 0.5
            art.layer.add(growth, forKey: "testPreviewGrowth")
            defer { art.layer.removeAnimation(forKey: "testPreviewGrowth") }
            try await waitForPlayerCondition {
                guard let presentation = art.layer.presentation() else { return false }
                return presentation.affineTransform().a < art.transform.a - 0.005
            }

            let visibleLayer = try #require(art.layer.presentation())
            let windowLayer = try #require(sourceWindow.layer.presentation())
            let onscreen = visibleLayer.convert(art.focusedFrameGuide.layoutFrame, to: windowLayer)
            let midGrowth = try #require(PreviewEntrySnapshot.capture(first, itemIndex: 0, in: sourceWindow,
                                                                      afterScreenUpdates: false))
            #expect(midGrowth.sourceFrame.width < snapshot.sourceFrame.width - 2)
            #expect(midGrowth.sourceFrame == onscreen)
            #expect(abs(midGrowth.snapshotView.bounds.width - onscreen.width) < 1)
            #expect(abs(midGrowth.snapshotView.bounds.height - onscreen.height) < 1)
        }

        #expect(metadata.frame == metadataAtFocusUpdate)
        #expect(indicator.frame == indicatorAtFocusUpdate)
        #expect(focused.image.width > resting.image.width)
        #expect(focused.metadata.height > resting.metadata.height)
        #expect(footer.transform == art.transform.inverted())
        #expect(metadata.transform.isIdentity)
        #expect(indicator.transform.isIdentity)
        #expect(metadata.frame == restingMetadataFrame)
        #expect(indicator.frame == restingIndicatorFrame)
        #expect(fade.frame == overlay.bounds)
        #expect(focused.metadata.minX - focused.image.minX >= 32)
        #expect(focused.image.maxX - focused.indicator.maxX >= 36)
        #expect(focused.image.maxY - focused.indicator.maxY >= 20)

        row.resetVisibleFocusAppearance(except: 0)
        #expect(badges.showsBadges)
        #expect(metadata.frame == metadataAtFocusUpdate)

        // Simulate preview cleanup before the original tile gets an unfocus callback.
        row.resetVisibleFocusAppearance(except: 1)
        #expect(art.transform.isIdentity)
        #expect(footer.transform.isIdentity)
        #expect(metadata.frame == restingMetadataFrame)
        #expect(indicator.frame == restingIndicatorFrame)
        #expect(badges.frame == restingBadgeFrame)
        #expect(badges.showsDot)
        #expect(!badges.showsBadges)

        // Refresh the focused cell while its appearance is still reset.
        try #require(focus.focusedItem === first)
        var refresh = PlexMetadata(ratingKey: "0", type: "movie", title: "North Point", duration: 7_200_000)
        refresh.editionTitle = "Extended Edition"
        refresh.viewOffset = 900_000
        let refreshedItem = PlexMediaMapper.item(refresh, providerID: "plex:server", serverURL: "https://example.com",
                                                 authToken: "token")
        first.configure(item: refreshedItem)
        #expect(!art.transform.isIdentity)
        #expect(footer.transform == art.transform.inverted())
        #expect(metadata.frame == metadataAtFocusUpdate)
        #expect(badges.showsBadges)
        art.image = originalArtwork

        try await move(to: second)
        #expect(art.image === originalArtwork)
        #expect(frames().metadata == resting.metadata)
        #expect(badges.showsDot)
        first.prepareForReuse()
        #expect(!badges.showsDot)
        #expect(badges.editionText == nil)
        #expect(first.accessibilityValue == nil)
    }
}

private nonisolated final class FeaturedArtworkProtocol: URLProtocol {
    private static let pending = Mutex<[URL: FeaturedArtworkProtocol]>([:])
    private static let image = Data(base64Encoded:
        "iVBORw0KGgoAAAANSUhEUgAAAAQAAAAFCAIAAADtz9qMAAAAEElEQVR4nGP4z8AARwxkcACbwRPtBhPQCgAAAABJRU5ErkJggg=="
    )!

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else { return }
        let source = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
            .first { $0.name == "url" }?.value ?? url.path
        if source.hasPrefix("/library/metadata/delayed-"), source.hasSuffix("/squareArt") {
            Self.pending.withLock { $0[url] = self }
            return
        }
        let status = source.hasSuffix("/squareArt") ? 404 : 200
        respond(to: url, status: status)
    }

    static func finishDelayedSquare(at url: URL) -> Bool {
        guard let pending = pending.withLock({ $0.removeValue(forKey: url) }) else { return false }
        pending.respond(to: url, status: 200)
        return true
    }

    private func respond(to url: URL, status: Int) {
        guard let response = HTTPURLResponse(url: url, statusCode: status,
                                             httpVersion: nil, headerFields: nil) else { return }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        if status == 200 { client?.urlProtocol(self, didLoad: Self.image) }
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {
        guard let url = request.url else { return }
        Self.pending.withLock { $0[url] = nil }
    }
}
