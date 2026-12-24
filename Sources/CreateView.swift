import PhotosUI
import StoreKit
import SwiftUI

/// The first screen: say what should happen, or start from a photo, and make it.
struct CreateView: View {
    @Environment(Studio.self) private var studio
    @Environment(\.purchase) private var purchase
    @AppStorage("prompt") private var prompt = ""
    @AppStorage("shape") private var shape = Shape.tall
    @AppStorage("agreed") private var agreed = ""
    @State private var kind = Kind.video
    @State private var offer = Offer.clips[0]
    @State private var picked: PhotosPickerItem?
    @State private var photo: UIImage?
    /// A photo just picked, until the person says they may use it.
    @State private var maybe: UIImage?
    @State private var waitingForYes: MakeRequest?
    @State private var idea: String?
    @FocusState private var typing: Bool

    private var words: String { prompt.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var sells: Offer { kind == .video ? offer : .pictures }
    private var freeFrame: Bool { studio.hasFree && photo == nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if !Idea.all.isEmpty { ideas }
                    asked
                    Picker("What to make", selection: $kind) {
                        Text("Clip").tag(Kind.video)
                        Text("Picture").tag(Kind.picture)
                    }
                    .pickerStyle(.segmented)
                    shapes
                    if kind == .video { lengths }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.page)
            .navigationTitle("GenMagic")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { typing = false } } }
            .safeAreaInset(edge: .bottom) { if !typing { action } }
            .sheet(item: $waitingForYes) { request in
                ConsentView { agreed = ConsentView.version; waitingForYes = nil; go(request) }
            }
            .alert("GenMagic", isPresented: Binding(get: { studio.problem != nil && studio.open == nil }, set: { if !$0 { studio.problem = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(studio.problem ?? "") }
            .alert("May you use this photo?", isPresented: Binding(get: { maybe != nil }, set: { if !$0 { maybe = nil } }), presenting: maybe) { image in
                Button("Yes, everyone in it agrees") { photo = image; kind = .video }
                Button("Cancel", role: .cancel) {}
            } message: { _ in Text("Use photos of yourself or of people who said yes to this. Undressing people, intimate scenes and making fun of them are refused.") }
            .onAppear { if photo == nil, let kept = Walk.photo, let poster = Idea.all.first(where: { $0.id == kept })?.poster { photo = UIImage(contentsOfFile: poster.path) } }
            .onChange(of: picked) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        maybe = image
                    } else { studio.problem = said("That photo could not be opened. Pick another one.") }
                    picked = nil
                }
            }
        }
    }

    // MARK: Ideas

    private var ideas: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Made with GenMagic. Tap one to start from its words.").font(.subheadline).foregroundStyle(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(Idea.all) { i in
                        Button { prompt = i.prompt; shape = i.shape; photo = nil; idea = i.id } label: { IdeaCard(idea: i, chosen: idea == i.id && prompt == i.prompt) }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("idea-\(i.id)")
                    }
                }
                .frame(height: 240)
                .padding(.horizontal, 20)
            }
            .padding(.horizontal, -20)
        }
        .padding(.top, 8)
    }

    // MARK: What was asked

    private var asked: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField(photo == nil ? "Say what should happen, for example: a corgi surfs a big wave at sunset" : "Say how the photo should move", text: $prompt, axis: .vertical)
                .lineLimit(3 ... 8)
                .font(.body)
                .focused($typing)
                .accessibilityIdentifier("prompt")
            HStack(spacing: 12) {
                if let photo {
                    Image(uiImage: photo).resizable().scaledToFill().frame(width: 48, height: 48).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    Text("Starts from your photo").font(.subheadline).foregroundStyle(.secondary)
                    Spacer()
                    Button { self.photo = nil } label: { Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(.secondary) }.accessibilityLabel("Remove the photo")
                } else {
                    PhotosPicker(selection: $picked, matching: .images) {
                        Label("Start from a photo", systemImage: "photo").font(.subheadline.weight(.medium))
                    }
                    .foregroundStyle(.primary)
                    Spacer()
                    if !prompt.isEmpty { Button("Clear") { prompt = ""; idea = nil }.font(.subheadline).foregroundStyle(.secondary) }
                }
            }
            .frame(minHeight: 48)
        }
        .padding(16)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    @ViewBuilder private var shapes: some View {
        if photo == nil {
            HStack(spacing: 10) {
                ForEach(Shape.choices, id: \.self) { s in
                    Choice(on: shape == s) { shape = s } label: {
                        HStack(spacing: 8) {
                            RoundedRectangle(cornerRadius: 3).stroke(lineWidth: 1.8).frame(width: s.ratio >= 1 ? 20 : 20 * s.ratio, height: s.ratio >= 1 ? 20 / s.ratio : 20)
                            Text(s.name).font(.subheadline)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
            }
        }
    }

    private var lengths: some View {
        HStack(spacing: 10) {
            ForEach(Offer.clips) { o in
                Choice(on: offer == o) { offer = o } label: {
                    VStack(spacing: 4) {
                        Text(o.name).font(.subheadline)
                        if let line = studio.units(o) > 0 ? said("Paid") : studio.shop.price(o) { Text(line).font(.headline) }
                    }
                    .frame(maxWidth: .infinity, minHeight: 64)
                }
                .accessibilityIdentifier("length-\(o.seconds ?? 0)")
            }
        }
    }

    // MARK: The button

    private var action: some View {
        VStack(spacing: 10) {
            if let busy = studio.busy {
                HStack(spacing: 10) { Mark(spins: true).frame(width: 26); Text(busy).font(.headline) }.frame(maxWidth: .infinity, minHeight: 54)
            } else if kind == .video && freeFrame {
                Button(Walk.storePictures ? "See the first picture" : "See the first picture, free") { press(.picture) }.buttonStyle(BigButton()).accessibilityIdentifier("free-picture")
                Button(clipWords) { press(.video) }.buttonStyle(BigButton(quiet: true)).accessibilityIdentifier("make-clip")
            } else if kind == .video {
                Button(clipWords) { press(.video) }.buttonStyle(BigButton()).accessibilityIdentifier("make-clip")
            } else {
                Button(pictureWords) { press(.picture) }.buttonStyle(BigButton()).accessibilityIdentifier("make-picture")
            }
            Text(footnote).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .disabled(words.isEmpty || studio.busy != nil)
        .padding(.horizontal, 20).padding(.vertical, 12)
        .background(.bar)
    }

    private var clipWords: String {
        if studio.units(offer) > 0 { return said("Make the clip, already paid") }
        return studio.shop.price(offer).map { said("Make the clip, \($0)") } ?? said("Make the clip")
    }
    private var pictureWords: String {
        if Walk.storePictures { return said("Make the picture") }
        if freeFrame { return said("Make the picture, free") }
        let left = studio.units(.pictures)
        if left > 0 { return said("Make the picture, \(left) left") }
        return studio.shop.price(.pictures).map { said("Get 20 pictures, \($0)") } ?? said("Get 20 pictures")
    }
    private var footnote: String {
        if words.isEmpty { return said("Write a line first, or tap an idea above.") }
        if Walk.storePictures { return said("Made with sound, in a few minutes.") }
        if kind == .picture { return said("Pictures are made from words. One payment, and nothing renews.") }
        return said("One payment for one clip, with sound. Nothing renews.")
    }

    private func press(_ k: Kind) {
        typing = false
        // The free picture is the clip's opening picture, in the clip's own shape.
        let image = k == .video ? photo?.sendable() : nil
        let r = MakeRequest(kind: k, prompt: words, image: image, shape: photo.map { k == .video ? Shape.nearest(to: $0.size) : shape } ?? shape, offer: k == .video ? offer : .pictures)
        if agreed == ConsentView.version { go(r) } else { waitingForYes = r }
    }
    private func go(_ r: MakeRequest) { Task { await studio.make(r, purchase: purchase) } }
}

extension MakeRequest: Identifiable {}

struct Choice<Label: View>: View {
    var on: Bool
    var act: () -> Void
    @ViewBuilder var label: Label
    var body: some View {
        Button(action: act) {
            label
                .foregroundStyle(.primary)
                .background(on ? Color.brand.opacity(0.1) : Color.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(on ? Color.brand : .clear, lineWidth: 2) }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct IdeaCard: View {
    var idea: Idea
    var chosen: Bool
    @State private var seen = false
    var body: some View {
        // The card has its own size and the picture lies over it: a picture that fills would otherwise push the words out.
        Color.card
            .frame(width: 160, height: 240)
            .overlay { if let poster = idea.poster, let image = UIImage(contentsOfFile: poster.path) { Image(uiImage: image).resizable().scaledToFill() } }
            .overlay { if let clip = idea.clip { LoopingClip(url: clip, playing: seen) } }
            .overlay { LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .center, endPoint: .bottom) }
            .overlay(alignment: .bottomLeading) { Text(LocalizedStringKey(idea.title)).font(.subheadline.weight(.semibold)).foregroundStyle(.white).multilineTextAlignment(.leading).padding(12) }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(chosen ? Color.brand : .clear, lineWidth: 3) }
        .onAppear { seen = true }
        .onDisappear { seen = false }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(LocalizedStringKey(idea.title)))
        .accessibilityAddTraits(.isButton)
    }
}

/// Asked once, before anything leaves the phone; asked again when another company's models make the clips.
struct ConsentView: View {
    static let version = "Meta-1"
    var yes: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Before your words leave this phone").font(.title2.weight(.bold)).fixedSize(horizontal: false, vertical: true)
                    line("sparkles", "Made by Meta's AI models", "Your words, and a photo if you add one, are sent to GenMagic and from there to AI models made by Meta, run by Meta or by a company that hosts them.")
                    line("checkmark.shield", "Checked by Anthropic's AI", "Claude, an AI model by Anthropic, reads your request and your photo before anything is made, and looks at the result before you see it. Intimate pictures of real people, anything sexual with minors, and cruelty are refused and deleted.")
                    line("person.crop.circle.badge.questionmark", "No account, no name", "What you make is kept under a random ID of this phone. You can delete all of it under Help.")
                    line("hand.raised", "Use photos you may use", "Ask people before you use a photo of them.")
                    HStack(spacing: 18) {
                        Link("Privacy policy", destination: API.site.appendingPathComponent("legal/privacy"))
                        Link("Terms", destination: API.site.appendingPathComponent("legal/terms"))
                    }
                    .font(.subheadline)
                }
                .padding(24)
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    Button("Agree and continue", action: yes).buttonStyle(BigButton()).accessibilityIdentifier("agree")
                    Button("Not now") { dismiss() }.buttonStyle(BigButton(quiet: true))
                }
                .padding(20).background(.bar)
            }
        }
        .preferredColorScheme(.light)
    }

    private func line(_ icon: String, _ title: LocalizedStringKey, _ words: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon).font(.title3).frame(width: 28)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(words).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
