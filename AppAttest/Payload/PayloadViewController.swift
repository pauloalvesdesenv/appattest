import UIKit

final class PayloadViewController: UIViewController {
    private let viewModel: PayloadViewModel

    init(viewModel: PayloadViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "JSON completo"
        navigationItem.largeTitleDisplayMode = .never
        embed(PayloadView(viewModel: viewModel))
    }
}
