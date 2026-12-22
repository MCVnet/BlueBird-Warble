import Foundation

public struct ModuleIdentity: Sendable {
    public var suiteName: String
    public var moduleName: String
    public var appName: String
    public var symbol: String
    public var accent: UInt32

    public init(suiteName: String, moduleName: String, appName: String, symbol: String, accent: UInt32) {
        self.suiteName = suiteName
        self.moduleName = moduleName
        self.appName = appName
        self.symbol = symbol
        self.accent = accent
    }

    public static let sync: Self = {
        let info = Bundle.main.infoDictionary ?? [:]
        return Self(suiteName: info["SuiteName"] as? String ?? "BlueBird - Tool Suite",
                    moduleName: info["SuiteModuleName"] as? String ?? "BlueBird - Sync",
                    appName: info["CFBundleDisplayName"] as? String ?? "BlueBird Sync",
                    symbol: info["SuiteSymbol"] as? String ?? "arrow.triangle.2.circlepath",
                    accent: UInt32(info["SuiteAccent"] as? String ?? "", radix: 16) ?? 0x2871C7)
    }()
}

public enum SuiteStorage {
    public static let identifier = "net.mcvnet.bluebird.sync"

    public static var applicationSupport: URL {
        if let location = ProcessInfo.processInfo.environment["BLUEBIRD_SYNC_STORE"], !location.isEmpty {
            return URL(fileURLWithPath: location, isDirectory: true)
        }
        return URL.applicationSupportDirectory.appending(path: identifier, directoryHint: .isDirectory)
    }
}
