#if os(iOS) && DEBUG
import SwiftUI

/// Every screen state and component gallery in one place, so nothing has to be looked up by file:
/// pin this preview in the canvas and browse. Home opens full screen with a Close button, room
/// states and galleries push as they do in the app, and the menu sets the appearance and text size
/// for all of them. A new screen state appears here by itself; a new gallery needs its entry below.
struct PreviewCatalog: View {
    /// When opened from the app's Home, a Close button that goes back to it.
    var close: (() -> Void)? = nil
    @State private var colorScheme: ColorScheme?
    @State private var textSize: DynamicTypeSize?
    @State private var home: HomePreviewState?

    var body: some View {
        NavigationStack {
            List {
                Section("Home") {
                    ForEach(HomePreviewState.allCases) { state in
                        Button(state.rawValue) { home = state }
                    }
                }
                Section("Room") {
                    ForEach(RoomPreviewState.allCases) { state in
                        NavigationLink(state.rawValue) { RoomScreenPreview(state: state, inNavigationStack: false) }
                    }
                }
                ForEach(Self.galleries, id: \.title) { section in
                    Section(section.title) {
                        ForEach(section.entries, id: \.title) { entry in
                            NavigationLink(entry.title) {
                                entry.view()
                                    .navigationTitle(entry.title)
                                    .navigationBarTitleDisplayMode(.inline)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Previews")
            .toolbar {
                if let close {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Close", systemImage: "xmark", action: close)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) { appearanceMenu }
            }
        }
        .catalogAppearance(colorScheme, textSize)
        .fullScreenCover(item: $home) { state in
            state.demo(close: { home = nil })
                .catalogAppearance(colorScheme, textSize)
        }
    }

    private var appearanceMenu: some View {
        Menu("Appearance", systemImage: "textformat.size") {
            Picker("Appearance", selection: $colorScheme) {
                Text("System").tag(ColorScheme?.none)
                Text("Light").tag(ColorScheme?.some(.light))
                Text("Dark").tag(ColorScheme?.some(.dark))
            }
            .pickerStyle(.menu)
            Picker("Text Size", selection: $textSize) {
                Text("System").tag(DynamicTypeSize?.none)
                Text("Extra Extra Extra Large").tag(DynamicTypeSize?.some(.xxxLarge))
                Text("Accessibility 3").tag(DynamicTypeSize?.some(.accessibility3))
                Text("Accessibility 5").tag(DynamicTypeSize?.some(.accessibility5))
            }
            .pickerStyle(.menu)
        }
    }

    private struct Entry {
        let title: String
        let view: () -> AnyView

        init(_ title: String, _ view: @escaping () -> some View) {
            self.title = title
            self.view = { AnyView(view()) }
        }
    }

    private struct GallerySection {
        let title: String
        let entries: [Entry]
    }

    private static let galleries = [
        GallerySection(title: "Home Components", entries: [
            Entry("Room bubbles") { RoomBubbleGallery() },
            Entry("Wobble") { BubbleWobbleGallery() },
        ]),
        GallerySection(title: "Room Components", entries: [
            Entry("Text and file messages") { MessageBubbleGallery() },
            Entry("Files") { FileContentGallery() },
            Entry("Photo bubbles") { PhotoBubbleGallery() },
            Entry("Video bubbles") { VideoBubbleGallery() },
            Entry("Stacks") { MessageStackGallery() },
            Entry("Voice messages") { VoiceMessageGallery() },
            Entry("Message list, unread") { MessageCollectionGallery(unread: 6) },
            Entry("Message list, unread from a new day") { MessageCollectionGallery(unread: 3) },
            Entry("Message list, late message from an earlier day") { MessageCollectionGallery(unread: 0, endsLate: true) },
            Entry("Message list, receiving") { ReceivingMessagesGallery() },
            Entry("Message list, catching up") { CatchingUpMessagesGallery() },
            Entry("Message list, catching up, slow reload") { CatchingUpMessagesGallery(reload: .seconds(3)) },
            Entry("Message list, link preview arriving") { LinkPreviewArrivingGallery() },
            Entry("Voice recorder") { VoicePageGallery() },
            Entry("Invite QR code") { InviteQRCodeGallery() },
            Entry("Background") { RoomBackgroundGallery() },
            Entry("Edit sheet") { RoomEditSheetGallery() },
        ]),
        GallerySection(title: "Shared", entries: [
            Entry("Room deletion") { RoomDeletionGallery() },
        ]),
    ]
}

private extension View {
    /// The catalog's appearance and text size; nil follows the system, or the canvas's settings.
    func catalogAppearance(_ colorScheme: ColorScheme?, _ textSize: DynamicTypeSize?) -> some View {
        preferredColorScheme(colorScheme)
            .transformEnvironment(\.dynamicTypeSize) { size in
                if let textSize { size = textSize }
            }
    }
}

#Preview("Catalog") { PreviewCatalog() }
#endif
