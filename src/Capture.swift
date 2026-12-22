import Foundation
import AVFoundation
import CoreAudio

/// Converts any incoming audio to 16 kHz mono, writes it to disk and keeps
/// the newest samples for live transcription. Called from audio threads.
final class Track: @unchecked Sendable {
    let url: URL
    private let lock = NSLock()
    private let target = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false)!
    private var converter: AVAudioConverter?
    private var file: AVAudioFile?
    private var pending: [Float] = []
    private var level: Float = 0
    private let keepPending: Bool
    private(set) var firstSample: Date?
    private(set) var frames = 0
    private(set) var inputFrames = 0
    private(set) var inputDescription = ""
    private(set) var calls = 0

    init(url: URL, live: Bool) throws {
        self.url = url
        keepPending = live
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 16000, AVNumberOfChannelsKey: 1,
                                       AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false]
        file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        lock.lock(); defer { lock.unlock() }
        guard let file, buffer.frameLength > 0 else { return }
        if firstSample == nil { firstSample = Date() }
        inputFrames += Int(buffer.frameLength)
        calls += 1
        inputDescription = buffer.format.description
        if converter == nil || converter!.inputFormat != buffer.format {
            converter = AVAudioConverter(from: buffer.format, to: target)
            converter?.downmix = true
        }
        guard let converter,
              let out = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: AVAudioFrameCount(Double(buffer.frameLength) * 16000 / buffer.format.sampleRate) + 64)
        else { return }
        var given = false
        converter.convert(to: out, error: nil) { _, status in
            if given { status.pointee = .noDataNow; return nil }
            given = true
            status.pointee = .haveData
            return buffer
        }
        let n = Int(out.frameLength)
        guard n > 0, let ch = out.floatChannelData?[0] else { return }
        try? file.write(from: out)
        var sum: Float = 0
        for i in 0..<n { sum += ch[i] * ch[i] }
        level = sqrt(sum / Float(n))
        frames += n
        if keepPending { pending.append(contentsOf: UnsafeBufferPointer(start: ch, count: n)) }
    }

    var currentLevel: Float { lock.lock(); defer { lock.unlock() }; return level }
    var pendingCount: Int { lock.lock(); defer { lock.unlock() }; return pending.count }
    var seconds: Double { lock.lock(); defer { lock.unlock() }; return Double(frames) / 16000 }

    func takePending() -> [Float] {
        lock.lock(); defer { lock.unlock() }
        let p = pending
        pending = []
        return p
    }

    func finish() {
        lock.lock(); defer { lock.unlock() }
        file?.close()
        file = nil
        level = 0
    }
}

/// Microphone input through AVAudioEngine.
final class Microphone {
    private let engine = AVAudioEngine()
    func start(into track: Track) throws {
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw AppError("Kein Mikrofon gefunden.") }
        input.installTap(onBus: 0, bufferSize: 2048, format: format) { buffer, _ in track.append(buffer) }
        engine.prepare()
        try engine.start()
    }
    func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
    }
}

/// Everything the Mac plays (call partners, videos) through a Core Audio process tap.
/// macOS asks once for permission to record system audio.
final class SystemAudio {
    private var tap = AudioObjectID(kAudioObjectUnknown)
    private var aggregate = AudioObjectID(kAudioObjectUnknown)
    private var proc: AudioDeviceIOProcID?
    private let queue = DispatchQueue(label: "BlueBirdWarble.SystemAudio", qos: .userInitiated)

    func start(into track: Track) throws {
        let description = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
        description.uuid = UUID()
        description.isPrivate = true
        description.muteBehavior = .unmuted
        guard AudioHardwareCreateProcessTap(description, &tap) == noErr else { throw AppError("Systemaudio ist nicht verfügbar.") }

        var address = AudioObjectPropertyAddress(mSelector: kAudioTapPropertyFormat, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var asbd = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        guard AudioObjectGetPropertyData(tap, &address, 0, nil, &size, &asbd) == noErr, let format = AVAudioFormat(streamDescription: &asbd) else {
            stop(); throw AppError("Das Format des Systemaudios ist unbekannt.")
        }

        var output = AudioObjectID(kAudioObjectUnknown)
        address.mSelector = kAudioHardwarePropertyDefaultSystemOutputDevice
        size = UInt32(MemoryLayout<AudioObjectID>.size)
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &output)
        var uid: Unmanaged<CFString>?
        address.mSelector = kAudioDevicePropertyDeviceUID
        size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        AudioObjectGetPropertyData(output, &address, 0, nil, &size, &uid)
        guard let outputUID = uid?.takeRetainedValue() as String? else { stop(); throw AppError("Kein Ausgabegerät gefunden.") }

        let settings: [String: Any] = [
            kAudioAggregateDeviceNameKey: "BlueBird Warble Systemaudio",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey: outputUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: outputUID]],
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapDriftCompensationKey: true, kAudioSubTapUIDKey: description.uuid.uuidString]],
        ]
        guard AudioHardwareCreateAggregateDevice(settings as CFDictionary, &aggregate) == noErr else { stop(); throw AppError("Systemaudio konnte nicht verbunden werden.") }
        let status = AudioDeviceCreateIOProcIDWithBlock(&proc, aggregate, queue) { _, input, _, _, _ in
            if let buffer = AVAudioPCMBuffer(pcmFormat: format, bufferListNoCopy: input, deallocator: nil) { track.append(buffer) }
        }
        guard status == noErr, AudioDeviceStart(aggregate, proc) == noErr else { stop(); throw AppError("Systemaudio konnte nicht gestartet werden.") }
    }

    func stop() {
        if let proc {
            AudioDeviceStop(aggregate, proc)
            AudioDeviceDestroyIOProcID(aggregate, proc)
            self.proc = nil
        }
        if aggregate != kAudioObjectUnknown { AudioHardwareDestroyAggregateDevice(aggregate); aggregate = kAudioObjectUnknown }
        if tap != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tap); tap = kAudioObjectUnknown }
    }
}
