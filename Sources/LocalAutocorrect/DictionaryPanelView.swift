import AppKit
import SwiftUI

/// Spotlight-style quick-add bar plus removable saved-word pills.
@MainActor
struct DictionaryPanelView: View {
    @Bindable var viewModel: DictionaryPanelViewModel
    @FocusState private var fieldFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            searchBar
            if let confirmation = viewModel.confirmation {
                Text(confirmation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
            }
            if !viewModel.words.isEmpty {
                savedWords
            }
        }
        .padding(12)
        .frame(width: DictionaryPanelLayout.width)
        .background(DictionaryVisualEffect())
        .clipShape(RoundedRectangle(cornerRadius: DictionaryPanelLayout.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DictionaryPanelLayout.cornerRadius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.6)
        )
        .onAppear {
            fieldFocused = true
        }
        .onChange(of: viewModel.focusRequestID) { _, _ in
            fieldFocused = true
        }
        .onExitCommand {
            viewModel.onDismiss?()
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "character.book.closed")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 22)
            TextField(
                "Add words separated by commas (e.g. pensi, zid, Qwen)…",
                text: $viewModel.draft
            )
            .textFieldStyle(.plain)
            .font(.system(size: 18, weight: .regular))
            .focused($fieldFocused)
            .onSubmit {
                viewModel.submit()
            }
            Text(viewModel.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Return" : "Add")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.quaternary.opacity(0.7), in: Capsule())
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
    }

    private var savedWords: some View {
        ScrollView {
            DictionaryFlowLayout(spacing: 6) {
                ForEach(viewModel.words, id: \.self) { word in
                    DictionaryWordPill(word: word) {
                        viewModel.remove(word)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: DictionaryPanelLayout.maxPillsHeight)
    }
}

private struct DictionaryWordPill: View {
    let word: String
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            Text(word)
                .font(.caption.weight(.medium))
                .lineLimit(1)
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Remove \(word)")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(.quaternary.opacity(0.75), in: Capsule())
    }
}

/// Native HUD vibrancy behind the SwiftUI content.
private struct DictionaryVisualEffect: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.isEmphasized = true
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = .hudWindow
        nsView.blendingMode = .behindWindow
        nsView.state = .active
    }
}

enum DictionaryPanelLayout {
    static let width: CGFloat = 580
    static let cornerRadius: CGFloat = 18
    static let maxPillsHeight: CGFloat = 168
}

/// Left-to-right wrapping layout for compact dictionary pills.
private struct DictionaryFlowLayout: Layout {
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
        let maxWidth = proposal.width ?? DictionaryPanelLayout.width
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
