// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright (C) 2025-2026 Bain Gurley

import Testing
import UIKit
@testable import Rivulet

@MainActor
struct SubtitleStyleMenuTests {
    @Test(ExclusiveKeyWindowTrait())
    func stylePreviewHidesASSWithoutUnloadingItsTrack() async throws {
        guard #available(tvOS 26.4, *) else { return }
        let controller = UIViewController()
        let window = try TestKeyWindow(rootViewController: controller)
        window.makeKeyAndVisible()
        defer { window.restorePreviousWindow() }
        let overlay = CaptionOverlayView(model: SubtitleModel())
        overlay.frame = controller.view.bounds
        controller.view.addSubview(overlay)
        let track = ASSTrackSource(trackId: 1, header: "[Script Info]\nScriptType: v4.00+\n", fonts: [])
        overlay.assTrack = track
        let ass = try #require(overlay.subviews.compactMap { $0 as? ASSOverlayView }.first)
        try #require(ass.isRendering)
        let menu = UIView(frame: CGRect(x: 100, y: 260, width: 450, height: 560))
        controller.view.addSubview(menu)

        overlay.showStylePreview(profileID: "MACaptionProfile-Classic", from: menu)
        overlay.layoutIfNeeded()
        try await waitForPlayerCondition { ass.isHidden }
        #expect(ass.track === track)
        #expect(ass.isRendering)

        overlay.endStylePreview(from: menu)
        try await waitForPlayerCondition { !ass.isHidden }
        #expect(ass.track === track)
        #expect(ass.isRendering)
    }

    @Test(ExclusiveKeyWindowTrait())
    func tallStyleMenuKeepsThePreviewInsideTheSafeArea() async throws {
        guard #available(tvOS 26.4, *) else { return }
        let controller = UIViewController()
        controller.additionalSafeAreaInsets.top = 80
        let window = try TestKeyWindow(rootViewController: controller)
        window.makeKeyAndVisible()
        defer { window.restorePreviousWindow() }

        let model = SubtitleModel()
        let overlay = CaptionOverlayView(model: model, videoSize: CGSize(width: 1920, height: 1080))
        overlay.frame = controller.view.bounds
        controller.view.addSubview(overlay)
        controller.view.layoutIfNeeded()
        let safeArea = overlay.safeAreaLayoutGuide.layoutFrame
        try #require(safeArea.minY > overlay.bounds.minY)
        let menu = UIView(frame: CGRect(x: 100, y: safeArea.minY + 100, width: 450, height: 600))
        controller.view.addSubview(menu)
        let originalLayers = overlay.subviews.count

        overlay.showStylePreview(profileID: "MACaptionProfile-Classic", from: menu)
        overlay.layoutIfNeeded()
        try await waitForPlayerCondition { overlay.subviews.count > originalLayers }
        let sample = try #require(overlay.subviews.last)
        #expect(sample.isHidden == false)
        #expect(sample.frame.minY == safeArea.minY)
        #expect(safeArea.contains(sample.frame))
        #expect(sample.frame.maxY <= menu.frame.minY)

        model.sourceTime = 5
        model.update(cues: [AetherSubtitleCue(id: 1, startTime: 0, endTime: 10, body: .text("Playback caption"))])
        overlay.videoSize = CGSize(width: 360, height: 1920)
        menu.frame = CGRect(x: safeArea.maxX - 450, y: safeArea.minY + 35, width: 450, height: 600)
        overlay.setNeedsLayout()
        overlay.layoutIfNeeded()
        #expect(sample.isHidden == false)
        #expect(safeArea.contains(sample.frame))
        #expect(sample.frame.maxX < menu.frame.minX)
        #expect(overlay.subviews.count == originalLayers + 1)

        menu.frame = safeArea
        overlay.setNeedsLayout()
        overlay.layoutIfNeeded()
        #expect(sample.isHidden)
        #expect(overlay.subviews.count == originalLayers + 2)

        menu.frame.size.width = 450
        overlay.setNeedsLayout()
        overlay.layoutIfNeeded()
        #expect(sample.isHidden == false)
        #expect(sample.frame.minX > menu.frame.maxX)
        #expect(overlay.subviews.count == originalLayers + 1)
    }

    @Test(ExclusiveKeyWindowTrait())
    func styleOpensOnTheSavedProfileAndBackClearsThePreview() async throws {
        guard #available(tvOS 26.4, *) else { return }
        let controller = UIViewController()
        let window = try TestKeyWindow(rootViewController: controller)
        let model = SubtitleModel()
        let overlay = CaptionOverlayView(model: model, videoSize: CGSize(width: 1920, height: 1080))
        overlay.frame = controller.view.bounds
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        controller.view.addSubview(overlay)
        let originalLayers = overlay.subviews.count
        let activeProfile = CaptionAppearance.activeStyleID
        let menu = CardTrackListView.subtitleMenu(
            tracks: [MediaTrack(id: 1, name: "English", languageCode: "en", codec: "srt")],
            selectedTrackId: 1, onTrackId: 1, captionOverlay: overlay
        ) { _ in }
        menu.frame = CGRect(x: 100, y: 200, width: 450, height: 560)
        controller.view.addSubview(menu)
        window.makeKeyAndVisible()
        defer { window.restorePreviousWindow() }
        controller.view.layoutIfNeeded()

        let style = try #require(rows(in: menu).last { $0.showsChevron })
        style.onTap?()
        let selected = try #require(rows(in: menu).first { $0.isChecked })
        let focus = try #require(UIFocusSystem.focusSystem(for: menu))
        try await waitForPlayerCondition { focus.focusedItem === selected }
        try await waitForPlayerCondition { overlay.subviews.count > originalLayers }
        let sample = try #require(overlay.subviews.last)
        #expect(sample.frame.width > 0)
        #expect(sample.frame.maxY < menu.frame.minY)
        #expect(CaptionAppearance.activeStyleID == activeProfile)

        model.sourceTime = 5
        model.update(cues: [AetherSubtitleCue(id: 1, startTime: 0, endTime: 10, body: .text("Playback caption"),
                                             placement: .init(alignment: 8, position: CGPoint(x: 0.5, y: 0.1)))])
        #expect(overlay.subviews.count == originalLayers + 1)

        #expect(menu.handleMenuPress())
        if sample.superview != nil {
            #expect(overlay.subviews.count == originalLayers + 1)
        }
        let parentStyle = try #require(rows(in: menu).last { $0.showsChevron })
        try await waitForPlayerCondition { focus.focusedItem === parentStyle }
        try await waitForPlayerCondition { sample.superview == nil && overlay.subviews.count == originalLayers + 1 }
    }

    @Test
    func choosingAStyleCommitsAndDismissesTheToolbox() throws {
        guard #available(tvOS 26.4, *) else { return }
        var selected = 0
        let styles = ["Default", "Classic"]
        let choice = CardChoiceConfig(title: "Style", options: styles,
                                      selected: { selected }, onSelect: { selected = $0 },
                                      captionProfileID: { index in
                                          styles.indices.contains(index) ? "MACaptionProfile-\(styles[index])" : nil
                                      })
        let menu = CardTrackListView(header: "Subtitles", rows: [], choices: [choice]) { _ in }
        let host = UIView(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))
        let anchor = UIView(frame: CGRect(x: 1500, y: 800, width: 66, height: 66))
        host.addSubview(anchor)
        let panel = PlayerRailPanelView.present(content: menu, width: 450, in: host, aboveRail: anchor, towards: anchor)
        var dismissed = false
        panel.onDismiss = { dismissed = true }
        defer { panel.dismissPanel() }

        let parentStyle = try #require(rows(in: menu).first)
        parentStyle.onTap?()
        let classic = try #require(rows(in: menu).first { $0.row.title == "Classic" })
        classic.onTap?()

        #expect(selected == 1)
        #expect(dismissed)
    }

    private func rows(in view: UIView) -> [CardTrackRowButton] {
        if let row = view as? CardTrackRowButton { return [row] }
        return view.subviews.flatMap(rows)
    }
}
