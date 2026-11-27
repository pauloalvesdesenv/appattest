import UIKit

final class NonceViewController: UIViewController {
    private let viewModel: NonceViewModel

    init(viewModel: NonceViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Nonce"
        navigationItem.largeTitleDisplayMode = .never
        embed(NonceView(viewModel: viewModel))
    }
}
