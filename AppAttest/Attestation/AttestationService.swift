import Combine
import CryptoKit
import DeviceCheck
import Foundation

struct RealAttestation {
    var keyId: String
    var nonce: String
    var attestationObjectBase64: String
    var attestationObjectJson: String
    var decoded: AttestationJSON
}

protocol AttestationServicing {
    func isSupported() -> AnyPublisher<Bool, Never>
    func generateRealKey() -> AnyPublisher<RealAttestation, Error>
    func attest(nonce: String) -> AnyPublisher<RealAttestation, Error>
}

struct AttestationService: AttestationServicing {
    func isSupported() -> AnyPublisher<Bool, Never> {
        Just(DCAppAttestService.shared.isSupported).eraseToAnyPublisher()
    }

    func generateRealKey() -> AnyPublisher<RealAttestation, Error> {
        attest(nonce: UUID().uuidString)
    }

    func attest(nonce: String) -> AnyPublisher<RealAttestation, Error> {
        Future { promise in
            Task {
                do {
                    guard DCAppAttestService.shared.isSupported else {
                        promise(.failure(AttestationUnavailable()))
                        return
                    }
                    let keyId = try await DCAppAttestService.shared.generateKey()
                    let hash = Data(SHA256.hash(data: Data(nonce.utf8)))
                    let attestation = try await DCAppAttestService.shared.attestKey(keyId, clientDataHash: hash)
                    let decoded = try AttestationJSON.decode(cbor: attestation)
                    promise(.success(RealAttestation(
                        keyId: keyId,
                        nonce: nonce,
                        attestationObjectBase64: attestation.base64EncodedString(),
                        attestationObjectJson: try decoded.pretty(),
                        decoded: decoded
                    )))
                } catch {
                    promise(.failure(error))
                }
            }
        }
        .eraseToAnyPublisher()
    }
}

private struct AttestationUnavailable: LocalizedError {
    var errorDescription: String? {
        "App Attest não está disponível neste aparelho."
    }
}
