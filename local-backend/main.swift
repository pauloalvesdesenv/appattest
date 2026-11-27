import CryptoKit
import Darwin
import Foundation

/// Backend local da POC. Faz o papel do servidor da Sicredi neste Mac.
/// A chave é um par P-256 gerado pelo app, no lugar do Secure Enclave,
/// porque o simulador não consegue falar com a Apple.
let appID = "56M82K2VN6.com.sicredi.poc.idp"
let listenPort: UInt16 = 8765

struct Envelope: Codable {
    var accepted: Bool
    var reason: String
    var checks: [String] = []
    var challengeId: String?
    var challenge: String?
    var counter: Int?
    var keyId: String?
    var mode: String?
}

struct ChallengeBody: Codable {
    var purpose: String
}

struct AttestBody: Codable {
    var challengeId: String
    var keyId: String
    var publicKey: String
    var clientDataHash: String
}

struct AssertBody: Codable {
    var challengeId: String
    var keyId: String
    var clientData: String
    var authenticatorData: String
    var signature: String
}

struct StoredKey: Codable {
    var keyId: String
    var counter: Int
}

struct StateBody: Codable {
    var appId: String
    var keys: [StoredKey]
    var fraudMetric: String
}

struct PendingChallenge {
    var bytes: Data
    var purpose: String
    var used = false
    var created = Date()
}

final class Store {
    private let lock = NSLock()
    private var challenges: [String: PendingChallenge] = [:]
    private var keys: [String: StoredKey] = [:]
    private var publicKeys: [String: Data] = [:]

    func issue(purpose: String) -> (id: String, bytes: Data) {
        lock.lock()
        defer { lock.unlock() }
        let now = Date()
        challenges = challenges.filter { now.timeIntervalSince($0.value.created) < 120 && !$0.value.used }
        let bytes = Data((0..<32).map { _ in UInt8.random(in: .min ... .max) })
        let id = UUID().uuidString
        challenges[id] = PendingChallenge(bytes: bytes, purpose: purpose)
        return (id, bytes)
    }

    func attest(_ body: AttestBody) -> Envelope {
        lock.lock()
        defer { lock.unlock() }
        var checks: [String] = []
        guard var challenge = challenges[body.challengeId] else {
            return Envelope(accepted: false, reason: "Challenge não existe.", checks: ["Challenge recusado."])
        }
        guard !challenge.used else {
            return Envelope(accepted: false, reason: "Challenge já foi usado.", checks: ["Challenge de uso único recusado."])
        }
        guard challenge.purpose == "attestation" else {
            return Envelope(accepted: false, reason: "Esse challenge não é de attestation.", checks: ["Finalidade do challenge não confere."])
        }
        guard Date().timeIntervalSince(challenge.created) < 120 else {
            return Envelope(accepted: false, reason: "Challenge expirado.", checks: ["Prazo de 2 minutos estourou."])
        }
        checks.append("Challenge de attestation existe e ainda não foi usado.")

        guard let publicKey = Data(base64Encoded: body.publicKey),
              let sentKeyID = Data(base64Encoded: body.keyId),
              let sentHash = Data(base64Encoded: body.clientDataHash) else {
            return Envelope(accepted: false, reason: "Base64 inválido.", checks: checks)
        }
        let expectedHash = Data(SHA256.hash(data: challenge.bytes))
        guard sentHash == expectedHash else {
            checks.append("clientDataHash não é o SHA-256 do challenge.")
            return Envelope(accepted: false, reason: "O hash não amarra este challenge.", checks: checks)
        }
        checks.append("clientDataHash é o SHA-256 do challenge.")

        let computedKeyID = Data(SHA256.hash(data: publicKey))
        guard computedKeyID == sentKeyID else {
            checks.append("keyId não é o SHA-256 da chave pública.")
            return Envelope(accepted: false, reason: "keyId não confere com a chave pública.", checks: checks)
        }
        checks.append("keyId é o SHA-256 da chave pública.")
        guard publicKey.count == 65, publicKey.first == 0x04 else {
            return Envelope(accepted: false, reason: "Chave pública fora do formato sem compressão.", checks: checks)
        }
        guard keys[body.keyId] == nil else {
            checks.append("Essa chave pública já está registrada.")
            return Envelope(accepted: false, reason: "Chave já registrada. Attestation repetida não substitui a anterior.", checks: checks)
        }

        challenge.used = true
        challenges[body.challengeId] = challenge
        keys[body.keyId] = StoredKey(keyId: body.keyId, counter: 0)
        publicKeys[body.keyId] = publicKey
        checks.append("Contador gravado como 0.")
        checks.append("Chave pública guardada para as próximas assertions.")
        return Envelope(
            accepted: true,
            reason: "Attestation local aceita. A cadeia de certificados da Apple não entra nesta POC.",
            checks: checks,
            counter: 0,
            keyId: body.keyId,
            mode: "chave local, sem a Apple"
        )
    }

    func assert(_ body: AssertBody) -> Envelope {
        lock.lock()
        defer { lock.unlock() }
        var checks: [String] = []
        guard var challenge = challenges[body.challengeId] else {
            return Envelope(accepted: false, reason: "Challenge não existe.", checks: ["Challenge recusado."])
        }
        guard !challenge.used else {
            checks.append("Challenge de uso único já foi consumido.")
            return Envelope(accepted: false, reason: "Replay: esse challenge já foi usado.", checks: checks)
        }
        guard challenge.purpose == "assertion" else {
            return Envelope(accepted: false, reason: "Esse challenge não é de assertion.", checks: ["Finalidade do challenge não confere."])
        }
        guard Date().timeIntervalSince(challenge.created) < 120 else {
            return Envelope(accepted: false, reason: "Challenge expirado.", checks: ["Prazo de 2 minutos estourou."])
        }
        checks.append("Challenge de assertion existe e ainda não foi usado.")

        guard let clientData = Data(base64Encoded: body.clientData),
              let authenticatorData = Data(base64Encoded: body.authenticatorData),
              let signatureData = Data(base64Encoded: body.signature),
              let stored = keys[body.keyId],
              let publicKeyData = publicKeys[body.keyId] else {
            return Envelope(accepted: false, reason: "Não há attestation aceita para esse keyId, ou o corpo veio inválido.", checks: checks)
        }
        guard clientData.starts(with: challenge.bytes) else {
            checks.append("O clientData não contém o challenge emitido.")
            return Envelope(accepted: false, reason: "Challenge dentro do pedido não confere.", checks: checks)
        }
        checks.append("O clientData começa com o challenge emitido.")

        guard authenticatorData.count >= 37 else {
            return Envelope(accepted: false, reason: "authenticatorData curto demais.", checks: checks)
        }
        let rpID = authenticatorData.prefix(32)
        let expectedRP = Data(SHA256.hash(data: Data(appID.utf8)))
        guard rpID == expectedRP else {
            checks.append("RP ID não é o SHA-256 do App ID \(appID).")
            return Envelope(accepted: false, reason: "App ID não confere.", checks: checks)
        }
        checks.append("RP ID confere com o App ID.")

        let counter = authenticatorData.subdata(in: 33..<37).withUnsafeBytes { raw in
            raw.load(as: UInt32.self).bigEndian
        }
        guard Int(counter) > stored.counter else {
            checks.append("Contador \(counter) não é maior que \(stored.counter).")
            return Envelope(accepted: false, reason: "Replay: contador não subiu.", checks: checks)
        }
        checks.append("Contador \(counter) é maior que \(stored.counter).")

        let clientDataHash = Data(SHA256.hash(data: clientData))
        let nonce = Data(SHA256.hash(data: authenticatorData + clientDataHash))
        guard let signature = try? P256.Signing.ECDSASignature(derRepresentation: signatureData),
              let publicKey = try? P256.Signing.PublicKey(x963Representation: publicKeyData),
              publicKey.isValidSignature(signature, for: nonce) else {
            checks.append("Assinatura não confere com a chave pública guardada.")
            return Envelope(accepted: false, reason: "Assinatura recusada.", checks: checks)
        }
        checks.append("Assinatura confere com a chave pública da attestation.")

        challenge.used = true
        challenges[body.challengeId] = challenge
        keys[body.keyId] = StoredKey(keyId: body.keyId, counter: Int(counter))
        return Envelope(
            accepted: true,
            reason: "Assertion aceita.",
            checks: checks,
            counter: Int(counter),
            keyId: body.keyId,
            mode: "verificada no backend local"
        )
    }

    func state() -> StateBody {
        lock.lock()
        defer { lock.unlock() }
        return StateBody(
            appId: appID,
            keys: keys.values.sorted { $0.keyId < $1.keyId },
            fraudMetric: "Não simulada. Essa chamada é do backend para a Apple, com o receipt."
        )
    }
}

let store = Store()
let encoder: JSONEncoder = {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    return encoder
}()
let decoder = JSONDecoder()

@main
struct Main {
    static func main() {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { fail("socket") }
        var yes: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout.size(ofValue: yes)))
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = listenPort.bigEndian
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bound == 0 else { fail("bind") }
        guard listen(fd, 16) == 0 else { fail("listen") }
        fputs("Backend local em http://127.0.0.1:\(listenPort) appId=\(appID)\n", stderr)
        while true {
            let client = accept(fd, nil, nil)
            if client < 0 { continue }
            handle(client)
            close(client)
        }
    }
}

func handle(_ client: Int32) {
    let data = readRequest(client)
    guard let headerEnd = data.range(of: Data("\r\n\r\n".utf8)) else {
        return
    }
    let head = String(decoding: data[..<headerEnd.lowerBound], as: UTF8.self)
    let lines = head.split(separator: "\r\n", omittingEmptySubsequences: false)
    let parts = lines.first?.split(separator: " ") ?? []
    guard parts.count >= 2 else { return }
    let method = String(parts[0])
    let path = String(parts[1])
    let body = data[headerEnd.upperBound...]
    fputs("\(method) \(path)\n", stderr)

    let (status, payload): (Int, Data)
    switch (method, path) {
    case ("GET", "/v1/health"):
        status = 200
        payload = Data(#"{"ok":true}"#.utf8)
    case ("GET", "/v1/state"):
        status = 200
        payload = (try? encoder.encode(store.state())) ?? Data("{}".utf8)
    case ("POST", "/v1/challenge"):
        status = 200
        payload = respond(challenge(body))
    case ("POST", "/v1/attest"):
        status = 200
        payload = respond(attest(body))
    case ("POST", "/v1/assert"):
        status = 200
        payload = respond(assertCall(body))
    default:
        status = 404
        payload = respond(Envelope(accepted: false, reason: "Caminho não existe."))
    }
    var response = "HTTP/1.1 \(status) \(status == 200 ? "OK" : "Not Found")\r\n"
    response += "Content-Type: application/json\r\n"
    response += "Content-Length: \(payload.count)\r\n"
    response += "Connection: close\r\n\r\n"
    var bytes = Data(response.utf8)
    bytes.append(payload)
    bytes.withUnsafeBytes { raw in
        _ = write(client, raw.baseAddress, raw.count)
    }
}

func challenge(_ body: Data) -> Envelope {
    let purpose = (try? decoder.decode(ChallengeBody.self, from: body))?.purpose ?? ""
    guard purpose == "attestation" || purpose == "assertion" else {
        return Envelope(accepted: false, reason: "purpose precisa ser attestation ou assertion.")
    }
    let issued = store.issue(purpose: purpose)
    return Envelope(
        accepted: true,
        reason: "Challenge de \(purpose) emitido.",
        checks: ["Bytes aleatórios guardados por no máximo 2 minutos.", "Uso único."],
        challengeId: issued.id,
        challenge: issued.bytes.base64EncodedString()
    )
}

func attest(_ body: Data) -> Envelope {
    guard let parsed = try? decoder.decode(AttestBody.self, from: body) else {
        return Envelope(accepted: false, reason: "Corpo da attestation inválido.")
    }
    let decision = store.attest(parsed)
    fputs("attest accepted=\(decision.accepted) \(decision.reason)\n", stderr)
    return decision
}

func assertCall(_ body: Data) -> Envelope {
    guard let parsed = try? decoder.decode(AssertBody.self, from: body) else {
        return Envelope(accepted: false, reason: "Corpo da assertion inválido.")
    }
    let decision = store.assert(parsed)
    fputs("assert accepted=\(decision.accepted) \(decision.reason)\n", stderr)
    return decision
}

func respond(_ envelope: Envelope) -> Data {
    (try? encoder.encode(envelope)) ?? Data("{}".utf8)
}

func readRequest(_ fd: Int32) -> Data {
    var data = Data()
    var buffer = [UInt8](repeating: 0, count: 8192)
    while data.count < 1_000_000 {
        let count = read(fd, &buffer, buffer.count)
        if count > 0 {
            data.append(buffer, count: count)
            if requestReady(data) { break }
        } else if count == 0 {
            break
        } else if errno == EINTR {
            continue
        } else {
            break
        }
    }
    return data
}

func requestReady(_ data: Data) -> Bool {
    guard let headerEnd = data.range(of: Data("\r\n\r\n".utf8)) else { return false }
    let head = String(decoding: data[..<headerEnd.lowerBound], as: UTF8.self)
    let length = head.split(separator: "\r\n").compactMap { line -> Int? in
        let pair = line.split(separator: ":", maxSplits: 1)
        guard pair.count == 2, pair[0].lowercased() == "content-length" else { return nil }
        return Int(pair[1].trimmingCharacters(in: .whitespaces))
    }.first ?? 0
    return data.distance(from: headerEnd.upperBound, to: data.endIndex) >= length
}

func fail(_ what: String) -> Never {
    fputs("\(what): \(String(cString: strerror(errno)))\n", stderr)
    exit(1)
}
