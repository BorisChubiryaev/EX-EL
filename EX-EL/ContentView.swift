import SwiftUI

struct HomeCard: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let systemImage: String
    let destination: AnyView
}

struct ContentView: View {

    private let cards: [HomeCard] = [
        HomeCard(
            title: "Сравнение файлов",
            subtitle: "CSV, TXT, XLSX, DOCX",
            systemImage: "doc.on.doc",
            destination: AnyView(DocumentDiffView())
        )
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {

                    Text("Главная")
                        .font(.largeTitle)
                        .bold()

                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 280))],
                        spacing: 20
                    ) {
                        ForEach(cards) { card in
                            NavigationLink(destination: card.destination) {
                                VStack(spacing: 12) {
                                    Image(systemName: card.systemImage)
                                        .font(.system(size: 40))

                                    Text(card.title)
                                        .font(.title3)
                                        .bold()

                                    Text(card.subtitle)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                                .padding()
                                .frame(maxWidth: .infinity)
                                .background(Color.gray.opacity(0.1))
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding()
            }
        }
    }
}

#Preview {
    ContentView()
}
