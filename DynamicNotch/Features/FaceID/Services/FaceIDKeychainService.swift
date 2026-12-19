//
//  FaceIDKeychainService.swift
//  DynamicNotch
//

import Foundation
import Security
import OpenDirectory

nonisolated enum FaceIDKeychainService {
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

    static func saveData(_ data: Data, service: String, account: String) -> Bool {
        guard !data.isEmpty else { return false }

        deleteData(service: service, account: account)

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        let status = SecItemAdd(query as CFDictionary, nil)
        return status == errSecSuccess
    }

    static func getData(service: String, account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        guard status == errSecSuccess, let data = item as? Data else {
            return nil
        }
        return data
    }

    static func deleteData(service: String, account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }

    static func savePassword(_ password: String) -> Bool {
        guard !password.isEmpty, let data = password.data(using: .utf8) else {
            return false
        }
        return saveData(data, service: serviceName, account: accountName)
    }

    static func getPassword() -> String? {
        guard let data = getData(service: serviceName, account: accountName) else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    static func deletePassword() {
        deleteData(service: serviceName, account: accountName)
    }

    static var hasPassword: Bool {
        getPassword() != nil
    }
}
