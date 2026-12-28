import AppKit
import SwiftUI

/// Spotlight-style quick-add bar plus removable saved-word pills.
@MainActor
struct DictionaryPanelView: View {
    @Bindable var viewModel: DictionaryPanelViewModel
    @FocusState private var fieldFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            searchBar
            if showsDetails {
                Divider()
                    .opacity(0.35)
                details
            }
        }
        .frame(width: DictionaryPanelLayout.width)
        .background(Color.clear)
        .clipShape(panelShape)
        .overlay {
            if DictionaryPanelLayout.showsFallbackRim {
                panelShape
                    .strokeBorder(Color.white.opacity(0.38), lineWidth: 0.75)
            }
        }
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

    private var showsDetails: Bool {
        viewModel.confirmation != nil || !viewModel.words.isEmpty
    }

    private var hasDraft: Bool {
        !viewModel.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var panelShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: DictionaryPanelLayout.cornerRadius, style: .continuous)
    }

    private var searchBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "text.book.closed")
                .font(.system(size: 22, weight: .regular))
                .foregroundStyle(.primary.opacity(0.72))
            TextField("Personal Dictionary (comma-separated)", text: $viewModel.draft)
                .textFieldStyle(.plain)
                .font(.system(size: 22, weight: .regular))
                .focused($fieldFocused)
                .onSubmit {
                    viewModel.submit()
                }
            if hasDraft {
                Button {
                    viewModel.submit()
                } label: {
                    Image(systemName: "return")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary.opacity(0.45))
                        .frame(width: 22, height: 22)
                        .background(.primary.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)
                .help("Add words")
            }
        }
        .padding(.horizontal, 20)
        .frame(height: DictionaryPanelLayout.barHeight)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let confirmation = viewModel.confirmation {
                Text(confirmation)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.primary.opacity(0.55))
            }
            if !viewModel.words.isEmpty {
                savedWords
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 14)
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

enum DictionaryPanelLayout {
    static let width: CGFloat = 640
    static let barHeight: CGFloat = 58
    static let cornerRadius: CGFloat = 29
    static let maxPillsHeight: CGFloat = 168
    static let contentWidth: CGFloat = width - 40

    static var showsFallbackRim: Bool {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            return false
        }
        #endif
        return true
    }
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
        let maxWidth = proposal.width ?? DictionaryPanelLayout.contentWidth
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
