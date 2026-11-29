//
//  CustomTextEditor.swift
//  MySimpleJournal
//
//  Created by Masahiro Yamashita on 2026/11/29.
//

import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// MARK: - Main CustomTextEditor
struct CustomTextEditor: View {
    @Binding var text: String
    @Binding var selectedRange: NSRange
    var onTextChange: ((String) -> Void)?
    var onSelectionChange: ((NSRange) -> Void)?

    var body: some View {
        #if canImport(UIKit)
        UIKitTextView(
            text: $text,
            selectedRange: $selectedRange,
            onTextChange: onTextChange,
            onSelectionChange: onSelectionChange
        )
        #elseif canImport(AppKit)
        AppKitTextView(
            text: $text,
            selectedRange: $selectedRange,
            onTextChange: onTextChange,
            onSelectionChange: onSelectionChange
        )
        #endif
    }
}

// MARK: - macOS (AppKit) Implementation
// MARK: - macOS (AppKit) Implementation
#if canImport(AppKit) && !targetEnvironment(macCatalyst)
struct AppKitTextView: NSViewRepresentable {
    @Binding var text: String
    @Binding var selectedRange: NSRange
    var font: NSFont = .systemFont(ofSize: NSFont.systemFontSize)
    var onTextChange: ((String) -> Void)?
    var onSelectionChange: ((NSRange) -> Void)?

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder

        let textView = FocusableNSTextView()
        textView.delegate = context.coordinator
        textView.font = font
        textView.textColor = .labelColor
        textView.insertionPointColor = .labelColor
        textView.isRichText = false
        textView.isSelectable = true
        textView.isEditable = true
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false

        // 縦スクロール・横幅自動折り返しの必須設定
        textView.minSize = NSSize(width: 0, height: 220)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.containerSize = NSSize(width: scrollView.contentSize.width, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true

        textView.string = text
        textView.setSelectedRange(safeRange(selectedRange, for: text))

        scrollView.documentView = textView
        return scrollView
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = nsView.documentView as? NSTextView else { return }

        // 日本語IME変換中（hasMarkedText）やユーザー入力中は絶対に上書きしない
        guard !context.coordinator.isUpdatingFromUser,
              !textView.hasMarkedText() else { return }

        if textView.string != text {
            textView.string = text
        }

        let targetRange = safeRange(selectedRange, for: textView.string)
        if textView.selectedRange() != targetRange {
            textView.setSelectedRange(targetRange)
            textView.scrollRangeToVisible(targetRange)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    private func safeRange(_ range: NSRange, for string: String) -> NSRange {
        let maxLength = (string as NSString).length
        guard range.location != NSNotFound else {
            return NSRange(location: maxLength, length: 0)
        }
        let safeLocation = min(max(0, range.location), maxLength)
        let safeLength = min(max(0, range.length), maxLength - safeLocation)
        return NSRange(location: safeLocation, length: safeLength)
    }

    class Coordinator: NSObject, NSTextViewDelegate {
        var parent: AppKitTextView
        var isUpdatingFromUser = false

        init(_ parent: AppKitTextView) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            // 日本語変換中の未確定文字はSwiftUIの@Bindingへ流さない
            if textView.hasMarkedText() { return }

            isUpdatingFromUser = true
            let currentText = textView.string
            let currentRange = textView.selectedRange()

            parent.text = currentText
            parent.selectedRange = currentRange
            parent.onTextChange?(currentText)

            DispatchQueue.main.async {
                self.isUpdatingFromUser = false
            }
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            if textView.hasMarkedText() { return }

            let currentRange = textView.selectedRange()
            guard parent.selectedRange != currentRange else { return }

            DispatchQueue.main.async {
                self.parent.selectedRange = currentRange
                self.parent.onSelectionChange?(currentRange)
            }
        }
    }
}

/// クリック時に確実にウィンドウのFirstResponder（入力フォーカス）を取得するNSTextViewサブクラス
final class FocusableNSTextView: NSTextView {
    override var acceptsFirstResponder: Bool { true }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        super.mouseDown(with: event)
    }
}
#endif

// MARK: - iOS / iPadOS (UIKit) Implementation
#if canImport(UIKit)
struct UIKitTextView: UIViewRepresentable {
    @Binding var text: String
    @Binding var selectedRange: NSRange
    var font: UIFont = .preferredFont(forTextStyle: .body)
    var onTextChange: ((String) -> Void)?
    var onSelectionChange: ((NSRange) -> Void)?

    func makeUIView(context: Context) -> UITextView {
        let textView = UITextView()
        textView.delegate = context.coordinator
        textView.font = font
        textView.autocapitalizationType = .none
        textView.autocorrectionType = .no
        textView.smartQuotesType = .no
        textView.smartDashesType = .no
        textView.isSelectable = true
        textView.isUserInteractionEnabled = true
        textView.backgroundColor = .clear
        textView.text = text
        textView.selectedRange = safeRange(selectedRange, for: text)
        return textView
    }

    func updateUIView(_ uiView: UITextView, context: Context) {
        context.coordinator.parent = self

        // ユーザー入力中や日本語IME変換中は上書きしない
        guard !context.coordinator.isUpdatingFromUser,
              uiView.markedTextRange == nil else { return }

        if uiView.text != text {
            uiView.text = text
        }

        let targetRange = safeRange(selectedRange, for: uiView.text ?? "")
        if uiView.selectedRange != targetRange {
            uiView.selectedRange = targetRange
            uiView.scrollRangeToVisible(targetRange)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    /// UTF-16ベースの安全なNSRangeを返す
    private func safeRange(_ range: NSRange, for string: String) -> NSRange {
        let maxLength = (string as NSString).length
        guard range.location != NSNotFound else {
            return NSRange(location: maxLength, length: 0)
        }
        let safeLocation = min(max(0, range.location), maxLength)
        let safeLength = min(max(0, range.length), maxLength - safeLocation)
        return NSRange(location: safeLocation, length: safeLength)
    }

    class Coordinator: NSObject, UITextViewDelegate {
        var parent: UIKitTextView
        var isUpdatingFromUser = false

        init(_ parent: UIKitTextView) {
            self.parent = parent
        }

        func textViewDidChange(_ textView: UITextView) {
            isUpdatingFromUser = true
            let currentText = textView.text ?? ""
            let currentRange = textView.selectedRange

            parent.text = currentText
            parent.selectedRange = currentRange
            parent.onTextChange?(currentText)

            DispatchQueue.main.async {
                self.isUpdatingFromUser = false
            }
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            let currentRange = textView.selectedRange
            guard parent.selectedRange != currentRange else { return }

            DispatchQueue.main.async {
                self.parent.selectedRange = currentRange
                self.parent.onSelectionChange?(currentRange)
            }
        }
    }
}
#endif

