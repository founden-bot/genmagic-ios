import SwiftUI

/// Everything this phone made, newest first.
struct LibraryView: View {
    @Binding var tab: Int
    @Environment(Studio.self) private var studio
    private var makes: [Make] { studio.holdings.makes.filter { $0.state != .withheld } }

    var body: some View {
        NavigationStack {
            Group {
                if makes.isEmpty {
                    VStack(spacing: 16) {
                        Mark().frame(width: 72)
                        Text("Nothing made yet").font(.title3.weight(.semibold))
                        Text(studio.holdings.free ? "Your first picture is free." : "Your clips and pictures will be here.").foregroundStyle(.secondary)
                        Button("Make something") { tab = 0 }.buttonStyle(BigButton()).frame(maxWidth: 240)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            ForEach(makes) { m in
                                Button { studio.open = m } label: { tile(m) }.buttonStyle(.plain)
                            }
                        }
                        .padding(20)
                    }
                    .refreshable { await studio.refresh() }
                }
            }
            .background(Color.page)
            .navigationTitle("My clips")
        }
    }

    private func tile(_ m: Make) -> some View {
        Thumb(make: m)
            .aspectRatio(3 / 4, contentMode: .fit)
            .overlay(alignment: .bottomLeading) {
                if m.ready && !m.isPicture { Image(systemName: "play.fill").foregroundStyle(.white).padding(8).background(.black.opacity(0.45), in: Circle()).padding(10) }
                if m.state == .failed { Text("Did not work").font(.footnote.weight(.medium)).padding(10) }
                if m.state == .making || (m.state == .done && !m.ready) { Text("Being made").font(.footnote.weight(.medium)).padding(10) }
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(m.prompt ?? "A clip")
            .accessibilityAddTraits(.isButton)
    }
}
