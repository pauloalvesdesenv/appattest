import SwiftUI
import UIKit

struct FlowValueRow: View {
    let title: String
    let value: String

    @State private var copied = false

    private var canCopy: Bool {
        !value.isEmpty && value != "—"
    }

    var body: some View {
        Button {
            copy()
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(title)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    if copied {
                        Text("Copiado")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.green)
                    }
                }
                Text(value)
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!canCopy)
        .accessibilityHint(canCopy ? "Copia o valor" : "")
    }

    private func copy() {
        guard canCopy else { return }
        UIPasteboard.general.string = value
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            copied = false
        }
    }
}
