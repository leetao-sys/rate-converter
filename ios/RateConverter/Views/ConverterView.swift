import SwiftUI

struct ConverterView: View {
    @StateObject private var model = ConverterModel()
    @FocusState private var focusedID: UUID?
    @State private var showingAdd = false
    @State private var showingStatusDetail = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(model.rows) { row in
                        CurrencyCardView(
                            row: row,
                            text: binding(for: row),
                            focus: $focusedID,
                            isEditing: model.isEditing,
                            canRemove: model.canRemove,
                            onRemove: { model.remove(row.id) }
                        )
                    }
                    addButton
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 12)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.page)
            .refreshable { await model.refresh() }
            .navigationTitle("汇率换算")
            .safeAreaInset(edge: .bottom) { statusBar }
            .toolbar { toolbarContent }
            .sheet(isPresented: $showingAdd) {
                AddCurrencyView(model: model) { code in
                    model.add(code)
                }
            }
            .task { await model.bootstrap() }
            .task { await model.runAutoRefresh() }
            .onChange(of: focusedID) { oldValue, _ in
                // 离开输入框时把表达式换算成结果（对应桌面版的 Commit）
                if let oldValue { model.commit(oldValue) }
            }
            .onChange(of: scenePhase) { _, phase in
                // 从后台切回来时，如果上次拉取失败或数据太旧就补一次
                if phase == .active, model.shouldRefreshOnActivate {
                    Task { await model.refresh() }
                }
            }
            .alert("汇率状态", isPresented: $showingStatusDetail) {
                Button("好", role: .cancel) {}
            } message: {
                Text(model.statusDetail)
            }
        }
    }

    // MARK: - 子视图

    private var addButton: some View {
        Button {
            focusedID = nil
            showingAdd = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .semibold))
                Text("添加货币")
                    .font(.system(size: 14))
            }
            .foregroundStyle(Theme.sub)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(
                        Theme.muted.opacity(0.7),
                        style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])
                    )
            }
        }
        .buttonStyle(.plain)
        .padding(.top, 2)
    }

    private var statusBar: some View {
        HStack(spacing: 6) {
            if model.isFetching {
                ProgressView().controlSize(.mini)
            }
            Text(model.statusText)
                .font(.system(size: 11.5))
                .foregroundStyle(color(for: model.statusTone))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(.bar)
        .contentShape(Rectangle())
        .onLongPressGesture { showingStatusDetail = true }
        .accessibilityHint("长按查看详情")
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button {
                Task { await model.refresh() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .rotationEffect(.degrees(model.isFetching ? 360 : 0))
                    .animation(
                        model.isFetching
                            ? .linear(duration: 0.9).repeatForever(autoreverses: false)
                            : .default,
                        value: model.isFetching
                    )
            }
            .disabled(model.isFetching)
            .accessibilityLabel("刷新汇率")

            Button(model.isEditing ? "完成" : "编辑") {
                withAnimation(.easeInOut(duration: 0.2)) {
                    model.isEditing.toggle()
                }
                if model.isEditing { focusedID = nil }
            }
        }

        // 数字键盘上方的工具条：切换货币、输入运算符、清空
        ToolbarItemGroup(placement: .keyboard) {
            Button { moveFocus(-1) } label: { Image(systemName: "chevron.up") }
                .accessibilityLabel("上一个货币")
            Button { moveFocus(+1) } label: { Image(systemName: "chevron.down") }
                .accessibilityLabel("下一个货币")

            Spacer()

            ForEach(["+", "−", "×", "÷"], id: \.self) { symbol in
                Button(symbol) { insertOperator(symbol) }
            }

            Spacer()

            Button("清空") {
                if let id = focusedID { model.clear(id) }
            }
            Button("完成") { focusedID = nil }
        }
    }

    // MARK: - 辅助

    private func binding(for row: CurrencyRow) -> Binding<String> {
        Binding(
            get: { model.rows.first(where: { $0.id == row.id })?.text ?? "" },
            set: { model.setAmount($0, for: row.id) }
        )
    }

    private func moveFocus(_ delta: Int) {
        guard
            let current = focusedID,
            let index = model.rows.firstIndex(where: { $0.id == current }),
            !model.rows.isEmpty
        else { return }
        let count = model.rows.count
        let next = ((index + delta) % count + count) % count
        focusedID = model.rows[next].id
    }

    private func insertOperator(_ symbol: String) {
        guard let id = focusedID else { return }
        let value: String
        switch symbol {
        case "×": value = "*"
        case "÷": value = "/"
        case "−": value = "-"
        default: value = symbol
        }
        model.append(value, to: id)
    }

    private func color(for tone: StatusTone) -> Color {
        switch tone {
        case .normal: return Theme.muted
        case .warn: return Theme.warn
        case .error: return Theme.error
        }
    }
}

#Preview {
    ConverterView()
}
