import PhotosUI
import SwiftUI

/// Couple chat. Messages are scoped to the couple by the server (RLS) and are NOT end-to-end encrypted.
struct ChatView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @State private var model: ChatViewModel
    @FocusState private var composerFocused: Bool
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var viewerItem: MediaViewerItem?
    @State private var reportTarget: ChatMessage?
    @State private var reportNotice: String?

    init() { _model = State(initialValue: ChatViewModel()) }
    fileprivate init(preview: ChatViewModel) { _model = State(initialValue: preview) }

    private var partner: String { session.partnerName ?? L("Your partner") }
    private var isPaired: Bool { if case .active = session.pairingStatus { return true } else { return false } }

    private struct RunKey: Equatable { let coupleID: UUID?; let foreground: Bool }
    private var runKey: RunKey {
        if case .active(let id, _, _) = session.pairingStatus { return RunKey(coupleID: id, foreground: scenePhase == .active) }
        return RunKey(coupleID: nil, foreground: false)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !isPaired {
                    Spacer()
                    StateMessageView(systemImage: "heart.circle", title: "Invite your partner to start chatting",
                                     message: "Chat opens once you're paired. Only the two of you can read it.",
                                     actionTitle: "Invite your partner") { session.go(.invitePartner) }
                    Spacer()
                } else {
                    content
                    composer
                }
            }
            .background(AmbientBackground())
            .navigationTitle(isPaired ? partner : L("Chat"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .task(id: runKey) {
            if runKey.coupleID != nil, runKey.foreground { await model.run(session: session) }
            else if runKey.coupleID == nil { model.reset() }
        }
        .onDisappear { model.stopMedia() }
        .fullScreenCover(item: $viewerItem) { MediaViewerScreen(item: $0) }
        .confirmationDialog("Why are you reporting this?", isPresented: Binding(get: { reportTarget != nil }, set: { if !$0 { reportTarget = nil } }), titleVisibility: .visible) {
            ForEach(ReportReason.allCases) { reason in
                Button(reason.title) { submitReport(reason) }
            }
            Button("Cancel", role: .cancel) { reportTarget = nil }
        } message: {
            Text("Your report goes to the Couplion team. Your partner isn't told.")
        }
        .alert(reportNotice ?? "", isPresented: Binding(get: { reportNotice != nil }, set: { if !$0 { reportNotice = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .onChange(of: model.coupleEnded) { _, ended in
            if ended { Task { await session.refreshPairing() }; model.coupleEnded = false }
        }
    }

    @ViewBuilder private var content: some View {
        switch model.loadState {
        case .idle, .loading where model.messages.isEmpty:
            Spacer(); ProgressView("Loading messages…").appText(.bodyMd, color: AppColor.onSurfaceVariant); Spacer()
        case .failed(let message) where model.messages.isEmpty:
            Spacer()
            StateMessageView(systemImage: "wifi.exclamationmark", title: "Couldn't load messages", message: LocalizedStringKey(message),
                             actionTitle: "Retry") { Task { await model.loadLatest() } }
            Spacer()
        default:
            connectionBanner
            if model.messages.isEmpty {
                Spacer()
                StateMessageView(systemImage: "bubble.left.and.bubble.right", title: "No messages yet",
                                 message: "Say hello to \(partner). Messages here are shared only between the two of you.")
                Spacer()
            } else {
                messageList
            }
        }
    }

    @ViewBuilder private var connectionBanner: some View {
        if model.connection == .reconnecting || model.connection == .offline {
            Label(model.connection == .offline ? L("You're offline. New messages may be delayed.") : L("Reconnecting…"),
                  systemImage: model.connection == .offline ? "wifi.slash" : "arrow.triangle.2.circlepath")
                .appText(.labelMd, color: AppColor.onSurfaceVariant)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, AppSpacing.xs)
                .background(AppColor.surfaceLowest)
                .accessibilityElement(children: .combine)
        }
    }

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    if model.isLoadingOlder { ProgressView().padding(.vertical, AppSpacing.sm) }
                    ForEach(Array(model.messages.enumerated()), id: \.element.id) { i, m in
                        let prev = i > 0 ? model.messages[i - 1] : nil
                        if prev == nil || !Calendar.current.isDate(prev!.date, inSameDayAs: m.date) {
                            Text(m.date, format: .dateTime.weekday(.wide).month().day())
                                .appText(.labelMd, color: AppColor.onSurfaceVariant)
                                .padding(.vertical, AppSpacing.md)
                        }
                        let grouped = prev != nil && prev!.isOwn == m.isOwn && Calendar.current.isDate(prev!.date, inSameDayAs: m.date)
                        bubble(m).padding(.top, grouped ? 3 : AppSpacing.sm).id(m.id)
                            .contextMenu {
                                if !m.isOwn, m.serverID != nil {
                                    Button(role: .destructive) { reportTarget = m } label: { Label("Report message", systemImage: "flag") }
                                }
                            }
                            .onAppear { if i == 0 { Task { await model.loadOlder() } } }
                    }
                }
                .padding(.horizontal, AppSpacing.margin)
                .padding(.vertical, AppSpacing.sm)
            }
            .defaultScrollAnchor(.bottom)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: model.messages.last?.id) {
                if let last = model.messages.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
            }
            .onChange(of: model.prependAnchor) { _, anchor in
                if let anchor { proxy.scrollTo(anchor, anchor: .top) }
            }
        }
    }

    private func submitReport(_ reason: ReportReason) {
        guard let m = reportTarget, let id = m.serverID else { return }
        reportTarget = nil
        Task {
            do {
                try await session.reports.report(kind: m.kind == .text ? "message" : "media", targetID: id, reason: reason)
                reportNotice = L("Thank you. Your report was sent.")
            } catch let e as AppError { reportNotice = e.message }
            catch { reportNotice = AppError.generic.message }
        }
    }

    private func timeText(_ m: ChatMessage) -> String { m.date.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(locale)) }

    private func senderName(_ m: ChatMessage) -> String { m.isOwn ? L("You") : partner }

    private func bubble(_ m: ChatMessage) -> some View {
        HStack {
            if m.isOwn { Spacer(minLength: 56) }
            VStack(alignment: m.isOwn ? .trailing : .leading, spacing: 4) {
                messageContent(m)
                HStack(spacing: 6) {
                    Text(timeText(m)).appText(.labelSm, color: AppColor.outline)
                    if m.isOwn { statusView(m) }
                }
            }
            if !m.isOwn { Spacer(minLength: 56) }
        }
        .modifier(BubbleAccessibility(isMedia: m.isMedia,
                                      label: "\(senderName(m)), \(timeText(m)), \(m.kind == .unsupported ? L("Unsupported message") : m.text)\(m.isOwn ? stateSuffix(m.state) : "")"))
        .accessibilityActions {
            if m.state == .failed { Button("Retry sending") { model.retry(m.id) } }
            if m.state == .failed && m.isMedia { Button("Discard") { model.discard(m.id) } }
            if m.state == .sending && m.isMedia { Button("Cancel upload") { model.cancelUpload(m.id) } }
        }
    }

    @ViewBuilder private func messageContent(_ m: ChatMessage) -> some View {
        switch m.kind {
        case .text:
            chrome(m) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(m.text).appText(.bodyMd, color: m.isOwn ? .white : AppColor.onSurface)
                    translationSlot(for: m)
                }
            }
        case .image, .video:
            VStack(alignment: m.isOwn ? .trailing : .leading, spacing: 4) {
                VisualMediaBubble(message: m, senderName: senderName(m), timeText: timeText(m)) { open(m) }
                    .opacity(m.state == .sending ? 0.85 : 1)
                if !m.text.isEmpty {
                    chrome(m) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(m.text).appText(.bodyMd, color: m.isOwn ? .white : AppColor.onSurface)
                            translationSlot(for: m)
                        }
                    }
                }
            }
        case .voice:
            VStack(alignment: m.isOwn ? .trailing : .leading, spacing: 4) {
                chrome(m, vertical: 4) { VoiceMessageView(message: m, audio: model.audio) }
                if !m.text.isEmpty {
                    chrome(m) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(m.text).appText(.bodyMd, color: m.isOwn ? .white : AppColor.onSurface)
                            translationSlot(for: m)
                        }
                    }
                }
            }
        case .unsupported:
            chrome(m) {
                Label("Unsupported message", systemImage: "questionmark.square.dashed")
                    .appText(.bodyMd, color: m.isOwn ? .white : AppColor.onSurfaceVariant)
            }
        }
    }

    /// Extension point under a message's text: a translation line can be shown here (translation is a separate task).
    @ViewBuilder private func translationSlot(for m: ChatMessage) -> some View { EmptyView() }

    private func chrome<Content: View>(_ m: ChatMessage, vertical: CGFloat = 10, @ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(.horizontal, 14).padding(.vertical, vertical)
            .background(m.isOwn ? AppColor.primaryContainer : AppColor.surfaceLowest,
                        in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
            .overlay {
                if !m.isOwn { RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous).stroke(AppColor.ghostBorder) }
                if m.state == .failed { RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous).stroke(AppColor.error, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])) }
            }
            .opacity(m.state == .sending ? 0.7 : 1)
            .shadowLevel1()
    }

    private func open(_ m: ChatMessage) {
        guard let media = m.media else { return }
        let title = m.kind == .video
            ? L("Video from %@, %@", senderName(m), timeText(m))
            : L("Photo from %@, %@", senderName(m), timeText(m))
        viewerItem = MediaViewerItem(id: m.id, kind: m.kind, media: media, title: title)
    }

    private func stateSuffix(_ s: ChatDeliveryState) -> String {
        switch s { case .sending: L(", sending"); case .sent: ""; case .failed: L(", failed to send") }
    }

    @ViewBuilder private func statusView(_ m: ChatMessage) -> some View {
        switch m.state {
        case .sending:
            if m.isMedia {
                HStack(spacing: 6) {
                    Label(m.isPreparing ? L("Preparing…") : L("Sending %lld%%", Int(m.uploadProgress * 100)), systemImage: "clock")
                        .appText(.labelSm, color: AppColor.outline)
                    Button { model.cancelUpload(m.id) } label: {
                        Text("Cancel").appText(.labelSm, color: AppColor.error).frame(minHeight: 44)
                    }
                    .accessibilityLabel("Cancel upload")
                }
            } else {
                Label("Sending…", systemImage: "clock").appText(.labelSm, color: AppColor.outline)
            }
        case .sent:
            EmptyView()
        case .failed:
            Button { model.retry(m.id) } label: {
                Label("Not sent. Retry", systemImage: "exclamationmark.circle").appText(.labelSm, color: AppColor.error)
                    .frame(minHeight: 44)
            }
            .accessibilityLabel("Message failed to send. Retry")
            if m.isMedia {
                Button { model.discard(m.id) } label: {
                    Text("Discard").appText(.labelSm, color: AppColor.outline).frame(minHeight: 44)
                }
                .accessibilityLabel("Discard message")
            }
        }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let err = model.sendError ?? model.recorder.errorMessage ?? model.audio.errorMessage {
                Label(err, systemImage: "exclamationmark.circle").appText(.labelMd, color: AppColor.error)
            }
            if model.recorder.permissionDenied { MicrophoneDeniedBanner() }
            if model.isTooLong {
                Text(verbatim: L("Too long: %lld / %lld", model.trimmedDraft.unicodeScalars.count, ChatViewModel.maxLength))
                    .appText(.labelMd, color: AppColor.error)
            }
            if model.recorder.isRecording {
                RecordingBar(recorder: model.recorder, onCancel: { model.cancelRecording() }, onSend: { model.finishRecording() })
            } else {
                inputRow
            }
        }
        .padding(.horizontal, AppSpacing.md).padding(.vertical, AppSpacing.sm)
        .background(.bar)
        .onChange(of: pickerItems) { _, items in
            guard !items.isEmpty else { return }
            model.sendPicked(items)
            pickerItems = []
        }
    }

    private var inputRow: some View {
        HStack(alignment: .bottom, spacing: AppSpacing.sm) {
            PhotosPicker(selection: $pickerItems, maxSelectionCount: MediaLimits.maxAttachmentsPerPick,
                         matching: .any(of: [.images, .videos])) {
                Image(systemName: "photo.on.rectangle.angled").font(.system(size: 19, weight: .medium))
                    .foregroundStyle(AppColor.primaryContainer)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Attach photos or videos")
            .accessibilityHint(L("Choose up to %lld from your library", MediaLimits.maxAttachmentsPerPick))

            TextField("Write a message", text: $model.draft, axis: .vertical)
                .lineLimit(1...5)
                .focused($composerFocused)
                .appText(.bodyMd, color: AppColor.charcoal)
                .padding(.horizontal, 14).padding(.vertical, 12)
                .background(AppColor.surfaceLowest, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(AppColor.inputBorder))
                .accessibilityLabel("Message")

            if model.trimmedDraft.isEmpty {
                Button { composerFocused = false; model.sendError = nil; Task { await model.toggleRecording() } } label: {
                    Image(systemName: "mic.fill").font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(AppColor.primaryContainer.opacity(model.recorder.state == .requestingPermission ? 0.4 : 1), in: Circle())
                }
                .disabled(model.recorder.state == .requestingPermission)
                .accessibilityLabel("Record voice message")
                .accessibilityHint("Tap to start recording, tap send when done")
            } else {
                Button { model.send() } label: {
                    Image(systemName: "arrow.up").font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(AppColor.primaryContainer.opacity(model.canSend ? 1 : 0.4), in: Circle())
                }
                .disabled(!model.canSend)
                .accessibilityLabel("Send message")
            }
        }
    }
}

/// Text bubbles read as one element; media bubbles keep their buttons individually reachable.
private struct BubbleAccessibility: ViewModifier {
    let isMedia: Bool
    let label: String
    func body(content: Content) -> some View {
        if isMedia {
            content.accessibilityElement(children: .contain)
        } else {
            content.accessibilityElement(children: .combine).accessibilityLabel(label)
        }
    }
}

#Preview("Not paired") { ChatView().environment(SessionStore()) }
#Preview("Demo") {
    let s = SessionStore(); s.partnerName = "Liam"
    return ChatView(preview: ChatViewModel(preview: [
        .init(text: "Good morning!", date: .now.addingTimeInterval(-86400 * 1.2), isOwn: false),
        .init(text: "Hi you", date: .now.addingTimeInterval(-3600), isOwn: true),
        .init(text: "Coffee this weekend?", date: .now.addingTimeInterval(-3500), isOwn: true, state: .failed),
        .init(text: "Yes please", date: .now.addingTimeInterval(-3000), isOwn: false),
        .init(text: "", date: .now.addingTimeInterval(-2000), isOwn: false, kind: .voice, media: ChatMedia(durationMs: 12_000)),
        .init(text: "", date: .now.addingTimeInterval(-1500), isOwn: false, kind: .unsupported)
    ], connection: .offline)).environment(s)
}
