import Combine
import Foundation

protocol NonceServicing {
    func request() -> AnyPublisher<String, Never>
}

struct NonceService: NonceServicing {
    func request() -> AnyPublisher<String, Never> {
        // Chamada fake. Quando a rota existir, troca o retorno pelo publisher abaixo.
        //
        // let url = URL(string: "http://127.0.0.1:8765/v1/challenge")!
        // var request = URLRequest(url: url)
        // request.httpMethod = "POST"
        // request.timeoutInterval = 5
        // request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // request.httpBody = Data(#"{"purpose":"attestation","appId":"56M82K2VN6.com.sicredi.poc.idp"}"#.utf8)
        // return URLSession.shared.dataTaskPublisher(for: request)
        //     .map(\.data)
        //     .tryMap { data -> String in
        //         struct Response: Decodable { var nonce: String?; var challenge: String? }
        //         let parsed = try JSONDecoder().decode(Response.self, from: data)
        //         guard let value = parsed.nonce ?? parsed.challenge, !value.isEmpty else {
        //             throw URLError(.badServerResponse)
        //         }
        //         return value
        //     }
        //     .replaceError(with: UUID().uuidString)
        //     .eraseToAnyPublisher()

        Just(UUID().uuidString).eraseToAnyPublisher()
    }
}
