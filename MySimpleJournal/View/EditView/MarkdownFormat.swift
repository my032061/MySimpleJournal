//
//  MarkdownFormat.swift
//  MySimpleJournal
//
//  Created by Masahiro Yamashita on 2026/11/29.
//


import Foundation

enum MarkdownFormat: CaseIterable {
    case heading1
    case heading2
    case heading3
    case bold
    case italic
    case inlineCode
    case codeBlock
    case bulletList
    case numberedList
    case quote
    case link

    var title: String {
        switch self {
        case .heading1: return "H1"
        case .heading2: return "H2"
        case .heading3: return "H3"
        case .bold: return "bold" //"太字"
        case .italic: return "italic" //斜体"
        case .inlineCode: return "code"//"コード"
        case .codeBlock: return "code block"//"コードブロック"
        case .bulletList: return "list"//"箇条書き"
        case .numberedList: return "numbered list"//番号付きリスト"
        case .quote: return "quote"//"引用"
        case .link: return "link" //リンク"
        }
    }

    var systemImage: String {
        switch self {
        case .heading1, .heading2, .heading3: return "number"
        case .bold: return "bold"
        case .italic: return "italic"
        case .inlineCode: return "chevron.left.forwardslash.chevron.right"
        case .codeBlock: return "curlybraces"
        case .bulletList: return "list.bullet"
        case .numberedList: return "list.number"
        case .quote: return "text.quote"
        case .link: return "link"
        }
    }
}

struct MarkdownFormatter {
    /// 現在のテキストと選択範囲を受け取り、書式適用後の「新しいテキスト」と「新しいカーソル範囲」を返す
    static func apply(_ format: MarkdownFormat, to text: String, selectedRange: NSRange) -> (String, NSRange) {
        let nsText = text as NSString
        let safeLoc = min(max(0, selectedRange.location), nsText.length)
        let safeLen = min(max(0, selectedRange.length), nsText.length - safeLoc)
        let range = NSRange(location: safeLoc, length: safeLen)

        switch format {
        case .bold:
            return toggleWrap(nsText: nsText, range: range, prefix: "**", suffix: "**", placeholder: "bold text")
        case .italic:
            return toggleWrap(nsText: nsText, range: range, prefix: "*", suffix: "*", placeholder: "italic text")
        case .inlineCode:
            return toggleWrap(nsText: nsText, range: range, prefix: "`", suffix: "`", placeholder: "code")
        case .codeBlock:
            return toggleWrap(nsText: nsText, range: range, prefix: "```\n", suffix: "\n```", placeholder: "Enter the code here") //コードをここに入力
        case .link:
            let selected = nsText.substring(with: range)
            if selected.isEmpty {
                let insertion = "[link text](https://)"
                let newText = nsText.replacingCharacters(in: range, with: insertion)
                // 「リンクテキスト」部分を選択状態にする
                let newRange = NSRange(location: range.location + 1, length: ("link text" as NSString).length)
                return (newText, newRange)
            } else {
                let insertion = "[\(selected)](https://)"
                let newText = nsText.replacingCharacters(in: range, with: insertion)
                // URL部分（https://）を選択状態にしてすぐ貼り付けられるようにする
                let urlStart = range.location + (selected as NSString).length + 3
                let newRange = NSRange(location: urlStart, length: ("https://" as NSString).length)
                return (newText, newRange)
            }
        case .heading1:
            return toggleLinePrefix(nsText: nsText, range: range, prefix: "# ")
        case .heading2:
            return toggleLinePrefix(nsText: nsText, range: range, prefix: "## ")
        case .heading3:
            return toggleLinePrefix(nsText: nsText, range: range, prefix: "### ")
        case .bulletList:
            return toggleLinePrefix(nsText: nsText, range: range, prefix: "- ")
        case .numberedList:
            return toggleLinePrefix(nsText: nsText, range: range, prefix: "1. ")
        case .quote:
            return toggleLinePrefix(nsText: nsText, range: range, prefix: "> ")
        }
    }

    /// 前後を囲む書式（すでに囲まれていれば解除するトグル動作）
    private static func toggleWrap(
        nsText: NSString,
        range: NSRange,
        prefix: String,
        suffix: String,
        placeholder: String
    ) -> (String, NSRange) {
        let prefixLen = (prefix as NSString).length
        let suffixLen = (suffix as NSString).length
        let selected = nsText.substring(with: range)

        // 1. 選択文字列自体がすでに prefix と suffix で囲まれている場合は解除
        if selected.hasPrefix(prefix), selected.hasSuffix(suffix), (selected as NSString).length >= prefixLen + suffixLen {
            let innerRange = NSRange(location: prefixLen, length: (selected as NSString).length - prefixLen - suffixLen)
            let unwrapped = (selected as NSString).substring(with: innerRange)
            let newText = nsText.replacingCharacters(in: range, with: unwrapped)
            return (newText, NSRange(location: range.location, length: (unwrapped as NSString).length))
        }

        // 2. 選択範囲のすぐ外側に prefix と suffix がある場合は解除
        if range.location >= prefixLen,
           range.location + range.length + suffixLen <= nsText.length {
            let before = nsText.substring(with: NSRange(location: range.location - prefixLen, length: prefixLen))
            let after = nsText.substring(with: NSRange(location: range.location + range.length, length: suffixLen))
            if before == prefix && after == suffix {
                let outerRange = NSRange(location: range.location - prefixLen, length: range.length + prefixLen + suffixLen)
                let newText = nsText.replacingCharacters(in: outerRange, with: selected)
                return (newText, NSRange(location: range.location - prefixLen, length: range.length))
            }
        }

        // 3. 新規に囲む（未選択ならプレースホルダーを挿入して選択状態にする）
        let targetText = selected.isEmpty ? placeholder : selected
        let wrapped = "\(prefix)\(targetText)\(suffix)"
        let newText = nsText.replacingCharacters(in: range, with: wrapped)
        let newRange = NSRange(location: range.location + prefixLen, length: (targetText as NSString).length)
        return (newText, newRange)
    }

    /// 行頭に挿入・解除する書式（複数行選択にも対応）
    private static func toggleLinePrefix(nsText: NSString, range: NSRange, prefix: String) -> (String, NSRange) {
        let lineRange = nsText.lineRange(for: range)
        let linesBlock = nsText.substring(with: lineRange)
        let prefixLen = (prefix as NSString).length

        // 末尾の改行を保持したまま各行を処理
        let hasTrailingNewline = linesBlock.hasSuffix("\n")
        var lines = linesBlock.components(separatedBy: "\n")
        if hasTrailingNewline {
            lines.removeLast()
        }

        // すべての非空行がすでに同じ prefix を持つ場合は解除、そうでなければ付与
        let nonEmptyLines = lines.filter { !$0.isEmpty }
        let shouldRemove = !nonEmptyLines.isEmpty && nonEmptyLines.allSatisfy { $0.hasPrefix(prefix) }

        let updatedLines = lines.map { line -> String in
            if shouldRemove {
                return line.hasPrefix(prefix) ? String(line.dropFirst(prefix.count)) : line
            } else {
                // 他の見出し記号（# や ##）がすでについている場合は置き換え
                let stripped = line.replacingOccurrences(of: "^#{1,6}\\s+", with: "", options: .regularExpression)
                return prefix + stripped
            }
        }

        var resultBlock = updatedLines.joined(separator: "\n")
        if hasTrailingNewline {
            resultBlock += "\n"
        }

        let newText = nsText.replacingCharacters(in: lineRange, with: resultBlock)
        let resultLen = (resultBlock as NSString).length

        // 1行だけの操作ならカーソル位置を自然にシフト
        if lines.count == 1 {
            let delta = shouldRemove ? -prefixLen : prefixLen
            let newLoc = max(lineRange.location, range.location + delta)
            return (newText, NSRange(location: newLoc, length: range.length))
        } else {
            return (newText, NSRange(location: lineRange.location, length: resultLen))
        }
    }
}
