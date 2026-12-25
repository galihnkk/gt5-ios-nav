import Foundation
import AVFoundation

/// Indonesian turn-by-turn TTS voice guidance with background audio mixing support.
public final class VoiceGuidanceService {
    public static let shared = VoiceGuidanceService()

    private let synthesizer = AVSpeechSynthesizer()
    private var lastAlertKey = ""
    private var lastOverspeedDate = Date.distantPast
    private var lastRainDate = Date.distantPast
    public var isMuted: Bool = false

    private init() {
        configureAudioSession()
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
        try? session.setActive(true, options: .notifyOthersOnDeactivation)
    }

    public func speak(_ text: String, force: Bool = false) {
        guard !isMuted || force, !text.isEmpty else { return }
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .word)
        }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "id-ID") ?? AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = 0.50
        utterance.pitchMultiplier = 1.02
        utterance.volume = 1.0
        synthesizer.speak(utterance)
    }

    public func checkTurnAnnouncement(maneuver: String, street: String, distanceMeters: Double) {
        let keyBase = "\(maneuver)|\(street)"
        let action = OsmRouterService.buildIndonesianInstruction(maneuver: maneuver, street: street)

        if maneuver == "arrive" && distanceMeters <= 35 && lastAlertKey != "\(keyBase)|arrive" {
            lastAlertKey = "\(keyBase)|arrive"
            speak("Anda telah tiba di tujuan.")
            return
        }

        if distanceMeters <= 45 && lastAlertKey != "\(keyBase)|45" {
            lastAlertKey = "\(keyBase)|45"
            speak("Sekarang, \(action).")
        } else if distanceMeters > 45 && distanceMeters <= 160 &&
                    lastAlertKey != "\(keyBase)|150" && lastAlertKey != "\(keyBase)|45" {
            lastAlertKey = "\(keyBase)|150"
            speak("Dalam \(Int(round(distanceMeters / 10) * 10)) meter, \(action).")
        } else if distanceMeters > 400 && distanceMeters <= 540 &&
                    lastAlertKey != "\(keyBase)|500" && lastAlertKey != "\(keyBase)|150" && lastAlertKey != "\(keyBase)|45" {
            lastAlertKey = "\(keyBase)|500"
            speak("Dalam 500 meter, \(action).")
        }
    }

    public func announceReroute() {
        lastAlertKey = ""
        speak("Anda keluar jalur. Menghitung ulang rute.")
    }

    public func announceOverspeed(limitKmh: Int) {
        guard Date().timeIntervalSince(lastOverspeedDate) > 18 else { return }
        lastOverspeedDate = Date()
        speak("Peringatan. Anda melebihi batas kecepatan \(limitKmh) kilometer per jam.")
    }

    public func announceRainAlert(probPct: Int) {
        guard Date().timeIntervalSince(lastRainDate) > 300 else { return }
        lastRainDate = Date()
        speak("Perhatian, kemungkinan hujan \(probPct) persen di area tujuan Anda.")
    }

    public func reset() {
        lastAlertKey = ""
    }
}
