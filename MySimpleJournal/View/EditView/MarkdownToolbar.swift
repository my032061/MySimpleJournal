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
    @ObservedObject var speechManager: SpeechRecognizerManager

    @State private var dictationStartRange: NSRange?
    @State private var lastInsertedLength: Int = 0

    private let formats: [MarkdownFormat] = [
        .heading1, .heading2, .heading3,
        .bold, .italic,
        .inlineCode, .codeBlock,
        .bulletList, .numberedList, .quote,
        .link
    ]

    var body: some View {
        VStack(spacing: 0) {
            // 録音中は認識中のテキストをリアルタイム表示（動作確認用にも便利）
            if speechManager.isRecording {
                HStack(spacing: 6) {
                    Image(systemName: "waveform")
                        .foregroundStyle(.red)
                    Text(speechManager.recognizedPreview.isEmpty ? "Listening... Please go ahead and speak." : speechManager.recognizedPreview) //聞き取り中... 話しかけてください
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color.red.opacity(0.08))
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    // 音声入力ボタン
                    Button {
                        if !speechManager.isRecording {
                            dictationStartRange = selectedRange
                            lastInsertedLength = 0
                        }
                        speechManager.toggleRecording { recognizedText in
                            applyRecognizedText(recognizedText)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: speechManager.isRecording ? "stop.circle.fill" : "mic.fill")
                                .font(.system(size: 13, weight: .semibold))
                            if speechManager.isRecording {
                                Text("Stop")
                                    .font(.caption.bold())
                            }
                        }
                        .foregroundStyle(speechManager.isRecording ? .white : .accentColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(speechManager.isRecording ? Color.red : Color.accentColor.opacity(0.12))
                        )
                    }
                    .buttonStyle(.plain)
                    .help(speechManager.isRecording ? "Stop voice input" : "Start voice input") //

                    Divider()
                        .frame(height: 18)

                    ForEach(formats, id: \.self) { format in
                        Button {
                            if speechManager.isRecording {
                                speechManager.stopRecording()
                            }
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
                        .help(format.title)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
            }
        }
        .alert("Voice input error", isPresented: Binding(
            get: { speechManager.errorMessage != nil },
            set: { if !$0 { speechManager.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(speechManager.errorMessage ?? "")
        }
    }

    private func applyRecognizedText(_ recognizedText: String) {
        let nsText = text as NSString
        let baseRange = dictationStartRange ?? selectedRange
        let safeLoc = min(max(0, baseRange.location), nsText.length)
        let replaceLen = min(lastInsertedLength == 0 ? baseRange.length : lastInsertedLength, nsText.length - safeLoc)

        let targetRange = NSRange(location: safeLoc, length: replaceLen)
        text = nsText.replacingCharacters(in: targetRange, with: recognizedText)

        let newLength = (recognizedText as NSString).length
        lastInsertedLength = newLength
        selectedRange = NSRange(location: safeLoc + newLength, length: 0)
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

