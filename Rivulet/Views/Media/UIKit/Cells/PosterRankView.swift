// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright (C) 2025-2026 Bain Gurley

import CoreText
import UIKit

final class PosterRankView: UIView {
    static let padding = UIEdgeInsets(top: 2, left: 16, bottom: 0, right: 20)

    private static let font = UIFont.systemFont(ofSize: 76, weight: .bold)
    private static let lineHeight = font.ascender - font.descender
    private static let fade = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
        colors: [0.90, 0.90, 0.12].map { UIColor(white: 1, alpha: $0).cgColor } as CFArray,
        locations: [0, 0.5, 1]
    )
    private var line: CTLine?
    private var textWidth: CGFloat = 0
    private var glyphBounds: CGRect = .zero

    init() {
        super.init(frame: .zero)
        isAccessibilityElement = false
        isUserInteractionEnabled = false
        isOpaque = false
        contentMode = .redraw
    }

    required init?(coder: NSCoder) { fatalError() }

    func setRank(_ rank: Int) {
        let text = rank.formatted(.number.grouping(.never))
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: Self.font]))
        self.line = line
        textWidth = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        glyphBounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        invalidateIntrinsicContentSize()
        setNeedsDisplay()
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: ceil(textWidth), height: ceil(Self.lineHeight))
    }

    override func draw(_ rect: CGRect) {
        guard let line, let context = UIGraphicsGetCurrentContext(), let fade = Self.fade,
              !glyphBounds.isEmpty else { return }
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        context.saveGState()
        context.translateBy(x: 0, y: Self.font.ascender)
        context.scaleBy(x: 1, y: -1)
        context.textMatrix = .identity
        context.textPosition = .zero
        CTLineDraw(line, context)
        context.restoreGState()
        context.setBlendMode(.sourceIn)
        context.drawLinearGradient(
            fade,
            start: CGPoint(x: 0, y: Self.font.ascender - glyphBounds.maxY),
            end: CGPoint(x: 0, y: Self.font.ascender - glyphBounds.minY),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
        context.endTransparencyLayer()
    }
}
