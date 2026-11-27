import Combine
import Foundation

protocol PayloadServicing {
    func generate() -> AnyPublisher<String, Error>
}

struct PayloadService: PayloadServicing {
    private let nonceService: NonceServicing
    private let attestationService: AttestationServicing
    private let fingerprintService: FingerprintServicing
    private let riskDataService: RiskDataServicing

    init(
        nonceService: NonceServicing,
        attestationService: AttestationServicing,
        fingerprintService: FingerprintServicing,
        riskDataService: RiskDataServicing
    ) {
        self.nonceService = nonceService
        self.attestationService = attestationService
        self.fingerprintService = fingerprintService
        self.riskDataService = riskDataService
    }

    func generate() -> AnyPublisher<String, Error> {
        Future { promise in
            Task {
                do {
                    let nonce = await self.nonceService.request().firstValue()
                    let supported = await self.attestationService.isSupported().firstValue()
                    let attest: DevicePayload.Attest?
                    if supported {
                        let result = try await self.attestationService.attest(nonce: nonce).firstValue()
                        attest = DevicePayload.Attest(
                            keyId: result.keyId,
                            attestationObject: result.attestationObjectBase64,
                            json: result.decoded
                        )
                    } else {
                        attest = nil
                    }
                    let fingerprint = try await self.fingerprintService.fingerprint().firstValue()
                    let riskData = await self.riskDataService.load().firstValue()
                    let payload = DevicePayload(
                        device: DevicePayload.Device(
                            platform: "IOS",
                            fingerprint: fingerprint,
                            attest: attest,
                            riskData: riskData
                        ),
                        proof: DevicePayload.Proof(nonce: nonce)
                    )
                    promise(.success(try payload.json()))
                } catch {
                    promise(.failure(error))
                }
            }
        }
        .eraseToAnyPublisher()
    }
}
