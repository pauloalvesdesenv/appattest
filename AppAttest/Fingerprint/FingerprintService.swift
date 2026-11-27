import Combine
import CryptoKit
import Foundation
import Security

struct InstallMarker: Codable, Equatable {
    var id: String
    var startedAt: Date
    /// Fica verdadeiro quando esta instalação achou um UUID que já estava no Keychain.
    var recoveredKeychainFromPreviousInstall: Bool
}

struct DeviceIdentityState: Codable, Equatable {
    var uuid: String
    var uuidCreatedAt: Date
    var installId: String
    var installStartedAt: Date
    var recoveredFromPreviousInstall: Bool
}

struct FingerprintSnapshot {
    var identity: DeviceIdentity?
    var fingerprint: String
    var errorMessage: String?
}

protocol FingerprintServicing {
    func load() -> AnyPublisher<FingerprintSnapshot, Never>
    func fingerprint() -> AnyPublisher<String, Error>
}

struct FingerprintService: FingerprintServicing {
    func load() -> AnyPublisher<FingerprintSnapshot, Never> {
        Just(makeSnapshot()).eraseToAnyPublisher()
    }

    func fingerprint() -> AnyPublisher<String, Error> {
        Future { promise in
            do {
                let identity = try Self.storedIdentity()
                promise(.success(Self.fingerprint(of: identity.uuid)))
            } catch {
                promise(.failure(error))
            }
        }
        .eraseToAnyPublisher()
    }

    private func makeSnapshot() -> FingerprintSnapshot {
        do {
            let existingInstall = Self.loadInstallMarker()
            let existingIdentity = try KeychainDeviceID.load()

            let install: InstallMarker
            if let existingInstall {
                install = existingInstall
            } else {
                install = InstallMarker(
                    id: UUID().uuidString,
                    startedAt: Date(),
                    recoveredKeychainFromPreviousInstall: existingIdentity != nil
                )
                Self.saveInstallMarker(install)
            }

            let identity = try Self.storedIdentity()
            try Self.writeStateFile(identity: identity, install: install)
            print(
                "POC uuid=\(identity.uuid) install=\(install.id) recovered=\(install.recoveredKeychainFromPreviousInstall)"
            )
            return FingerprintSnapshot(
                identity: identity,
                fingerprint: Self.fingerprint(of: identity.uuid),
                errorMessage: nil
            )
        } catch {
            return FingerprintSnapshot(identity: nil, fingerprint: "—", errorMessage: error.localizedDescription)
        }
    }

    private static func storedIdentity() throws -> DeviceIdentity {
        if let existing = try KeychainDeviceID.load() {
            return existing
        }
        let identity = DeviceIdentity(uuid: UUID().uuidString, createdAt: Date())
        try KeychainDeviceID.save(identity)
        return identity
    }

    private static func fingerprint(of uuid: String) -> String {
        let digest = SHA256.hash(data: Data(uuid.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private static let installKey = "install-marker"

    private static func loadInstallMarker() -> InstallMarker? {
        guard let data = UserDefaults.standard.data(forKey: installKey) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(InstallMarker.self, from: data)
    }

    private static func saveInstallMarker(_ marker: InstallMarker) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(marker) else { return }
        UserDefaults.standard.set(data, forKey: installKey)
    }

    private static func writeStateFile(identity: DeviceIdentity, install: InstallMarker) throws {
        let state = DeviceIdentityState(
            uuid: identity.uuid,
            uuidCreatedAt: identity.createdAt,
            installId: install.id,
            installStartedAt: install.startedAt,
            recoveredFromPreviousInstall: install.recoveredKeychainFromPreviousInstall
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(state)
        let url = try FileManager.default.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        ).appendingPathComponent("poc-state.json")
        try data.write(to: url, options: .atomic)
    }
}

private struct KeychainError: LocalizedError {
    var status: OSStatus

    var errorDescription: String? {
        "Keychain falhou com status \(status)"
    }
}

private enum KeychainDeviceID {
    static let service = "com.sicredi.poc.idp.device-id"
    static let account = "device-uuid"

    static func load() throws -> DeviceIdentity? {
        let query = baseQuery.merging([
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]) { _, new in new }

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess, let data = item as? Data else {
            throw KeychainError(status: status)
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(DeviceIdentity.self, from: data)
    }

    static func save(_ identity: DeviceIdentity) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(identity)

        let update = SecItemUpdate(
            baseQuery as CFDictionary,
            [
                kSecValueData as String: data,
                kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
            ] as CFDictionary
        )
        if update == errSecSuccess {
            return
        }
        if update != errSecItemNotFound {
            throw KeychainError(status: update)
        }

        var add = baseQuery
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(add as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw KeychainError(status: status)
        }
    }

    private static var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: kCFBooleanFalse as Any,
        ]
    }
}
