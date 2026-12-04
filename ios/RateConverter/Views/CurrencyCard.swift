import SwiftUI

/// 一张货币卡片：徽标 + 代码/中文名 + 金额输入 + 单行汇率
struct CurrencyCardView: View {
    let row: CurrencyRow
    @Binding var text: String
    var focus: FocusState<UUID?>.Binding
    let isEditing: Bool
    let canRemove: Bool
    var onRemove: () -> Void

    private var isFocused: Bool { focus.wrappedValue == row.id }

    var body: some View {
        HStack(spacing: 12) {
            CurrencyBadge(code: row.code)

            VStack(alignment: .leading, spacing: 2) {
                Text(row.code)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Text(CurrencyCatalog.name(row.code))
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.sub)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 3) {
                TextField("", text: $text)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .focused(focus, equals: row.id)
                    .accessibilityLabel("\(CurrencyCatalog.name(row.code))金额")

                Text(row.rateText)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            if isEditing {
                Button(action: onRemove) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 19))
                        .foregroundStyle(canRemove ? Theme.muted : Theme.muted.opacity(0.35))
                }
                .buttonStyle(.plain)
                .disabled(!canRemove)
                .accessibilityLabel("移除 \(row.code)")
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cornerRadius)
                .strokeBorder(
                    isFocused ? Theme.accent : Theme.line,
                    lineWidth: isFocused ? 2 : 1
                )
        }
        .contentShape(Rectangle())
        .onTapGesture { focus.wrappedValue = row.id }
        .contextMenu {
            if canRemove {
                Button(role: .destructive, action: onRemove) {
                    Label("移除 \(row.code)", systemImage: "trash")
                }
            }
        }
    }
}
