//
//  SpeechRecognizerManager.swift
//  MySimpleJournal
//
//  Created by Masahiro Yamashita on 2026/12/04.
//

import Foundation
import Combine
import Speech
import AVFoundation

@MainActor
final class SpeechRecognizerManager: ObservableObject {
    @Published var isRecording = false
    @Published var recognizedPreview = ""
    @Published var errorMessage: String?

    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "ja-JP"))
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let audioEngine = AVAudioEngine()
    private var isStoppingManually = false

    func toggleRecording(onResult: @escaping (String) -> Void) {
        if isRecording {
            stopRecording()
        } else {
            Task {
                await startRecording(onResult: onResult)
            }
        }
    }

    func startRecording(onResult: @escaping (String) -> Void) async {
        errorMessage = nil
        recognizedPreview = ""

        // 1. 音声認識の権限確認
        let authStatus = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
        guard authStatus == .authorized else {
            errorMessage = "Speech recognition permission has not been granted (status: \(authStatus.rawValue))."//"音声認識の権限が許可されていません（ステータス: \(authStatus.rawValue)）。"
            return
        }

        // 2. マイクの権限確認
        #if os(iOS)
        let micGranted = await AVAudioApplication.requestRecordPermission()
        #else
        let micGranted = await AVCaptureDevice.requestAccess(for: .audio)
        #endif
        guard micGranted else {
            errorMessage = "Microphone access is not permitted. Please check your system settings."//"マイクの使用が許可されていません。システム設定を確認してください。"
            return
        }

        guard let speechRecognizer, speechRecognizer.isAvailable else {
            errorMessage = "The voice recognition service is currently unavailable."//"現在、音声認識サービスを利用できません。"
            return
        }

        stopRecording()
        audioEngine.reset()
        isStoppingManually = false

        do {
            #if os(iOS)
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .duckOthers])
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)
            #endif

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            self.recognitionRequest = request

            let inputNode = audioEngine.inputNode
            let recordingFormat = inputNode.outputFormat(forBus: 0)

            guard recordingFormat.sampleRate > 0, recordingFormat.channelCount > 0 else {
                errorMessage = "No valid microphone input device found."//"有効なマイク入力デバイスが見つかりません。"
                return
            }

            inputNode.removeTap(onBus: 0)
            if #available(macOS 27.0, iOS 27.0, *) {
                try inputNode.installAudioTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
                    let pcmBuffer = AVAudioPCMBuffer(copying: buffer)
                    request.append(pcmBuffer)
                }
            } else {
                inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
                    request.append(buffer)
                }
            }

            audioEngine.prepare()
            try audioEngine.start()
            isRecording = true

            recognitionTask = speechRecognizer.recognitionTask(with: request) { [weak self] result, error in
                Task { @MainActor in
                    guard let self else { return }

                    // 手動停止後の最終コールバック（空文字になることがある）は無視する
                    guard !self.isStoppingManually else { return }

                    if let result {
                        let text = result.bestTranscription.formattedString
                        if !text.isEmpty {
                            self.recognizedPreview = text
                            onResult(text)
                        }
                    }

                    if let error {
                        let nsError = error as NSError
                        let ignoredCodes: Set<Int> = [203, 216, 301, 1110]
                        if !self.isStoppingManually && !ignoredCodes.contains(nsError.code) {
                            self.errorMessage = "Recognition error (\(nsError.code)): \(error.localizedDescription)"//認識エラー
                        }
                        self.stopRecording()
                    } else if result?.isFinal == true {
                        self.stopRecording()
                    }
                }
            }
        } catch {
            errorMessage = "Failed to start voice input: \(error.localizedDescription)"//音声入力の開始に失敗しました:
            stopRecording()
        }
    }

    func stopRecording() {
        // 先にフラグを立てて、これ以降のコールバックによる上書きを防ぐ
        isStoppingManually = true

        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }

        let task = recognitionTask
        let request = recognitionRequest
        recognitionTask = nil
        recognitionRequest = nil

        request?.endAudio()
        task?.cancel()

        isRecording = false
        recognizedPreview = ""

        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }
}

