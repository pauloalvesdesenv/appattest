import Combine
import Foundation

final class FingerprintViewModel: ObservableObject {
    @Published private(set) var identity: DeviceIdentity?
    @Published private(set) var fingerprint = "—"
    @Published private(set) var errorMessage: String?

    private let service: FingerprintServicing
    private var cancellables = Set<AnyCancellable>()
    private var didStart = false

    init(service: FingerprintServicing) {
        self.service = service
    }

    func onAppear() {
        guard !didStart else { return }
        didStart = true
        service.load()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] snapshot in
                self?.identity = snapshot.identity
                self?.fingerprint = snapshot.fingerprint
                self?.errorMessage = snapshot.errorMessage
            }
            .store(in: &cancellables)
    }
}
