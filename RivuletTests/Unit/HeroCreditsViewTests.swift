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

    private func person(_ name: String) -> MediaPerson {
        MediaPerson(id: name, name: name, role: nil, imageURL: nil)
    }
}
