import UIKit

final class HomeCoordinator: Coordinator, HomeNavigating {
    private let navigationController: UINavigationController
    private var children: [Coordinator] = []

    init(navigationController: UINavigationController) {
        self.navigationController = navigationController
    }

    func start() {
        let viewModel = HomeViewModel(service: HomeService())
        viewModel.navigator = self
        let controller = HomeViewController(viewModel: viewModel)
        navigationController.setViewControllers([controller], animated: false)
    }

    func open(_ route: SampleRoute) {
        switch route {
        case .fingerprint:
            push(FingerprintCoordinator(navigationController: navigationController))
        case .riskData:
            push(RiskDataCoordinator(navigationController: navigationController))
        case .attestation:
            push(AttestationCoordinator(navigationController: navigationController))
        case .nonce:
            push(NonceCoordinator(navigationController: navigationController))
        case .payload:
            push(PayloadCoordinator(navigationController: navigationController))
        }
    }

    private func push(_ coordinator: Coordinator) {
        children.append(coordinator)
        coordinator.start()
    }
}
