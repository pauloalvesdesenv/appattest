import SwiftUI

struct FingerprintView: View {
    @ObservedObject var viewModel: FingerprintViewModel

    var body: some View {
        List {
            Section {
                Text("SHA-256 do UUID gravado no Keychain. Apagar o app não apaga o UUID, então este hash volta igual na próxima instalação.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Section {
                FlowValueRow(title: "Fingerprint", value: viewModel.fingerprint)
                FlowValueRow(title: "UUID no Keychain", value: viewModel.identity?.uuid ?? "—")
            }
            if let errorMessage = viewModel.errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }
        }
        .task { viewModel.onAppear() }
    }
}
