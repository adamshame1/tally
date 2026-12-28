import Foundation

struct PackagedFood: Identifiable, Hashable {
    let id: String
    let name: String
    let brand: String
    let kcalPer100g: Double
    let servingGrams: Double?
    let macrosPer100g: Macros
}

/// Keyword search of packaged products. Free and keyless; limited to 10 searches a
/// minute, so call it when the user submits, not on every keystroke.
enum OpenFoodFacts {
    static func search(_ text: String) async throws -> [PackagedFood] {
        var url = URLComponents(string: "https://search.openfoodfacts.org/search")!
        url.queryItems = [
            .init(name: "q", value: text),
            .init(name: "page_size", value: "25"),
            .init(name: "fields", value: "code,product_name,brands,nutriments,serving_quantity"),
        ]
        var request = URLRequest(url: url.url!, timeoutInterval: 15)
        request.setValue("Tally - iOS - Version 1.0 - personal app", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try decode(data)
    }

    static func decode(_ data: Data) throws -> [PackagedFood] {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let hits = root["hits"] as? [[String: Any]] else { throw URLError(.cannotParseResponse) }
        var seen = Set<String>()
        return hits.compactMap { hit in
            guard let code = hit["code"] as? String, seen.insert(code).inserted,
                  let name = hit["product_name"] as? String, !name.isEmpty,
                  let nutriments = hit["nutriments"] as? [String: Any],
                  let kcal = number(nutriments["energy-kcal_100g"]) else { return nil }
            let brand = (hit["brands"] as? [String])?.first.map(cleanBrand) ?? ""
            let serving = number(hit["serving_quantity"]).flatMap { $0 > 0 ? $0 : nil }
            let macros = Macros(number(nutriments["proteins_100g"]), number(nutriments["carbohydrates_100g"]),
                                number(nutriments["fat_100g"]), number(nutriments["sugars_100g"]))
            return PackagedFood(id: code, name: name, brand: brand, kcalPer100g: kcal, servingGrams: serving,
                                macrosPer100g: macros)
        }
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
