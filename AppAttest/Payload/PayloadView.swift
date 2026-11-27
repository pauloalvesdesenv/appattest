import SwiftUI

struct PayloadView: View {
    @ObservedObject var viewModel: PayloadViewModel

    var body: some View {
        List {
            Section {
                Text("Junta fingerprint, risk data, nonce e, neste iPhone, o attestation object.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button(viewModel.busy ? "Gerando…" : "Gerar de novo") {
                    viewModel.generate()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(viewModel.busy)
            }
            if viewModel.busy, viewModel.json == nil {
                Section {
                    Text("Montando o JSON…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            if let errorMessage = viewModel.errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }
            if let json = viewModel.json {
                Section {
                    FlowValueRow(title: "JSON", value: json)
                }
            }
        }
        .task { viewModel.onAppear() }
    }
}
