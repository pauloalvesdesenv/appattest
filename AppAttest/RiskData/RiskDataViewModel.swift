import Combine
import Foundation

struct FlowField: Identifiable {
    let id = UUID()
    let title: String
    let value: String
}

final class RiskDataViewModel: ObservableObject {
    @Published private(set) var fields: [FlowField] = []

    private let service: RiskDataServicing
    private var cancellables = Set<AnyCancellable>()
    private var didStart = false

    init(service: RiskDataServicing) {
        self.service = service
    }

    func onAppear() {
        guard !didStart else { return }
        didStart = true
        service.load()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] data in
                self?.fields = [
                    FlowField(title: "Bundle", value: data.bundleId),
                    FlowField(title: "Versão do app", value: data.appVersion),
                    FlowField(title: "Sistema", value: data.osVersion),
                    FlowField(title: "Modelo", value: data.deviceModel),
                    FlowField(title: "Fabricante", value: data.deviceManufacturer),
                    FlowField(title: "Rede", value: data.networkType),
                    FlowField(title: "Operadora", value: data.carrier ?? "—"),
                    FlowField(title: "Latitude", value: data.latitude.map { String($0) } ?? "—"),
                    FlowField(title: "Longitude", value: data.longitude.map { String($0) } ?? "—"),
                    FlowField(title: "Precisão", value: data.accuracy.map { String($0) } ?? "—"),
                    FlowField(title: "Fuso", value: data.timezone),
                    FlowField(title: "Idioma", value: data.language),
                    FlowField(title: "Horário", value: data.deviceTimestamp),
                ]
            }
            .store(in: &cancellables)
    }
}
