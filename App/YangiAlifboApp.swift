import SwiftUI

@main
struct YangiAlifboApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

struct ContentView: View {
    @State private var test = ""

    private let steps = [
        "Sozlamalar ilovasini oçing",
        "Umumiy → Klaviatura → Klaviaturalar",
        "«Yangi klaviatura qöşiş…» ni bosing",
        "Röyxatdan «O'zbekcha 2026» ni tanlang",
        "Tebraniş va ovoz uçun: «O'zbekcha 2026» ni bosib, «Töliq ruxsat» (Полный доступ) ni yoqing",
        "Istalgan joyda 🌐 tugmasini bosib turib, «O'zbekcha 2026» ga ötkazing",
    ]

    var body: some View {
        NavigationView {
            List {
                Section {
                    HStack(spacing: 10) {
                        ForEach(["Ö", "Ğ", "Ş", "Ç"], id: \.self) { l in
                            Text(l)
                                .font(.system(size: 30, weight: .bold, design: .rounded))
                                .frame(width: 54, height: 54)
                                .background(Color.blue.opacity(0.12))
                                .cornerRadius(12)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    Text("O'RQ-1184 qonuni böyiça yangi lotin alifbosi: 28 harf va tutuq belgisi.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }

                Section(header: Text("Qanday yoqiladi")) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                        HStack(alignment: .top) {
                            Text("\(i + 1).").bold().frame(width: 22, alignment: .leading)
                            Text(s)
                        }
                    }
                    Button("Sozlamalarni oçiş") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                }

                Section(header: Text("Sinab köring"),
                        footer: Text("Ö⇄ tugmasi kursordan oldingi eski lotin (o', g', sh, ch) yoki kirill matnni yangi alifboga ögiradi. Ç tugmasini bosib tursangiz — C, V ni bosib tursangiz — W. Böşliqni bosib turib sursangiz — kursor siljiydi. Tepadagi takliflar siz yozgan so'zlardan örganib boradi.")) {
                    TextEditor(text: $test)
                        .frame(minHeight: 120)
                }
            }
            .navigationTitle("Yangi Alifbo")
        }
        .navigationViewStyle(.stack)
    }
}
