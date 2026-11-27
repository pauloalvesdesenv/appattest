import UIKit

final class AttestationViewController: UIViewController {
    private let viewModel: AttestationViewModel

    init(viewModel: AttestationViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Attestation"
        navigationItem.largeTitleDisplayMode = .never
        embed(AttestationView(viewModel: viewModel))
    }
}
