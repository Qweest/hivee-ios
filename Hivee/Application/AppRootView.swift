#if os(iOS)
import SwiftUI

struct AppRootView: View {
    @ObservedObject var messaging: MessagingService
    @ObservedObject var engine: EngineRuntime
    @State private var path: [UUID] = []
    @State private var transitionRoomID: UUID?
    @Namespace private var roomTransition
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack(path: $path) {
            HomeView(rooms: messaging.rooms, transitionNamespace: roomTransition,
                     transitionRoomID: transitionRoomID, addRoom: messaging.addRoom) { room in
                guard path.isEmpty else { return }
                transitionRoomID = room.id
                path.append(room.id)
            }
            .allowsHitTesting(messaging.ready)
            .overlay { startupStatus }
            .navigationDestination(for: UUID.self) { id in
                if let room = messaging.rooms.rooms.first(where: { $0.id == id }) {
                    let chat = ChatView(room: room, conversation: messaging.conversation(id),
                        connectionState: messaging.states[id] ?? .creating,
                        retryInvitation: { messaging.retry(id) })
                    Group {
                        if !reduceMotion { chat.navigationTransition(.zoom(sourceID: id, in: roomTransition)) }
                        else { chat }
                    }
                    .task { await messaging.loadHistory(id) }
                }
            }
        }
        .onOpenURL(perform: messaging.openURL)
        .onChange(of: messaging.destination) { _, id in
            guard let id else { return }
            transitionRoomID = nil
            path = [id]
            messaging.destination = nil
        }
        .alert("Messaging needs attention", isPresented: Binding(get: { messaging.error != nil }, set: { if !$0 { messaging.error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(messaging.error ?? "") }
    }

    @ViewBuilder private var startupStatus: some View {
        if let message = messaging.storageFailure {
            ContentUnavailableView("Saved rooms unavailable", systemImage: "exclamationmark.folder", description: Text(message))
        } else if case let .failed(message) = engine.state {
            ContentUnavailableView {
                Label("Messaging unavailable", systemImage: "exclamationmark.bubble")
            } description: { Text(message) } actions: {
                Button("Try again") { engine.retryStartup() }.buttonStyle(.borderedProminent)
            }
        } else if !messaging.ready {
            ProgressView("Starting messaging")
                .padding().background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
        }
    }
}
#endif
