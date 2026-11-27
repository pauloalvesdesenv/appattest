import Combine
import Foundation

final class PayloadViewModel: ObservableObject {
    @Published private(set) var busy = false
    @Published private(set) var json: String?
    @Published private(set) var errorMessage: String?

    private let service: PayloadServicing
    private var cancellables = Set<AnyCancellable>()
    private var didStart = false

    init(service: PayloadServicing) {
        self.service = service
    }

    func onAppear() {
        guard !didStart else { return }
        didStart = true
        generate()
    }

    func generate() {
        guard !busy else { return }
        busy = true
        errorMessage = nil
        service.generate()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] completion in
                self?.busy = false
                if case .failure(let error) = completion {
                    self?.errorMessage = error.localizedDescription
                }
            } receiveValue: { [weak self] json in
                self?.json = json
            }
            .store(in: &cancellables)
    }
}
