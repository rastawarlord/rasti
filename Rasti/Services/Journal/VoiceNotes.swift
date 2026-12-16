//
//  VoiceNotes.swift
//  Rasti
//
//  Voice notes: record audio with AVAudioRecorder, play it back, and turn it
//  into text with the Speech framework on request. Audio stays on this device
//  in Application Support. Nothing is recorded or transcribed without a tap.
//

import AVFoundation
import Foundation
import Speech

enum VoiceNoteError: LocalizedError {
    case microphoneDenied
    case speechDenied
    case speechUnavailable

    var errorDescription: String? {
        switch self {
        case .microphoneDenied:
            return "Microphone access is off. Turn it on for Rasti in Settings."
        case .speechDenied:
            return "Speech recognition is off. Turn it on for Rasti in Settings."
        case .speechUnavailable:
            return "Speech recognition is not available right now."
        }
    }
}

enum VoiceNoteFiles {
    static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let url = base.appendingPathComponent("voice-notes", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func url(for fileName: String) -> URL {
        folder.appendingPathComponent(fileName)
    }

    static func newFileName(for id: UUID) -> String {
        "\(id.uuidString).m4a"
    }

    static func delete(_ fileName: String) {
        guard !fileName.isEmpty else { return }
        try? FileManager.default.removeItem(at: url(for: fileName))
    }
}

@MainActor
@Observable
final class VoiceRecorder {
    private(set) var isRecording = false
    private var recorder: AVAudioRecorder?

    func start(fileName: String) async throws {
        guard await AVAudioApplication.requestRecordPermission() else {
            throw VoiceNoteError.microphoneDenied
        }
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        try session.setActive(true)
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44_100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ]
        let newRecorder = try AVAudioRecorder(url: VoiceNoteFiles.url(for: fileName), settings: settings)
        newRecorder.record()
        recorder = newRecorder
        isRecording = true
    }

    func stop() {
        recorder?.stop()
        recorder = nil
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false)
    }
}

@MainActor
@Observable
final class VoicePlayer {
    private var player: AVAudioPlayer?

    func play(fileName: String) throws {
        let newPlayer = try AVAudioPlayer(contentsOf: VoiceNoteFiles.url(for: fileName))
        newPlayer.play()
        player = newPlayer
    }
}

enum VoiceTranscriber {
    /// Transcribes a recording. Uses on-device recognition when the device supports it.
    static func transcribe(fileName: String) async throws -> String {
        let status = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
        guard status == .authorized else { throw VoiceNoteError.speechDenied }
        guard let recognizer = SFSpeechRecognizer(), recognizer.isAvailable else {
            throw VoiceNoteError.speechUnavailable
        }
        let request = SFSpeechURLRecognitionRequest(url: VoiceNoteFiles.url(for: fileName))
        request.shouldReportPartialResults = false
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        return try await withCheckedThrowingContinuation { continuation in
            recognizer.recognitionTask(with: request) { result, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if let result, result.isFinal {
                    continuation.resume(returning: result.bestTranscription.formattedString)
                }
            }
        }
    }
}
