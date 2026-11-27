import UIKit

final class FingerprintViewController: UIViewController {
    private let viewModel: FingerprintViewModel

    init(viewModel: FingerprintViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Fingerprint"
        navigationItem.largeTitleDisplayMode = .never
        embed(FingerprintView(viewModel: viewModel))
    }
}
