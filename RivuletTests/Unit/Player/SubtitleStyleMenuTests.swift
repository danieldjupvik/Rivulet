// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright (C) 2025-2026 Bain Gurley

import Testing
import UIKit
@testable import Rivulet

@MainActor
struct SubtitleStyleMenuTests {
    @Test
    func manageStylesKeepsItsGearAtMenuWidth() throws {
        let cases = [
            (title: "Manage Styles", rtl: false, truncates: false),
            ("Untertitelstile und Darstellung verwalten", false, true),
            ("إدارة أنماط الترجمة والتسميات التوضيحية", true, true)
        ]
        for (title, rtl, truncates) in cases {
            let row = CardTrackRowButton(
                row: .init(title: title, subtitle: nil, trackId: nil, isSelected: false),
                trailingSymbol: "gear"
            )
            let content = row.subviews.flatMap(\.subviews)
            for view in [row] + row.subviews + content {
                view.semanticContentAttribute = rtl ? .forceRightToLeft : .forceLeftToRight
            }
            row.frame = CGRect(x: 0, y: 0, width: 408, height: 66)
            row.layoutIfNeeded()
            let gear = try #require(content.compactMap { $0 as? UIImageView }.first { !$0.isHidden })
            let label = try #require(content.compactMap { $0 as? UILabel }.first { $0.text == title })
            #expect(gear.frame.width == gear.intrinsicContentSize.width)
            #expect(gear.frame.width > 0)
            #expect(rtl ? gear.frame.maxX < label.frame.minX : label.frame.maxX < gear.frame.minX)
            #expect(label.frame.width > 0)
            #expect((label.frame.width < label.intrinsicContentSize.width) == truncates)
            #expect(label.lineBreakMode == .byTruncatingTail)
        }
    }

    @Test
    @available(tvOS 26.4, *)
    func styleMenuKeepsCustomProfilesAndSkipsMissingPresets() throws {
        let choice = try #require(CardChoiceConfig.captionStyle(available: [
            ("MACaptionProfile-Default", "Default"), ("MACaptionProfile-LargeText", "Large"),
            ("MACaptionProfile-Classic", "Classic"), ("custom-1", "Blue"), ("custom-2", "Yellow")
        ]))
        let profile = try #require(choice.captionProfileID)
        #expect(choice.options == ["Blue", "Yellow", "Default", "Classic", "Large"])
        #expect(choice.options.indices.compactMap(profile) == [
            "custom-1", "custom-2", "MACaptionProfile-Default", "MACaptionProfile-Classic", "MACaptionProfile-LargeText"
        ])
        #expect(profile(choice.options.count) == nil)
    }

    @Test(ExclusiveKeyWindowTrait())
    @available(tvOS 26.4, *)
    func replacingPendingPreviewsRestoresOnlyTheNewestCue() async throws {
        let (window, host, model, overlay) = try makeScene()
        defer { window.restorePreviousWindow() }
        let saved = CaptionAppearance.activeStyleID
        let originalLayers = overlay.subviews.count
        func addMenu() -> CardTrackListView {
            let menu = CardTrackListView.subtitleMenu(tracks: [], selectedTrackId: nil, onTrackId: nil,
                                                       captionOverlay: overlay) { _ in }
            menu.isUserInteractionEnabled = false
            menu.frame = CGRect(x: 100, y: 350, width: 450, height: 560)
            host.addSubview(menu)
            return menu
        }

        let first = addMenu()
        for id in ["MACaptionProfile-Classic", "MACaptionProfile-LargeText"] {
            overlay.showStylePreview(profileID: id, from: first)
            overlay.layoutIfNeeded()
        }
        let replacement = addMenu()
        overlay.showStylePreview(profileID: "MACaptionProfile-OutlineText", from: replacement)
        overlay.layoutIfNeeded()
        first.removeFromSuperview()

        try await waitForPlayerCondition { overlay.subviews.count > originalLayers }
        let sample = try #require(overlay.subviews.last)
        #expect(sample.layer.cornerRadius == 0)
        #expect(!sample.isHidden)
        #expect(CaptionAppearance.activeStyleID == saved)
        model.update(cues: [
            AetherSubtitleCue(id: 1, startTime: 0, endTime: 4, body: .text("Earlier")),
            AetherSubtitleCue(id: 2, startTime: 5, endTime: 10, body: .text("Newest"))
        ])
        model.sourceTime = 6
        overlay.layoutIfNeeded()
        #expect(overlay.subviews.count == originalLayers + 1)
        replacement.removeFromSuperview()
        try await waitForPlayerCondition { sample.superview == nil }
        overlay.layoutIfNeeded()
        let cue = try #require(overlay.subviews.last)
        let label = try #require(cue.subviews.compactMap { $0 as? UILabel }.last)
        #expect(label.attributedText?.string == "Newest")
        #expect(!label.bounds.isEmpty)
        #expect(CaptionAppearance.activeStyleID == saved)
    }

    @Test(ExclusiveKeyWindowTrait())
    @available(tvOS 26.4, *)
    func stylePreviewHidesASSWithoutUnloadingItsTrack() async throws {
        let (window, host, _, overlay) = try makeScene()
        defer { window.restorePreviousWindow() }
        let track = ASSTrackSource(trackId: 1, header: "[Script Info]\nScriptType: v4.00+\n", fonts: [])
        overlay.assTrack = track
        let ass = try #require(overlay.subviews.compactMap { $0 as? ASSOverlayView }.first)
        try #require(ass.isRendering)
        let menu = UIView(frame: CGRect(x: 100, y: 260, width: 450, height: 560))
        host.addSubview(menu)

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
    @available(tvOS 26.4, *)
    func tallStyleMenuKeepsThePreviewInsideTheSafeArea() async throws {
        let (window, host, model, overlay) = try makeScene(topInset: 80)
        defer { window.restorePreviousWindow() }
        let safeArea = overlay.safeAreaLayoutGuide.layoutFrame
        try #require(safeArea.minY > overlay.bounds.minY)
        let menu = UIView(frame: CGRect(x: 100, y: safeArea.minY + 100, width: 450, height: 600))
        host.addSubview(menu)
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
        overlay.suppressesPlaybackCaptions = true
        overlay.layoutIfNeeded()
        #expect(overlay.subviews.count == originalLayers + 1)
        overlay.suppressesPlaybackCaptions = false
        overlay.layoutIfNeeded()
        #expect(overlay.subviews.count == originalLayers + 2)

        menu.frame.size.width = 450
        overlay.setNeedsLayout()
        overlay.layoutIfNeeded()
        #expect(sample.isHidden == false)
        #expect(sample.frame.minX > menu.frame.maxX)
        #expect(overlay.subviews.count == originalLayers + 1)
    }

    @Test(ExclusiveKeyWindowTrait())
    @available(tvOS 26.4, *)
    func styleOpensOnTheSavedProfileAndBackClearsThePreview() async throws {
        let (window, host, model, overlay) = try makeScene()
        defer { window.restorePreviousWindow() }
        let originalLayers = overlay.subviews.count
        let activeProfile = CaptionAppearance.activeStyleID
        let menu = CardTrackListView.subtitleMenu(
            tracks: [MediaTrack(id: 1, name: "English", languageCode: "en", codec: "srt")],
            selectedTrackId: 1, onTrackId: 1, captionOverlay: overlay
        ) { _ in }
        menu.frame = CGRect(x: 100, y: 200, width: 450, height: 560)
        host.addSubview(menu)
        host.layoutIfNeeded()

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
    @available(tvOS 26.4, *)
    func choosingAStyleCommitsAndDismissesTheToolbox() throws {
        var selected = 0
        let profiles = [CaptionAppearance.systemDefaultProfileID, CaptionAppearance.classicProfileID]
        let choice = CardChoiceConfig(title: "Style", options: ["Default", "Classic"],
                                      selected: { selected }, onSelect: { selected = $0 },
                                      captionProfileID: { profiles[safe: $0] })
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

    private func makeScene(topInset: CGFloat = 0) throws -> (TestKeyWindow, UIView, SubtitleModel, CaptionOverlayView) {
        let controller = UIViewController()
        controller.additionalSafeAreaInsets.top = topInset
        let window = try TestKeyWindow(rootViewController: controller)
        window.makeKeyAndVisible()
        let model = SubtitleModel()
        let overlay = CaptionOverlayView(model: model, videoSize: CGSize(width: 1920, height: 1080))
        overlay.frame = controller.view.bounds
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        controller.view.addSubview(overlay)
        controller.view.layoutIfNeeded()
        return (window, controller.view, model, overlay)
    }

    private func rows(in view: UIView) -> [CardTrackRowButton] {
        if let row = view as? CardTrackRowButton { return [row] }
        return view.subviews.flatMap(rows)
    }
}
