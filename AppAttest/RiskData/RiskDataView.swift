import SwiftUI

struct RiskDataView: View {
    @ObservedObject var viewModel: RiskDataViewModel

    var body: some View {
        List {
            Section {
                Text("Contexto do aparelho neste momento. A operadora não é informada pelo iOS atual. Latitude, longitude e precisão pedem permissão de localização.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Section {
                if viewModel.fields.isEmpty {
                    Text("Lendo o aparelho…")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(viewModel.fields) { field in
                        FlowValueRow(title: field.title, value: field.value)
                    }
                }
            }
        }
        .task { viewModel.onAppear() }
    }
}
