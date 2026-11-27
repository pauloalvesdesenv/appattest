import UIKit

final class AttestationCoordinator: Coordinator {
    private let navigationController: UINavigationController

    init(navigationController: UINavigationController) {
        self.navigationController = navigationController
    }

    func start() {
        let viewModel = AttestationViewModel(service: AttestationService())
        let controller = AttestationViewController(viewModel: viewModel)
        navigationController.pushViewController(controller, animated: true)
    }
}
