@preconcurrency import AVFoundation
import Foundation
import Observation
@preconcurrency import Speech

/// Liefert Audio für ein Lernelement: gebündelte Aufnahme, falls vorhanden, sonst Sprachsynthese.
/// Hook für echte Audiodateien: `Content/<lang>/audio/<id>.m4a` bzw. das `audio`-Feld im Pack.
protocol AudioProviding {
    func url(forAudio name: String?, itemID: String?) -> URL?
}

struct BundledAudioProvider: AudioProviding {
    var packFolder: URL?

    func url(forAudio name: String?, itemID: String?) -> URL? {
        guard let folder = packFolder?.appendingPathComponent("audio", isDirectory: true) else { return nil }
        let candidates = [name, itemID.map { "\($0).m4a" }].compactMap { $0 }
        for c in candidates {
            let url = folder.appendingPathComponent(c)
            if FileManager.default.fileExists(atPath: url.path) { return url }
        }
        return nil
    }
}

/// Vorlesen (TTS th-TH) und Abspielen gebündelter Aufnahmen.
@MainActor
@Observable
final class SpeechService {
    private let synthesizer = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?
    var audio: any AudioProviding
    var locale: String
    var isMuted = false

    init(locale: String, audio: any AudioProviding) {
        self.locale = locale
        self.audio = audio
    }

    var hasVoice: Bool { AVSpeechSynthesisVoice(language: locale) != nil }

    func speak(_ text: String, audioName: String? = nil, itemID: String? = nil, slow: Bool = false) {
        guard !isMuted, !text.isEmpty else { return }
        stop()
        configureSession()
        if !slow, let url = audio.url(forAudio: audioName, itemID: itemID),
           let p = try? AVAudioPlayer(contentsOf: url) {
            player = p
            p.play()
            return
        }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: locale)
        utterance.rate = slow ? AVSpeechUtteranceDefaultSpeechRate * 0.6 : AVSpeechUtteranceDefaultSpeechRate * 0.85
        utterance.pitchMultiplier = 1.0
        synthesizer.speak(utterance)
    }

    func stop() {
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        player?.stop()
    }

    private func configureSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true, options: [])
    }
}

/// Spracherkennung für „Nachsprechen“. Nicht verfügbar → die Übung wird übersprungen.
@MainActor
@Observable
final class SpeechRecognizerService {
    enum State: Equatable {
        case idle, listening, finished(String), unavailable(String)
    }

    private(set) var state: State = .idle
    private(set) var transcript = ""
    private(set) var level: Float = 0

    private let locale: Locale
    private var recognizer: SFSpeechRecognizer?
    private var engine: AVAudioEngine?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var timeout: Task<Void, Never>?

    init(localeIdentifier: String) {
        locale = Locale(identifier: localeIdentifier)
        recognizer = SFSpeechRecognizer(locale: locale)
    }

    /// Grundsätzlich verfügbar (ohne Berechtigungsabfrage).
    var isSupported: Bool {
        guard let recognizer else { return false }
        return recognizer.isAvailable && SFSpeechRecognizer.authorizationStatus() != .denied
            && AVAudioApplication.shared.recordPermission != .denied
    }

    func requestAuthorization() async -> Bool {
        let speech = await Self.requestSpeechAuthorization()
        guard speech == .authorized else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }

    /// Der Callback kommt auf einer beliebigen Queue – deshalb nicht MainActor-isoliert.
    private nonisolated static func requestSpeechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { cont in
            SFSpeechRecognizer.requestAuthorization { cont.resume(returning: $0) }
        }
    }

    func start() async {
        guard let recognizer, recognizer.isAvailable else {
            state = .unavailable(String(localized: "Spracherkennung für Thai ist auf diesem Gerät nicht verfügbar."))
            return
        }
        guard await requestAuthorization() else {
            state = .unavailable(String(localized: "Mikrofon oder Spracherkennung ist nicht erlaubt."))
            return
        }
        stop()
        transcript = ""
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            let engine = AVAudioEngine()
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            if recognizer.supportsOnDeviceRecognition { request.requiresOnDeviceRecognition = true }
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.makeTap(request: request) { [weak self] lvl in
                Task { @MainActor in self?.level = lvl }
            })
            engine.prepare()
            try engine.start()
            self.engine = engine
            self.request = request
            state = .listening
            task = recognizer.recognitionTask(with: request, resultHandler: Self.makeResultHandler { [weak self] text, final in
                Task { @MainActor in self?.handle(text: text, final: final) }
            })
            timeout = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 6_000_000_000)
                self?.finish()
            }
        } catch {
            state = .unavailable(error.localizedDescription)
            stop()
        }
    }

    func finish() {
        guard state == .listening else { return }
        state = .finished(transcript)
        stop()
    }

    func stop() {
        timeout?.cancel()
        timeout = nil
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        engine = nil
        request = nil
        task = nil
        level = 0
    }

    func reset() {
        stop()
        state = .idle
        transcript = ""
    }

    private func handle(text: String?, final: Bool) {
        if let text { transcript = text }
        if final { finish() }
    }

    /// Läuft auf dem Audio-Thread – darf nicht MainActor-isoliert sein.
    private nonisolated static func makeTap(request: SFSpeechAudioBufferRecognitionRequest,
                                            level: @escaping @Sendable (Float) -> Void) -> AVAudioNodeTapBlock {
        nonisolated(unsafe) let request = request
        return { buffer, _ in
            request.append(buffer)
            guard let data = buffer.floatChannelData?[0] else { return }
            let n = Int(buffer.frameLength)
            guard n > 0 else { return }
            var sum: Float = 0
            for i in 0..<n { sum += data[i] * data[i] }
            level(min(1, sqrt(sum / Float(n)) * 8))
        }
    }

    private nonisolated static func makeResultHandler(
        _ handler: @escaping @Sendable (String?, Bool) -> Void
    ) -> (SFSpeechRecognitionResult?, Error?) -> Void {
        { result, error in
            handler(result?.bestTranscription.formattedString, (result?.isFinal ?? false) || error != nil)
        }
    }
}
