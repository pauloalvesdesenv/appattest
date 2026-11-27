import SwiftUI

struct AttestationView: View {
    @ObservedObject var viewModel: AttestationViewModel

    var body: some View {
        List {
            Section {
                Text(viewModel.supported == false
                     ? "Este aparelho não atesta. A chamada só existe num iPhone físico."
                     : "Ao abrir, o app pede a chave ao Secure Enclave e o objeto à Apple.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if viewModel.supported == true {
                    Button(viewModel.busy ? "Pedindo…" : "Repetir") {
                        viewModel.generateRealKey()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(viewModel.busy)
                }
            }
            if viewModel.busy, viewModel.realKeyId == nil {
                Section {
                    Text("Pedindo pra Apple…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            if let realCallMessage = viewModel.realCallMessage {
                Section {
                    Text(realCallMessage)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            if viewModel.attestationNonce != nil || viewModel.realKeyId != nil || viewModel.attestationObjectBase64 != nil || viewModel.attestationObjectJson != nil {
                Section {
                    if let attestationNonce = viewModel.attestationNonce {
                        FlowValueRow(title: "Nonce", value: attestationNonce)
                    }
                    if let realKeyId = viewModel.realKeyId {
                        FlowValueRow(title: "keyId", value: realKeyId)
                    }
                    if let attestationObjectBase64 = viewModel.attestationObjectBase64 {
                        FlowValueRow(title: "attestationObject", value: attestationObjectBase64)
                    }
                    if let attestationObjectJson = viewModel.attestationObjectJson {
                        FlowValueRow(title: "JSON", value: attestationObjectJson)
                    }
                }
            }
        }
        .task { viewModel.onAppear() }
    }
}
