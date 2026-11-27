import Foundation

enum AttestationJSON: Encodable {
    case string(String)
    case int(Int64)
    case double(Double)
    case bool(Bool)
    case null
    case bytes(Data)
    case array([AttestationJSON])
    case object([String: AttestationJSON])

    static func decode(cbor data: Data) throws -> AttestationJSON {
        var reader = CBORReader(data: data)
        let value = try reader.read()
        guard reader.isAtEnd else { throw CBORError.trailingBytes }
        return value
    }

    func pretty() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return String(decoding: try encoder.encode(self), as: UTF8.self)
    }

    func encode(to encoder: Encoder) throws {
        switch self {
        case .string(let value):
            var container = encoder.singleValueContainer()
            try container.encode(value)
        case .int(let value):
            var container = encoder.singleValueContainer()
            try container.encode(value)
        case .double(let value):
            var container = encoder.singleValueContainer()
            if value.isFinite {
                try container.encode(value)
            } else {
                try container.encode(String(value))
            }
        case .bool(let value):
            var container = encoder.singleValueContainer()
            try container.encode(value)
        case .null:
            var container = encoder.singleValueContainer()
            try container.encodeNil()
        case .bytes(let data):
            var container = encoder.singleValueContainer()
            try container.encode(data.base64EncodedString())
        case .array(let values):
            var container = encoder.unkeyedContainer()
            for value in values {
                try container.encode(value)
            }
        case .object(let map):
            var container = encoder.container(keyedBy: DynamicCodingKey.self)
            for key in map.keys.sorted() {
                try container.encode(map[key], forKey: DynamicCodingKey(key))
            }
        }
    }
}

private struct DynamicCodingKey: CodingKey {
    var stringValue: String
    var intValue: Int?

    init(_ value: String) {
        stringValue = value
        intValue = nil
    }

    init?(stringValue: String) {
        self.init(stringValue)
    }

    init?(intValue: Int) {
        nil
    }
}

private struct CBORError: LocalizedError {
    var message: String

    static let truncated = CBORError(message: "CBOR incompleto")
    static let unsupported = CBORError(message: "CBOR com um tipo que este leitor não abre")
    static let trailingBytes = CBORError(message: "CBOR tem bytes sobrando")
    static let badText = CBORError(message: "Texto do CBOR não é UTF-8")

    var errorDescription: String? { message }
}

private struct CBORReader {
    let data: Data
    var index = 0

    var isAtEnd: Bool { index >= data.count }

    mutating func read() throws -> AttestationJSON {
        let header = try next()
        let major = header >> 5
        let info = header & 0x1f
        switch major {
        case 0:
            return .int(try fit(argument(info)))
        case 1:
            let magnitude = try argument(info)
            guard magnitude < UInt64(Int64.max) else { throw CBORError.unsupported }
            return .int(-1 - Int64(magnitude))
        case 2:
            return .bytes(try byteString(info))
        case 3:
            let bytes = try textBytes(info)
            guard let text = String(data: bytes, encoding: .utf8) else { throw CBORError.badText }
            return .string(text)
        case 4:
            return .array(try items(info))
        case 5:
            return .object(try map(info))
        case 6:
            _ = try argument(info)
            return try read()
        case 7:
            return try simple(info)
        default:
            throw CBORError.unsupported
        }
    }

    private mutating func byteString(_ info: UInt8) throws -> Data {
        try chunks(info, major: 2)
    }

    private mutating func textBytes(_ info: UInt8) throws -> Data {
        if info != 31 {
            return try take(count(info))
        }
        var collected = Data()
        while try !peekBreak() {
            let header = try next()
            let chunkMajor = header >> 5
            let chunkInfo = header & 0x1f
            guard chunkMajor == 3, chunkInfo != 31 else { throw CBORError.unsupported }
            collected.append(try take(count(chunkInfo)))
        }
        return collected
    }

    private mutating func chunks(_ info: UInt8, major: UInt8) throws -> Data {
        if info != 31 {
            return try take(count(info))
        }
        var collected = Data()
        while try !peekBreak() {
            let header = try next()
            let chunkMajor = header >> 5
            let chunkInfo = header & 0x1f
            guard chunkMajor == major, chunkInfo != 31 else { throw CBORError.unsupported }
            collected.append(try take(count(chunkInfo)))
        }
        return collected
    }

    private mutating func items(_ info: UInt8) throws -> [AttestationJSON] {
        if info == 31 {
            var values: [AttestationJSON] = []
            while true {
                if try peekBreak() { break }
                values.append(try read())
            }
            return values
        }
        let total = try count(info)
        var values: [AttestationJSON] = []
        values.reserveCapacity(total)
        for _ in 0..<total {
            values.append(try read())
        }
        return values
    }

    private mutating func map(_ info: UInt8) throws -> [String: AttestationJSON] {
        var pairs = 0
        let indefinite = info == 31
        if !indefinite {
            pairs = try count(info)
        }
        var values: [String: AttestationJSON] = [:]
        while indefinite ? true : pairs > 0 {
            if indefinite, try peekBreak() { break }
            let key = try read()
            values[try objectKey(key)] = try read()
            if !indefinite { pairs -= 1 }
        }
        return values
    }

    private mutating func simple(_ info: UInt8) throws -> AttestationJSON {
        switch info {
        case 20: return .bool(false)
        case 21: return .bool(true)
        case 22, 23: return .null
        case 25:
            let bits = UInt16(try argument(info))
            return .double(float16(bits))
        case 26:
            let bits = UInt32(try argument(26))
            return .double(Double(Float(bitPattern: bits)))
        case 27:
            let bits = try argument(27)
            return .double(Double(bitPattern: bits))
        default:
            throw CBORError.unsupported
        }
    }

    private mutating func argument(_ info: UInt8) throws -> UInt64 {
        switch info {
        case 0...23:
            return UInt64(info)
        case 24:
            return UInt64(try next())
        case 25:
            let bytes = try take(2)
            return UInt64(bytes[0]) << 8 | UInt64(bytes[1])
        case 26:
            let bytes = try take(4)
            return bytes.reduce(0) { ($0 << 8) | UInt64($1) }
        case 27:
            let bytes = try take(8)
            return bytes.reduce(0) { ($0 << 8) | UInt64($1) }
        default:
            throw CBORError.unsupported
        }
    }

    private mutating func count(_ info: UInt8) throws -> Int {
        let value = try argument(info)
        guard value <= UInt64(Int.max) else { throw CBORError.unsupported }
        return Int(value)
    }

    private func fit(_ value: UInt64) throws -> Int64 {
        guard value <= UInt64(Int64.max) else { throw CBORError.unsupported }
        return Int64(value)
    }

    private func objectKey(_ value: AttestationJSON) throws -> String {
        switch value {
        case .string(let text):
            return text
        case .int(let number):
            return String(number)
        case .bytes(let data):
            return data.base64EncodedString()
        default:
            throw CBORError.unsupported
        }
    }

    private mutating func peekBreak() throws -> Bool {
        guard let byte = data[safe: index] else { throw CBORError.truncated }
        guard byte == 0xff else { return false }
        index += 1
        return true
    }

    private mutating func next() throws -> UInt8 {
        guard let byte = data[safe: index] else { throw CBORError.truncated }
        index += 1
        return byte
    }

    private mutating func take(_ count: Int) throws -> Data {
        guard count >= 0, index + count <= data.count else { throw CBORError.truncated }
        let slice = data.subdata(in: index..<(index + count))
        index += count
        return slice
    }

    private func float16(_ bits: UInt16) -> Double {
        let sign = (bits & 0x8000) == 0 ? 1.0 : -1.0
        let exponent = (bits & 0x7c00) >> 10
        let fraction = bits & 0x03ff
        if exponent == 0 {
            return sign * Double(fraction) * exp2(-24)
        }
        if exponent == 31 {
            return fraction == 0 ? sign * Double.infinity : Double.nan
        }
        return sign * (1 + Double(fraction) / 1024) * exp2(Double(exponent) - 15)
    }
}

private extension Data {
    subscript(safe index: Int) -> UInt8? {
        guard index >= 0, index < count else { return nil }
        return self[index]
    }
}
