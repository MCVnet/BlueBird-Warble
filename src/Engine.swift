import Foundation
import AVFoundation

// MARK: - Errors and paths

struct AppError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

let appName = "BlueBird Warble"

/// Copies the settings of the old DiktatBar app once, so the renamed app keeps them.
func migrateOldSettings() {
    let defaults = UserDefaults.standard
    guard !defaults.bool(forKey: "migratedFromDiktatBar") else { return }
    if let old = defaults.persistentDomain(forName: "de.mcvnet.DiktatBar") {
        for (key, value) in old where defaults.object(forKey: key) == nil { defaults.set(value, forKey: key) }
    }
    defaults.set(true, forKey: "migratedFromDiktatBar")
}

enum Paths {
    static let support: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let url = base.appendingPathComponent(appName)
        // The app used to be called DiktatBar: take over its models, recordings and history.
        let old = base.appendingPathComponent("DiktatBar")
        if !FileManager.default.fileExists(atPath: url.path) && FileManager.default.fileExists(atPath: old.path) {
            try? FileManager.default.moveItem(at: old, to: url)
        }
        try? FileManager.default.createDirectory(at: url.appendingPathComponent("Models"), withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: url.appendingPathComponent("Meetings"), withIntermediateDirectories: true)
        return url
    }()
    static var models: URL { support.appendingPathComponent("Models") }
    static var meetings: URL { support.appendingPathComponent("Meetings") }
    static var history: URL { support.appendingPathComponent("history.json") }
    static let fluid = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("FluidAudio/Models")
    static let bin = Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS")
    static let resources = Bundle.main.bundleURL.appendingPathComponent("Contents/Resources")
    static func temporaryFolder() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        return dir
    }
}

// MARK: - Models

enum ASRModel: String, CaseIterable, Identifiable, Sendable {
    case parakeet, qwen, whisperTurbo, whisperBase
    var id: String { rawValue }
    var title: String {
        switch self {
        case .parakeet: "Parakeet Ultra"
        case .qwen: "Qwen3-ASR 1.7B"
        case .whisperTurbo: "Whisper Large v3 Turbo"
        case .whisperBase: "Whisper Base"
        }
    }
    var summary: String {
        switch self {
        case .parakeet: "Schnell und präzise für Diktate. 25 europäische Sprachen."
        case .qwen: "Höchste Genauigkeit. 30 Sprachen und 22 chinesische Dialekte."
        case .whisperTurbo: "Großes Whisper-Modell mit 99 Sprachen und Fachbegriffen."
        case .whisperBase: "Klein und mitgeliefert. Gut für kurze Notizen."
        }
    }
    var size: String {
        switch self {
        case .parakeet: "613 MB"
        case .qwen: "2,5 GB"
        case .whisperTurbo: "574 MB"
        case .whisperBase: "142 MB"
        }
    }
    var symbol: String {
        switch self {
        case .parakeet: "bird"
        case .qwen: "sparkles"
        case .whisperTurbo: "hare"
        case .whisperBase: "leaf"
        }
    }
    /// Remote files and their local names in Paths.models.
    var files: [(URL, String)] {
        switch self {
        case .whisperTurbo:
            [(URL(string: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo-q5_0.bin")!, "whisper-large-v3-turbo-q5.bin")]
        case .qwen:
            [(URL(string: "https://huggingface.co/ggml-org/Qwen3-ASR-1.7B-GGUF/resolve/main/Qwen3-ASR-1.7B-Q8_0.gguf")!, "qwen3-asr-1.7b-q8.gguf"),
             (URL(string: "https://huggingface.co/ggml-org/Qwen3-ASR-1.7B-GGUF/resolve/main/mmproj-Qwen3-ASR-1.7B-Q8_0.gguf")!, "qwen3-asr-1.7b-mmproj.gguf")]
        default: []
        }
    }
    var builtIn: Bool { self == .whisperBase }
    var installed: Bool {
        switch self {
        case .whisperBase: true
        case .parakeet: FileManager.default.fileExists(atPath: Paths.fluid.appendingPathComponent("parakeet-ultra").path)
        default: files.allSatisfy { FileManager.default.fileExists(atPath: Paths.models.appendingPathComponent($0.1).path) }
        }
    }
    func remove() throws {
        switch self {
        case .whisperBase: return
        case .parakeet: try FileManager.default.removeItem(at: Paths.fluid.appendingPathComponent("parakeet-ultra"))
        default: for f in files { try? FileManager.default.removeItem(at: Paths.models.appendingPathComponent(f.1)) }
        }
    }
    func local(_ index: Int) -> String { Paths.models.appendingPathComponent(files[index].1).path }
}

var diarizerInstalled: Bool {
    FileManager.default.fileExists(atPath: Paths.fluid.appendingPathComponent("speaker-diarization").path)
}

// MARK: - Processes

/// Runs a helper and returns stdout. Output goes through files, so large logs cannot block the pipe.
@discardableResult
func runTool(_ exe: URL, _ args: [String], error message: String) throws -> String {
    let dir = try Paths.temporaryFolder()
    defer { try? FileManager.default.removeItem(at: dir) }
    let out = dir.appendingPathComponent("out"), err = dir.appendingPathComponent("err")
    FileManager.default.createFile(atPath: out.path, contents: nil)
    FileManager.default.createFile(atPath: err.path, contents: nil)
    let p = Process()
    p.executableURL = exe
    p.arguments = args
    p.standardInput = FileHandle.nullDevice
    p.standardOutput = try FileHandle(forWritingTo: out)
    p.standardError = try FileHandle(forWritingTo: err)
    try p.run()
    p.waitUntilExit()
    let text = (try? String(contentsOf: out, encoding: .utf8)) ?? ""
    if p.terminationStatus != 0 {
        let detail = ((try? String(contentsOf: err, encoding: .utf8)) ?? "").split(separator: "\n").last.map(String.init) ?? ""
        throw AppError(detail.isEmpty ? message : message + " (" + detail + ")")
    }
    return text
}

func engineTool() -> URL { Paths.bin.appendingPathComponent("diktat-engine") }

func toWav16k(_ source: URL, _ target: URL) throws {
    try runTool(URL(fileURLWithPath: "/usr/bin/afconvert"), [source.path, target.path, "-f", "WAVE", "-d", "LEI16@16000", "-c", "1"],
                error: "Das Audioformat konnte nicht gelesen werden.")
}

// MARK: - Transcription

/// Transcribes several 16 kHz WAV files with one model. Returns one text per file.
func transcribeMany(_ files: [URL], model: ASRModel, language: String, vocabulary: String) throws -> [String] {
    guard !files.isEmpty else { return [] }
    guard model.installed else { throw AppError("\(model.title) ist noch nicht geladen. Lade es unter „Modelle“.") }
    switch model {
    case .whisperBase, .whisperTurbo:
        let weights = model == .whisperBase ? Paths.resources.appendingPathComponent("base.bin").path : model.local(0)
        var args = ["-m", weights, "-l", language, "-otxt", "-nt", "-np", "-t", "6"]
        if !vocabulary.isEmpty { args += ["--prompt", vocabulary] }
        for f in files { args += ["-f", f.path] }
        try runTool(Paths.bin.appendingPathComponent("whisper-cli"), args, error: "Whisper konnte die Aufnahme nicht verarbeiten.")
        return files.map { f in
            let raw = (try? String(contentsOfFile: f.path + ".txt", encoding: .utf8)) ?? ""
            return raw.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: " ")
        }
    case .parakeet:
        let out = try runTool(engineTool(), ["parakeet", language] + files.map(\.path), error: "Parakeet konnte die Aufnahme nicht verarbeiten.")
        return (try? JSONDecoder().decode([String].self, from: Data(out.utf8))) ?? []
    case .qwen:
        return try files.map { f in
            var args = ["-m", model.local(0), "--mmproj", model.local(1), "--audio", f.path, "-p", " ", "--jinja", "--temp", "0", "--no-warmup", "-n", "2048"]
            if !vocabulary.isEmpty { args += ["-sys", vocabulary] }
            let out = try runTool(Paths.bin.appendingPathComponent("llama-mtmd-cli"), args, error: "Qwen3-ASR konnte die Aufnahme nicht verarbeiten.")
            let text = out.components(separatedBy: "<asr_text>").last ?? out
            return text.replacingOccurrences(of: "<|im_end|>", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }
}

func transcribeFile(_ file: URL, model: ASRModel, language: String, vocabulary: String) throws -> String {
    let dir = try Paths.temporaryFolder()
    defer { try? FileManager.default.removeItem(at: dir) }
    let wav = dir.appendingPathComponent("audio.wav")
    try toWav16k(file, wav)
    let text = try transcribeMany([wav], model: model, language: language, vocabulary: vocabulary).first ?? ""
    if text.isEmpty { throw AppError("Keine Sprache erkannt.") }
    return text
}

// MARK: - Speakers

struct Turn: Codable, Sendable { var speaker: String; var start: Double; var end: Double }

struct Line: Codable, Sendable, Identifiable, Hashable {
    var id = UUID()
    var speaker: String
    var start: Double
    var text: String
}

func diarize(_ wav: URL) throws -> [Turn] {
    let out = try runTool(engineTool(), ["diarize", wav.path], error: "Die Sprechererkennung ist fehlgeschlagen.")
    return (try? JSONDecoder().decode([Turn].self, from: Data(out.utf8))) ?? []
}

func readSamples(_ url: URL) throws -> [Float] {
    let file = try AVAudioFile(forReading: url, commonFormat: .pcmFormatFloat32, interleaved: false)
    guard file.length > 0, let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)) else { return [] }
    try file.read(into: buffer)
    return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
}

func writeSamples(_ samples: ArraySlice<Float>, to url: URL) throws {
    let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false)!
    let settings: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 16000, AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false]
    let file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
    guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(max(1, samples.count))) else { return }
    buffer.frameLength = AVAudioFrameCount(samples.count)
    samples.withUnsafeBufferPointer { src in buffer.floatChannelData![0].update(from: src.baseAddress!, count: samples.count) }
    try file.write(from: buffer)
    file.close()
}

/// One recorded source of a conversation. `offset` is when its first sample arrived, in seconds after the start.
struct Source: Sendable { var wav: URL; var offset: Double; var isMicrophone: Bool }

/// Detects who spoke when, transcribes every turn and labels it.
/// Microphone voices become "Ich" (or "Raum n" when several people share it), call voices "Sprecher n".
func transcribeConversation(_ sources: [Source], model: ASRModel, language: String, vocabulary: String,
                            progress: @Sendable (String) -> Void) throws -> [Line] {
    let dir = try Paths.temporaryFolder()
    defer { try? FileManager.default.removeItem(at: dir) }
    var slices: [(URL, String, Double)] = []
    let hasCall = sources.contains { !$0.isMicrophone }
    // Call audio first: its turns tell which microphone turns are only loudspeaker echo.
    let ordered = sources.enumerated().sorted { !$0.element.isMicrophone && $1.element.isMicrophone }
    var callSpeech: [(Double, Double)] = []
    for (n, source) in ordered {
        let samples = try readSamples(source.wav)
        guard samples.count > 8000 else { continue }
        progress("Sprecher werden erkannt …")
        let found = try? diarize(source.wav)
        // Without speaker models the whole track counts as one voice.
        let turns = found ?? [Turn(speaker: "S1", start: 0, end: Double(samples.count) / 16000)]
        // Merge short pauses of the same voice and drop fragments.
        var merged: [Turn] = []
        for t in turns {
            if var last = merged.last, last.speaker == t.speaker, t.start - last.end < 1.2 {
                last.end = t.end
                merged[merged.count - 1] = last
            } else { merged.append(t) }
        }
        merged = merged.filter { $0.end - $0.start >= 0.4 }
        if source.isMicrophone {
            // Drop microphone turns that mostly coincide with call speech (speakers without headphones).
            merged = merged.filter { t in
                let a = t.start + source.offset, b = t.end + source.offset
                let overlap = callSpeech.reduce(0.0) { $0 + max(0, min(b, $1.1) - max(a, $1.0)) }
                return overlap < 0.5 * (b - a)
            }
        } else {
            callSpeech += merged.map { ($0.start + source.offset, $0.end + source.offset) }
        }
        var names: [String: String] = [:]
        let voices = Set(merged.map(\.speaker)).count
        for t in merged where names[t.speaker] == nil {
            let index = names.count + 1
            if source.isMicrophone && hasCall { names[t.speaker] = voices == 1 ? "Ich" : "Raum \(index)" }
            else { names[t.speaker] = "Sprecher \(index)" }
        }
        for (i, t) in merged.enumerated() {
            let a = max(0, Int((t.start - 0.15) * 16000)), b = min(samples.count, Int((t.end + 0.15) * 16000))
            guard b - a > 3200 else { continue }
            let url = dir.appendingPathComponent("s\(n)-\(i).wav")
            try writeSamples(samples[a..<b], to: url)
            slices.append((url, names[t.speaker] ?? "Sprecher", t.start + source.offset))
        }
    }
    progress("\(model.title) transkribiert \(slices.count) Abschnitte …")
    let texts = try transcribeMany(slices.map(\.0), model: model, language: language, vocabulary: vocabulary)
    var lines: [Line] = []
    for (slice, text) in zip(slices, texts).sorted(by: { $0.0.2 < $1.0.2 }) where !text.isEmpty {
        if var last = lines.last, last.speaker == slice.1 {
            last.text += " " + text
            lines[lines.count - 1] = last
        } else { lines.append(Line(speaker: slice.1, start: slice.2, text: text)) }
    }
    return lines
}

func formatTime(_ seconds: Double) -> String { String(format: "%02d:%02d", Int(seconds) / 60, Int(seconds) % 60) }

func transcriptText(_ lines: [Line]) -> String {
    lines.map { "[\(formatTime($0.start))] \($0.speaker): \($0.text)" }.joined(separator: "\n\n")
}

// MARK: - Downloads

final class Download: NSObject, @unchecked Sendable {
    /// Downloads `url` to `target`, reporting progress between 0 and 1.
    static func fetch(_ url: URL, to target: URL, progress: @escaping @Sendable (Double) -> Void) async throws {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            var observation: NSKeyValueObservation?
            let task = URLSession.shared.downloadTask(with: url) { tmp, response, error in
                observation?.invalidate()
                if let error { cont.resume(throwing: error); return }
                guard let tmp, (response as? HTTPURLResponse)?.statusCode == 200 else { cont.resume(throwing: AppError("Download fehlgeschlagen.")); return }
                do {
                    try? FileManager.default.removeItem(at: target)
                    try FileManager.default.moveItem(at: tmp, to: target)
                    cont.resume()
                } catch { cont.resume(throwing: error) }
            }
            observation = task.progress.observe(\.fractionCompleted) { p, _ in progress(p.fractionCompleted) }
            task.resume()
        }
    }
}
