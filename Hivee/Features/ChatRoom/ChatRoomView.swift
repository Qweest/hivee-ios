#if os(iOS)
import AVFoundation
import SwiftUI
import PhotosUI
import QuickLook
import UniformTypeIdentifiers

/// A room opened from Home: its invite as a QR code with a share button, a spinner while the
/// invite is created or someone is connecting, and once connected its messages with the
/// composer. Once the other person has deleted the room, the composer goes and the conversation
/// ends with "Left the room". The room menu clears the messages and deletes the room.
struct ChatRoomView: View {
    let room: Room
    let state: RoomConnectionState
    var messages: [ChatMessage] = []
    var newMessageCount = 0
    /// The messages may be missing some that arrived while the app was away; a reload is coming.
    var isOutdated = false
    var actions = MessageActions()
    /// Creates the room's invite link if it has none; failures are handled by the screen's owner.
    let prepareInvite: () async -> Void
    let deleteRoom: () -> Void
    /// A new name or color for the room, from the edit sheet.
    var updateRoom: (Room) -> Void = { _ in }
    /// Joins the room of a Hivee invite link tapped in a message.
    var openInvite: (URL) -> Void = { _ in }
    /// The room while its deletion waits for confirmation.
    @State private var confirmingDeletion: Room?
    @State private var isConfirmingClear = false
    @State private var isEditing = false
    /// The edit sheet grows out of the name pill.
    @Namespace private var editTransition
    @State private var isComposerFocused = false
    /// Where messages sent from the composer and the Files button start.
    @State private var composerSource: LaunchSource?
    @State private var filesSource: LaunchSource?
    @State private var photosSource: LaunchSource?
    @State private var cameraSource: LaunchSource?
    @State private var voiceSource: LaunchSource?
    @State private var isUsingCamera = false
    /// Why the camera can't open, shown as an alert.
    @State private var cameraProblem: CameraProblem?
    @State private var isPickingPhotos = false
    @State private var pickedPhotos: [PhotosPickerItem] = []
    @State private var sendLaunch: SendLaunch?
    @State private var footerMode = FooterMode.text
    @State private var isPickingFiles = false
    /// Some picked files were left out for being too large.
    @State private var dropsLargeFiles = false
    /// The file open in Quick Look.
    @State private var openFile: URL?
    /// The bottom edge of the screen, in window coordinates: the bar comes from below it.
    @State private var screenBottom: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL

    // The body is split into stages because one long chain of modifiers took the compiler too
    // long to type-check in preview builds.
    var body: some View {
        withBackgroundWork
    }

    /// The room: the conversation or the connection panel, its background, header and edit sheet.
    private var roomScreen: some View {
        ZStack {
            // Once connected: the messages, with the composer pinned to the keyboard.
            if isConnected {
                MessageCollection(messages: messages, newMessageCount: newMessageCount, isOutdated: isOutdated,
                                  hasLeft: state == .left,
                                  retry: actions.retry, delete: actions.delete, download: actions.download,
                                  open: { message in open(message) }, openLink: openLink, seen: actions.seen,
                                  launch: sendLaunch,
                                  bar: Footer(isShown: state == .ready, screenBottom: screenBottom) { bar })
                    .ignoresSafeArea()
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { screenBottom = $0 }
            }
            // The invite or spinner while connecting, centered, and scrolling only when it does
            // not fit (landscape, large text). It stays in place once connected so it can fade
            // out, but no longer takes touches.
            ScrollView {
                ZStack {
                    // Only the height comes from the scroll view's size. Taking the width from it
                    // too made the whole room wider than the screen when a side safe area (the
                    // iPhone Duo's status bar column) arrived, shifting it past the left edge.
                    Color.clear.containerRelativeFrame(.vertical)
                    ConnectionPanel(state: state)
                }
                .frame(maxWidth: .infinity)
            }
            .defaultScrollAnchor(.center, for: .alignment)
            .scrollBounceBehavior(.basedOnSize)
            .scrollEdgeEffectStyle(.soft, for: [.top, .bottom])
            .allowsHitTesting(!isConnected)
        }
        .background { RoomBackground(room: room, isConnected: isConnected).equatable() }
        .navigationTitle(room.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                // The pill itself is the source: a toolbar item in the center slot is not found,
                // and the sheet zoomed out of the middle of the screen.
                RoomTitlePill(name: room.name) { isEditing = true }
                    .matchedTransitionSource(id: Self.editSourceID, in: editTransition)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if isConnected {
                        Button("Clear Messages", systemImage: "eraser", role: .destructive) { isConfirmingClear = true }
                            .disabled(messages.isEmpty)
                            .accessibilityIdentifier("chat-room-clear")
                    }
                    Button("Delete Room", systemImage: "minus.circle", role: .destructive) {
                        if state.asksBeforeDeleting { confirmingDeletion = room } else { deleteRoom() }
                    }
                } label: {
                    Label("Room Options", systemImage: optionsSymbol)
                }
                .accessibilityIdentifier("chat-room-options")
                // On the menu button, so the confirmations come out of it.
                .roomDeletionAlert(for: $confirmingDeletion, style: .dialog) { _ in deleteRoom() }
                .confirmationDialog("Clear Messages?", isPresented: $isConfirmingClear, titleVisibility: .visible) {
                    Button("Clear", role: .destructive) { actions.clear() }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("All messages and files in this room will be removed from this device. The other person keeps their copy.")
                }
            }
        }
        .sheet(isPresented: $isEditing) {
            RoomEditSheet(room: room, update: updateRoom)
                .modifier(EditTransition(namespace: editTransition, sourceID: Self.editSourceID))
        }
        .animation(Motion.gentle(reduceMotion: reduceMotion), value: room.paletteIndex)
    }

    /// Quick Look, the file and photo pickers, and the camera.
    private var withPickers: some View {
        roomScreen
        // The room's other files on this device come along, to swipe between them.
        .quickLookPreview($openFile, in: openableFiles)
        .fileImporter(isPresented: $isPickingFiles, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else { return }
            let picked = Self.files(from: urls)
            if picked.count < min(urls.count, Self.maxFilesPerPick) { dropsLargeFiles = true }
            launch(actions.sendFiles(picked), from: filesSource)
        }
        .photosPicker(isPresented: $isPickingPhotos, selection: $pickedPhotos, maxSelectionCount: Self.maxFilesPerPick,
                      matching: .any(of: [.images, .videos]), preferredItemEncoding: .compatible)
        .onChange(of: pickedPhotos) { _, items in
            guard !items.isEmpty else { return }
            pickedPhotos = []
            Task { await sendMedia(items) }
        }
        .fullScreenCover(isPresented: $isUsingCamera) {
            CameraPicker { capture in Task { await send(capture) } }
                .ignoresSafeArea()
        }
    }

    /// The camera problem, files left out, and the delete confirmation.
    private var withAlerts: some View {
        withPickers
        .alert(cameraProblem?.title ?? "", isPresented: Binding(get: { cameraProblem != nil },
                                                               set: { if !$0 { cameraProblem = nil } }),
               presenting: cameraProblem) { problem in
            if problem == .denied {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                Button("Cancel", role: .cancel) {}
            } else {
                Button("OK", role: .cancel) {}
            }
        } message: { problem in
            Text(problem.message)
        }
        .alert("Some files weren’t added", isPresented: $dropsLargeFiles) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Files larger than 1 GB can’t be sent.")
        }
    }

    /// Creating the invite, loading messages, and the other person leaving.
    private var withBackgroundWork: some View {
        withAlerts
        .task(id: state == .creatingInvite) {
            if state == .creatingInvite { await prepareInvite() }
        }
        .task(id: isConnected) {
            if isConnected { await actions.load() }
        }
        // The other person deleted the room: the keyboard closes as the composer leaves, rather
        // than vanishing with the field, and the bar goes back to the composer, so the voice page
        // stops listening as the bar leaves.
        .onChange(of: state) { _, state in
            guard state == .left else { return }
            isComposerFocused = false
            footerMode = .text
        }
        .accessibilityIdentifier("chat-room")
    }

    /// What the footer holds: its modes, with the composer in the middle. Swiping away from the
    /// composer closes the keyboard and keeps the draft.
    private var bar: some View {
        FooterPages(mode: $footerMode, camera: openCamera, cameraSourceChanged: { cameraSource = $0 },
                    files: { isPickingFiles = true }, filesSourceChanged: { filesSource = $0 },
                    photos: { isPickingPhotos = true }, photosSourceChanged: { photosSource = $0 },
                    sendVoice: { voice in launch(actions.sendVoice(voice).map { [$0] } ?? [], from: voiceSource) },
                    voiceSourceChanged: { voiceSource = $0 }) {
            MessageComposer(send: send, fieldChanged: { composerSource = $0 }, isFocused: $isComposerFocused)
        }
        .onChange(of: footerMode) { _, mode in
            if mode != .text { isComposerFocused = false }
        }
    }

    /// Sends, and has the new bubble start from the field.
    private func send(_ text: String) {
        launch(actions.send(text).map { [$0] } ?? [], from: composerSource)
    }

    /// Has messages just sent start from the control they were sent from, unless Reduce Motion is
    /// on. Each bubble takes the source when it first appears; shortly after, the room lets go of it.
    private func launch(_ messageIDs: [String], from source: LaunchSource?) {
        guard !reduceMotion, !messageIDs.isEmpty, let source, !source.frame.isEmpty else { return }
        sendLaunch = SendLaunch(messageIDs: messageIDs, source: source)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { sendLaunch = nil }
    }

    /// Loads the picked photos and videos, compresses them off the main thread, and sends them in
    /// the order picked, starting from the Gallery button. One that can't be loaded is left out.
    private func sendMedia(_ items: [PhotosPickerItem]) async {
        var ids: [String] = []
        // Photos and videos go in separate commands; each run of one kind is sent together.
        var photos: [PickedPhoto] = []
        var videos: [PickedVideo] = []
        func flush() {
            if !photos.isEmpty { ids += actions.sendPhotos(photos) }
            if !videos.isEmpty { ids += actions.sendVideos(videos) }
            photos = []
            videos = []
        }
        for item in items {
            if item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }) {
                guard let movie = try? await item.loadTransferable(type: PickedMovie.self) else { continue }
                let video = await Task.detached(priority: .userInitiated) { await VideoCompression.compress(movie.url) }.value
                try? FileManager.default.removeItem(at: movie.url)
                guard let video else { continue }
                if !photos.isEmpty { flush() }
                videos.append(video)
            } else {
                guard let data = try? await item.loadTransferable(type: Data.self),
                      let photo = await Task.detached(priority: .userInitiated, operation: { PhotoCompression.compress(data) }).value
                else { continue }
                if !videos.isEmpty { flush() }
                photos.append(photo)
            }
        }
        flush()
        launch(ids, from: photosSource)
    }

    /// Opens the camera, or says why it can't: there is none, or access to it is off. The first
    /// time, iOS asks for access as the camera opens.
    private func openCamera() {
        guard CameraPicker.isAvailable else {
            cameraProblem = .unavailable
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .denied, .restricted: cameraProblem = .denied
        default: isUsingCamera = true
        }
    }

    /// Compresses what the camera took off the main thread and sends it like a picked photo or
    /// video, starting from the Camera button. One that can't be compressed is left out.
    private func send(_ capture: CameraPicker.Capture) async {
        switch capture {
        case .photo(let image):
            guard let photo = await Task.detached(priority: .userInitiated, operation: {
                image.jpegData(compressionQuality: 1).flatMap(PhotoCompression.compress)
            }).value else { return }
            launch(actions.sendPhotos([photo]), from: cameraSource)
        case .video(let url):
            let video = await Task.detached(priority: .userInitiated) { await VideoCompression.compress(url) }.value
            try? FileManager.default.removeItem(at: url)
            guard let video else { return }
            launch(actions.sendVideos([video]), from: cameraSource)
        }
    }

    enum CameraProblem: Equatable {
        case unavailable, denied

        var title: String {
            switch self {
            case .unavailable: "No Camera"
            case .denied: "Camera Access Is Off"
            }
        }

        var message: String {
            switch self {
            case .unavailable: "This device has no camera Hivee can use."
            case .denied: "To take photos and videos to send, allow Hivee to use the camera in Settings."
            }
        }
    }

    /// The room's files that can be opened, oldest first, except that a stack's items come in the
    /// order its strip shows them, so swiping in Quick Look goes the way the strip runs. Voice
    /// messages play in their bubble and are left out, so swiping in Quick Look moves only between
    /// files, photos and videos.
    private var openableFiles: [URL] {
        MessageGroups.leftToRight(messages).compactMap { $0.file?.canOpen == true && $0.file?.voice == nil ? $0.file?.url : nil }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// Opens a file in Quick Look, if its copy is still on this device.
    private func open(_ message: ChatMessage) {
        guard let url = message.file?.url, FileManager.default.fileExists(atPath: url.path) else { return }
        openFile = url
    }

    /// Opens a link tapped in a message: a Hivee invite joins its room, a web link opens in the
    /// in-app browser, and anything else (email) goes to the system.
    private func openLink(_ url: URL) {
        switch url.scheme?.lowercased() {
        case "hivee": openInvite(url)
        case "http", "https": InAppBrowser.open(url)
        default: openURL(url)
        }
    }

    /// At most this many files are sent from one pick; any beyond them are left out silently.
    static let maxFilesPerPick = 5
    /// The largest file the engine sends without a SimpleX badge.
    static let maxFileSize: Int64 = 1024 * 1024 * 1024

    /// The first few picked files that can be sent, with their names and sizes.
    private static func files(from urls: [URL]) -> [PickedFile] {
        urls.prefix(maxFilesPerPick).compactMap { url in
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, Int64(size) <= maxFileSize else {
                return nil
            }
            return PickedFile(url: url, name: url.lastPathComponent, size: Int64(size))
        }
    }

    /// Connected now, or connected until the other person left: the room has messages.
    private var isConnected: Bool { state == .ready || state == .left }


    private var optionsSymbol: String { "ellipsis" }
    private static let editSourceID = "room-edit"
}

/// The edit sheet zooming out of the name pill and back into it; with Reduce Motion, the
/// standard sheet.
private struct EditTransition: ViewModifier {
    let namespace: Namespace.ID
    let sourceID: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content.navigationTransition(.zoom(sourceID: sourceID, in: namespace))
        }
    }
}

/// A spinner while the invite is created or someone is connecting; the QR card and share button
/// while the invite waits; nothing once the room is ready or the other person has left. Each change
/// is a cross-fade on the shared no-bounce spring. Each is centered on its own in the same place,
/// the spinner underneath the card, so neither pushes the other while they cross-fade.
private struct ConnectionPanel: View {
    let state: RoomConnectionState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Metrics {
        static let spacing: CGFloat = 20
    }

    var body: some View {
        ZStack {
            switch state {
            case .creatingInvite:
                GlassActivityIndicator(label: "Creating invite link")
                    .transition(.opacity)
                    .zIndex(0)
            case .invite(let url):
                // Zero blend spacing: the card and the button stay separate glass.
                GlassGroup(spacing: 0) {
                    VStack(spacing: Metrics.spacing) {
                        InviteQRCode(url: url)
                        shareButton(url)
                    }
                }
                .transition(.opacity)
                .zIndex(1)
            case .connecting:
                GlassActivityIndicator(label: "Connecting")
                    .transition(.opacity)
                    .zIndex(0)
            case .ready, .left:
                EmptyView()
            }
        }
        .animation(Motion.gentle(reduceMotion: reduceMotion), value: state)
    }
}

private extension ConnectionPanel {
    func shareButton(_ url: URL) -> some View {
        ShareLink(item: url) {
            Label("Share invitation", systemImage: "square.and.arrow.up")
        }
        .shareButtonStyle()
        .controlSize(.large)
    }
}

/// The bar away below the screen: at 40% of its size, shrunk toward its bottom center, and moved
/// down until its top reaches the screen's bottom edge (the bottom edge plus the bar's height
/// for its bottom), so nothing of it shows, with or without the keyboard. The move is applied
/// after the shrink, so it is not shrunk with it. Only the drawing moves, so the content above
/// does not shift.
private struct BarAway: ViewModifier {
    let isAway: Bool
    /// The screen's bottom edge in window coordinates; zero until measured, when the bar moves
    /// down by its own height instead.
    let screenBottom: CGFloat

    func body(content: Content) -> some View {
        content.visualEffect { [isAway, screenBottom] effect, proxy in
            let frame = proxy.frame(in: .global)
            let drop = max(screenBottom - frame.minY, frame.height)
            return effect
                .scaleEffect(isAway ? BarAway.scale : 1, anchor: .bottom)
                .offset(y: isAway ? drop : 0)
        }
    }

    nonisolated static let scale: CGFloat = 0.4
}

/// The room's footer, pinned above the keyboard, and everything in it. It is always there once
/// the room is connected and keeps its height, so the conversation above never moves when it
/// shows or hides: only its drawing rises from below the bottom edge of the screen or sinks
/// back below it, on a slightly slower version of the shared spring, coming up after a short pause. A room that opens already
/// connected brings it up on appearing. Away, it takes no touches and is hidden from VoiceOver. With Reduce Motion it fades.
private struct Footer<Content: View>: View {
    let isShown: Bool
    let screenBottom: CGFloat
    @ViewBuilder let content: Content
    @State private var isUp = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        content
            .modifier(BarAway(isAway: !isUp && !reduceMotion, screenBottom: screenBottom))
            .opacity(reduceMotion && !isUp ? 0 : 1)
            .allowsHitTesting(isShown)
            .accessibilityHidden(!isShown)
            .onAppear { move(up: isShown) }
            .onChange(of: isShown) { _, isShown in move(up: isShown) }
    }

    /// Coming up waits a moment first; going away starts at once.
    private func move(up: Bool) {
        let animation = reduceMotion ? Motion.reduced : Self.spring
        withAnimation(up ? animation.delay(Self.enterDelay) : animation) { isUp = up }
    }

    private static var enterDelay: TimeInterval { 0.1 }
    /// The shared spring's bounce, a little slower, for the footer's longer journey from below
    /// the screen.
    private static var spring: Animation { .spring(duration: 0.7, bounce: 0.3) }
}

private extension View {
    func shareButtonStyle() -> some View {
        // Prominent styles fill with the app's accent color and draw a white label.
        buttonStyle(.glassProminent)
    }
}

/// The room name centered in the navigation bar on a glass capsule, with a small chevron saying
/// it opens something: tapping it edits the room.
private struct RoomTitlePill: View {
    let name: String
    let edit: () -> Void

    var body: some View {
        Button(action: edit) {
            HStack(spacing: 6) {
                Text(name)
                    .font(.headline)
                    .lineLimit(1)
                Image(systemName: "chevron.down.circle.fill")
                    .font(.subheadline)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.secondary)
            }
            .padding(.leading, 14)
            .padding(.trailing, 10)
            .padding(.vertical, 8)
            .glassEffect(.regular.interactive(), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityHint("Edits the room")
        .accessibilityAddTraits([.isHeader, .isButton])
        .accessibilityIdentifier("chat-room-name")
    }
}

#if DEBUG
private let previewInvite = InviteLink.shareURL(for: "https://smp.example/i#preview-short-link")

private func previewRoom(_ index: Int = 0, name: String? = nil) -> Room {
    let fixture = Room.fixtures(count: index + 1)[index]
    return Room(id: fixture.id, createdAt: fixture.createdAt, name: name ?? fixture.name,
                emoji: fixture.emoji, paletteIndex: fixture.paletteIndex,
                showsBackgroundEmoji: fixture.showsBackgroundEmoji, showsSolidOverlay: fixture.showsSolidOverlay)
}

private let previewMessages = DemoMessages.conversation()
private let previewLongConversation = DemoMessages.conversation(count: 150)

/// The room screen's states with made-up rooms and messages, light ones first and the stress
/// cases last. The preview catalog lists them all.
enum RoomPreviewState: String, CaseIterable, Identifiable {
    case creatingLink = "Creating link"
    case invite = "Invite"
    case connecting = "Connecting"
    case readyEmpty = "Ready, empty"
    case conversation = "Conversation"
    case left = "Other person left"
    /// Walks through the creator's states: creating the link, the link, someone joining, ready
    /// with a conversation, and the other person deleting the room.
    case cycling = "All states, cycling"
    case longName = "Long name"
    case longConversation = "Long conversation"

    var id: Self { self }
}

/// One state of the room screen. Its own previews put it in a navigation stack, as Home does; the
/// catalog pushes it onto the catalog's.
struct RoomScreenPreview: View {
    let state: RoomPreviewState
    var room = previewRoom()
    var inNavigationStack = true
    @State private var cyclingState = RoomConnectionState.creatingInvite

    var body: some View {
        if inNavigationStack {
            NavigationStack { screen }
        } else {
            screen
        }
    }

    @ViewBuilder private var screen: some View {
        switch state {
        case .creatingLink: roomScreen(.creatingInvite)
        case .invite: roomScreen(.invite(previewInvite))
        case .connecting: roomScreen(.connecting)
        case .readyEmpty: roomScreen(.ready)
        case .conversation: roomScreen(.ready, messages: previewMessages)
        case .left: roomScreen(.left, messages: previewMessages)
        case .cycling:
            roomScreen(cyclingState, messages: previewMessages)
                .task {
                    let steps: [RoomConnectionState] = [.invite(previewInvite), .connecting, .ready, .left, .creatingInvite]
                    while !Task.isCancelled {
                        for step in steps {
                            try? await Task.sleep(for: .seconds(2))
                            cyclingState = step
                        }
                    }
                }
        case .longName: roomScreen(.invite(previewInvite), room: previewRoom(name: "Holographic White House"))
        case .longConversation: roomScreen(.ready, messages: previewLongConversation)
        }
    }

    private func roomScreen(_ state: RoomConnectionState, room: Room? = nil, messages: [ChatMessage] = []) -> some View {
        ChatRoomView(room: room ?? self.room, state: state, messages: messages, prepareInvite: {}, deleteRoom: {})
    }
}

#Preview("Creating link") { RoomScreenPreview(state: .creatingLink) }
#Preview("Invite") { RoomScreenPreview(state: .invite) }
#Preview("Connecting") { RoomScreenPreview(state: .connecting) }
#Preview("Ready, empty") { RoomScreenPreview(state: .readyEmpty) }
#Preview("Conversation") { RoomScreenPreview(state: .conversation) }
#Preview("Other person left") { RoomScreenPreview(state: .left) }
#Preview("All states, cycling") { RoomScreenPreview(state: .cycling, room: previewRoom(1)) }
#Preview("Dark, large text", traits: .darkLargeText()) { RoomScreenPreview(state: .conversation, room: previewRoom(2)) }
#Preview("Long name") { RoomScreenPreview(state: .longName) }
#Preview("Long conversation") { RoomScreenPreview(state: .longConversation) }
#endif

#endif
