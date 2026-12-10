import Foundation

struct Gym: Codable, Identifiable, Hashable {
    let id, name, address, hours: String
    let membersOnly, paused: Bool
}

struct Meal: Codable, Identifiable, Hashable {
    let id, name, collection, diet: String
    let portionGrams: Int?
    let pricePaise, available: Int
    let ingredients, allergens, storageInstructions: String?
    let nutrition: [String: Double]?
}

struct Stock: Codable, Identifiable, Hashable {
    let id: String
    let gym, meal, lot: String
    let onHand, held: Int
    let quarantined: Bool
}

struct Order: Codable, Identifiable {
    let id, gymId, pickupAt, status: String
    let quantity, totalPaise: Int
    let pickupCode, refundStatus: String?
    let checkoutUrl: URL?
    let lines: [OrderLine]
}

struct OrderLine: Codable, Identifiable {
    let id, name: String
    let quantity, unitPricePaise: Int
}

struct StockControl: Encodable {
    let reason: String
    let quantity: Int
}

struct AffectedOrder: Decodable, Identifiable {
    let id, status: String
    let quantity: Int
}

struct StockDelivery: Encodable {
    let gym, recipe, lot, useBy: String
    let quantity: Int
}

struct StockReceipt: Decodable {
    let id: String
}

struct Reservation: Codable {
    let gym, pickupAt: String
    let items: [String:Int]
    let key: UUID
}

struct CustomerSession: Decodable {
    let token: String
}

struct Checkout: Decodable {
    let id: String
    let checkoutUrl: URL
}

struct APIError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

struct API {
    let base: URL
    var token = ""

    func request<T: Decodable>(_ path: String, body: Data? = nil) async throws -> T {
        var request = URLRequest(url: base.appendingPathComponent(path))
        request.timeoutInterval = 15
        if let body = body {
            request.httpMethod = "POST"
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if !token.isEmpty { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let status = (response as? HTTPURLResponse)?.statusCode, (200..<300).contains(status) else {
            let payload = try? JSONDecoder().decode([String: String].self, from: data)
            throw APIError(message: payload?["error"] ?? "Service unavailable. Try again.")
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(T.self, from: data)
    }
}


struct RecipeVersion: Decodable, Identifiable {
    let id, familyId, name, collection, diet: String
    let version, pricePaise: Int
    let portionGrams: Int?
    let approved, pilot: Bool
    let ingredients, allergens, storageInstructions, nutritionSource: String?
    let nutrition: [String: Double]
}

struct RecipeDraft: Encodable {
    var family = ""
    var name = ""
    var collection = "Everyday Meals"
    var diet = "Veg"
    var portionGrams = 300
    var pricePaise = 19900
    var ingredients = ""
    var allergens = ""
    var storageInstructions = ""
    var nutritionSource = ""
    var nutrition: [String: Double] = [:]
    var pilot = false
}


struct PickupSlot: Codable, Identifiable {
    let startAt, endAt: String
    var id: String { startAt }
}

struct PickupHours: Decodable, Identifiable {
    let weekday, openMinute, closeMinute: Int
    var id: Int { weekday }
}

struct PickupHoursUpdate: Encodable {
    let weekday: Int
    let openMinute, closeMinute: Int?

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(weekday,forKey:.weekday)
        try values.encode(openMinute,forKey:.openMinute)
        try values.encode(closeMinute,forKey:.closeMinute)
    }

    private enum CodingKeys: String, CodingKey { case weekday, openMinute, closeMinute }
}
