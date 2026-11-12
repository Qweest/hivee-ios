#if os(iOS)
import SwiftUI

/// A room opened from Home. There is no messaging yet: the screen shows the room's identity
/// and its actions over the room background.
struct ChatRoomView: View {
    let room: Room
    let deleteRoom: () -> Void
    @State private var confirmsDeletion = false

    var body: some View {
        RoomBackground(room: room)
            .navigationTitle(room.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    RoomTitlePill(name: room.name)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Delete Room", systemImage: "trash", role: .destructive) {
                            confirmsDeletion = true
                        }
                    } label: {
                        Label("Room Options", systemImage: optionsSymbol)
                    }
                    .accessibilityIdentifier("chat-room-options")
                }
            }
            .alert("Delete “\(room.name)”?", isPresented: $confirmsDeletion) {
                Button("Delete", role: .destructive, action: deleteRoom)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This room will be removed from this device.")
            }
            .accessibilityIdentifier("chat-room")
    }

    private var optionsSymbol: String {
        if #available(iOS 26, *) { "ellipsis" } else { "ellipsis.circle" }
    }
}

/// The room name centered in the navigation bar on a glass capsule.
private struct RoomTitlePill: View {
    let name: String

    var body: some View {
        surface
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(name)
            .accessibilityAddTraits(.isHeader)
    }

    private var title: some View {
        Text(name)
            .font(.headline)
            .lineLimit(1)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
    }

    @ViewBuilder
    private var surface: some View {
        if #available(iOS 26, *) {
            title.glassEffect(.regular, in: .capsule)
        } else {
            title.background(.regularMaterial, in: Capsule())
        }
    }
}

#if DEBUG
#Preview("Room") {
    NavigationStack {
        ChatRoomView(room: Room.fixtures(count: 1)[0], deleteRoom: {})
    }
}

#Preview("Dark") {
    NavigationStack {
        ChatRoomView(room: Room.fixtures(count: 3)[2], deleteRoom: {})
    }
    .preferredColorScheme(.dark)
}

#Preview("Long name / large text") {
    let fixture = Room.fixtures(count: 1)[0]
    NavigationStack {
        ChatRoomView(room: Room(id: fixture.id, createdAt: fixture.createdAt, name: "Holographic White House",
                                emoji: fixture.emoji, paletteIndex: fixture.paletteIndex), deleteRoom: {})
    }
    .environment(\.dynamicTypeSize, .accessibility3)
}
#endif

#endif
