import Combine
import Foundation

protocol HomeNavigating: AnyObject {
    func open(_ route: SampleRoute)
}

final class HomeViewModel: ObservableObject {
    @Published private(set) var flows: [SampleFlow] = []

    weak var navigator: HomeNavigating?
    private let service: HomeServicing
    private var cancellables = Set<AnyCancellable>()

    init(service: HomeServicing) {
        self.service = service
        service.flows()
            .sink { [weak self] flows in
                self?.flows = flows
            }
            .store(in: &cancellables)
    }

    func select(_ route: SampleRoute) {
        navigator?.open(route)
    }
}
