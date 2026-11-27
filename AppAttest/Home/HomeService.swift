import Combine
import Foundation

enum SampleRoute: Hashable {
    case fingerprint
    case riskData
    case attestation
    case nonce
    case payload
}

struct SampleFlow: Identifiable {
    let route: SampleRoute
    let title: String
    let subtitle: String
    let symbol: String

    var id: SampleRoute { route }

    static let all: [SampleFlow] = [
        SampleFlow(
            route: .fingerprint,
            title: "Fingerprint",
            subtitle: "Hash do UUID que fica no Keychain e continua no aparelho depois de apagar o app.",
            symbol: "touchid"
        ),
        SampleFlow(
            route: .riskData,
            title: "Risk Data",
            subtitle: "Modelo, sistema, rede, idioma e horário deste aparelho no momento do pedido.",
            symbol: "iphone"
        ),
        SampleFlow(
            route: .attestation,
            title: "Attestation",
            subtitle: "Objeto que a Apple emite uma vez, quando a chave nasce neste iPhone.",
            symbol: "checkmark.seal"
        ),
        SampleFlow(
            route: .nonce,
            title: "Nonce",
            subtitle: "Valor de uso único. Amarra a prova a este pedido e não serve de novo.",
            symbol: "number"
        ),
        SampleFlow(
            route: .payload,
            title: "JSON completo",
            subtitle: "Pedido inteiro: fingerprint, risk data, nonce e attestation.",
            symbol: "doc.text"
        ),
    ]
}

protocol HomeServicing {
    func flows() -> AnyPublisher<[SampleFlow], Never>
}

struct HomeService: HomeServicing {
    func flows() -> AnyPublisher<[SampleFlow], Never> {
        Just(SampleFlow.all).eraseToAnyPublisher()
    }
}
