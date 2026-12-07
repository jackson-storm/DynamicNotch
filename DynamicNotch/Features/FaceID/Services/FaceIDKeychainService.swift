//
//  FaceIDKeychainService.swift
//  DynamicNotch
//

import Foundation
import Security
import OpenDirectory

enum FaceIDKeychainService {
    private static let serviceName = "com.Jackson.DynamicNotch.FaceID"
    private static let accountName = NSUserName()

    /// Verifies if the provided password authenticates the current macOS user account.
    static func verifyPassword(_ password: String) -> Bool {
        guard !password.isEmpty else { return false }
        do {
            let session = ODSession.default()
            let node = try ODNode(session: session, type: ODNodeType(kODNodeTypeLocalNodes))
            let record = try node.record(withRecordType: kODRecordTypeUsers, name: NSUserName(), attributes: nil)
            try record.verifyPassword(password)
            return true
        } catch {
            return false
        }
    }

    static func savePassword(_ password: String) -> Bool {
        // [disable-faceid] Never store the macOS login password.
        deletePassword()
        return false
    }

    private static func _unusedSavePassword(_ password: String) -> Bool {
        guard !password.isEmpty, let data = password.data(using: .utf8) else {
            return false
        }

        // Remove old entry if existing
        deletePassword()

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: accountName,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        let status = SecItemAdd(query as CFDictionary, nil)
        return status == errSecSuccess
    }

    static func getPassword() -> String? {
        // [disable-faceid] Wipe any password saved by an earlier version and never return it.
        deletePassword()
        return nil
    }

    private static func _unusedGetPassword() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: accountName,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        guard status == errSecSuccess, let data = item as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    static func deletePassword() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: accountName
        ]
        SecItemDelete(query as CFDictionary)
    }

    static var hasPassword: Bool {
        getPassword() != nil
    }
}
