//
//  ViewController.swift
//  MacPro — 导入文件夹或 GLB → 左侧模型列表 → 右侧网格 ID / 编辑配件 ID / 导出
//

import Cocoa
import UniformTypeIdentifiers

/// 顶栏胶囊按钮：动作 / 开关两种外观
final class HeaderChipButton: NSButton {
    enum Kind { case action, toggle }

    let kind: Kind
    var isPrimary = false {
        didSet { needsDisplay = true }
    }
    var isActive = false {
        didSet { needsDisplay = true }
    }
    /// 选中时文字颜色（爆炸→复位可用黄）
    var activeTitleColor: NSColor = .white {
        didSet { needsDisplay = true }
    }

    private var hovering = false
    private var label = ""

    init(title: String, kind: Kind) {
        self.kind = kind
        self.label = title
        super.init(frame: .zero)
        self.title = ""
        isBordered = false
        bezelStyle = .shadowlessSquare
        setButtonType(.momentaryChange)
        focusRingType = .none
        wantsLayer = false
        translatesAutoresizingMaskIntoConstraints = false
        font = .systemFont(ofSize: 12, weight: .medium)
        setAccessibilityLabel(title)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setChipTitle(_ text: String) {
        label = text
        setAccessibilityLabel(text)
        invalidateIntrinsicContentSize()
        needsDisplay = true
    }

    override var intrinsicContentSize: NSSize {
        let w = label.size(withAttributes: [.font: font as Any]).width
        return NSSize(width: ceil(w) + 18, height: 22)
    }

    override func draw(_ dirtyRect: NSRect) {
        let rect = bounds.insetBy(dx: 0.5, dy: 0.5)
        let path = NSBezierPath(roundedRect: rect, xRadius: 6, yRadius: 6)

        let fill: NSColor
        let stroke: NSColor
        let text: NSColor
        switch kind {
        case .action:
            if isPrimary {
                fill = hovering
                    ? NSColor(calibratedRed: 0.32, green: 0.56, blue: 0.96, alpha: 0.92)
                    : NSColor(calibratedRed: 0.26, green: 0.50, blue: 0.92, alpha: 0.88)
                stroke = NSColor(calibratedRed: 0.55, green: 0.74, blue: 1.0, alpha: 0.55)
                text = .white
            } else if hovering {
                fill = NSColor(white: 1, alpha: 0.14)
                stroke = NSColor(white: 1, alpha: 0.28)
                text = NSColor(white: 0.98, alpha: 1)
            } else {
                fill = NSColor(white: 1, alpha: 0.08)
                stroke = NSColor(white: 1, alpha: 0.16)
                text = NSColor(white: 0.90, alpha: 1)
            }
        case .toggle:
            if isActive {
                fill = hovering
                    ? NSColor(calibratedRed: 0.30, green: 0.55, blue: 0.95, alpha: 0.55)
                    : NSColor(calibratedRed: 0.28, green: 0.52, blue: 0.92, alpha: 0.42)
                stroke = NSColor(calibratedRed: 0.55, green: 0.75, blue: 1.0, alpha: 0.75)
                text = activeTitleColor
            } else if hovering {
                fill = NSColor(white: 1, alpha: 0.16)
                stroke = NSColor(white: 1, alpha: 0.30)
                text = NSColor(white: 0.98, alpha: 1)
            } else {
                fill = NSColor(white: 1, alpha: 0.10)
                stroke = NSColor(white: 1, alpha: 0.22)
                text = NSColor(white: 0.92, alpha: 1)
            }
        }

        fill.setFill()
        path.fill()
        stroke.setStroke()
        path.lineWidth = 1
        path.stroke()

        let attrs: [NSAttributedString.Key: Any] = [
            .font: font as Any,
            .foregroundColor: text,
        ]
        let size = label.size(withAttributes: attrs)
        let origin = NSPoint(
            x: (bounds.width - size.width) / 2,
            y: (bounds.height - size.height) / 2 - 0.5
        )
        label.draw(at: origin, withAttributes: attrs)
        _ = dirtyRect
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        ))
    }

    override func mouseEntered(with event: NSEvent) {
        hovering = true
        needsDisplay = true
        _ = event
    }

    override func mouseExited(with event: NSEvent) {
        hovering = false
        needsDisplay = true
        _ = event
    }
}

/// 模型区里的 WASD 方块提示
final class MoveHintView: NSView {
    private var pressed: Set<String> = []

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var intrinsicContentSize: NSSize { NSSize(width: 156, height: 108) }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func setPressed(_ keys: Set<String>) {
        pressed = keys
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let key: CGFloat = 26
        let gap: CGFloat = 4
        let originX = (bounds.width - (key * 3 + gap * 2)) / 2
        let topY = bounds.height - key
        drawKey("W", rect: NSRect(x: originX + key + gap, y: topY, width: key, height: key), on: pressed.contains("w"))
        let bottomY = topY - gap - key
        drawKey("A", rect: NSRect(x: originX, y: bottomY, width: key, height: key), on: pressed.contains("a"))
        drawKey("S", rect: NSRect(x: originX + key + gap, y: bottomY, width: key, height: key), on: pressed.contains("s"))
        drawKey("D", rect: NSRect(x: originX + (key + gap) * 2, y: bottomY, width: key, height: key), on: pressed.contains("d"))

        drawCaption("可用 WASD 调整位置", y: 22)
        drawCaption("可在 View 中关闭", y: 6)
        _ = dirtyRect
    }

    private func drawCaption(_ text: String, y: CGFloat) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11, weight: .medium),
            .foregroundColor: NSColor(white: 0.78, alpha: 1),
        ]
        let size = text.size(withAttributes: attrs)
        text.draw(at: NSPoint(x: (bounds.width - size.width) / 2, y: y), withAttributes: attrs)
    }

    private func drawKey(_ title: String, rect: NSRect, on: Bool) {
        let path = NSBezierPath(roundedRect: rect, xRadius: 5, yRadius: 5)
        (on ? NSColor(white: 0.92, alpha: 1) : NSColor(white: 1, alpha: 0.10)).setFill()
        path.fill()
        NSColor(white: 1, alpha: on ? 0.9 : 0.28).setStroke()
        path.lineWidth = 1
        path.stroke()
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .semibold),
            .foregroundColor: on ? NSColor(white: 0.12, alpha: 1) : NSColor(white: 0.94, alpha: 1),
        ]
        let size = title.size(withAttributes: attrs)
        title.draw(
            at: NSPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2 - 0.5),
            withAttributes: attrs
        )
    }
}

/// 大方块 + 左/右侧小条，表示侧栏
final class PanelToggleButton: NSButton {
    enum Side { case left, right }

    let side: Side
    var isPanelOpen = true {
        didSet { needsDisplay = true }
    }

    private var hovering = false

    init(side: Side) {
        self.side = side
        super.init(frame: .zero)
        title = ""
        imagePosition = .noImage
        isBordered = false
        bezelStyle = .shadowlessSquare
        setButtonType(.momentaryChange)
        wantsLayer = false
        translatesAutoresizingMaskIntoConstraints = false
        toolTip = side == .left ? "模型面板" : "网格 ID 面板"
        setAccessibilityLabel(toolTip)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var intrinsicContentSize: NSSize { NSSize(width: 16, height: 16) }

    override func draw(_ dirtyRect: NSRect) {
        let strokeWhite: CGFloat = hovering ? 1 : (isPanelOpen ? 0.92 : 0.78)
        let fillWhite: CGFloat = hovering ? 0.88 : (isPanelOpen ? 0.76 : 0.58)
        let stroke = NSColor(white: strokeWhite, alpha: 1)
        let fill = NSColor(white: fillWhite, alpha: isPanelOpen || hovering ? 0.95 : 0.82)
        PanelLayoutIcon.draw(in: bounds, side: side, stroke: stroke, fill: fill, inset: 0.7)
        _ = dirtyRect
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        ))
    }

    override func mouseEntered(with event: NSEvent) {
        hovering = true
        needsDisplay = true
        _ = event
    }

    override func mouseExited(with event: NSEvent) {
        hovering = false
        needsDisplay = true
        _ = event
    }
}

enum PanelLayoutIcon {
    static func draw(in bounds: NSRect, side: PanelToggleButton.Side, stroke: NSColor, fill: NSColor, inset: CGFloat = 6) {
        let box = bounds.insetBy(dx: inset, dy: inset)
        let radius: CGFloat = 2.5
        let stripW = max(3.5, box.width * 0.28)

        let outer = NSBezierPath(roundedRect: box, xRadius: radius, yRadius: radius)
        stroke.setStroke()
        outer.lineWidth = 1.4
        outer.stroke()

        let strip: NSRect
        if side == .left {
            strip = NSRect(x: box.minX, y: box.minY, width: stripW, height: box.height)
        } else {
            strip = NSRect(x: box.maxX - stripW, y: box.minY, width: stripW, height: box.height)
        }
        let stripPath = NSBezierPath(roundedRect: strip, xRadius: 1.2, yRadius: 1.2)
        fill.setFill()
        stripPath.fill()

        stroke.setStroke()
        let divider = NSBezierPath()
        let x = side == .left ? box.minX + stripW : box.maxX - stripW
        divider.move(to: NSPoint(x: x, y: box.minY + 0.8))
        divider.line(to: NSPoint(x: x, y: box.maxY - 0.8))
        divider.lineWidth = 1.2
        divider.stroke()
    }

    static func image(side: PanelToggleButton.Side, size: CGFloat = 18) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size))
        image.lockFocus()
        let stroke = NSColor(white: 0.82, alpha: 1)
        let fill = NSColor(white: 0.65, alpha: 1)
        draw(in: NSRect(x: 0, y: 0, width: size, height: size), side: side, stroke: stroke, fill: fill)
        image.unlockFocus()
        image.isTemplate = false
        return image
    }
}

/// 灰色渐变立方体图标
enum CubeIcon {
    static let image: NSImage = {
        let size = NSSize(width: 28, height: 28)
        let image = NSImage(size: size)
        image.lockFocus()
        let top = NSBezierPath()
        top.move(to: NSPoint(x: 14, y: 25))
        top.line(to: NSPoint(x: 25, y: 19))
        top.line(to: NSPoint(x: 14, y: 13))
        top.line(to: NSPoint(x: 3, y: 19))
        top.close()
        NSGradient(starting: NSColor(white: 0.78, alpha: 1), ending: NSColor(white: 0.52, alpha: 1))?
            .draw(in: top, angle: -90)

        let left = NSBezierPath()
        left.move(to: NSPoint(x: 3, y: 19))
        left.line(to: NSPoint(x: 14, y: 13))
        left.line(to: NSPoint(x: 14, y: 3))
        left.line(to: NSPoint(x: 3, y: 9))
        left.close()
        NSGradient(starting: NSColor(white: 0.58, alpha: 1), ending: NSColor(white: 0.34, alpha: 1))?
            .draw(in: left, angle: -90)

        let right = NSBezierPath()
        right.move(to: NSPoint(x: 25, y: 19))
        right.line(to: NSPoint(x: 14, y: 13))
        right.line(to: NSPoint(x: 14, y: 3))
        right.line(to: NSPoint(x: 25, y: 9))
        right.close()
        NSGradient(starting: NSColor(white: 0.46, alpha: 1), ending: NSColor(white: 0.26, alpha: 1))?
            .draw(in: right, angle: -90)

        NSColor(white: 0.18, alpha: 0.55).setStroke()
        top.lineWidth = 0.8
        left.lineWidth = 0.8
        right.lineWidth = 0.8
        top.stroke()
        left.stroke()
        right.stroke()
        image.unlockFocus()
        return image
    }()
}

final class GlbRowView: NSTableCellView {
    let iconView = NSImageView()
    let nameLabel = NSTextField(labelWithString: "")
    let importBtn = NSButton(title: "导入", target: nil, action: nil)
    var onImport: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        iconView.image = CubeIcon.image
        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = .systemFont(ofSize: 13)
        nameLabel.textColor = .white
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        importBtn.bezelStyle = .inline
        importBtn.isBordered = false
        importBtn.font = .systemFont(ofSize: 12, weight: .medium)
        importBtn.contentTintColor = NSColor(white: 0.62, alpha: 1)
        importBtn.translatesAutoresizingMaskIntoConstraints = false
        importBtn.target = self
        importBtn.action = #selector(importTapped)
        importBtn.setContentHuggingPriority(.required, for: .horizontal)
        importBtn.toolTip = "导入配件 JSON"

        addSubview(iconView)
        addSubview(nameLabel)
        addSubview(importBtn)
        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 28),
            iconView.heightAnchor.constraint(equalToConstant: 28),
            nameLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 8),
            nameLabel.trailingAnchor.constraint(equalTo: importBtn.leadingAnchor, constant: -6),
            nameLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            importBtn.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            importBtn.centerYAnchor.constraint(equalTo: centerYAnchor),
            importBtn.heightAnchor.constraint(equalToConstant: 22),
        ])
    }

    @objc private func importTapped() {
        onImport?()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

final class PartRowView: NSTableCellView {
    let idLabel = NSTextField(labelWithString: "")
    let infoLabel = NSTextField(labelWithString: "")
    let detailLabel = NSTextField(labelWithString: "")
    let editBtn = NSButton(title: "编辑", target: nil, action: nil)
    var onEdit: (() -> Void)?

    private let divider = NSView()
    private var infoCenterY: NSLayoutConstraint?
    private var infoTop: NSLayoutConstraint?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = 6
        layer?.masksToBounds = true

        idLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        idLabel.textColor = NSColor(white: 0.48, alpha: 1)
        idLabel.alignment = .right
        idLabel.translatesAutoresizingMaskIntoConstraints = false

        infoLabel.font = .systemFont(ofSize: 13)
        infoLabel.textColor = NSColor(white: 0.90, alpha: 1)
        infoLabel.maximumNumberOfLines = 1
        infoLabel.lineBreakMode = .byTruncatingTail
        infoLabel.cell?.wraps = false
        infoLabel.cell?.isScrollable = false
        infoLabel.translatesAutoresizingMaskIntoConstraints = false

        detailLabel.font = .systemFont(ofSize: 11)
        detailLabel.textColor = NSColor(white: 0.46, alpha: 1)
        detailLabel.lineBreakMode = .byTruncatingTail
        detailLabel.maximumNumberOfLines = 1
        detailLabel.cell?.wraps = false
        detailLabel.cell?.isScrollable = false
        detailLabel.translatesAutoresizingMaskIntoConstraints = false
        detailLabel.isHidden = true

        editBtn.bezelStyle = .inline
        editBtn.isBordered = false
        editBtn.font = .systemFont(ofSize: 12, weight: .medium)
        editBtn.contentTintColor = NSColor(white: 0.58, alpha: 1)
        editBtn.translatesAutoresizingMaskIntoConstraints = false
        editBtn.target = self
        editBtn.action = #selector(editTapped)
        editBtn.setContentHuggingPriority(.required, for: .horizontal)

        divider.wantsLayer = true
        divider.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
        divider.translatesAutoresizingMaskIntoConstraints = false

        addSubview(idLabel)
        addSubview(infoLabel)
        addSubview(detailLabel)
        addSubview(editBtn)
        addSubview(divider)

        let centerY = infoLabel.centerYAnchor.constraint(equalTo: centerYAnchor)
        let top = infoLabel.topAnchor.constraint(equalTo: topAnchor, constant: 7)
        infoCenterY = centerY
        infoTop = top

        NSLayoutConstraint.activate([
            idLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            idLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            idLabel.widthAnchor.constraint(equalToConstant: 28),

            editBtn.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            editBtn.centerYAnchor.constraint(equalTo: centerYAnchor),
            editBtn.heightAnchor.constraint(equalToConstant: 22),

            infoLabel.leadingAnchor.constraint(equalTo: idLabel.trailingAnchor, constant: 10),
            infoLabel.trailingAnchor.constraint(equalTo: editBtn.leadingAnchor, constant: -8),
            centerY,

            detailLabel.leadingAnchor.constraint(equalTo: infoLabel.leadingAnchor),
            detailLabel.trailingAnchor.constraint(equalTo: infoLabel.trailingAnchor),
            detailLabel.topAnchor.constraint(equalTo: infoLabel.bottomAnchor, constant: 2),

            divider.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            divider.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            divider.bottomAnchor.constraint(equalTo: bottomAnchor),
            divider.heightAnchor.constraint(equalToConstant: 1),
        ])
        top.isActive = false
    }

    func configure(info: String, partId: String) {
        infoLabel.stringValue = info
        let hasPartId = !partId.isEmpty
        detailLabel.stringValue = partId
        detailLabel.isHidden = !hasPartId
        infoCenterY?.isActive = !hasPartId
        infoTop?.isActive = hasPartId
    }

    func applySelection(_ selected: Bool) {
        layer?.backgroundColor = selected
            ? NSColor.white.withAlphaComponent(0.08).cgColor
            : NSColor.clear.cgColor
        idLabel.textColor = selected ? NSColor(white: 0.78, alpha: 1) : NSColor(white: 0.48, alpha: 1)
        infoLabel.textColor = selected ? NSColor(white: 0.96, alpha: 1) : NSColor(white: 0.88, alpha: 1)
        detailLabel.textColor = selected ? NSColor(white: 0.62, alpha: 1) : NSColor(white: 0.46, alpha: 1)
        editBtn.contentTintColor = selected ? NSColor(white: 0.86, alpha: 1) : NSColor(white: 0.55, alpha: 1)
    }

    @objc private func editTapped() {
        onEdit?()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

/// 左右侧栏拖动条
final class PanelSplitHandle: NSView {
    var onDrag: ((CGFloat) -> Void)?
    private var lastX: CGFloat = 0

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = false
    }

    override var isOpaque: Bool { false }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .resizeLeftRight)
    }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        lastX = event.locationInWindow.x
        window.trackEvents(
            matching: [.leftMouseDragged, .leftMouseUp],
            timeout: .infinity,
            mode: .eventTracking
        ) { [weak self] ev, stop in
            guard let self, let ev else {
                stop.pointee = true
                return
            }
            if ev.type == .leftMouseUp {
                stop.pointee = true
                return
            }
            let x = ev.locationInWindow.x
            let dx = x - self.lastX
            self.lastX = x
            self.onDrag?(dx)
        }
    }
}

/// 配件信息输入框。中文输入法组字期间也要立刻收起提示文字。
final class PartInfoTextView: NSTextView {
    var onEditingChange: (() -> Void)?

    override func didChangeText() {
        super.didChangeText()
        onEditingChange?()
    }

    override func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        super.setMarkedText(string, selectedRange: selectedRange, replacementRange: replacementRange)
        onEditingChange?()
    }

    override func unmarkText() {
        super.unmarkText()
        onEditingChange?()
    }

    override func insertText(_ insertString: Any, replacementRange: NSRange) {
        super.insertText(insertString, replacementRange: replacementRange)
        onEditingChange?()
    }
}

/// 网格列表：鼠标移到某一行时回调该行
final class PartHoverTableView: NSTableView {
    var onHoverRow: ((Int) -> Void)?
    private var hoverArea: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea {
            removeTrackingArea(hoverArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .mouseMoved, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        hoverArea = area
    }

    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        onHoverRow?(row(at: point))
        super.mouseMoved(with: event)
    }
}

/// 模型区右侧：配件信息面板，编辑也在这里完成
final class PartInfoOverlay: NSView, NSTextViewDelegate {
    private let idCaption = NSTextField(labelWithString: "网格 ID")
    private let idBadge = NSView()
    private let idValue = NSTextField(labelWithString: "")
    private let readOnlyLabel = NSTextField(labelWithString: "只读")
    private let partCaption = NSTextField(labelWithString: "配件 ID")
    private let partValue = NSTextField(labelWithString: "")
    private let editPartCaption = NSTextField(labelWithString: "配件 ID")
    private let partIdBox = NSView()
    private let partIdField = NSTextField(string: "")
    private let infoCaption = NSTextField(labelWithString: "配件信息")
    private let infoLabel = NSTextField(wrappingLabelWithString: "")
    private let infoScroll = NSScrollView()
    private let infoDocument = NSView()
    private let editorBox = NSView()
    private let editorScroll = NSScrollView()
    private let editor = PartInfoTextView()
    private let editorPlaceholder = NSTextField(labelWithString: "填写配件信息")
    private let cancelBtn = HeaderChipButton(title: "清空", kind: .action)
    private let saveBtn = HeaderChipButton(title: "保存", kind: .action)
    private var overlayHeight: NSLayoutConstraint?
    private var infoScrollHeight: NSLayoutConstraint?
    private var editorHeight: NSLayoutConstraint?
    private var buttonHeight: NSLayoutConstraint?
    private var partIdBoxHeight: NSLayoutConstraint?
    private var infoTopDisplay: NSLayoutConstraint?
    private var infoTopEdit: NSLayoutConstraint?

    private let overlayWidth: CGFloat = 320
    private let captionColumn: CGFloat = 64
    private var maxOverlayHeight: CGFloat = 240
    private(set) var isEditing = false
    private(set) var editingMeshId = -1
    var onSave: ((Int, String, String) -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        appearance = NSAppearance(named: .darkAqua)
        layer?.backgroundColor = NSColor(white: 0.13, alpha: 0.96).cgColor
        layer?.cornerRadius = 14
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.white.withAlphaComponent(0.10).cgColor
        layer?.masksToBounds = true
        translatesAutoresizingMaskIntoConstraints = false

        styleCaption(idCaption)
        styleCaption(partCaption)
        styleCaption(editPartCaption)
        styleCaption(infoCaption)

        idBadge.wantsLayer = true
        idBadge.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.05).cgColor
        idBadge.layer?.cornerRadius = 6
        idBadge.translatesAutoresizingMaskIntoConstraints = false

        idValue.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        idValue.textColor = NSColor(white: 0.62, alpha: 1)
        idValue.alignment = .left
        idValue.translatesAutoresizingMaskIntoConstraints = false

        readOnlyLabel.font = .systemFont(ofSize: 10, weight: .medium)
        readOnlyLabel.textColor = NSColor(white: 0.38, alpha: 1)
        readOnlyLabel.translatesAutoresizingMaskIntoConstraints = false

        partValue.font = .systemFont(ofSize: 13, weight: .medium)
        partValue.textColor = NSColor(white: 0.94, alpha: 1)
        partValue.alignment = .left
        partValue.lineBreakMode = .byTruncatingTail
        partValue.translatesAutoresizingMaskIntoConstraints = false

        styleFieldBox(partIdBox)
        partIdField.font = .systemFont(ofSize: 13)
        partIdField.textColor = NSColor(white: 0.94, alpha: 1)
        partIdField.drawsBackground = false
        partIdField.isBordered = false
        partIdField.isBezeled = false
        partIdField.focusRingType = .none
        partIdField.placeholderString = "输入配件 ID"
        partIdField.translatesAutoresizingMaskIntoConstraints = false
        if let cell = partIdField.cell as? NSTextFieldCell {
            cell.placeholderAttributedString = NSAttributedString(
                string: "输入配件 ID",
                attributes: [
                    .foregroundColor: NSColor(white: 0.40, alpha: 1),
                    .font: NSFont.systemFont(ofSize: 13),
                ]
            )
        }
        partIdBox.addSubview(partIdField)

        infoLabel.font = .systemFont(ofSize: 13)
        infoLabel.textColor = NSColor(white: 0.90, alpha: 1)
        infoLabel.maximumNumberOfLines = 0
        infoLabel.translatesAutoresizingMaskIntoConstraints = false

        infoDocument.translatesAutoresizingMaskIntoConstraints = false
        infoDocument.addSubview(infoLabel)

        configureScroll(infoScroll)
        infoScroll.documentView = infoDocument
        addSubview(infoScroll)

        styleFieldBox(editorBox)
        configureScroll(editorScroll)
        editor.minSize = NSSize(width: 0, height: 0)
        editor.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        editor.isVerticallyResizable = true
        editor.isHorizontallyResizable = false
        editor.autoresizingMask = [.width]
        editor.isRichText = false
        editor.importsGraphics = false
        editor.font = .systemFont(ofSize: 13)
        editor.textColor = NSColor(white: 0.94, alpha: 1)
        editor.insertionPointColor = NSColor(white: 0.94, alpha: 1)
        editor.backgroundColor = .clear
        editor.drawsBackground = false
        editor.textContainerInset = NSSize(width: 2, height: 4)
        editor.textContainer?.widthTracksTextView = true
        editor.delegate = self
        editor.onEditingChange = { [weak self] in
            self?.editorEditingChanged()
        }
        editorScroll.documentView = editor
        editorScroll.drawsBackground = false

        editorPlaceholder.font = .systemFont(ofSize: 13)
        editorPlaceholder.textColor = NSColor(white: 0.40, alpha: 1)
        editorPlaceholder.translatesAutoresizingMaskIntoConstraints = false
        editorBox.addSubview(editorPlaceholder)
        editorBox.addSubview(editorScroll)

        cancelBtn.target = self
        cancelBtn.action = #selector(cancelTapped)
        saveBtn.target = self
        saveBtn.action = #selector(saveTapped)
        saveBtn.isPrimary = true

        addSubview(idCaption)
        addSubview(idBadge)
        addSubview(idValue)
        addSubview(readOnlyLabel)
        addSubview(partCaption)
        addSubview(partValue)
        addSubview(editPartCaption)
        addSubview(partIdBox)
        addSubview(infoCaption)
        addSubview(infoScroll)
        addSubview(editorBox)
        addSubview(cancelBtn)
        addSubview(saveBtn)

        let height = heightAnchor.constraint(equalToConstant: 36)
        let scrollH = infoScroll.heightAnchor.constraint(equalToConstant: 0)
        let editH = editorBox.heightAnchor.constraint(equalToConstant: 0)
        let btnH = saveBtn.heightAnchor.constraint(equalToConstant: 0)
        let fieldH = partIdBox.heightAnchor.constraint(equalToConstant: 0)
        let infoDisplay = infoCaption.topAnchor.constraint(equalTo: partCaption.bottomAnchor, constant: 12)
        let infoEdit = infoCaption.topAnchor.constraint(equalTo: partIdBox.bottomAnchor, constant: 12)
        overlayHeight = height
        infoScrollHeight = scrollH
        editorHeight = editH
        buttonHeight = btnH
        partIdBoxHeight = fieldH
        infoTopDisplay = infoDisplay
        infoTopEdit = infoEdit

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: overlayWidth),
            height,

            idCaption.topAnchor.constraint(equalTo: topAnchor, constant: 16),
            idCaption.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            idCaption.widthAnchor.constraint(equalToConstant: captionColumn),

            idValue.firstBaselineAnchor.constraint(equalTo: idCaption.firstBaselineAnchor),
            idValue.leadingAnchor.constraint(equalTo: idCaption.trailingAnchor, constant: 10),

            idBadge.centerYAnchor.constraint(equalTo: idValue.centerYAnchor),
            idBadge.leadingAnchor.constraint(equalTo: idValue.leadingAnchor, constant: -7),
            idBadge.trailingAnchor.constraint(equalTo: idValue.trailingAnchor, constant: 7),
            idBadge.heightAnchor.constraint(equalToConstant: 22),

            readOnlyLabel.centerYAnchor.constraint(equalTo: idCaption.centerYAnchor),
            readOnlyLabel.leadingAnchor.constraint(equalTo: idBadge.trailingAnchor, constant: 6),
            readOnlyLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -16),

            partCaption.topAnchor.constraint(equalTo: idCaption.bottomAnchor, constant: 12),
            partCaption.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            partCaption.widthAnchor.constraint(equalToConstant: captionColumn),

            partValue.firstBaselineAnchor.constraint(equalTo: partCaption.firstBaselineAnchor),
            partValue.leadingAnchor.constraint(equalTo: partCaption.trailingAnchor, constant: 10),
            partValue.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),

            editPartCaption.topAnchor.constraint(equalTo: idBadge.bottomAnchor, constant: 12),
            editPartCaption.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),

            partIdBox.topAnchor.constraint(equalTo: editPartCaption.bottomAnchor, constant: 6),
            partIdBox.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            partIdBox.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            fieldH,

            partIdField.leadingAnchor.constraint(equalTo: partIdBox.leadingAnchor, constant: 10),
            partIdField.trailingAnchor.constraint(equalTo: partIdBox.trailingAnchor, constant: -10),
            partIdField.centerYAnchor.constraint(equalTo: partIdBox.centerYAnchor),

            infoDisplay,
            infoCaption.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            infoCaption.widthAnchor.constraint(equalToConstant: captionColumn),

            infoScroll.topAnchor.constraint(equalTo: infoCaption.topAnchor),
            infoScroll.leadingAnchor.constraint(equalTo: infoCaption.trailingAnchor, constant: 10),
            infoScroll.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            scrollH,

            editorBox.topAnchor.constraint(equalTo: infoCaption.bottomAnchor, constant: 6),
            editorBox.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            editorBox.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            editH,

            editorScroll.topAnchor.constraint(equalTo: editorBox.topAnchor, constant: 4),
            editorScroll.leadingAnchor.constraint(equalTo: editorBox.leadingAnchor, constant: 8),
            editorScroll.trailingAnchor.constraint(equalTo: editorBox.trailingAnchor, constant: -6),
            editorScroll.bottomAnchor.constraint(equalTo: editorBox.bottomAnchor, constant: -4),

            editorPlaceholder.leadingAnchor.constraint(equalTo: editorBox.leadingAnchor, constant: 12),
            editorPlaceholder.topAnchor.constraint(equalTo: editorBox.topAnchor, constant: 10),

            saveBtn.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            saveBtn.topAnchor.constraint(equalTo: editorBox.bottomAnchor, constant: 12),
            btnH,

            cancelBtn.trailingAnchor.constraint(equalTo: saveBtn.leadingAnchor, constant: -8),
            cancelBtn.centerYAnchor.constraint(equalTo: saveBtn.centerYAnchor),
            cancelBtn.heightAnchor.constraint(equalTo: saveBtn.heightAnchor),

            infoDocument.leadingAnchor.constraint(equalTo: infoScroll.contentView.leadingAnchor),
            infoDocument.topAnchor.constraint(equalTo: infoScroll.contentView.topAnchor),
            infoDocument.widthAnchor.constraint(equalTo: infoScroll.contentView.widthAnchor),

            infoLabel.topAnchor.constraint(equalTo: infoDocument.topAnchor),
            infoLabel.leadingAnchor.constraint(equalTo: infoDocument.leadingAnchor),
            infoLabel.trailingAnchor.constraint(equalTo: infoDocument.trailingAnchor),
            infoLabel.bottomAnchor.constraint(equalTo: infoDocument.bottomAnchor),
        ])
        infoEdit.isActive = false
        setEditingVisible(false)
        isHidden = true
    }

    private func styleCaption(_ label: NSTextField) {
        label.font = .systemFont(ofSize: 12, weight: .medium)
        label.textColor = NSColor(white: 0.48, alpha: 1)
        label.alignment = .left
        label.translatesAutoresizingMaskIntoConstraints = false
    }

    private func styleFieldBox(_ box: NSView) {
        box.wantsLayer = true
        box.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
        box.layer?.cornerRadius = 8
        box.layer?.borderWidth = 1
        box.layer?.borderColor = NSColor.white.withAlphaComponent(0.10).cgColor
        box.translatesAutoresizingMaskIntoConstraints = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show(meshId: Int, partId: String, info: String) {
        isEditing = false
        editingMeshId = -1
        idValue.stringValue = "\(meshId)"
        let partText = partId.trimmingCharacters(in: .whitespacesAndNewlines)
        partValue.stringValue = partText.isEmpty ? "—" : partText
        partValue.textColor = partText.isEmpty ? NSColor(white: 0.42, alpha: 1) : NSColor(white: 0.94, alpha: 1)
        let text = info.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            infoLabel.attributedStringValue = infoText("—", empty: true)
        } else {
            infoLabel.attributedStringValue = infoText(text, empty: false)
        }
        infoLabel.isHidden = false
        infoScroll.isHidden = false
        setEditingVisible(false)
        isHidden = false
        refreshSize()
        infoScroll.contentView.scroll(to: .zero)
        infoScroll.reflectScrolledClipView(infoScroll.contentView)
    }

    func beginEdit(meshId: Int, partId: String, info: String) {
        isEditing = true
        editingMeshId = meshId
        idValue.stringValue = "\(meshId)"
        partIdField.stringValue = partId
        infoLabel.isHidden = true
        infoScroll.isHidden = true
        editor.string = info
        editor.frame = NSRect(x: 0, y: 0, width: overlayWidth - 48, height: 64)
        updateEditorPlaceholder()
        setEditingVisible(true)
        isHidden = false
        refreshSize()
        window?.makeFirstResponder(editor)
    }

    func hideOverlay() {
        isEditing = false
        editingMeshId = -1
        isHidden = true
        window?.makeFirstResponder(nil)
    }

    func setAvailableHeight(_ height: CGFloat) {
        let next = max(80, height)
        guard abs(maxOverlayHeight - next) > 0.5 else { return }
        maxOverlayHeight = next
        if !isHidden { refreshSize() }
    }

    override func layout() {
        super.layout()
        if !isHidden { refreshSize() }
    }

    func textDidChange(_ notification: Notification) {
        editorEditingChanged()
    }

    private func editorEditingChanged() {
        guard isEditing else { return }
        updateEditorPlaceholder()
        refreshSize()
    }

    func commitEdit() -> (Int, String, String)? {
        guard isEditing, editingMeshId >= 0 else { return nil }
        commitMarkedText()
        return (editingMeshId, partIdField.stringValue, editor.string)
    }

    private func commitMarkedText() {
        if editor.hasMarkedText() {
            editor.unmarkText()
        }
    }

    @objc private func cancelTapped() {
        guard isEditing, editingMeshId >= 0 else { return }
        partIdField.stringValue = ""
        editor.string = ""
        onSave?(editingMeshId, "", "")
        updateEditorPlaceholder()
        refreshSize()
        window?.makeFirstResponder(editor)
    }

    @objc private func saveTapped() {
        guard isEditing, editingMeshId >= 0 else { return }
        commitMarkedText()
        let meshId = editingMeshId
        let partId = partIdField.stringValue
        let text = editor.string
        onSave?(meshId, partId, text)
        show(meshId: meshId, partId: partId, info: text)
    }

    private func configureScroll(_ scroll: NSScrollView) {
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
    }

    private func setEditingVisible(_ editing: Bool) {
        partCaption.isHidden = editing
        partValue.isHidden = editing
        idBadge.isHidden = !editing
        readOnlyLabel.isHidden = !editing
        idValue.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        idValue.textColor = editing ? NSColor(white: 0.62, alpha: 1) : NSColor(white: 0.94, alpha: 1)
        editPartCaption.isHidden = !editing
        partIdBox.isHidden = !editing
        editorBox.isHidden = !editing
        cancelBtn.isHidden = !editing
        saveBtn.isHidden = !editing
        infoTopDisplay?.isActive = !editing
        infoTopEdit?.isActive = editing
        partIdBoxHeight?.constant = editing ? 32 : 0
        if !editing {
            editorHeight?.constant = 0
            buttonHeight?.constant = 0
            editorPlaceholder.isHidden = true
        } else {
            infoScrollHeight?.constant = 0
            updateEditorPlaceholder()
        }
    }

    private func infoText(_ text: String, empty: Bool) -> NSAttributedString {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 3
        return NSAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .medium),
            .foregroundColor: empty ? NSColor(white: 0.42, alpha: 1) : NSColor(white: 0.94, alpha: 1),
            .paragraphStyle: style,
        ])
    }

    private func updateEditorPlaceholder() {
        let composing = editor.hasMarkedText()
        editorPlaceholder.isHidden = !isEditing || composing || !editor.string.isEmpty
    }

    private func refreshSize() {
        let contentWidth = isEditing ? overlayWidth - 52 : overlayWidth - 16 - captionColumn - 10 - 16
        let idH: CGFloat = isEditing ? 22 : max(ceil(idCaption.fittingSize.height), ceil(idValue.fittingSize.height))
        if isEditing {
            let captionH = ceil(editPartCaption.fittingSize.height)
            let infoCapH = ceil(infoCaption.fittingSize.height)
            let fieldH: CGFloat = 32
            let chrome = 16 + idH + 12 + captionH + 6 + fieldH + 12 + infoCapH + 6 + 12 + 26 + 14
            let maxEdit = max(64, maxOverlayHeight - chrome)
            let textH = editorTextHeight(width: overlayWidth - 52) + 8
            let shown = min(max(68, textH), maxEdit)
            editorHeight?.constant = shown
            buttonHeight?.constant = 26
            infoScrollHeight?.constant = 0
            overlayHeight?.constant = chrome + shown
            editorScroll.hasVerticalScroller = textH > shown + 0.5
            return
        }

        infoLabel.preferredMaxLayoutWidth = contentWidth
        let partH = max(ceil(partCaption.fittingSize.height), ceil(partValue.fittingSize.height))
        let infoCapH = ceil(infoCaption.fittingSize.height)
        let chrome = 16 + idH + 12 + partH + 12 + 16
        let infoH = ceil(infoLabel.fittingSize.height)
        let maxInfo = max(20, maxOverlayHeight - chrome)
        let shownInfoHeight = min(infoH, maxInfo)
        if infoScrollHeight?.constant != shownInfoHeight {
            infoScrollHeight?.constant = shownInfoHeight
        }
        let infoRowH = max(infoCapH, shownInfoHeight)
        let nextHeight = chrome + infoRowH
        if overlayHeight?.constant != nextHeight {
            overlayHeight?.constant = nextHeight
        }
        infoScroll.hasVerticalScroller = infoH > shownInfoHeight + 0.5
        infoDocument.frame.size = NSSize(width: contentWidth, height: max(infoH, shownInfoHeight))
    }

    private func editorTextHeight(width: CGFloat) -> CGFloat {
        editor.textContainer?.containerSize = NSSize(width: width, height: CGFloat.greatestFiniteMagnitude)
        guard let container = editor.textContainer, let layout = editor.layoutManager else { return 56 }
        layout.ensureLayout(for: container)
        let used = layout.usedRect(for: container).height + editor.textContainerInset.height * 2
        return ceil(used)
    }
}

private struct PartRecord {
    var partId: String = ""
    var info: String = ""
}

final class ViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate, NSMenuItemValidation, NSSearchFieldDelegate {
    private let glView = ModelGLView(frame: .zero)
    private let hud = NSTextField(labelWithString: "请导入文件夹或 GLB")
    private let partOverlay = PartInfoOverlay(frame: .zero)
    private var holdTimer: Timer?
    private var holdTick: (() -> Void)?
    private var dragControlsLight = false
    private var exploded = false
    private var explodeFactor: Float = 1.0
    private var sunOn = true
    private var torchOn = true
    private var lampOn = true
    private var sunIntensity: Float = 1.0
    private var torchIntensity: Float = 1.0
    private var lampIntensity: Float = 1.0
    private var selectedColorIndex = 3
    private var colorChips: [NSButton] = []
    private let animPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let explodeSlider = NSSlider(value: 1, minValue: 0, maxValue: 3, target: nil, action: nil)
    private let sunSlider = NSSlider(value: 1, minValue: 0, maxValue: 2, target: nil, action: nil)
    private let torchSlider = NSSlider(value: 1, minValue: 0, maxValue: 4, target: nil, action: nil)
    private let lampSlider = NSSlider(value: 1, minValue: 0, maxValue: 4, target: nil, action: nil)

    private let headerBar = NSView()
    private let moveHint = MoveHintView(frame: .zero)
    private var showMoveHint = true
    private var autoRotateOn = true
    private var partIsolateOn = true
    private var meshOnlyOn = false
    private var hoverSelectOn = true
    private var hoverMeshId = -1
    private let leftSidebar = NSView()
    private let rightSidebar = NSView()
    private let glbTable = NSTableView()
    private let partTable = PartHoverTableView()
    private let partSearch = NSSearchField()
    private let partEmptyLabel = NSTextField(labelWithString: "没有匹配的配件")
    private var partQuery = ""
    private var visiblePartIds: [Int] = []
    private var keyMonitor: Any?
    private var appMenusInstalled = false
    private var heldMoveKeys: Set<String> = []
    private let leftPanelBtn = PanelToggleButton(side: .left)
    private let rightPanelBtn = PanelToggleButton(side: .right)
    private var leftWidth: NSLayoutConstraint?
    private var rightWidth: NSLayoutConstraint?
    private var leftOpen = true
    private var rightOpen = true
    private var leftPanelWidth: CGFloat = 240
    private var rightPanelWidth: CGFloat = 320
    private let leftSplit = PanelSplitHandle(frame: .zero)
    private let rightSplit = PanelSplitHandle(frame: .zero)
    private let panelMinWidth: CGFloat = 180
    private let panelMaxWidth: CGFloat = 560
    private let minViewportWidth: CGFloat = 280

    private var folderURL: URL?
    private var accessURL: URL?
    private var accessing = false
    private var glbURLs: [URL] = []
    private var currentGlb: URL?
    private var meshNames: [String] = []
    /// 网格 ID → 用户填写的配件编号和信息
    private var partRecords: [Int: PartRecord] = [:]
    private var selectedMeshId = -1
    private var suppressGlbLoad = false
    private var suppressPartEdit = false
    private var didRestoreImport = false

    private let lampColors: [(NSColor, Float, Float, Float)] = [
        (NSColor(calibratedRed: 1, green: 0.18, blue: 0.12, alpha: 1), 1, 0.18, 0.12),
        (NSColor(calibratedRed: 1, green: 0.85, blue: 0.2, alpha: 1), 1, 0.85, 0.2),
        (NSColor(calibratedRed: 0.35, green: 0.72, blue: 1, alpha: 1), 0.35, 0.72, 1),
        (NSColor.white, 1, 1, 1),
    ]

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 1400, height: 760))
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.black.cgColor
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        restoreUIState()
        setupHeaderBar()
        view.addSubview(headerBar)

        glView.translatesAutoresizingMaskIntoConstraints = false
        glView.faceCameraEnabled = autoRotateOn
        glView.partIsolateEnabled = partIsolateOn
        glView.meshOnlyEnabled = meshOnlyOn
        view.addSubview(glView)

        hud.translatesAutoresizingMaskIntoConstraints = false
        hud.textColor = .white
        hud.font = .systemFont(ofSize: 12)
        hud.alignment = .center
        hud.drawsBackground = false
        hud.isBezeled = false
        view.addSubview(hud)
        view.addSubview(partOverlay)
        view.addSubview(moveHint)

        setupSidebars()
        view.addSubview(leftSidebar)
        view.addSubview(rightSidebar)
        view.addSubview(leftSplit)
        view.addSubview(rightSplit)

        leftSplit.onDrag = { [weak self] dx in self?.resizeLeftPanel(by: dx) }
        rightSplit.onDrag = { [weak self] dx in self?.resizeRightPanel(by: dx) }

        glView.onPick = { [weak self] meshId in
            self?.handlePick(meshId: Int(meshId))
        }

        let left = leftSidebar.widthAnchor.constraint(equalToConstant: leftOpen ? leftPanelWidth : 0)
        let right = rightSidebar.widthAnchor.constraint(equalToConstant: rightOpen ? rightPanelWidth : 0)
        leftWidth = left
        rightWidth = right
        NSLayoutConstraint.activate([
            headerBar.topAnchor.constraint(equalTo: view.topAnchor),
            headerBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            headerBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            headerBar.heightAnchor.constraint(equalToConstant: 34),

            leftSidebar.topAnchor.constraint(equalTo: headerBar.bottomAnchor),
            leftSidebar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            leftSidebar.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            left,

            rightSidebar.topAnchor.constraint(equalTo: headerBar.bottomAnchor),
            rightSidebar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            rightSidebar.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            right,

            glView.topAnchor.constraint(equalTo: headerBar.bottomAnchor),
            glView.leadingAnchor.constraint(equalTo: leftSidebar.trailingAnchor),
            glView.trailingAnchor.constraint(equalTo: rightSidebar.leadingAnchor),
            glView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            hud.leadingAnchor.constraint(equalTo: glView.leadingAnchor, constant: 16),
            hud.trailingAnchor.constraint(equalTo: glView.trailingAnchor, constant: -16),
            hud.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -12),

            moveHint.leadingAnchor.constraint(equalTo: glView.leadingAnchor, constant: 16),
            moveHint.bottomAnchor.constraint(equalTo: glView.bottomAnchor, constant: -36),
            moveHint.widthAnchor.constraint(equalToConstant: 156),
            moveHint.heightAnchor.constraint(equalToConstant: 108),

            partOverlay.topAnchor.constraint(equalTo: glView.topAnchor, constant: 16),
            partOverlay.trailingAnchor.constraint(equalTo: glView.trailingAnchor, constant: -16),

            leftSplit.centerXAnchor.constraint(equalTo: leftSidebar.trailingAnchor),
            leftSplit.topAnchor.constraint(equalTo: leftSidebar.topAnchor),
            leftSplit.bottomAnchor.constraint(equalTo: leftSidebar.bottomAnchor),
            leftSplit.widthAnchor.constraint(equalToConstant: 10),

            rightSplit.centerXAnchor.constraint(equalTo: rightSidebar.leadingAnchor),
            rightSplit.topAnchor.constraint(equalTo: rightSidebar.topAnchor),
            rightSplit.bottomAnchor.constraint(equalTo: rightSidebar.bottomAnchor),
            rightSplit.widthAnchor.constraint(equalToConstant: 10),
        ])

        applySelectedLampColor()
        applyLightState()
        explodeSlider.doubleValue = Double(explodeFactor)
        glView.dragControlsLight = dragControlsLight
        glView.faceCameraEnabled = autoRotateOn
        glView.partIsolateEnabled = partIsolateOn
        glView.meshOnlyEnabled = meshOnlyOn
        refreshButtonStates()
        refreshPanelButtons()
        applyPanelVisibility()
        applyMoveHintVisibility()
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        let inset: CGFloat = 16
        partOverlay.setAvailableHeight(glView.bounds.height - inset * 2)
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        refreshWindowTitle()
        view.window?.setContentSize(NSSize(width: 1400, height: 760))
        view.window?.makeFirstResponder(glView)
        view.window?.acceptsMouseMovedEvents = true
        glView.resumeRendering()
        installKeyMonitor()
        installAppMenus()
        restoreLastImport()
    }

    override func viewWillDisappear() {
        super.viewWillDisappear()
        commitEditingIfNeeded()
        saveUIState()
        glView.pauseRendering()
        stopHold()
        heldMoveKeys.removeAll()
        removeKeyMonitor()
    }

    deinit {
        stopAccess()
        glView.shutdown()
    }

    private func setupHeaderBar() {
        headerBar.translatesAutoresizingMaskIntoConstraints = false
        headerBar.wantsLayer = true
        headerBar.layer?.backgroundColor = NSColor(white: 0.16, alpha: 1).cgColor

        leftPanelBtn.target = self
        leftPanelBtn.action = #selector(toggleModelPanel)
        rightPanelBtn.target = self
        rightPanelBtn.action = #selector(togglePartPanel)

        animPopup.removeAllItems()
        animPopup.addItem(withTitle: "Anim")
        animPopup.target = self
        animPopup.action = #selector(onAnimChanged)
        animPopup.isHidden = true
        animPopup.translatesAutoresizingMaskIntoConstraints = false

        let importBtn = actionButton("文件", action: #selector(onImport))
        let exportBtn = actionButton("导出", action: #selector(onExport))

        let explode = toggleButton("爆炸", action: #selector(onExplode))
        explode.identifier = NSUserInterfaceItemIdentifier("explode")

        explodeSlider.target = self
        explodeSlider.action = #selector(onExplodeFactorChanged(_:))
        explodeSlider.isContinuous = true
        explodeSlider.controlSize = .small
        explodeSlider.toolTip = "爆炸距离"
        explodeSlider.translatesAutoresizingMaskIntoConstraints = false
        explodeSlider.widthAnchor.constraint(equalToConstant: 88).isActive = true

        let sun = toggleButton("太阳", action: #selector(onSun))
        sun.identifier = NSUserInterfaceItemIdentifier("sun")
        let torch = toggleButton("手电", action: #selector(onTorch))
        torch.identifier = NSUserInterfaceItemIdentifier("torch")
        let lamp = toggleButton("灯", action: #selector(onLamp))
        lamp.identifier = NSUserInterfaceItemIdentifier("lamp")

        sunSlider.target = self
        sunSlider.action = #selector(onSunIntensityChanged(_:))
        sunSlider.isContinuous = true
        sunSlider.controlSize = .small
        sunSlider.toolTip = "太阳强度"
        sunSlider.translatesAutoresizingMaskIntoConstraints = false
        sunSlider.widthAnchor.constraint(equalToConstant: 88).isActive = true

        torchSlider.target = self
        torchSlider.action = #selector(onTorchIntensityChanged(_:))
        torchSlider.isContinuous = true
        torchSlider.controlSize = .small
        torchSlider.toolTip = "手电强度"
        torchSlider.translatesAutoresizingMaskIntoConstraints = false
        torchSlider.widthAnchor.constraint(equalToConstant: 72).isActive = true

        lampSlider.target = self
        lampSlider.action = #selector(onLampIntensityChanged(_:))
        lampSlider.isContinuous = true
        lampSlider.controlSize = .small
        lampSlider.toolTip = "灯强度"
        lampSlider.translatesAutoresizingMaskIntoConstraints = false
        lampSlider.widthAnchor.constraint(equalToConstant: 72).isActive = true

        colorChips.removeAll()
        var colorViews: [NSView] = []
        for (i, entry) in lampColors.enumerated() {
            let chip = NSButton(frame: NSRect(x: 0, y: 0, width: 20, height: 20))
            chip.title = ""
            chip.bezelStyle = .shadowlessSquare
            chip.isBordered = false
            chip.wantsLayer = true
            chip.layer?.backgroundColor = entry.0.cgColor
            chip.layer?.cornerRadius = 9
            chip.layer?.borderWidth = 1
            chip.layer?.borderColor = NSColor.white.withAlphaComponent(0.25).cgColor
            chip.tag = i
            chip.target = self
            chip.action = #selector(onColor(_:))
            chip.translatesAutoresizingMaskIntoConstraints = false
            chip.widthAnchor.constraint(equalToConstant: 18).isActive = true
            chip.heightAnchor.constraint(equalToConstant: 18).isActive = true
            colorChips.append(chip)
            colorViews.append(chip)
        }

        let control = toggleButton("控制", action: #selector(onControlLight))
        control.identifier = NSUserInterfaceItemIdentifier("control")
        control.toolTip = "拖动时控制灯"

        let autoRotate = toggleButton("自动转动", action: #selector(onAutoRotate))
        autoRotate.identifier = NSUserInterfaceItemIdentifier("autoRotate")
        autoRotate.toolTip = "开启后选中零件会转到对应位置"

        let isolate = toggleButton("透视", action: #selector(onPartIsolate))
        isolate.identifier = NSUserInterfaceItemIdentifier("partIsolate")
        isolate.toolTip = "开启后其他零件透明，选中零件为黄色"

        let meshOnly = toggleButton("网格", action: #selector(onMeshOnly))
        meshOnly.identifier = NSUserInterfaceItemIdentifier("meshOnly")
        meshOnly.toolTip = "只显示右侧选中的网格，不使用选中高亮和透视效果"

        let center = NSStackView(views: [animPopup, explode, explodeSlider, sun, sunSlider, torch, torchSlider, lamp, lampSlider] + colorViews + [control, autoRotate, isolate, meshOnly])
        center.orientation = .horizontal
        center.alignment = .centerY
        center.spacing = 6
        center.translatesAutoresizingMaskIntoConstraints = false

        headerBar.addSubview(leftPanelBtn)
        headerBar.addSubview(importBtn)
        headerBar.addSubview(center)
        headerBar.addSubview(exportBtn)
        headerBar.addSubview(rightPanelBtn)

        NSLayoutConstraint.activate([
            leftPanelBtn.widthAnchor.constraint(equalToConstant: 16),
            leftPanelBtn.heightAnchor.constraint(equalToConstant: 16),
            leftPanelBtn.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor, constant: 10),
            leftPanelBtn.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),

            importBtn.leadingAnchor.constraint(equalTo: leftPanelBtn.trailingAnchor, constant: 12),
            importBtn.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),

            center.centerXAnchor.constraint(equalTo: headerBar.centerXAnchor),
            center.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),
            center.heightAnchor.constraint(equalToConstant: 22),
            center.leadingAnchor.constraint(greaterThanOrEqualTo: importBtn.trailingAnchor, constant: 12),
            center.trailingAnchor.constraint(lessThanOrEqualTo: exportBtn.leadingAnchor, constant: -12),

            rightPanelBtn.widthAnchor.constraint(equalToConstant: 16),
            rightPanelBtn.heightAnchor.constraint(equalToConstant: 16),
            rightPanelBtn.trailingAnchor.constraint(equalTo: headerBar.trailingAnchor, constant: -10),
            rightPanelBtn.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),

            exportBtn.trailingAnchor.constraint(equalTo: rightPanelBtn.leadingAnchor, constant: -10),
            exportBtn.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),
        ])
    }

    private func setupSidebars() {
        styleSidebar(leftSidebar)
        styleSidebar(rightSidebar)

        let glbTitle = sectionLabel("模型")
        let partTitle = sectionLabel("网格 ID")
        let glbScroll = makeScroll(table: glbTable, rowHeight: 40, id: "glb")
        let partScroll = makeScroll(table: partTable, rowHeight: 36, id: "part")
        partTable.selectionHighlightStyle = .none
        partTable.intercellSpacing = NSSize(width: 0, height: 2)
        partTable.onHoverRow = { [weak self] row in
            self?.hoverPartRow(row)
        }

        let leftHeader = NSStackView(views: [glbTitle, NSView()])
        leftHeader.orientation = .horizontal
        leftHeader.alignment = .centerY
        leftHeader.spacing = 8

        let leftStack = NSStackView(views: [leftHeader, glbScroll])
        leftStack.orientation = .vertical
        leftStack.spacing = 8
        leftStack.alignment = .width
        leftStack.translatesAutoresizingMaskIntoConstraints = false
        leftSidebar.addSubview(leftStack)

        let rightHeader = NSStackView(views: [partTitle, NSView()])
        rightHeader.orientation = .horizontal
        rightHeader.alignment = .centerY
        rightHeader.spacing = 8

        configurePartSearch()
        partEmptyLabel.font = .systemFont(ofSize: 12)
        partEmptyLabel.textColor = NSColor(white: 0.48, alpha: 1)
        partEmptyLabel.alignment = .center
        partEmptyLabel.isHidden = true
        partEmptyLabel.translatesAutoresizingMaskIntoConstraints = false

        let rightStack = NSStackView(views: [rightHeader, partSearch, partEmptyLabel, partScroll])
        rightStack.orientation = .vertical
        rightStack.spacing = 8
        rightStack.alignment = .width
        rightStack.translatesAutoresizingMaskIntoConstraints = false
        rightSidebar.addSubview(rightStack)

        NSLayoutConstraint.activate([
            leftStack.topAnchor.constraint(equalTo: leftSidebar.topAnchor, constant: 12),
            leftStack.leadingAnchor.constraint(equalTo: leftSidebar.leadingAnchor, constant: 10),
            leftStack.trailingAnchor.constraint(equalTo: leftSidebar.trailingAnchor, constant: -10),
            leftStack.bottomAnchor.constraint(equalTo: leftSidebar.bottomAnchor, constant: -12),

            rightStack.topAnchor.constraint(equalTo: rightSidebar.topAnchor, constant: 12),
            rightStack.leadingAnchor.constraint(equalTo: rightSidebar.leadingAnchor, constant: 10),
            rightStack.trailingAnchor.constraint(equalTo: rightSidebar.trailingAnchor, constant: -10),
            rightStack.bottomAnchor.constraint(equalTo: rightSidebar.bottomAnchor, constant: -12),
        ])
        glbScroll.setContentHuggingPriority(.defaultLow, for: .vertical)
        partScroll.setContentHuggingPriority(.defaultLow, for: .vertical)
        partSearch.heightAnchor.constraint(equalToConstant: 28).isActive = true
        partEmptyLabel.heightAnchor.constraint(equalToConstant: 20).isActive = true
    }

    private func configurePartSearch() {
        partSearch.placeholderString = "搜索 ID 或文字"
        partSearch.font = .systemFont(ofSize: 12)
        partSearch.appearance = NSAppearance(named: .darkAqua)
        partSearch.focusRingType = .none
        partSearch.sendsSearchStringImmediately = true
        partSearch.sendsWholeSearchString = false
        partSearch.delegate = self
        partSearch.translatesAutoresizingMaskIntoConstraints = false
        partSearch.setContentHuggingPriority(.defaultLow, for: .horizontal)
        partSearch.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    }

    private func styleSidebar(_ sidebar: NSView) {
        sidebar.translatesAutoresizingMaskIntoConstraints = false
        sidebar.wantsLayer = true
        sidebar.layer?.backgroundColor = NSColor(white: 0.10, alpha: 0.96).cgColor
    }

    private func sectionLabel(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: 12, weight: .semibold)
        label.textColor = NSColor(white: 0.75, alpha: 1)
        return label
    }

    private func makeScroll(table: NSTableView, rowHeight: CGFloat, id: String) -> NSScrollView {
        table.headerView = nil
        table.backgroundColor = .clear
        table.rowHeight = rowHeight
        table.selectionHighlightStyle = .regular
        table.allowsEmptySelection = true
        table.dataSource = self
        table.delegate = self
        table.identifier = NSUserInterfaceItemIdentifier(id)
        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(id))
        col.resizingMask = .autoresizingMask
        table.addTableColumn(col)
        table.target = self
        table.action = #selector(onTableClick(_:))
        table.doubleAction = #selector(onTableClick(_:))

        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        scroll.drawsBackground = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        return scroll
    }

    private func actionButton(_ title: String, action: Selector) -> HeaderChipButton {
        let b = HeaderChipButton(title: title, kind: .action)
        b.target = self
        b.action = action
        return b
    }

    private func toggleButton(_ title: String, action: Selector) -> HeaderChipButton {
        let b = HeaderChipButton(title: title, kind: .toggle)
        b.target = self
        b.action = action
        return b
    }

    private func chip(id: String) -> HeaderChipButton? {
        findChip(in: view, id: id)
    }

    private func findChip(in root: NSView, id: String) -> HeaderChipButton? {
        if let b = root as? HeaderChipButton, b.identifier?.rawValue == id { return b }
        for sub in root.subviews {
            if let hit = findChip(in: sub, id: id) { return hit }
        }
        return nil
    }

    @objc private func onImport() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "导入"
        panel.message = "选择文件夹或单个 GLB"
        var types: [UTType] = [.folder]
        if let glb = UTType(filenameExtension: "glb") {
            types.append(glb)
        }
        panel.allowedContentTypes = types
        panel.beginSheetModal(for: view.window ?? NSWindow()) { [weak self] result in
            guard result == .OK, let url = panel.url else { return }
            self?.openImport(url)
        }
    }

    private func openImport(_ url: URL) {
        var isDir: ObjCBool = false
        FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
        if isDir.boolValue {
            openFolder(url)
        } else if url.pathExtension.lowercased() == "glb" {
            openSingleGlb(url)
        } else {
            hud.stringValue = "请选择文件夹或 GLB 文件"
        }
    }

    private func openFolder(_ url: URL, selectingPath: String? = nil) {
        beginAccess(url)
        folderURL = url
        glbURLs = scanGlbs(in: url)
        glbTable.reloadData()
        hud.stringValue = glbURLs.isEmpty
            ? "该文件夹没有 GLB"
            : "\(url.lastPathComponent) · \(glbURLs.count) 个 GLB"
        rememberImport(url)
        presentImportedGlbs(selectingPath: selectingPath)
        refreshWindowTitle()
    }

    private func openSingleGlb(_ url: URL) {
        beginAccess(url)
        folderURL = nil
        glbURLs = [url]
        glbTable.reloadData()
        hud.stringValue = url.lastPathComponent
        rememberImport(url)
        presentImportedGlbs()
        refreshWindowTitle()
    }

    private func presentImportedGlbs(selectingPath: String? = nil) {
        let index = selectingPath.flatMap { path in
            glbURLs.firstIndex { $0.standardizedFileURL.path == URL(fileURLWithPath: path).standardizedFileURL.path }
        } ?? 0
        if glbURLs.indices.contains(index) {
            suppressGlbLoad = true
            glbTable.selectRowIndexes(IndexSet(integer: index), byExtendingSelection: false)
            suppressGlbLoad = false
            loadGlb(glbURLs[index])
        } else {
            currentGlb = nil
            meshNames = []
            partRecords = [:]
            selectedMeshId = -1
            glView.clearSelection()
            reloadPartList()
            commitEditingIfNeeded()
            partOverlay.hideOverlay()
        }
    }

    private func scanGlbs(in folder: URL) -> [URL] {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }
        var found: [URL] = []
        for case let file as URL in enumerator {
            if file.pathExtension.lowercased() == "glb" {
                found.append(file)
            }
        }
        return found.sorted {
            glbTitle($0).localizedStandardCompare(glbTitle($1)) == .orderedAscending
        }
    }

    private func beginAccess(_ url: URL) {
        stopAccess()
        accessURL = url
        accessing = url.startAccessingSecurityScopedResource()
    }

    private func stopAccess() {
        if accessing, let accessURL {
            accessURL.stopAccessingSecurityScopedResource()
        }
        accessing = false
        accessURL = nil
    }

    private func glbTitle(_ url: URL) -> String {
        url.lastPathComponent
    }

    private func rememberImport(_ url: URL) {
        do {
            let data = try url.bookmarkData(
                options: .withSecurityScope,
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            UserDefaults.standard.set(data, forKey: "MacPro.lastImportBookmark")
        } catch {
            return
        }
    }

    private func restoreLastImport() {
        guard !didRestoreImport else { return }
        didRestoreImport = true
        guard let data = UserDefaults.standard.data(forKey: "MacPro.lastImportBookmark") else { return }
        var stale = false
        guard let url = try? URL(
            resolvingBookmarkData: data,
            options: [.withSecurityScope],
            relativeTo: nil,
            bookmarkDataIsStale: &stale
        ) else {
            hud.stringValue = "上次导入的模型无法打开"
            return
        }
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else {
            hud.stringValue = "上次导入的模型不存在"
            return
        }
        let selected = UserDefaults.standard.string(forKey: "MacPro.lastSelectedGlb")
        if isDir.boolValue {
            openFolder(url, selectingPath: selected)
        } else if url.pathExtension.lowercased() == "glb" {
            openSingleGlb(url)
        }
        if stale {
            rememberImport(url)
        }
    }

    private func refreshWindowTitle() {
        let path = currentGlb?.path ?? folderURL?.path
        if let path, !path.isEmpty {
            view.window?.title = "MacPro    \(path)"
        } else {
            view.window?.title = "MacPro"
        }
    }

    private func loadGlb(_ url: URL, force: Bool = false) {
        if !force, currentGlb == url { return }
        exploded = false
        glView.implode()
        glView.clearSelection()
        selectedMeshId = -1
        commitEditingIfNeeded()
        partOverlay.hideOverlay()
        currentGlb = url
        hoverMeshId = -1
        UserDefaults.standard.set(url.path, forKey: "MacPro.lastSelectedGlb")
        refreshWindowTitle()
        guard glView.loadModel(atPath: url.path) else {
            hud.stringValue = "Assimp load failed: \(url.lastPathComponent)"
            meshNames = []
            partRecords = [:]
            reloadPartList()
            return
        }
        meshNames = glView.meshNames()
        partRecords = loadSavedRecords(for: url)
        for i in 0..<meshNames.count where partRecords[i] == nil {
            let name = meshNames[i]
            partRecords[i] = PartRecord(partId: "", info: name.isEmpty ? "" : name)
        }
        reloadPartList()
        let n = glView.animationCount()
        hud.stringValue = "\(url.lastPathComponent) — \(glView.meshCount()) 部件 · \(n) clips"
        let names = glView.animationNames()
        animPopup.removeAllItems()
        if names.isEmpty {
            animPopup.isHidden = true
        } else {
            animPopup.addItems(withTitles: names)
            animPopup.isHidden = false
        }
        refreshButtonStates()
    }

    @objc private func onReload() {
        commitEditingIfNeeded()
        if let folder = folderURL {
            let keep = currentGlb?.standardizedFileURL.path
            glbURLs = scanGlbs(in: folder)
            glbTable.reloadData()
            hud.stringValue = glbURLs.isEmpty
                ? "该文件夹没有 GLB"
                : "\(folder.lastPathComponent) · \(glbURLs.count) 个 GLB"
            let index = keep.flatMap { path in
                glbURLs.firstIndex { $0.standardizedFileURL.path == path }
            } ?? (glbURLs.isEmpty ? nil : 0)
            if let index, glbURLs.indices.contains(index) {
                suppressGlbLoad = true
                glbTable.selectRowIndexes(IndexSet(integer: index), byExtendingSelection: false)
                suppressGlbLoad = false
                loadGlb(glbURLs[index], force: true)
            } else {
                currentGlb = nil
                meshNames = []
                partRecords = [:]
                selectedMeshId = -1
                glView.clearSelection()
                reloadPartList()
                partOverlay.hideOverlay()
                refreshWindowTitle()
            }
            return
        }
        guard let url = currentGlb else {
            hud.stringValue = "请先导入文件夹或 GLB"
            return
        }
        loadGlb(url, force: true)
    }

    private func hoverPartRow(_ row: Int) {
        guard hoverSelectOn, !partOverlay.isEditing else { return }
        guard let meshId = partMeshId(at: row) else { return }
        guard meshId != selectedMeshId, meshId != hoverMeshId else { return }
        hoverMeshId = meshId
        highlightPart(meshId: meshId)
    }

    @objc private func onTableClick(_ sender: NSTableView) {
        let row = sender.clickedRow
        guard row >= 0 else { return }
        if sender === glbTable {
            guard row < glbURLs.count else { return }
            loadGlb(glbURLs[row])
        } else if sender === partTable {
            guard let meshId = partMeshId(at: row) else { return }
            highlightPart(meshId: meshId)
        }
    }

    private func highlightPart(meshId: Int) {
        selectedMeshId = meshId
        hoverMeshId = meshId
        glView.selectMesh(meshId)
        reloadPartList()
        if meshId >= 0, meshId < meshNames.count {
            if partOverlay.isEditing, partOverlay.editingMeshId == meshId {
                // 正在这块面板里编辑同一配件时，保持编辑状态
            } else {
                commitEditingIfNeeded()
                let record = partRecords[meshId] ?? PartRecord()
                partOverlay.show(meshId: meshId, partId: record.partId, info: record.info)
            }
        }
    }

    private func handlePick(meshId: Int) {
        if meshId >= 0, meshId < meshNames.count {
            highlightPart(meshId: meshId)
        } else {
            selectedMeshId = -1
            reloadPartList()
            commitEditingIfNeeded()
            partOverlay.hideOverlay()
        }
    }

    private func commitEditingIfNeeded() {
        guard let edit = partOverlay.commitEdit() else { return }
        partRecords[edit.0] = PartRecord(partId: edit.1, info: edit.2)
        if let currentGlb { saveInfos(for: currentGlb) }
        reloadPartList()
    }

    private func beginEditPart(meshId: Int) {
        guard meshId >= 0, meshId < meshNames.count else { return }
        highlightPart(meshId: meshId)
        partOverlay.onSave = { [weak self] id, partId, text in
            guard let self else { return }
            self.partRecords[id] = PartRecord(partId: partId, info: text)
            if let currentGlb = self.currentGlb { self.saveInfos(for: currentGlb) }
            self.reloadPartList()
        }
        let record = partRecords[meshId] ?? PartRecord()
        partOverlay.beginEdit(meshId: meshId, partId: record.partId, info: record.info)
    }

    @objc private func onOpenPartInfoFolder() {
        guard let dir = partInfoDirectory() else {
            hud.stringValue = "无法打开信息文件夹"
            return
        }
        NSWorkspace.shared.open(dir)
    }

    @objc private func onExport() {
        guard currentGlb != nil, !meshNames.isEmpty else {
            hud.stringValue = "没有可导出的配件"
            return
        }
        let panel = NSSavePanel()
        panel.canCreateDirectories = true
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "\(currentGlb?.deletingPathExtension().lastPathComponent ?? "parts")_parts.json"
        panel.directoryURL = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
        panel.prompt = "导出"
        panel.beginSheetModal(for: view.window ?? NSWindow()) { [weak self] result in
            guard result == .OK, let url = panel.url, let self else { return }
            do {
                try self.writeExport(to: url)
                self.hud.stringValue = "已导出 \(url.lastPathComponent)"
            } catch {
                self.hud.stringValue = "导出失败: \(error.localizedDescription)"
            }
        }
    }

    private func importPartJSON(for glb: URL) {
        commitEditingIfNeeded()
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.json]
        panel.prompt = "导入"
        panel.message = "选择要导入到 \(glbTitle(glb)) 的配件 JSON"
        panel.beginSheetModal(for: view.window ?? NSWindow()) { [weak self] result in
            guard result == .OK, let jsonURL = panel.url, let self else { return }
            self.applyImportedPartJSON(jsonURL, to: glb)
        }
    }

    private func applyImportedPartJSON(_ jsonURL: URL, to glb: URL) {
        let accessed = jsonURL.startAccessingSecurityScopedResource()
        defer {
            if accessed { jsonURL.stopAccessingSecurityScopedResource() }
        }
        guard let data = try? Data(contentsOf: jsonURL),
              let imported = parsePartJSON(data) else {
            hud.stringValue = "无法导入这个 JSON"
            return
        }
        if imported.isEmpty {
            hud.stringValue = "JSON 里没有配件"
            return
        }
        if currentGlb != glb {
            loadGlb(glb)
        }
        guard currentGlb == glb, !meshNames.isEmpty else {
            hud.stringValue = "模型加载失败，无法导入"
            return
        }
        var count = 0
        for (id, record) in imported where meshNames.indices.contains(id) {
            partRecords[id] = record
            count += 1
        }
        guard count > 0 else {
            hud.stringValue = "JSON 里的网格 ID 和当前模型对不上"
            return
        }
        saveInfos(for: glb)
        reloadPartList()
        if selectedMeshId >= 0, meshNames.indices.contains(selectedMeshId) {
            let record = partRecords[selectedMeshId] ?? PartRecord()
            partOverlay.show(meshId: selectedMeshId, partId: record.partId, info: record.info)
        }
        hud.stringValue = "已导入 \(count) 个配件"
    }

    private func parsePartJSON(_ data: Data) -> [Int: PartRecord]? {
        guard let raw = try? JSONSerialization.jsonObject(with: data) else { return nil }
        if let parts = raw as? [[String: Any]] {
            return records(fromParts: parts)
        }
        if let payload = raw as? [String: Any], let parts = payload["parts"] as? [[String: Any]] {
            return records(fromParts: parts)
        }
        if let dict = raw as? [String: Any] {
            var out: [Int: PartRecord] = [:]
            for (key, value) in dict {
                guard let id = Int(key) else { continue }
                if let record = record(from: value, fallbackId: id) {
                    out[id] = record.1
                }
            }
            return out
        }
        return nil
    }

    private func records(fromParts parts: [[String: Any]]) -> [Int: PartRecord] {
        var out: [Int: PartRecord] = [:]
        for item in parts {
            guard let parsed = record(from: item, fallbackId: nil) else { continue }
            out[parsed.0] = parsed.1
        }
        return out
    }

    private func record(from value: Any, fallbackId: Int?) -> (Int, PartRecord)? {
        if let info = value as? String, let fallbackId {
            return (fallbackId, PartRecord(partId: "", info: info))
        }
        guard let item = value as? [String: Any] else { return nil }
        let id = intValue(item["mesh_id"]) ?? intValue(item["图形ID"]) ?? intValue(item["id"]) ?? fallbackId
        guard let id else { return nil }
        let partId = item["part_number"] as? String ?? item["配件ID"] as? String ?? ""
        let info = item["info"] as? String ?? ""
        return (id, PartRecord(partId: partId, info: info))
    }

    private func intValue(_ value: Any?) -> Int? {
        if let n = value as? Int { return n }
        if let n = value as? NSNumber { return n.intValue }
        if let s = value as? String { return Int(s) }
        return nil
    }

    private func partJSONObject(id: Int, record: PartRecord) -> [String: Any] {
        [
            "mesh_id": id,
            "part_number": record.partId,
            "info": record.info,
        ]
    }

    private func writeExport(to url: URL) throws {
        var parts: [[String: Any]] = []
        for id in 0..<meshNames.count {
            parts.append(partJSONObject(id: id, record: partRecords[id] ?? PartRecord()))
        }
        let data = try JSONSerialization.data(withJSONObject: parts, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: url, options: .atomic)
    }

    private func partInfoDirectory() -> URL? {
        let fm = FileManager.default
        guard let base = try? fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true) else {
            return nil
        }
        let dir = base.appendingPathComponent("MacPro/partinfo", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func infoStoreURL(for glb: URL) -> URL? {
        guard let dir = partInfoDirectory() else { return nil }
        let key = glb.path.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? glb.lastPathComponent
        return dir.appendingPathComponent("\(key).json")
    }

    private func loadSavedRecords(for glb: URL) -> [Int: PartRecord] {
        guard let url = infoStoreURL(for: glb),
              let data = try? Data(contentsOf: url),
              let parsed = parsePartJSON(data) else {
            return [:]
        }
        return parsed
    }

    private func saveInfos(for glb: URL) {
        guard let url = infoStoreURL(for: glb) else { return }
        let parts = partRecords.keys.sorted().map { id in
            partJSONObject(id: id, record: partRecords[id] ?? PartRecord())
        }
        if let data = try? JSONSerialization.data(withJSONObject: parts, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: url, options: .atomic)
        }
    }

    private func installAppMenus() {
        guard !appMenusInstalled else { return }
        guard let mainMenu = NSApp.mainMenu else { return }
        appMenusInstalled = true

        if let fileMenu = mainMenu.item(withTitle: "File")?.submenu {
            // 清掉模板里的 New / Open / Save…，只保留导入导出（类似 Blender File）
            let keepTitles: Set<String> = ["Close", "Close All"]
            for item in fileMenu.items.reversed() {
                if item.isSeparatorItem { fileMenu.removeItem(item); continue }
                if keepTitles.contains(item.title) { continue }
                fileMenu.removeItem(item)
            }
            let importItem = NSMenuItem(title: "文件…", action: #selector(onImport), keyEquivalent: "o")
            importItem.target = self
            let reloadItem = NSMenuItem(title: "重新加载", action: #selector(onReload), keyEquivalent: "r")
            reloadItem.target = self
            let exportItem = NSMenuItem(title: "导出…", action: #selector(onExport), keyEquivalent: "e")
            exportItem.target = self
            let openFolderItem = NSMenuItem(title: "打开信息文件夹", action: #selector(onOpenPartInfoFolder), keyEquivalent: "")
            openFolderItem.target = self
            fileMenu.insertItem(importItem, at: 0)
            fileMenu.insertItem(reloadItem, at: 1)
            fileMenu.insertItem(exportItem, at: 2)
            fileMenu.insertItem(openFolderItem, at: 3)
            fileMenu.insertItem(.separator(), at: 4)
        }

        let mcpMenu = NSMenu(title: "MCP")
        let startMCPItem = NSMenuItem(title: "启动 MCP Server", action: #selector(startMCPServerMenu), keyEquivalent: "")
        startMCPItem.target = self
        mcpMenu.addItem(startMCPItem)
        let stopMCPItem = NSMenuItem(title: "停止 MCP Server", action: #selector(stopMCPServerMenu), keyEquivalent: "")
        stopMCPItem.target = self
        mcpMenu.addItem(stopMCPItem)
        mcpMenu.addItem(.separator())
        let copyMCPAddressItem = NSMenuItem(title: "复制 MCP 地址", action: #selector(copyMCPAddressMenu), keyEquivalent: "")
        copyMCPAddressItem.target = self
        mcpMenu.addItem(copyMCPAddressItem)
        let addressItem = NSMenuItem(title: "地址：http://127.0.0.1:17890/mcp", action: nil, keyEquivalent: "")
        addressItem.isEnabled = false
        mcpMenu.addItem(addressItem)
        let mcpMenuItem = NSMenuItem(title: "MCP", action: nil, keyEquivalent: "")
        mcpMenuItem.submenu = mcpMenu
        if let fileIndex = mainMenu.items.firstIndex(where: { $0.title == "File" }) {
            mainMenu.insertItem(mcpMenuItem, at: fileIndex + 1)
        } else {
            mainMenu.addItem(mcpMenuItem)
        }

        if let viewMenu = mainMenu.item(withTitle: "View")?.submenu {
            let modelItem = NSMenuItem(title: "模型列表", action: #selector(toggleModelPanel), keyEquivalent: "")
            modelItem.target = self
            modelItem.image = PanelLayoutIcon.image(side: .left)
            let partItem = NSMenuItem(title: "网格 ID 列表", action: #selector(togglePartPanel), keyEquivalent: "")
            partItem.target = self
            partItem.image = PanelLayoutIcon.image(side: .right)
            let hintItem = NSMenuItem(title: "方向提示", action: #selector(toggleMoveHint), keyEquivalent: "")
            hintItem.target = self
            let hoverItem = NSMenuItem(title: "悬浮选中", action: #selector(toggleHoverSelect), keyEquivalent: "")
            hoverItem.target = self
            viewMenu.insertItem(modelItem, at: 0)
            viewMenu.insertItem(partItem, at: 1)
            viewMenu.insertItem(hintItem, at: 2)
            viewMenu.insertItem(hoverItem, at: 3)
            viewMenu.insertItem(.separator(), at: 4)
        }
    }

    @objc private func toggleMoveHint() {
        setMoveHintVisible(!showMoveHint)
    }

    @objc private func startMCPServerMenu() {
        (NSApp.delegate as? AppDelegate)?.startMCPServer()
        hud.stringValue = "MCP Server 已启动：127.0.0.1:17890/mcp"
    }

    @objc private func stopMCPServerMenu() {
        (NSApp.delegate as? AppDelegate)?.stopMCPServer()
        hud.stringValue = "MCP Server 已停止"
    }

    @objc private func copyMCPAddressMenu() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("http://127.0.0.1:17890/mcp", forType: .string)
        hud.stringValue = "MCP 地址已复制"
    }

    @objc private func toggleHoverSelect() {
        hoverSelectOn.toggle()
        hoverMeshId = -1
        saveUIState()
    }

    private func setMoveHintVisible(_ visible: Bool) {
        showMoveHint = visible
        saveUIState()
        applyMoveHintVisibility()
    }

    private func applyMoveHintVisibility() {
        moveHint.isHidden = !showMoveHint
        if !showMoveHint {
            moveHint.setPressed([])
        }
    }

    @objc private func toggleModelPanel() {
        setLeftOpen(!leftOpen)
    }

    @objc private func togglePartPanel() {
        setRightOpen(!rightOpen)
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(startMCPServerMenu) {
            menuItem.isEnabled = !((NSApp.delegate as? AppDelegate)?.isMCPServerRunning ?? false)
            return true
        }
        if menuItem.action == #selector(stopMCPServerMenu) {
            menuItem.isEnabled = (NSApp.delegate as? AppDelegate)?.isMCPServerRunning ?? false
            return true
        }
        if menuItem.action == #selector(toggleModelPanel) {
            menuItem.state = leftOpen ? .on : .off
            return true
        }
        if menuItem.action == #selector(togglePartPanel) {
            menuItem.state = rightOpen ? .on : .off
            return true
        }
        if menuItem.action == #selector(toggleMoveHint) {
            menuItem.state = showMoveHint ? .on : .off
            return true
        }
        if menuItem.action == #selector(toggleHoverSelect) {
            menuItem.state = hoverSelectOn ? .on : .off
            return true
        }
        if menuItem.action == #selector(onExport) {
            return !meshNames.isEmpty
        }
        if menuItem.action == #selector(onReload) {
            return currentGlb != nil || folderURL != nil
        }
        if menuItem.action == #selector(onImport) {
            return true
        }
        if menuItem.action == #selector(onOpenPartInfoFolder) {
            return true
        }
        return true
    }

    private func setLeftOpen(_ open: Bool, animated: Bool = true) {
        leftOpen = open
        saveUIState()
        refreshPanelButtons()
        animatePanel(
            open: open,
            sidebar: leftSidebar,
            split: leftSplit,
            width: leftWidth,
            target: open ? leftPanelWidth : 0,
            animated: animated
        )
    }

    private func setRightOpen(_ open: Bool, animated: Bool = true) {
        rightOpen = open
        saveUIState()
        refreshPanelButtons()
        animatePanel(
            open: open,
            sidebar: rightSidebar,
            split: rightSplit,
            width: rightWidth,
            target: open ? rightPanelWidth : 0,
            animated: animated
        )
    }

    private func animatePanel(
        open: Bool,
        sidebar: NSView,
        split: NSView,
        width: NSLayoutConstraint?,
        target: CGFloat,
        animated: Bool
    ) {
        if open {
            sidebar.isHidden = false
            split.isHidden = false
        }
        let apply = {
            width?.constant = target
            self.view.layoutSubtreeIfNeeded()
        }
        guard animated, view.window != nil else {
            apply()
            sidebar.isHidden = !open
            split.isHidden = !open
            return
        }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.22
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            context.allowsImplicitAnimation = true
            width?.animator().constant = target
            self.view.layoutSubtreeIfNeeded()
        }, completionHandler: { [weak self] in
            guard let self else { return }
            let stillClosed = (sidebar === self.leftSidebar) ? !self.leftOpen : !self.rightOpen
            if stillClosed {
                sidebar.isHidden = true
                split.isHidden = true
            }
        })
    }

    private func resizeLeftPanel(by dx: CGFloat) {
        guard leftOpen else { return }
        leftPanelWidth = clampPanelWidth(leftPanelWidth + dx, otherOpen: rightOpen, otherWidth: rightPanelWidth)
        leftWidth?.constant = leftPanelWidth
        view.layoutSubtreeIfNeeded()
        saveUIState()
    }

    private func resizeRightPanel(by dx: CGFloat) {
        guard rightOpen else { return }
        rightPanelWidth = clampPanelWidth(rightPanelWidth - dx, otherOpen: leftOpen, otherWidth: leftPanelWidth)
        rightWidth?.constant = rightPanelWidth
        view.layoutSubtreeIfNeeded()
        saveUIState()
    }

    private func clampPanelWidth(_ width: CGFloat, otherOpen: Bool, otherWidth: CGFloat) -> CGFloat {
        let other = otherOpen ? otherWidth : 0
        let available = max(panelMinWidth, view.bounds.width - other - minViewportWidth)
        return min(panelMaxWidth, available, max(panelMinWidth, width))
    }

    private func refreshPanelButtons() {
        leftPanelBtn.isPanelOpen = leftOpen
        rightPanelBtn.isPanelOpen = rightOpen
    }

    @objc private func onAnimChanged() {
        let idx = animPopup.indexOfSelectedItem
        guard idx >= 0 else { return }
        _ = glView.playAnimation(at: idx)
    }

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] event in
            guard let self else { return event }
            return self.handleMoveKey(event) ? nil : event
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
        }
        keyMonitor = nil
    }

    private func handleMoveKey(_ event: NSEvent) -> Bool {
        guard view.window?.isKeyWindow == true else { return false }
        if isEditingText { return false }
        guard let chars = event.charactersIgnoringModifiers?.lowercased(),
              ["w", "a", "s", "d"].contains(chars) else { return false }
        if event.modifierFlags.contains(.command) || event.modifierFlags.contains(.control) {
            return false
        }
        if event.type == .keyDown {
            if !event.isARepeat {
                heldMoveKeys.insert(chars)
                moveHint.setPressed(heldMoveKeys)
                startHold { [weak self] in self?.tickHeldMoveKeys() }
            }
            return true
        }
        if event.type == .keyUp {
            heldMoveKeys.remove(chars)
            moveHint.setPressed(heldMoveKeys)
            if heldMoveKeys.isEmpty { stopHold() }
            return true
        }
        return false
    }

    private var isEditingText: Bool {
        guard let responder = view.window?.firstResponder else { return false }
        if responder is NSTextView { return true }
        if let field = responder as? NSTextField, field.isEditable { return true }
        return false
    }

    private func tickHeldMoveKeys() {
        if heldMoveKeys.contains("w") { moveForward() }
        if heldMoveKeys.contains("s") { moveBack() }
        if heldMoveKeys.contains("a") {
            if dragControlsLight { glView.lightMoveX(-1) } else { glView.cameraPan(-1) }
        }
        if heldMoveKeys.contains("d") {
            if dragControlsLight { glView.lightMoveX(1) } else { glView.cameraPan(1) }
        }
    }

    private func moveForward() {
        if dragControlsLight { glView.lightDolly(1) } else { glView.cameraPanY(1) }
    }

    private func moveBack() {
        if dragControlsLight { glView.lightDolly(-1) } else { glView.cameraPanY(-1) }
    }

    @objc private func onExplode() {
        exploded.toggle()
        if exploded { glView.explode(explodeFactor) } else { glView.implode() }
        refreshButtonStates()
        saveUIState()
    }

    @objc private func onExplodeFactorChanged(_ sender: NSSlider) {
        explodeFactor = Float(sender.doubleValue)
        if exploded {
            glView.setExplodeFactor(explodeFactor)
        }
        saveUIState()
    }

    @objc private func onSun() {
        sunOn.toggle()
        glView.setDirLightEnabled(sunOn)
        refreshButtonStates()
        saveUIState()
    }

    @objc private func onSunIntensityChanged(_ sender: NSSlider) {
        sunIntensity = Float(sender.doubleValue)
        glView.setDirLightIntensity(sunIntensity)
        if !sunOn {
            sunOn = true
            glView.setDirLightEnabled(true)
            refreshButtonStates()
        }
        saveUIState()
    }

    @objc private func onTorch() {
        torchOn.toggle()
        glView.setSpotLightEnabled(torchOn)
        refreshButtonStates()
        saveUIState()
    }

    @objc private func onTorchIntensityChanged(_ sender: NSSlider) {
        torchIntensity = Float(sender.doubleValue)
        glView.setSpotLightIntensity(torchIntensity)
        if !torchOn {
            torchOn = true
            glView.setSpotLightEnabled(true)
            refreshButtonStates()
        }
        saveUIState()
    }

    @objc private func onLamp() {
        lampOn.toggle()
        glView.setPointLightEnabled(lampOn)
        refreshButtonStates()
        saveUIState()
    }

    @objc private func onLampIntensityChanged(_ sender: NSSlider) {
        lampIntensity = Float(sender.doubleValue)
        glView.setPointLightIntensity(lampIntensity)
        if !lampOn {
            lampOn = true
            glView.setPointLightEnabled(true)
            refreshButtonStates()
        }
        saveUIState()
    }

    @objc private func onControlLight() {
        dragControlsLight.toggle()
        glView.dragControlsLight = dragControlsLight
        refreshButtonStates()
        saveUIState()
    }

    @objc private func onAutoRotate() {
        autoRotateOn.toggle()
        glView.faceCameraEnabled = autoRotateOn
        refreshButtonStates()
        saveUIState()
    }

    @objc private func onPartIsolate() {
        if meshOnlyOn { return }
        partIsolateOn.toggle()
        glView.partIsolateEnabled = partIsolateOn
        refreshButtonStates()
        saveUIState()
    }

    @objc private func onMeshOnly() {
        guard selectedMeshId >= 0 else {
            hud.stringValue = "请先在右侧选择网格"
            return
        }
        meshOnlyOn.toggle()
        if meshOnlyOn {
            partIsolateOn = false
            glView.partIsolateEnabled = false
        }
        glView.meshOnlyEnabled = meshOnlyOn
        refreshButtonStates()
        saveUIState()
    }

    @objc private func onColor(_ sender: NSButton) {
        selectedColorIndex = sender.tag
        applySelectedLampColor()
        refreshButtonStates()
        saveUIState()
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        tableView === glbTable ? glbURLs.count : visiblePartIds.count
    }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        if tableView === glbTable { return 40 }
        guard let meshId = partMeshId(at: row) else { return 36 }
        let partId = (partRecords[meshId]?.partId ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return partId.isEmpty ? 36 : 52
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        if tableView === glbTable {
            let id = NSUserInterfaceItemIdentifier("glbRow")
            let cell = (tableView.makeView(withIdentifier: id, owner: self) as? GlbRowView) ?? GlbRowView()
            cell.identifier = id
            let glb = glbURLs[row]
            cell.nameLabel.stringValue = glbTitle(glb)
            cell.onImport = { [weak self] in
                self?.importPartJSON(for: glb)
            }
            return cell
        }
        guard let meshId = partMeshId(at: row) else { return nil }
        let id = NSUserInterfaceItemIdentifier("partRow")
        let cell = (tableView.makeView(withIdentifier: id, owner: self) as? PartRowView) ?? PartRowView()
        cell.identifier = id
        cell.idLabel.stringValue = "\(meshId)"
        let record = partRecords[meshId] ?? PartRecord()
        let info = record.info.replacingOccurrences(of: "\n", with: " ")
        let partId = record.partId.trimmingCharacters(in: .whitespacesAndNewlines)
        cell.configure(info: info.isEmpty ? "—" : info, partId: partId)
        cell.onEdit = { [weak self] in
            self?.beginEditPart(meshId: meshId)
        }
        cell.applySelection(meshId == selectedMeshId)
        return cell
    }

    func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool {
        true
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        guard let table = notification.object as? NSTableView else { return }
        let row = table.selectedRow
        guard row >= 0 else { return }
        if table === glbTable {
            guard !suppressGlbLoad, row < glbURLs.count else { return }
            loadGlb(glbURLs[row])
        } else if table === partTable {
            guard !suppressPartEdit, let meshId = partMeshId(at: row) else { return }
            highlightPart(meshId: meshId)
        }
    }

    func controlTextDidChange(_ obj: Notification) {
        guard let field = obj.object as? NSSearchField, field === partSearch else { return }
        partQuery = field.stringValue
        let query = partQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty {
            reloadPartList()
            return
        }
        let matches = meshNames.indices.filter { partMatchesQuery($0) }
        if let first = matches.first {
            highlightPart(meshId: first)
        } else {
            selectedMeshId = -1
            glView.clearSelection()
            commitEditingIfNeeded()
            partOverlay.hideOverlay()
            reloadPartList()
        }
    }

    private func partMeshId(at row: Int) -> Int? {
        guard visiblePartIds.indices.contains(row) else { return nil }
        return visiblePartIds[row]
    }

    private func partMatchesQuery(_ meshId: Int) -> Bool {
        let query = partQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty { return true }
        if "\(meshId)".contains(query) { return true }
        let record = partRecords[meshId] ?? PartRecord()
        if record.partId.localizedStandardContains(query) { return true }
        let info = record.info.replacingOccurrences(of: "\n", with: " ")
        if info.localizedStandardContains(query) { return true }
        if meshNames.indices.contains(meshId), meshNames[meshId].localizedStandardContains(query) {
            return true
        }
        return false
    }

    private func reloadPartList() {
        visiblePartIds = meshNames.indices.filter { partMatchesQuery($0) }
        let query = partQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        partEmptyLabel.isHidden = query.isEmpty || !visiblePartIds.isEmpty || meshNames.isEmpty
        partTable.reloadData()
        suppressPartEdit = true
        if let row = visiblePartIds.firstIndex(of: selectedMeshId) {
            partTable.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
            partTable.scrollRowToVisible(row)
        } else {
            partTable.deselectAll(nil)
        }
        suppressPartEdit = false
    }

    private func applySelectedLampColor() {
        let c = lampColors[selectedColorIndex]
        glView.setPointLightColorR(c.1, g: c.2, b: c.3)
    }

    private func applyLightState() {
        glView.setDirLightEnabled(sunOn)
        glView.setDirLightIntensity(sunIntensity)
        glView.setSpotLightEnabled(torchOn)
        glView.setSpotLightIntensity(torchIntensity)
        glView.setPointLightEnabled(lampOn)
        glView.setPointLightIntensity(lampIntensity)
        sunSlider.doubleValue = Double(sunIntensity)
        torchSlider.doubleValue = Double(torchIntensity)
        lampSlider.doubleValue = Double(lampIntensity)
    }

    private func applyPanelVisibility() {
        leftSidebar.isHidden = !leftOpen
        leftSplit.isHidden = !leftOpen
        rightSidebar.isHidden = !rightOpen
        rightSplit.isHidden = !rightOpen
    }

    private func restoreUIState() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: "MacPro.leftPanelWidth") != nil {
            leftPanelWidth = CGFloat(defaults.double(forKey: "MacPro.leftPanelWidth"))
        }
        if defaults.object(forKey: "MacPro.rightPanelWidth") != nil {
            rightPanelWidth = CGFloat(defaults.double(forKey: "MacPro.rightPanelWidth"))
        }
        if defaults.object(forKey: "MacPro.leftOpen") != nil {
            leftOpen = defaults.bool(forKey: "MacPro.leftOpen")
        }
        if defaults.object(forKey: "MacPro.rightOpen") != nil {
            rightOpen = defaults.bool(forKey: "MacPro.rightOpen")
        }
        if defaults.object(forKey: "MacPro.sunOn") != nil {
            sunOn = defaults.bool(forKey: "MacPro.sunOn")
        }
        if defaults.object(forKey: "MacPro.torchOn") != nil {
            torchOn = defaults.bool(forKey: "MacPro.torchOn")
        }
        if defaults.object(forKey: "MacPro.lampOn") != nil {
            lampOn = defaults.bool(forKey: "MacPro.lampOn")
        }
        if defaults.object(forKey: "MacPro.sunIntensity") != nil {
            sunIntensity = defaults.float(forKey: "MacPro.sunIntensity")
        }
        if defaults.object(forKey: "MacPro.torchIntensity") != nil {
            torchIntensity = defaults.float(forKey: "MacPro.torchIntensity")
        }
        if defaults.object(forKey: "MacPro.lampIntensity") != nil {
            lampIntensity = defaults.float(forKey: "MacPro.lampIntensity")
        }
        if defaults.object(forKey: "MacPro.lampColor") != nil {
            let index = defaults.integer(forKey: "MacPro.lampColor")
            if lampColors.indices.contains(index) {
                selectedColorIndex = index
            }
        }
        if defaults.object(forKey: "MacPro.showMoveHint") != nil {
            showMoveHint = defaults.bool(forKey: "MacPro.showMoveHint")
        }
        if defaults.object(forKey: "MacPro.dragControlsLight") != nil {
            dragControlsLight = defaults.bool(forKey: "MacPro.dragControlsLight")
        }
        if defaults.object(forKey: "MacPro.explodeFactor") != nil {
            explodeFactor = min(3, max(0, defaults.float(forKey: "MacPro.explodeFactor")))
        }
        if defaults.object(forKey: "MacPro.selectRotateOn") != nil {
            autoRotateOn = defaults.bool(forKey: "MacPro.selectRotateOn")
        }
        if defaults.object(forKey: "MacPro.partIsolateOn") != nil {
            partIsolateOn = defaults.bool(forKey: "MacPro.partIsolateOn")
        }
        if defaults.object(forKey: "MacPro.meshOnlyOn") != nil {
            meshOnlyOn = defaults.bool(forKey: "MacPro.meshOnlyOn")
        }
        if defaults.object(forKey: "MacPro.hoverSelectOn") != nil {
            hoverSelectOn = defaults.bool(forKey: "MacPro.hoverSelectOn")
        }
        leftPanelWidth = min(panelMaxWidth, max(panelMinWidth, leftPanelWidth))
        rightPanelWidth = min(panelMaxWidth, max(panelMinWidth, rightPanelWidth))
    }

    private func saveUIState() {
        let defaults = UserDefaults.standard
        defaults.set(Double(leftPanelWidth), forKey: "MacPro.leftPanelWidth")
        defaults.set(Double(rightPanelWidth), forKey: "MacPro.rightPanelWidth")
        defaults.set(leftOpen, forKey: "MacPro.leftOpen")
        defaults.set(rightOpen, forKey: "MacPro.rightOpen")
        defaults.set(sunOn, forKey: "MacPro.sunOn")
        defaults.set(torchOn, forKey: "MacPro.torchOn")
        defaults.set(lampOn, forKey: "MacPro.lampOn")
        defaults.set(sunIntensity, forKey: "MacPro.sunIntensity")
        defaults.set(torchIntensity, forKey: "MacPro.torchIntensity")
        defaults.set(lampIntensity, forKey: "MacPro.lampIntensity")
        defaults.set(selectedColorIndex, forKey: "MacPro.lampColor")
        defaults.set(showMoveHint, forKey: "MacPro.showMoveHint")
        defaults.set(dragControlsLight, forKey: "MacPro.dragControlsLight")
        defaults.set(explodeFactor, forKey: "MacPro.explodeFactor")
        defaults.set(autoRotateOn, forKey: "MacPro.selectRotateOn")
        defaults.set(partIsolateOn, forKey: "MacPro.partIsolateOn")
        defaults.set(meshOnlyOn, forKey: "MacPro.meshOnlyOn")
        defaults.set(hoverSelectOn, forKey: "MacPro.hoverSelectOn")
    }

    private func refreshButtonStates() {
        if let sun = chip(id: "sun") {
            sun.isActive = sunOn
            sun.activeTitleColor = .white
        }
        if let torch = chip(id: "torch") {
            torch.isActive = torchOn
            torch.activeTitleColor = .white
        }
        if let lamp = chip(id: "lamp") {
            lamp.isActive = lampOn
            lamp.activeTitleColor = .white
        }
        explodeSlider.alphaValue = exploded ? 1 : 0.4
        sunSlider.alphaValue = sunOn ? 1 : 0.4
        torchSlider.alphaValue = torchOn ? 1 : 0.4
        lampSlider.alphaValue = lampOn ? 1 : 0.4
        if let explode = chip(id: "explode") {
            explode.setChipTitle(exploded ? "复位" : "爆炸")
            explode.isActive = exploded
            explode.activeTitleColor = exploded ? NSColor.systemYellow : .white
        }
        if let control = chip(id: "control") {
            control.isActive = dragControlsLight
            control.activeTitleColor = .white
        }
        if let autoRotate = chip(id: "autoRotate") {
            autoRotate.isActive = autoRotateOn
            autoRotate.activeTitleColor = .white
        }
        if let isolate = chip(id: "partIsolate") {
            isolate.isActive = partIsolateOn
            isolate.activeTitleColor = .white
        }
        if let meshOnly = chip(id: "meshOnly") {
            meshOnly.isActive = meshOnlyOn
            meshOnly.activeTitleColor = .white
        }
        for (i, chip) in colorChips.enumerated() {
            let selected = i == selectedColorIndex
            chip.layer?.borderWidth = selected ? 2 : 1
            chip.layer?.borderColor = NSColor.white.withAlphaComponent(selected ? 0.95 : 0.22).cgColor
            chip.alphaValue = lampOn ? 1 : 0.35
        }
    }

    private func startHold(_ tick: @escaping () -> Void) {
        holdTick = tick
        tick()
        holdTimer?.invalidate()
        holdTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            self?.holdTick?()
        }
        if let holdTimer {
            RunLoop.main.add(holdTimer, forMode: .common)
        }
    }

    private func stopHold() {
        holdTimer?.invalidate()
        holdTimer = nil
        holdTick = nil
    }

    // MARK: - MCP scene access

    /// Snapshot exposed to the local MCP service. Geometry buffers are not
    /// included yet; the C++ viewer currently exposes mesh names only.
    func mcpSceneSnapshot() -> [[String: Any]] {
        meshNames.enumerated().map { index, sourceName in
            let record = partRecords[index] ?? PartRecord()
            return [
                "mesh_id": index,
                "source_name": sourceName,
                "name": record.info.isEmpty ? sourceName : record.info,
                "part_id": record.partId,
            ]
        }
    }

    func mcpRenameMesh(meshID: Int, name: String) -> Result<String, Error> {
        guard meshNames.indices.contains(meshID) else {
            return .failure(NSError(domain: "MacProMCP", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unknown mesh_id \(meshID)"]))
        }
        var record = partRecords[meshID] ?? PartRecord()
        record.info = name
        partRecords[meshID] = record
        if let currentGlb { saveInfos(for: currentGlb) }
        reloadPartList()
        return .success("网格 \(meshID) 已命名为 \(name)")
    }

    func mcpSelectMesh(meshID: Int) -> Result<String, Error> {
        guard meshNames.indices.contains(meshID) else {
            return .failure(NSError(domain: "MacProMCP", code: 2, userInfo: [NSLocalizedDescriptionKey: "Unknown mesh_id \(meshID)"]))
        }
        highlightPart(meshId: meshID)
        return .success("已选中网格 \(meshID)")
    }

    func mcpModels() -> [[String: Any]] {
        glbURLs.map { url in
            ["model_id": url.path, "name": url.lastPathComponent, "path": url.path,
             "mesh_count": url == currentGlb ? meshNames.count : 0, "is_current": url == currentGlb]
        }
    }

    func mcpCurrentModel() -> [String: Any] {
        ["model_id": currentGlb?.path ?? "", "name": currentGlb?.lastPathComponent ?? "",
         "path": currentGlb?.path ?? "", "mesh_count": meshNames.count,
         "selected_mesh_id": selectedMeshId, "meshes": mcpSceneSnapshot()]
    }

    func mcpMeshGeometry(meshID: Int, detail: String, maxVertices: Int) -> Result<String, Error> {
        guard meshNames.indices.contains(meshID), let json = glView.meshGeometryJSON(meshID, detail: detail, maxVertices: maxVertices) else {
            return .failure(NSError(domain: "MacProMCP", code: 10, userInfo: [NSLocalizedDescriptionKey: "Unknown mesh_id \(meshID)"]))
        }
        return .success(json)
    }

    func mcpPreview(meshID: Int?) -> Result<String, Error> {
        if let meshID {
            guard meshNames.indices.contains(meshID) else { return .failure(NSError(domain: "MacProMCP", code: 11, userInfo: [NSLocalizedDescriptionKey: "Unknown mesh_id \(meshID)"])) }
            highlightPart(meshId: meshID)
            meshOnlyOn = true
            partIsolateOn = false
            glView.partIsolateEnabled = false
            glView.meshOnlyEnabled = true
        }
        guard let image = glView.previewPNGBase64() else { return .failure(NSError(domain: "MacProMCP", code: 12, userInfo: [NSLocalizedDescriptionKey: "Unable to capture preview"])) }
        return .success("data:image/png;base64,\(image)")
    }

    func mcpRotate(dx: Float, dy: Float) -> Result<String, Error> {
        glView.orbit(dx, dy: dy); glView.orbitEnd(); return .success("视角已旋转")
    }

    func mcpZoom(amount: Float) -> Result<String, Error> { glView.dolly(amount); return .success("视角已缩放") }

    func mcpPan(x: Float, y: Float) -> Result<String, Error> {
        glView.cameraPan(x); glView.cameraPanY(y); return .success("视角已平移")
    }

    func mcpResetView() -> Result<String, Error> {
        guard let currentGlb else { return .failure(NSError(domain: "MacProMCP", code: 13, userInfo: [NSLocalizedDescriptionKey: "No current model"])) }
        loadGlb(currentGlb, force: true); return .success("视角已恢复")
    }

    func mcpIsolate(meshID: Int) -> Result<String, Error> {
        guard meshNames.indices.contains(meshID) else { return .failure(NSError(domain: "MacProMCP", code: 14, userInfo: [NSLocalizedDescriptionKey: "Unknown mesh_id \(meshID)"])) }
        highlightPart(meshId: meshID); meshOnlyOn = true; partIsolateOn = false
        glView.partIsolateEnabled = false; glView.meshOnlyEnabled = true; refreshButtonStates()
        return .success("已独立显示网格 \(meshID)")
    }

    func mcpShowAll() -> Result<String, Error> {
        meshOnlyOn = false; glView.meshOnlyEnabled = false; refreshButtonStates()
        return .success("已恢复显示全部网格")
    }

    func mcpFillAnnotation(meshID: Int, partID: String, name: String) -> Result<String, Error> {
        guard meshNames.indices.contains(meshID) else { return .failure(NSError(domain: "MacProMCP", code: 15, userInfo: [NSLocalizedDescriptionKey: "Unknown mesh_id \(meshID)"])) }
        partRecords[meshID] = PartRecord(partId: partID, info: name)
        highlightPart(meshId: meshID)
        return .success("已填写网格 \(meshID) 的配件 ID 和名称")
    }

    func mcpSaveAnnotation(meshID: Int) -> Result<String, Error> {
        guard meshNames.indices.contains(meshID), let currentGlb else { return .failure(NSError(domain: "MacProMCP", code: 16, userInfo: [NSLocalizedDescriptionKey: "No current mesh/model"])) }
        saveInfos(for: currentGlb); return .success("网格 \(meshID) 的配件标注已保存")
    }
}
