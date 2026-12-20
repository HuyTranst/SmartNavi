import Foundation
import AVFoundation

/// Dịch vụ chỉ đường bằng giọng nói tiếng Việt sử dụng AVSpeechSynthesizer.
/// Hoạt động khi khóa màn hình và tự động giảm âm lượng nhạc nền (duckOthers).
@MainActor
final class VoiceGuidanceService: NSObject, ObservableObject, VoiceGuidanceProtocol {
    @Published var isMuted: Bool = false
    @Published var volume: Float = 1.0
    @Published var alertDistanceMeters: Double = 200.0

    private let synthesizer = AVSpeechSynthesizer()
    private var lastSpokenKey: String = ""
    private var lastSpokenTime: Date = .distantPast

    override init() {
        super.init()
        synthesizer.delegate = self
        configureAudioSession()
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(
                .playback,
                mode: .voicePrompt,
                options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers]
            )
        } catch {
            // Không làm crash app nếu thiết bị hạn chế audio session
        }
    }

    func speak(_ text: String, priority: VoicePriority = .normal) {
        guard !isMuted else { return }
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        // Chống đọc lặp lại cùng một câu trong vòng 6 giây (trừ cảnh báo khẩn cấp)
        let now = Date()
        if priority != .urgent && cleaned == lastSpokenKey && now.timeIntervalSince(lastSpokenTime) < 6.0 {
            return
        }
        lastSpokenKey = cleaned
        lastSpokenTime = now

        if priority == .urgent && synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        do {
            try AVAudioSession.sharedInstance().setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            // Tiếp tục phát nếu có thể
        }

        let utterance = AVSpeechUtterance(string: cleaned)
        utterance.voice = AVSpeechSynthesisVoice(language: "vi-VN")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.96
        utterance.pitchMultiplier = 1.0
        utterance.volume = max(0.0, min(1.0, volume))
        synthesizer.speak(utterance)
    }

    /// Tạo câu chỉ dẫn chuẩn tiếng Việt cho thao tác rẽ sắp tới.
    func announceManeuver(_ maneuver: RouteManeuver, distanceMeters: Double) {
        let roundedDist: Int
        if distanceMeters >= 450 {
            roundedDist = 500
        } else if distanceMeters >= 180 {
            roundedDist = Int((distanceMeters / 50.0).rounded()) * 50
        } else if distanceMeters >= 80 {
            roundedDist = 100
        } else {
            roundedDist = max(20, Int((distanceMeters / 10.0).rounded()) * 10)
        }

        let streetSuffix = maneuver.streetName.isEmpty ? "" : " vào \(maneuver.streetName)"
        let phrase: String
        switch maneuver.type {
        case .arrive:
            phrase = distanceMeters <= 40 ? "Bạn đã đến nơi." : "Sau \(roundedDist) mét, bạn sẽ đến nơi."
        case .uTurn:
            phrase = "Sau \(roundedDist) mét, quay đầu khi có thể."
        case .roundabout:
            phrase = "Sau \(roundedDist) mét, đi vào vòng xuyến\(streetSuffix)."
        case .straight:
            phrase = "Đi thẳng \(roundedDist) mét\(streetSuffix)."
        default:
            phrase = "Sau \(roundedDist) mét, \(maneuver.type.vietnameseAction.lowercased())\(streetSuffix)."
        }
        speak(phrase, priority: distanceMeters <= 100 ? .high : .normal)
    }

    func announceRerouting() {
        speak("Đang tính toán lại tuyến đường.", priority: .high)
    }

    func announceArrival() {
        speak("Bạn đã đến nơi. Chúc bạn một hành trình an toàn.", priority: .urgent)
    }

    func announceSpeedCamera(camera: SpeedCamera, distanceMeters: Double) {
        let rounded = max(20, Int((distanceMeters / 10.0).rounded()) * 10)
        let limitPart = camera.speedLimitKmh.map { " Giới hạn \($0) ki-lô-mét trên giờ." } ?? ""
        speak("Chú ý! Phía trước \(rounded) mét có camera phạt nguội \(camera.name).\(limitPart)", priority: .urgent)
    }

    func stopSpeaking() {
        synthesizer.stopSpeaking(at: .immediate)
    }
}

extension VoiceGuidanceService: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
