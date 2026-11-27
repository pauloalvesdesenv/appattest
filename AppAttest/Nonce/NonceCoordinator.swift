import UIKit

final class NonceCoordinator: Coordinator {
    private let navigationController: UINavigationController

    init(navigationController: UINavigationController) {
        self.navigationController = navigationController
    }

    func start() {
        let viewModel = NonceViewModel(service: NonceService())
        let controller = NonceViewController(viewModel: viewModel)
        navigationController.pushViewController(controller, animated: true)
    }
}
