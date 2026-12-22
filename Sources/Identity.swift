import Foundation
import Security
import SwiftUI

/// Who this phone is to GenMagic: a random ID and a secret, made here once and kept in the keychain, so what was paid
/// for is still there after the app is deleted and installed again. There is no account and no name behind it.
enum Identity {
    static let current: (id: UUID, secret: String) = parse(Walk.phone) ?? parse(read()) ?? make()

    static var header: String { "Device \(current.id.uuidString.lowercased()).\(current.secret)" }

    private static func make() -> (UUID, String) {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        let secret = Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
        let id = UUID()
        save("\(id.uuidString).\(secret)")
        return (id, secret)
    }

    private static func parse(_ kept: String?) -> (UUID, String)? {
        guard let parts = kept?.split(separator: ".", maxSplits: 1), parts.count == 2, let id = UUID(uuidString: String(parts[0])) else { return nil }
        return (id, String(parts[1]))
    }

    #if targetEnvironment(simulator)
    // The simulator's unsigned builds have no keychain.
    private static func save(_ value: String) { UserDefaults.standard.set(value, forKey: "identity") }
    private static func read() -> String? { UserDefaults.standard.string(forKey: "identity") }
    #else
    private static let item: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "co.genmagic.app",
        kSecAttrAccount as String: "phone",
    ]
    private static func save(_ value: String) {
        var new = item
        new[kSecValueData as String] = Data(value.utf8)
        new[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemDelete(item as CFDictionary)
        SecItemAdd(new as CFDictionary, nil)
    }
    private static func read() -> String? {
        var query = item
        query[kSecReturnData as String] = true
        var found: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess, let data = found as? Data else { return nil }
        return String(decoding: data, as: UTF8.self)
    }
    #endif
}

/// What the automated walk through the app (UITests) sets, in debug builds only: its own test secret, the phone that
/// holds the sample clips, and store pictures without prices (App Store guideline 2.3.7 allows none).
enum Walk {
    #if DEBUG
    private static func set(_ name: String) -> String? { ProcessInfo.processInfo.environment[name].flatMap { $0.isEmpty ? nil : $0 } }
    static let secret = set("GENMAGIC_TEST")
    static let phone = set("GENMAGIC_PHONE")
    static let photo = set("GENMAGIC_PHOTO")
    static let storePictures = ProcessInfo.processInfo.arguments.contains("-storePictures")
    static let tab = ProcessInfo.processInfo.arguments.contains("-openMine") ? 1 : 0
    /// Tests/PaidClipTests.swift runs inside the app and starts it itself, once Apple's test shop is open.
    static let within = ["XCTestConfigurationFilePath", "XCTestBundlePath", "XCTestSessionIdentifier"].contains { ProcessInfo.processInfo.environment[$0] != nil } && set("GENMAGIC_UI") == nil
    /// The screen's own buttons, for a test that runs inside the app and cannot touch the glass.
    @MainActor static var buttons: [String: () -> Void] = [:]
    #else
    static let secret: String? = nil, phone: String? = nil, photo: String? = nil
    static let storePictures = false, tab = 0, within = false
    #endif
}

extension View {
    /// Lets a test inside the app press this button (debug builds only).
    func pressable(_ name: String, _ action: @escaping () -> Void) -> some View {
        #if DEBUG
        onAppear { Walk.buttons[name] = action }
        #else
        self
        #endif
    }
}
