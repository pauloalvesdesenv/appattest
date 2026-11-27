import SwiftUI

struct NonceView: View {
    @ObservedObject var viewModel: NonceViewModel

    var body: some View {
        List {
            Section {
                Text("Valor aleatório deste pedido. A chamada ao servidor está comentada no service.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Section {
                FlowValueRow(title: "Nonce", value: viewModel.nonce ?? "—")
                Button("Gerar outro") {
                    viewModel.load()
                }
            }
        }
        .task { viewModel.onAppear() }
    }
}
