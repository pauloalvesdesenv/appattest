import UIKit

final class RiskDataCoordinator: Coordinator {
    private let navigationController: UINavigationController

    init(navigationController: UINavigationController) {
        self.navigationController = navigationController
    }

    func start() {
        let viewModel = RiskDataViewModel(service: RiskDataService())
        let controller = RiskDataViewController(viewModel: viewModel)
        navigationController.pushViewController(controller, animated: true)
    }
}
