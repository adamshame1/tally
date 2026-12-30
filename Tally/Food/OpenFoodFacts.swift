import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Packaged products from all over the world, online. Free and keyless; limited to 10 searches a
/// minute, so search when the user submits, not on every keystroke.
enum OpenFoodFacts {
    static func search(_ text: String) async throws -> [PackagedFood] {
        var url = URLComponents(string: "https://search.openfoodfacts.org/search")!
        url.queryItems = [
            .init(name: "q", value: text),
            .init(name: "page_size", value: "25"),
            .init(name: "fields", value: "code,product_name,brands,nutriments,serving_quantity"),
        ]
        let (data, status) = try await get(url.url!)
        guard status == 200 else { throw URLError(.badServerResponse) }
        return try decode(data)
    }

    /// One product by its barcode. nil when it isn't listed, or has no calories.
    static func product(_ code: String) async throws -> PackagedFood? {
        var url = URLComponents(string: "https://world.openfoodfacts.org/api/v2/product/\(code)")!
        url.queryItems = [.init(name: "fields", value: "code,product_name,product_name_en,brands,nutriments,serving_quantity")]
        let (data, status) = try await get(url.url!)
        if status == 404 { return nil }
        guard status == 200, let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw URLError(.badServerResponse) }
        return (root["product"] as? [String: Any]).flatMap { food($0, code: code) }
    }

    private static func get(_ url: URL) async throws -> (Data, Int?) {
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("Tally - iOS - Version 1.0 - personal app", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        return (data, (response as? HTTPURLResponse)?.statusCode)
    }

    static func decode(_ data: Data) throws -> [PackagedFood] {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let hits = root["hits"] as? [[String: Any]] else { throw URLError(.cannotParseResponse) }
        var seen = Set<String>()
        return hits.compactMap { hit in
            guard let code = hit["code"] as? String, seen.insert(code).inserted else { return nil }
            return food(hit, code: Barcode.normal(code) ?? code)
        }
    }

    private static func food(_ product: [String: Any], code: String) -> PackagedFood? {
        let names = [product["product_name_en"], product["product_name"]].compactMap { $0 as? String }
        guard let name = names.first(where: { !$0.isEmpty }),
              let nutriments = product["nutriments"] as? [String: Any],
              let kcal = number(nutriments["energy-kcal_100g"]) else { return nil }
        // A list in search answers, and text with commas for one product.
        let brand = (product["brands"] as? [String])?.first.map(cleanBrand)
            ?? (product["brands"] as? String)?.split(separator: ",").first.map(String.init) ?? ""
        return PackagedFood(id: code, name: name, brand: brand, kcalPer100g: kcal,
                            servingGrams: number(product["serving_quantity"]).flatMap { $0 > 0 ? $0 : nil },
                            macrosPer100g: Macros(number(nutriments["proteins_100g"]), number(nutriments["carbohydrates_100g"]),
                                                  number(nutriments["fat_100g"]), number(nutriments["sugars_100g"])))
    }

    /// The data is crowd-sourced: some numbers arrive as text.
    private static func number(_ value: Any?) -> Double? {
        if let n = value as? Double { return n }
        if let n = value as? Int { return Double(n) }
        return (value as? String).flatMap(Double.init)
    }

    /// "xx:nestle" -> "Nestle"
    private static func cleanBrand(_ tag: String) -> String {
        (tag.split(separator: ":").last.map(String.init) ?? tag)
            .replacingOccurrences(of: "-", with: " ").capitalized
    }
}
