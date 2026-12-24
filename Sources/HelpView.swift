import SwiftUI

struct HelpView: View {
    @Environment(Studio.self) private var studio
    @State private var asking = false
    @State private var told: String?
    @State private var looking = false

    var body: some View {
        NavigationStack {
            List {
                Section("How it works") {
                    Text("Write what should happen, or start from a photo. GenMagic makes a clip with sound that you can save and share.")
                    Text("You pay once for each clip, or once for 20 pictures. There is no subscription.")
                    Text("If a clip does not work, what you paid for stays yours and you can make it again.")
                }
                Section("Purchases") {
                    ForEach(Offer.all) { o in
                        if studio.units(o) > 0 { LabeledContent(o == .pictures ? said("Pictures left") : said("\(o.name), paid"), value: "\(studio.units(o))") }
                    }
                    Button(looking ? "Looking" : "Look for a missing purchase") { look() }.disabled(looking)
                }
                Section("Write to us") {
                    Link("hello@genmagic.co", destination: URL(string: "mailto:hello@genmagic.co?subject=GenMagic%20for%20iPhone")!)
                    Link("Help on genmagic.co", destination: API.site.appendingPathComponent("support"))
                    LabeledContent("This phone's ID") { Text(Identity.current.id.uuidString.prefix(8)).textSelection(.enabled) }
                }
                Section {
                    Text("Refused, before anything is made and again on the result: anything sexual, children in unsafe scenes, intimate or degrading scenes with real people, real people by name, hate, cruelty, and characters or logos that belong to others.")
                    Text("Repeated tries close GenMagic on that phone. To report a result, open it and press Report.")
                } header: { Text("What is not allowed") }
                Section("Who can see it") {
                    Text("Only you. GenMagic has no feed, no profiles and no search: what you make is on this phone, and nobody else sees it unless you share it yourself.")
                }
                Section("Your data") {
                    Link("Privacy policy", destination: API.site.appendingPathComponent("legal/privacy"))
                    Link("Terms", destination: API.site.appendingPathComponent("legal/terms"))
                    Button("Delete everything I made", role: .destructive) { asking = true }
                }
            }
            .navigationTitle("Help")
            .confirmationDialog("Delete every clip and picture this phone made, with its words? This cannot be undone. Clips you paid for and have not made yet stay yours.", isPresented: $asking, titleVisibility: .visible) {
                Button("Delete everything", role: .destructive) { Task { if await studio.erase() { told = said("Everything this phone made is deleted.") } } }
            }
            .alert("GenMagic", isPresented: Binding(get: { told != nil }, set: { if !$0 { told = nil } })) { Button("OK", role: .cancel) {} } message: { Text(told ?? "") }
        }
    }

    private func look() {
        looking = true
        Task {
            let found = await studio.shop.claimWaiting()
            await studio.refresh()
            looking = false
            told = found ? said("Found it. It is ready to use.") : said("Every purchase on this phone has been added. If you miss one, write to us.")
        }
    }
}
