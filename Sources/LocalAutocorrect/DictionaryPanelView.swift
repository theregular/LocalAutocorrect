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
                    Color(white: 0.80, opacity: 0.72)
                    LinearGradient(
                        stops: [
                            .init(color: Color.white.opacity(0.16), location: 0),
                            .init(color: .clear, location: 0.45)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            }
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(0.75), lineWidth: 1.0)
            )
    }

    private var hasDraft: Bool {
        !viewModel.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var searchBar: some View {
        HStack(spacing: 15) {
            Image(systemName: "text.book.closed")
                .font(.system(size: 23, weight: .regular))
                .frame(width: 24, height: 24)
                .foregroundStyle(Color(white: 0.24).opacity(0.88))
                .blendMode(.plusDarker)
                .shadow(color: Color.white.opacity(0.32), radius: 0, x: 0, y: 0.5)
            ZStack(alignment: .leading) {
                if viewModel.draft.isEmpty {
                    Text("Personal Dictionary")
                        .font(.system(size: 26, weight: .regular))
                        .foregroundStyle(Color(white: 0.24).opacity(0.82))
                        .blendMode(.plusDarker)
                        .shadow(color: Color.white.opacity(0.30), radius: 0, x: 0, y: 0.5)
                        .allowsHitTesting(false)
                }
                TextField("", text: $viewModel.draft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 26, weight: .regular))
                    .foregroundStyle(Color(white: 0.14))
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
                        .foregroundStyle(Color(white: 0.24).opacity(0.72))
                        .frame(width: 22, height: 22)
                        .background(Color.black.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)
                .help("Add words")
            }
        }
        .padding(.horizontal, 20)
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
    static let barHeight: CGFloat = 56
    static let cornerRadius: CGFloat = 28
}
