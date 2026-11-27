import Foundation

struct DevicePayload: Encodable {
    var device: Device
    var proof: Proof

    func json() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(self)
        return String(decoding: data, as: UTF8.self)
    }

    struct Device: Encodable {
        var platform: String
        var fingerprint: String
        var attest: Attest?
        var riskData: RiskData

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(platform, forKey: .platform)
            try container.encode(fingerprint, forKey: .fingerprint)
            try container.encode(attest, forKey: .attest)
            try container.encode(riskData, forKey: .riskData)
        }

        private enum CodingKeys: String, CodingKey {
            case platform, fingerprint, attest, riskData
        }
    }

    struct Attest: Encodable {
        var keyId: String
        var attestationObject: String
        var json: AttestationJSON
    }

    struct RiskData: Encodable {
        var bundleId: String
        var appVersion: String
        var osVersion: String
        var deviceModel: String
        var deviceManufacturer: String
        var networkType: String
        var carrier: String?
        var latitude: Double?
        var longitude: Double?
        var accuracy: Double?
        var timezone: String
        var language: String
        var deviceTimestamp: String

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(bundleId, forKey: .bundleId)
            try container.encode(appVersion, forKey: .appVersion)
            try container.encode(osVersion, forKey: .osVersion)
            try container.encode(deviceModel, forKey: .deviceModel)
            try container.encode(deviceManufacturer, forKey: .deviceManufacturer)
            try container.encode(networkType, forKey: .networkType)
            try container.encode(carrier, forKey: .carrier)
            try container.encode(latitude, forKey: .latitude)
            try container.encode(longitude, forKey: .longitude)
            try container.encode(accuracy, forKey: .accuracy)
            try container.encode(timezone, forKey: .timezone)
            try container.encode(language, forKey: .language)
            try container.encode(deviceTimestamp, forKey: .deviceTimestamp)
        }

        private enum CodingKeys: String, CodingKey {
            case bundleId, appVersion, osVersion, deviceModel, deviceManufacturer
            case networkType, carrier, latitude, longitude, accuracy
            case timezone, language, deviceTimestamp
        }
    }

    struct Proof: Encodable {
        var nonce: String
    }
}
