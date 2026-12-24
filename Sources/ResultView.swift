import Photos
import StoreKit
import SwiftUI
import UserNotifications

/// One clip or picture, from "making" to saved: it opens itself the moment something starts.
struct ResultView: View {
    var id: String
    @Environment(Studio.self) private var studio
    @Environment(\.dismiss) private var dismiss
    @Environment(\.purchase) private var purchase
    @Environment(\.requestReview) private var requestReview
    @AppStorage("askedForReview") private var askedForReview = false
    @State private var file: URL?
    @State private var saved = false
    @State private var note: String?
    @State private var reporting = false
    @State private var offer = Offer.clips[0]
    @State private var told = false

    private var make: Make? { studio.open?.id == id ? studio.open : studio.holdings.makes.first { $0.id == id } }
    private var shape: Shape { studio.requests[id]?.shape ?? .tall }

    var body: some View {
        NavigationStack {
            Group {
                if let make {
                    if make.ready { ready(make) } else if make.state == .failed || make.state == .withheld { ended(make) } else { making(make) }
                } else { Color.page }
            }
            .background(Color.page)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button { dismiss() } label: { Image(systemName: "xmark") }.accessibilityLabel("Close").accessibilityIdentifier("close") }
                if let make, make.ready {
                    ToolbarItem(placement: .topBarTrailing) { Button("Report") { reporting = true } }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $reporting) { ReportView(id: id) }
            .alert("GenMagic", isPresented: Binding(get: { note != nil || (studio.problem != nil && make != nil) }, set: { if !$0 { note = nil; studio.problem = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(note ?? studio.problem ?? "") }
        }
        .tint(.brand)
        .preferredColorScheme(.light)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .task(id: make?.ready) {
            guard let make, make.ready else { return }
            file = try? await API.file(make)
            if file == nil { note = said("It is ready, but it could not be loaded. Check your connection and open it again.") }
        }
    }

    // MARK: Being made

    private func making(_ make: Make) -> some View {
        VStack(spacing: 24) {
            Spacer()
            Mark(spins: true).frame(width: 96)
            VStack(spacing: 8) {
                Text(make.state == .done ? "One last check" : make.isPicture ? "Making your picture" : "Making your clip").font(.title2.weight(.bold))
                Text(make.isPicture ? "This takes about half a minute." : "This usually takes a few minutes. You can close this: it will be under My clips.")
                    .font(.body).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            if let prompt = make.prompt { Text(prompt).font(.subheadline).foregroundStyle(.secondary).lineLimit(3).multilineTextAlignment(.center) }
            Spacer()
            if !make.isPicture {
                Button(told ? "We will remind you" : "Remind me when it should be ready") { remind() }.buttonStyle(BigButton(quiet: true)).disabled(told)
            }
        }
        .padding(24)
        .accessibilityIdentifier("making")
    }

    private func remind() {
        Task {
            let center = UNUserNotificationCenter.current()
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { note = said("Notifications are off for GenMagic. You can turn them on in Settings."); return }
            let content = UNMutableNotificationContent()
            content.title = said("Your clip should be ready")
            content.body = said("Open GenMagic to see it.")
            content.sound = .default
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 240, repeats: false)))
            told = true
        }
    }

    // MARK: Ended without a result

    private func ended(_ make: Make) -> some View {
        VStack(spacing: 20) {
            Spacer()
            Text(make.state == .withheld ? "This one was not kept" : "This one did not work").font(.title2.weight(.bold))
            Text(inEnglish ? make.error ?? said("Something broke off. What you paid for is still yours.") : make.state == .withheld ? said("The result broke our rules, so it was deleted. What you paid for is still yours.") : said("Something broke off. What you paid for is still yours.")).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Spacer()
            Button("Change the words") { dismiss() }.buttonStyle(BigButton())
        }
        .padding(24)
    }

    // MARK: Ready

    private func ready(_ make: Make) -> some View {
        VStack(spacing: 16) {
            Group {
                if let file {
                    if make.isPicture, let image = UIImage(contentsOfFile: file.path) { Image(uiImage: image).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous)) } else if !make.isPicture { LoopingClip(url: file, sound: true, fill: false).clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous)) }
                } else { ProgressView() }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(make.isPicture ? "Your picture" : "Your clip")
            .accessibilityIdentifier(make.isPicture ? "picture-ready" : "clip-ready")
            HStack(spacing: 10) {
                Button { save(make) } label: { Label(saved ? "Saved" : "Save", systemImage: saved ? "checkmark" : "arrow.down.to.line") }.buttonStyle(BigButton(quiet: true)).disabled(saved || file == nil).accessibilityIdentifier("save")
                if let file { ShareLink(item: file) { Label("Share", systemImage: "square.and.arrow.up") }.buttonStyle(BigButton(quiet: true)) }
            }
            if make.isPicture { move(make) }
        }
        .padding(.horizontal, 20).padding(.bottom, 16)
    }

    /// A finished picture is a clip's first moment.
    private func move(_ make: Make) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                ForEach(Offer.clips) { o in
                    Choice(on: offer == o) { offer = o } label: { Text(o.name).font(.subheadline).frame(maxWidth: .infinity, minHeight: 44) }
                }
            }
            if let busy = studio.busy {
                HStack(spacing: 10) { Mark(spins: true).frame(width: 26); Text(busy).font(.headline) }.frame(minHeight: 54)
            } else {
                Button(studio.units(offer) > 0 ? said("Make it move, already paid") : studio.shop.price(offer).map { said("Make it move, \($0)") } ?? said("Make it move")) { animate(make) }
                    .buttonStyle(BigButton()).disabled(file == nil).accessibilityIdentifier("make-it-move").pressable("make-it-move") { animate(make) }
            }
            Text(Walk.storePictures ? "Made with sound, in a few minutes." : "One payment for one clip, with sound. Nothing renews.").font(.footnote).foregroundStyle(.secondary)
        }
    }

    private func animate(_ make: Make) {
        guard let file, let image = UIImage(contentsOfFile: file.path), let sent = image.sendable() else { return }
        let r = MakeRequest(kind: .video, prompt: make.prompt ?? "Bring this picture to life", image: sent, shape: .nearest(to: image.size), offer: offer)
        Task { await studio.make(r, purchase: purchase) }
    }

    private func save(_ make: Make) {
        guard let file else { return }
        Task {
            guard await PHPhotoLibrary.requestAuthorization(for: .addOnly) == .authorized else { note = said("GenMagic may not add to your photos. You can allow it in Settings."); return }
            do {
                try await PHPhotoLibrary.shared().performChanges {
                    if make.isPicture { PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: file) } else { PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: file) }
                }
                saved = true
                // Someone who keeps a clip is asked once what they think, by the App Store's own question.
                if !make.isPicture, !askedForReview, Walk.secret == nil {
                    askedForReview = true
                    try? await Task.sleep(for: .seconds(1.5))
                    requestReview()
                }
            } catch { note = said("It could not be saved. Check that this phone has room left.") }
        }
    }
}

struct ReportView: View {
    var id: String
    @Environment(\.dismiss) private var dismiss
    @State private var why: String?
    @State private var more = ""
    @State private var state = ""
    @State private var sent = false
    private let reasons = ["It shows a real person without their permission", "It is sexual or intimate", "It is violent or hateful", "It involves a child in a wrong way", "Something else"]

    var body: some View {
        NavigationStack {
            if sent { thanks } else { form }
        }
    }

    /// Stays until it is closed, so the person sees that the report arrived.
    private var thanks: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "checkmark.circle.fill").font(.system(size: 56)).foregroundStyle(Color.brand)
            Text("Thank you. We have it.").font(.title2.weight(.bold)).accessibilityIdentifier("report-sent")
            Text("We look at every report. You can also write to hello@genmagic.co.").foregroundStyle(.secondary).multilineTextAlignment(.center)
            Spacer()
            Button("Done") { dismiss() }.buttonStyle(BigButton())
        }
        .padding(24)
        .navigationTitle("Report").navigationBarTitleDisplayMode(.inline)
    }

    private var form: some View {
        Form {
            Section("What is wrong with it?") {
                ForEach(reasons, id: \.self) { r in
                    Button { why = r } label: { HStack { Text(LocalizedStringKey(r)).foregroundStyle(Color.primary); Spacer(); if why == r { Image(systemName: "checkmark") } } }
                }
            }
            Section("Anything to add?") { TextField("Optional", text: $more, axis: .vertical).lineLimit(2 ... 5) }
            if !state.isEmpty { Text(state).foregroundStyle(.secondary) }
            Section { Button("Send") { send() }.disabled(why == nil) } footer: { Text("We look at every report. You can also write to hello@genmagic.co.") }
        }
        .navigationTitle("Report").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
    }
    private func send() {
        Task {
            do {
                try await API.report(id, [why ?? "", more].filter { !$0.isEmpty }.joined(separator: ": "))
                sent = true
            } catch { state = (error as? APIError)?.message ?? APIError.odd.message }
        }
    }
}
