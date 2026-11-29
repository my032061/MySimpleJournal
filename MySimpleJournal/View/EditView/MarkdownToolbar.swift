//
//  MarkdownToolbar.swift
//  MySimpleJournal
//
//  Created by Masahiro Yamashita on 2026/11/29.
//


import SwiftUI

struct MarkdownToolbar: View {
    @Binding var text: String
    @Binding var selectedRange: NSRange

    private let formats: [MarkdownFormat] = [
        .heading1, .heading2, .heading3,
        .bold, .italic,
        .inlineCode, .codeBlock,
        .bulletList, .numberedList, .quote,
        .link
    ]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(formats, id: \.self) { format in
                    Button {
                        let (updatedText, updatedRange) = MarkdownFormatter.apply(
                            format,
                            to: text,
                            selectedRange: selectedRange
                        )
                        text = updatedText
                        selectedRange = updatedRange
                    } label: {
                        toolbarLabel(for: format)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(Color.primary.opacity(0.06))
                            )
                    }
                    .buttonStyle(.plain)
                    .help(format.title) // macOSでホバー時にツールチップ表示
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
    }

    @ViewBuilder
    private func toolbarLabel(for format: MarkdownFormat) -> some View {
        switch format {
        case .heading1, .heading2, .heading3:
            Text(format.title)
                .font(.caption.bold())
        default:
            Image(systemName: format.systemImage)
                .font(.system(size: 13, weight: .medium))
        }
    }
}