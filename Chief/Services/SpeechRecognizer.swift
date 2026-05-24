import Foundation
import Speech
import AVFoundation

@MainActor
@Observable
final class SpeechRecognizer {
    var transcript: String = ""
    var isListening: Bool = false
    var unavailable: Bool = false
    var lastError: String?

    private let recognizer: SFSpeechRecognizer?
    private var task: SFSpeechRecognitionTask?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private let audioEngine = AVAudioEngine()

    init(locale: Locale = Locale(identifier: "en-US")) {
        self.recognizer = SFSpeechRecognizer(locale: locale)
        if recognizer?.isAvailable != true { unavailable = true }
    }

    func requestAuthorization() async -> Bool {
        await withCheckedContinuation { (cont: CheckedContinuation<Bool, Never>) in
            SFSpeechRecognizer.requestAuthorization { status in
                cont.resume(returning: status == .authorized)
            }
        }
    }

    func start() async throws {
        transcript = ""
        lastError = nil
        guard let recognizer, recognizer.isAvailable else {
            unavailable = true
            throw NSError(domain: "Chief.SR", code: 1, userInfo: [NSLocalizedDescriptionKey: "Recognizer unavailable"])
        }

        let granted = await requestAuthorization()
        guard granted else {
            unavailable = true
            throw NSError(domain: "Chief.SR", code: 2, userInfo: [NSLocalizedDescriptionKey: "Speech not authorized"])
        }

        let micGranted = await AVAudioApplication.requestRecordPermission()
        guard micGranted else {
            unavailable = true
            throw NSError(domain: "Chief.SR", code: 3, userInfo: [NSLocalizedDescriptionKey: "Mic not authorized"])
        }

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        request = SFSpeechAudioBufferRecognitionRequest()
        request?.shouldReportPartialResults = true

        let input = audioEngine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buf, _ in
            self?.request?.append(buf)
        }

        audioEngine.prepare()
        try audioEngine.start()
        isListening = true

        task = recognizer.recognitionTask(with: request!) { [weak self] result, error in
            guard let self else { return }
            if let result {
                Task { @MainActor in self.transcript = result.bestTranscription.formattedString }
            }
            if error != nil || (result?.isFinal ?? false) {
                Task { @MainActor in self.cleanupEngine() }
            }
        }
    }

    func stop() {
        cleanupEngine()
    }

    private func cleanupEngine() {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        request?.endAudio()
        task?.finish()
        task = nil
        request = nil
        isListening = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

extension AVAudioApplication {
    static func requestRecordPermission() async -> Bool {
        await withCheckedContinuation { (cont: CheckedContinuation<Bool, Never>) in
            AVAudioApplication.requestRecordPermission { granted in
                cont.resume(returning: granted)
            }
        }
    }
}
