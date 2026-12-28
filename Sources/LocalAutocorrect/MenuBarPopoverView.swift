import SwiftUI
import TypingIntelligence

/// Compact Control Center-style panel shown from the menu-bar extra.
@MainActor
struct MenuBarPopoverView: View {
    @Bindable var viewModel: MenuBarPopoverViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            typingSection
            polishSection
            utilitiesSection
        }
        .padding(12)
        .frame(width: MenuBarPopoverPresentation.preferredWidth)
        .background(.regularMaterial)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text("LocalAutocorrect")
                    .font(.headline)
                Spacer(minLength: 8)
                statusPill
            }
            Text(viewModel.modelLoadedStatus)
                .font(.caption)
                .foregroundStyle(.secondary)
            if !viewModel.accessibilityGranted {
                Button("Open Accessibility Settings…") {
                    viewModel.performExternalAction(.openAccessibilitySettings)
                }
                .buttonStyle(.borderless)
                .font(.caption)
            }
        }
    }

    private var statusPill: some View {
        Text(viewModel.statusLine)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(statusTint.opacity(0.18), in: Capsule())
            .foregroundStyle(statusTint)
    }

    private var statusTint: Color {
        switch viewModel.statusLine {
        case "Ready":
            return .green
        case "Polishing…":
            return .blue
        case "Paused":
            return .secondary
        case "Accessibility needed":
            return .orange
        default:
            return .secondary
        }
    }

    private var typingSection: some View {
        popoverSection {
            Toggle("Enabled", isOn: enabledBinding)
            Toggle("Auto-Capitalise", isOn: autoCapitaliseBinding)
            Toggle("Autocorrect", isOn: autocorrectBinding)
            Toggle("Fix Double Caps", isOn: doubleCapsBinding)
            Toggle(viewModel.exclusionToggleTitle, isOn: excludeAppBinding)
                .disabled(viewModel.currentAppBundleID == nil)
        }
    }

    private var polishSection: some View {
        popoverSection {
            Text("Polish (⌥⌘V) & Model")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Toggle("One-Shot Polish (⌥⌘V)", isOn: polishShortcutBinding)

            if viewModel.models.isEmpty {
                Text("No models available")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 2)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(viewModel.models, id: \.id) { model in
                        Button {
                            viewModel.selectModel(model)
                        } label: {
                            HStack {
                                Text(model.displayName)
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Spacer(minLength: 8)
                                if model.id == viewModel.activeModelID {
                                    Image(systemName: "checkmark")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Toggle("Keep Model Loaded", isOn: keepModelLoadedBinding)

            VStack(alignment: .leading, spacing: 4) {
                Text("Auto-Unload After")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Picker("Auto-Unload After", selection: idleUnloadBinding) {
                    ForEach(ModelMemoryPolicy.allowedIdleUnloadMinutes, id: \.self) { minutes in
                        Text(MenuBarPopoverPresentation.idleUnloadLabel(minutes: minutes))
                            .tag(minutes)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .disabled(!viewModel.autoUnloadPickerEnabled)
                .opacity(viewModel.autoUnloadPickerEnabled ? 1 : 0.45)
            }

            Button("Unload Model") {
                viewModel.unloadLoadedModel()
            }
            .disabled(!viewModel.unloadButtonEnabled)
        }
    }

    private var utilitiesSection: some View {
        popoverSection {
            Toggle("Debug Logging", isOn: debugLoggingBinding)
            HStack {
                Button("Open Log") {
                    viewModel.performExternalAction(.openDebugLog)
                }
                Button("Open Config") {
                    viewModel.performExternalAction(.openConfigFile)
                }
                Spacer(minLength: 0)
            }
            .buttonStyle(.borderless)
            Text(viewModel.personalDictionaryTitle)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Button {
                viewModel.performExternalAction(.openPersonalDictionary)
            } label: {
                HStack {
                    Text(MenuBarPopoverPresentation.addWordsTitle)
                    Spacer(minLength: 8)
                    Text(MenuBarPopoverPresentation.dictionaryShortcutHint)
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.borderless)
            if !viewModel.ignoredWords.isEmpty {
                dictionaryPills
            }
            Divider()
            Button("Quit LocalAutocorrect") {
                viewModel.performExternalAction(.quit)
            }
            .buttonStyle(.borderless)
        }
    }

    private var dictionaryPills: some View {
        ScrollView {
            DictionaryChipFlowLayout(spacing: 6) {
                ForEach(viewModel.ignoredWords, id: \.self) { word in
                    DictionaryChip(word: word) {
                        viewModel.removeIgnoredWord(word)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: MenuBarPopoverPresentation.dictionaryChipListMaxHeight)
    }

    private func popoverSection<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            content()
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var enabledBinding: Binding<Bool> {
        Binding(
            get: { viewModel.isEnabled },
            set: { viewModel.setEnabled($0) }
        )
    }

    private var autoCapitaliseBinding: Binding<Bool> {
        Binding(
            get: { viewModel.autoCapitaliseSentences },
            set: { viewModel.setAutoCapitaliseSentences($0) }
        )
    }

    private var autocorrectBinding: Binding<Bool> {
        Binding(
            get: { viewModel.autoCorrectSpelling },
            set: { viewModel.setAutoCorrectSpelling($0) }
        )
    }

    private var doubleCapsBinding: Binding<Bool> {
        Binding(
            get: { viewModel.fixDoubleCaps },
            set: { viewModel.setFixDoubleCaps($0) }
        )
    }

    private var excludeAppBinding: Binding<Bool> {
        Binding(
            get: { viewModel.currentAppExcluded },
            set: { viewModel.setCurrentAppExcluded($0) }
        )
    }

    private var polishShortcutBinding: Binding<Bool> {
        Binding(
            get: { viewModel.polishShortcutEnabled },
            set: { viewModel.setPolishShortcutEnabled($0) }
        )
    }

    private var keepModelLoadedBinding: Binding<Bool> {
        Binding(
            get: { viewModel.keepModelLoaded },
            set: { viewModel.setKeepModelLoaded($0) }
        )
    }

    private var idleUnloadBinding: Binding<Int> {
        Binding(
            get: { viewModel.idleUnloadMinutes },
            set: { viewModel.setIdleUnloadMinutes($0) }
        )
    }

    private var debugLoggingBinding: Binding<Bool> {
        Binding(
            get: { viewModel.debugLogging },
            set: { viewModel.setDebugLogging($0) }
        )
    }
}

private struct DictionaryChip: View {
    let word: String
    let onRemove: () -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 4) {
            Text(word)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.primary.opacity(isHovered ? 0.72 : 0.4))
            }
            .buttonStyle(.plain)
            .help("Remove \(word)")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(.primary.opacity(0.08), in: Capsule())
        .onHover { isHovered = $0 }
    }
}

/// Left-to-right wrapping layout for compact dictionary chips.
private struct DictionaryChipFlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(proposal: proposal, subviews: subviews).size
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        let result = arrange(proposal: proposal, subviews: subviews)
        for (index, origin) in result.origins.enumerated() {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y),
                proposal: .unspecified
            )
        }
    }

    private func arrange(
        proposal: ProposedViewSize,
        subviews: Subviews
    ) -> (origins: [CGPoint], size: CGSize) {
        let maxWidth = proposal.width ?? (MenuBarPopoverPresentation.preferredWidth - 44)
        var origins: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var usedWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
            usedWidth = max(usedWidth, x - spacing)
        }

        return (origins, CGSize(width: max(usedWidth, maxWidth), height: y + rowHeight))
    }
}
