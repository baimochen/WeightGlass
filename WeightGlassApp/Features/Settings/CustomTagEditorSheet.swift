import SwiftData
import SwiftUI
import WeightCore

/// 可复用的自定义标签创建弹窗（支持标签名称与图标选择）
struct CustomTagEditorSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let existingTagTitles: Set<String>
    var onCreated: ((String) -> Void)?

    @State private var name: String = ""
    @State private var selectedSymbol: String = TagDefinition.customSymbolOptions.first ?? "tag.fill"
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("标签名称") {
                    TextField("例如：生酮日、轻断食、夜跑后", text: $name)
                        .onChange(of: name) { _, _ in
                            errorMessage = nil
                        }
                    if let errorMessage {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }

                Section("选择图标") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: 10)], spacing: 10) {
                        ForEach(TagDefinition.customSymbolOptions, id: \.self) { symbol in
                            let isSelected = selectedSymbol == symbol
                            Button {
                                selectedSymbol = symbol
                            } label: {
                                Image(systemName: symbol)
                                    .font(.title3)
                                    .frame(width: 44, height: 44)
                                    .background(
                                        isSelected ? Color.teal.opacity(0.22) : Color(.tertiarySystemFill),
                                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    )
                                    .foregroundStyle(isSelected ? .teal : .primary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("新建自定义标签")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .buttonStyle(.glass)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("添加") {
                        saveCustomTag()
                    }
                    .buttonStyle(.glassProminent)
                    .tint(.teal)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func saveCustomTag() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if existingTagTitles.contains(trimmed) {
            errorMessage = "该标签名称已存在"
            return
        }

        let custom = StoredCustomTag(name: trimmed, systemImage: selectedSymbol)
        modelContext.insert(custom)
        try? modelContext.save()
        onCreated?(trimmed)
        dismiss()
    }
}
