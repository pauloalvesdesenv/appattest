import Combine
import Foundation

final class AttestationViewModel: ObservableObject {
    @Published private(set) var supported: Bool?
    @Published private(set) var busy = false
    @Published private(set) var realKeyId: String?
    @Published private(set) var realCallMessage: String?
    @Published private(set) var attestationObjectBase64: String?
    @Published private(set) var attestationObjectJson: String?
    @Published private(set) var attestationNonce: String?

    private let service: AttestationServicing
    private var cancellables = Set<AnyCancellable>()
    private var didStart = false

    init(service: AttestationServicing) {
        self.service = service
    }

    func onAppear() {
        guard !didStart else { return }
        didStart = true
        service.isSupported()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] supported in
                guard let self else { return }
                self.supported = supported
                if supported == false {
                    if self.realCallMessage == nil {
                        self.realCallMessage = "Este simulador não atesta. A chamada real só existe num iPhone, com a capability App Attest no App ID."
                    }
                    return
                }
                if self.realKeyId == nil {
                    self.generateRealKey()
                }
            }
            .store(in: &cancellables)
    }

    func generateRealKey() {
        guard supported == true else {
            realCallMessage = "App Attest não está disponível neste aparelho. Use um iPhone físico."
            return
        }
        guard !busy else { return }
        busy = true
        realKeyId = nil
        realCallMessage = nil
        attestationObjectBase64 = nil
        attestationObjectJson = nil
        attestationNonce = nil
        service.generateRealKey()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] completion in
                self?.busy = false
                if case .failure(let error) = completion {
                    self?.realCallMessage = error.localizedDescription
                }
            } receiveValue: { [weak self] result in
                self?.realKeyId = result.keyId
                self?.attestationNonce = result.nonce
                self?.attestationObjectBase64 = result.attestationObjectBase64
                self?.attestationObjectJson = result.attestationObjectJson
                self?.realCallMessage = "Attestation object veio da Apple. O nonce abaixo entrou no hash."
            }
            .store(in: &cancellables)
    }
}
