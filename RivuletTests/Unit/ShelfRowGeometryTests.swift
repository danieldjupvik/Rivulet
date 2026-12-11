// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright (C) 2025-2026 Bain Gurley

import Testing
import UIKit
@testable import Rivulet

@MainActor
struct ShelfRowGeometryTests {
    @Test(arguments: [false, true], [false, true])
    func preparesViewportWithoutLateWidthRepair(initiallySized: Bool, hasHeader: Bool) throws {
        let height = MediaRowMetrics.posterHeight + MediaRowMetrics.focusGrowthPadding
            + (hasHeader ? ShelfRowCell.headerHeight : 0)
        let row = ShelfRowCell(frame: CGRect(x: 0, y: 0, width: initiallySized ? 1920 : 0, height: height))
        row.headerTitle = hasHeader ? "Related" : nil
        let inner = try #require(row.rowCollectionView)
        var requests: [Int] = []
        row.cellProvider = { collection, path in
            requests.append(path.item)
            return collection.dequeueReusableCell(withReuseIdentifier: PosterCell.reuseID, for: path)
        }
        row.configure(kind: .poster, realCount: 20, hasSkeleton: false,
                      contentToken: 1, initialOffset: 0, panelOvershoot: (left: hasHeader ? 30 : 0, right: 0))
        #expect(abs(inner.bounds.width - row.contentView.bounds.width) < 0.01)
        let initiallyPrepared = requests
        row.bounds.size.width = 1920
        row.setNeedsLayout()
        row.layoutIfNeeded()
        #expect(abs(inner.bounds.width - row.contentView.bounds.width) < 0.01)
        if initiallySized {
            #expect(requests == initiallyPrepared)
        }
        let prepared = requests
        row.layoutIfNeeded()
        inner.layoutIfNeeded()
        #expect(requests == prepared)
        #expect(inner.indexPathsForVisibleItems.count > 1)
        #expect(abs(inner.frame.minY - (hasHeader ? ShelfRowCell.headerHeight : 0)) < 0.01)

        row.prepareForReuse()
        row.configure(kind: .poster, realCount: 20, hasSkeleton: false,
                      contentToken: 2, initialOffset: 600,
                      panelOvershoot: (left: hasHeader ? 30 : 0, right: 0))
        #expect(inner.contentOffset.x == 600)
        row.bounds.size.width = 1280
        row.setNeedsLayout()
        row.layoutIfNeeded()
        #expect(abs(inner.bounds.width - row.contentView.bounds.width) < 0.01)
        #expect(inner.contentOffset.x == 600)
    }

    @Test(arguments: [nil, "old", "new"] as [String?])
    func recyclingShelfClearsOnlyItsOwnHeaderLift(replacementSection: String?) throws {
        let kind = ShelfRowCell.TileKind.poster
        let collection = UICollectionView(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080),
                                          collectionViewLayout: UICollectionViewFlowLayout())
        let oldRow = ShelfRowCell(frame: CGRect(x: 0, y: 100, width: 1920, height: 400))
        let newRow = ShelfRowCell(frame: CGRect(x: 0, y: 600, width: 1920, height: 400))
        collection.addSubview(oldRow)
        collection.addSubview(newRow)
        let header = HubHeaderView(frame: CGRect(x: 80, y: 60, width: 1760, height: 40))
        header.configure(title: "Recently Added", style: .swiftUIInfiniteRow)
        let text = try #require(header.subviews.compactMap { $0 as? UIStackView }.first)
        let target = ShelfHeaderLift.Target(frame: CGRect(x: 80, y: 0, width: kind.tileWidth, height: 400),
                                            rise: kind.focusRise)
        var lift = ShelfHeaderLift.State<String>()
        oldRow.onHeaderFocusChanged = { row, target, coordinator in
            lift.update(section: "old", row: row, target: target, in: collection, with: coordinator) { _ in header }
        }
        lift.update(section: "old", row: oldRow, target: target, in: collection) { _ in header }
        #expect(text.transform.ty == -kind.focusRise)

        guard let replacementSection else {
            oldRow.prepareForReuse()
            #expect(text.transform.isIdentity)
            lift.display(header, section: "old", in: collection)
            #expect(text.transform.isIdentity)
            return
        }

        header.prepareForReuse()
        header.frame.origin.y = 560
        lift.update(section: replacementSection, row: newRow, target: target, in: collection) { _ in nil }
        lift.display(header, section: replacementSection, in: collection)
        #expect(text.transform.ty == -kind.focusRise)

        oldRow.prepareForReuse()
        #expect(text.transform.ty == -kind.focusRise)

        lift.update(section: replacementSection, row: newRow, target: nil, in: collection) { _ in header }
        #expect(text.transform.isIdentity)
    }
}
