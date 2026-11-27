import Combine
import Foundation

final class NonceViewModel: ObservableObject {
    @Published private(set) var nonce: String?

    private let service: NonceServicing
    private var cancellables = Set<AnyCancellable>()
    private var didStart = false

    init(service: NonceServicing) {
        self.service = service
    }

    func onAppear() {
        guard !didStart else { return }
        didStart = true
        load()
    }

    func load() {
        service.request()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] nonce in
                self?.nonce = nonce
            }
            .store(in: &cancellables)
    }
}
