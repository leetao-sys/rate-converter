import SwiftUI

/// 搜索并选择要添加的货币
struct AddCurrencyView: View {
    @ObservedObject var model: ConverterModel
    var onPick: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var results: [String] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let candidates = model.availableCurrencies
        guard !trimmed.isEmpty else { return candidates }
        let upper = trimmed.uppercased()
        return candidates.filter {
            $0.contains(upper) || CurrencyCatalog.name($0).contains(trimmed)
        }
    }

    var body: some View {
        NavigationStack {
            List(results, id: \.self) { code in
                Button {
                    onPick(code)
                    dismiss()
                } label: {
                    HStack(spacing: 12) {
                        CurrencyBadge(code: code, size: 30)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(code)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Theme.text)
                            Text(CurrencyCatalog.name(code))
                                .font(.system(size: 12.5))
                                .foregroundStyle(Theme.sub)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "plus.circle")
                            .foregroundStyle(Theme.accent)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .listStyle(.plain)
            .searchable(
                text: $query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "搜索代码或中文名，如 EUR、欧元"
            )
            .navigationTitle("添加货币")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("取消") { dismiss() }
                }
            }
            .overlay {
                if results.isEmpty {
                    ContentUnavailableView(
                        "没有匹配的货币",
                        systemImage: "magnifyingglass",
                        description: Text("试试其他代码或中文名")
                    )
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
