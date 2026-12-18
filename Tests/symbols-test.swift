import AppKit

@main
@MainActor
struct SymbolTests {
    static var failures = 0
    static var passes = 0

    static func main() {
        let catalog = SymbolCatalog.shared
        check("full picker", catalog.symbols.count > 2_000)
        check("no duplicates", Set(catalog.symbols).count == catalog.symbols.count)
        check("the picker offers only Lucide and brand art", catalog.symbols.allSatisfy {
            $0.hasPrefix("lucide:") || Lucide.bundled.contains($0)
        })
        for key in catalog.symbols {
            let image = Lucide.selectedImage(key)
            check("draws \(key)", image?.tiffRepresentation != nil)
        }
        check("suggestions are available", Set(SymbolCatalog.suggested).isSubset(of: catalog.symbols))
        for (key, name) in Lucide.pickerNames {
            check("mapped selection \(key)", Lucide.selection(key) == "lucide:" + name)
        }
        check("suggested comes first", catalog.categories.first == .suggested)
        check("the bundled marks are second", catalog.categories.dropFirst().first == .bundled)
        check("all symbols is third", catalog.categories.dropFirst(2).first == .all)
        check("subject categories exist", catalog.categories.count > 10)
        for category in catalog.categories {
            check("nonempty \(category.title)", !catalog.symbols(in: category).isEmpty)
        }
        check("bluetooth is reachable", catalog.search("bluetooth", in: .all).contains("bluetooth"))
        check("alias search", catalog.search("cup.and.saucer", in: .all).contains("lucide:coffee"))
        check("word order", catalog.search("saucer cup", in: .all).contains("lucide:coffee"))
        check("nonsense matches nothing", catalog.search("zzzqqq", in: .all).isEmpty)
        check("empty query", catalog.search("", in: .all) == catalog.symbols)
        check("search escapes suggestions", catalog.search("thermometer", in: .suggested).count > 1)
        check("new choice", Lucide.selection("lucide:bolt") == "lucide:bolt")
        check("old symbol", Lucide.selection("bolt") == "lucide:zap")
        check("filled choice", Lucide.selection("cup.and.saucer.fill") == "lucide:coffee")
        check("bundled choice", Lucide.selection("bluetooth") == "bluetooth")
        let unmapped = "figure.walk.circle.fill"
        check("unmapped SF choice remains available",
              Lucide.selection(unmapped) == unmapped && Lucide.selectedImage(unmapped) != nil)

        print(
            failures == 0 ? "\nAll \(passes) checks passed." : "\n\(failures) failure(s), \(passes) passed.")
        exit(failures == 0 ? 0 : 1)
    }

    static func check(_ desc: String, _ condition: Bool, _ detail: String = "") {
        if condition {
            passes += 1
        } else {
            fail(desc, detail: detail)
        }
    }

    static func fail(_ desc: String, detail: String) {
        failures += 1
        print("FAIL  \(desc)  \(detail)")
    }
}
