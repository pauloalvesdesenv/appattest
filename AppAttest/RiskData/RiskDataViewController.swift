import UIKit

final class RiskDataViewController: UIViewController {
    private let viewModel: RiskDataViewModel

    init(viewModel: RiskDataViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Risk Data"
        navigationItem.largeTitleDisplayMode = .never
        embed(RiskDataView(viewModel: viewModel))
    }
}
