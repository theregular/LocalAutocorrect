import AppKit
import SwiftUI

/// Single-line Spotlight pill used only to type personal-dictionary words.
@MainActor
struct DictionaryPanelView: View {
    @Bindable var viewModel: DictionaryPanelViewModel
    @FocusState private var fieldFocused: Bool

    var body: some View {
        frostedBar
            .environment(\.colorScheme, .light)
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

    private var frostedBar: some View {
        searchBar
            .frame(width: DictionaryPanelLayout.width, height: DictionaryPanelLayout.barHeight)
            .background {
                ZStack {
                    DictionaryVisualEffect()
                    Color(white: 0.85, opacity: 0.62)
                    LinearGradient(
                        colors: [Color.white.opacity(0.22), .clear],
                        startPoint: .top,
                        endPoint: .center
                    )
                }
            }
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(0.65), lineWidth: 1.0)
            )
    }

    private var hasDraft: Bool {
        !viewModel.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var searchBar: some View {
        HStack(spacing: 14) {
            Image(systemName: "text.book.closed")
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(Color.black.opacity(0.62))
                .blendMode(.plusDarker)
                .shadow(color: .white.opacity(0.25), radius: 0, x: 0, y: 0.5)
            ZStack(alignment: .leading) {
                if viewModel.draft.isEmpty {
                    Text("Personal Dictionary")
                        .font(.system(size: 26, weight: .regular))
                        .foregroundStyle(Color.black.opacity(0.56))
                        .blendMode(.plusDarker)
                        .shadow(color: .white.opacity(0.25), radius: 0, x: 0, y: 0.5)
                        .allowsHitTesting(false)
                }
                TextField("", text: $viewModel.draft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 26, weight: .regular))
                    .foregroundStyle(Color.black.opacity(0.78))
                    .blendMode(.plusDarker)
                    .focused($fieldFocused)
                    .accessibilityLabel("Personal Dictionary")
                    .onSubmit {
                        viewModel.submit()
                    }
            }
            if hasDraft {
                Button {
                    viewModel.submit()
                } label: {
                    Image(systemName: "return")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.black.opacity(0.45))
                        .frame(width: 22, height: 22)
                        .background(Color.black.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)
                .help("Add words")
            }
        }
        .padding(.horizontal, 22)
        .frame(height: DictionaryPanelLayout.barHeight)
    }
}

/// Behind-window frosted blur that stays bright even over dark apps.
private struct DictionaryVisualEffect: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        applySpotlightAppearance(to: view)
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        applySpotlightAppearance(to: nsView)
    }

    private func applySpotlightAppearance(to view: NSVisualEffectView) {
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        view.appearance = NSAppearance(named: .aqua)
    }
}

enum DictionaryPanelLayout {
    static let width: CGFloat = 640
    static let barHeight: CGFloat = 58
    static let cornerRadius: CGFloat = 29
}
