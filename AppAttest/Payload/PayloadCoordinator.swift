import UIKit

final class PayloadCoordinator: Coordinator {
    private let navigationController: UINavigationController

    init(navigationController: UINavigationController) {
        self.navigationController = navigationController
    }

    func start() {
        let viewModel = PayloadViewModel(service: PayloadService(
            nonceService: NonceService(),
            attestationService: AttestationService(),
            fingerprintService: FingerprintService(),
            riskDataService: RiskDataService()
        ))
        let controller = PayloadViewController(viewModel: viewModel)
        navigationController.pushViewController(controller, animated: true)
    }
}
