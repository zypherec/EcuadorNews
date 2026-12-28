import AVFoundation
import Foundation
import Observation

@MainActor
@Observable
final class BriefingAudioPlayer: NSObject, AVSpeechSynthesizerDelegate {
    var isPlaying: Bool = false
    var isPaused: Bool = false
    var progress: Double = 0.0

    private let synthesizer = AVSpeechSynthesizer()
    private var totalCharacters: Int = 1

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func togglePlay(script: String) {
        let trimmed = script.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if isPlaying && !isPaused {
            synthesizer.pauseSpeaking(at: .word)
            isPaused = true
            return
        }

        if isPaused {
            synthesizer.continueSpeaking()
            isPaused = false
            return
        }

        configureAudioSession()
        synthesizer.stopSpeaking(at: .immediate)

        totalCharacters = max(1, trimmed.count)
        progress = 0.0

        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = bestSpanishVoice()
        utterance.rate = 0.50
        utterance.pitchMultiplier = 1.0
        utterance.postUtteranceDelay = 0.15

        isPlaying = true
        isPaused = false
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        isPlaying = false
        isPaused = false
        progress = 0.0
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true)
    }

    private func bestSpanishVoice() -> AVSpeechSynthesisVoice? {
        let voices = AVSpeechSynthesisVoice.speechVoices().filter {
            $0.language.lowercased().hasPrefix("es")
        }
        // Prefer Latin American Spanish (es-MX / es-US / es-CO / es-419) and higher quality voices
        let sorted = voices.sorted { lhs, rhs in
            let lLatam = !lhs.language.lowercased().hasPrefix("es-es")
            let rLatam = !rhs.language.lowercased().hasPrefix("es-es")
            if lLatam != rLatam { return lLatam }
            return lhs.quality.rawValue > rhs.quality.rawValue
        }
        return sorted.first ?? AVSpeechSynthesisVoice(language: "es-MX")
    }

    // MARK: - AVSpeechSynthesizerDelegate

    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        willSpeakRangeOfSpeechString characterRange: NSRange,
        utterance: AVSpeechUtterance
    ) {
        let spoken = characterRange.location + characterRange.length
        Task { @MainActor in
            self.progress = min(1.0, max(0.0, Double(spoken) / Double(self.totalCharacters)))
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.isPlaying = false
            self.isPaused = false
            self.progress = 1.0
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.isPlaying = false
            self.isPaused = false
            self.progress = 0.0
        }
    }
}
