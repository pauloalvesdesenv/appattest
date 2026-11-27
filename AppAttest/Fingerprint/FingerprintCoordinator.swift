import UIKit

final class FingerprintCoordinator: Coordinator {
    private let navigationController: UINavigationController

    init(navigationController: UINavigationController) {
        self.navigationController = navigationController
    }

    func start() {
        let viewModel = FingerprintViewModel(service: FingerprintService())
        let controller = FingerprintViewController(viewModel: viewModel)
        navigationController.pushViewController(controller, animated: true)
    }
}
