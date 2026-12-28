import AppKit
import SwiftUI

/// Single-line Spotlight pill used only to type personal-dictionary words.
@MainActor
struct DictionaryPanelView: View {
    @Bindable var viewModel: DictionaryPanelViewModel
    @FocusState private var fieldFocused: Bool

    var body: some View {
        chromedBar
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

    @ViewBuilder
    private var chromedBar: some View {
        let bar = searchBar
            .frame(width: DictionaryPanelLayout.width, height: DictionaryPanelLayout.barHeight)
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            bar.glassEffect(.regular, in: Capsule())
        } else {
            fallbackBar(bar)
        }
        #else
        fallbackBar(bar)
        #endif
    }

    private func fallbackBar<Content: View>(_ bar: Content) -> some View {
        bar
            .background(DictionaryVisualEffect())
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(0.38), lineWidth: 0.75)
            )
    }

    private var hasDraft: Bool {
        !viewModel.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var searchBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "text.book.closed")
                .font(.system(size: 22, weight: .regular))
                .foregroundStyle(.primary.opacity(0.72))
            TextField("Personal Dictionary", text: $viewModel.draft)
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
}

/// Light frosted fallback when Liquid Glass is unavailable.
private struct DictionaryVisualEffect: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = .popover
        nsView.blendingMode = .behindWindow
        nsView.state = .active
    }
}

enum DictionaryPanelLayout {
    static let width: CGFloat = 640
    static let barHeight: CGFloat = 58
    static let cornerRadius: CGFloat = 29
}
