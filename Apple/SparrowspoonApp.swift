import SwiftUI
import os.signpost
import MetricKit

private let telemetry = OSLog(subsystem: "in.sparrowspoon", category: .pointsOfInterest)
private let forest = Color(red: 0.07, green: 0.23, blue: 0.18)
private let ivory = Color(red: 0.97, green: 0.95, blue: 0.90)

final class AppMetrics: NSObject, MXMetricManagerSubscriber {
    static let shared = AppMetrics()
    private let queue = DispatchQueue(label: "in.sparrowspoon.metrics")
    private let logger = Logger(subsystem: "in.sparrowspoon", category: "MetricKit")

    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        let count = payloads.count
        queue.async { self.logger.info("Diagnostic report count: \(count)") }
    }

    #if os(iOS)
    func didReceive(_ payloads: [MXMetricPayload]) {
        let count = payloads.count
        queue.async { self.logger.info("Metric report count: \(count)") }
    }
    #endif
}

@main
struct SparrowspoonApp: App {
    init() {
        MXMetricManager.shared.add(AppMetrics.shared)
        os_signpost(.event, log: telemetry, name: "App initialized")
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .tint(forest)
        }
    }
}

struct RootView: View {
    @AppStorage("api-url") private var endpoint = ""
    @State private var token = ""
    @State private var showConfiguration = false

    private var api: API? {
        guard let url = URL(string: endpoint), url.host != nil, url.user == nil,
              url.password == nil, url.query == nil, url.fragment == nil,
              url.scheme == "https" || (url.scheme == "http" && url.host == "localhost") else {
            return nil
        }
        return API(base: url, token: token)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Sparrowspoon").font(.headline).foregroundStyle(forest)
                Spacer()
                Button("Connection") { showConfiguration = true }
            }
            .padding()
            .background(ivory)
            if let api = api {
                #if os(macOS)
                OperationsView(api: api).id(endpoint)
                #else
                ShopView(api: api).id(endpoint)
                #endif
            } else {
                Spacer()
                Button("Connect to Sparrowspoon") { showConfiguration = true }
                Spacer()
            }
        }
        .sheet(isPresented: $showConfiguration) {
            VStack(alignment: .leading, spacing: 16) {
                Text("API connection").font(.title2)
                TextField("https://your-staging-host", text: $endpoint)
                SecureField("Access token", text: $token)
                Text("Browsing is public. Staff and order actions require access.")
                    .font(.footnote)
                Button("Done") { showConfiguration = false }
            }
            .padding(24)
            #if os(macOS)
            .frame(minWidth: 380)
            #endif
        }
    }
}

#if os(iOS)
import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins

struct ShopView: View {
    let api: API
    @AppStorage("selected-gym") private var selection = ""
    @Environment(\.openURL) private var openURL
    @State private var gyms: [Gym] = []
    @State private var meals: [Meal] = []
    @State private var orders: [Order] = []
    @State private var menuGym = ""
    @State private var loading = false
    @State private var search = ""
    @State private var error = ""
    @State private var tab = 0
    @State private var cart: Meal?
    @State private var quantity = 1
    @State private var pickup = Date().addingTimeInterval(900)
    @State private var attempt: Reservation?
    @State private var checkingOut = false

    private var visibleMeals: [Meal] {
        guard menuGym == selection else { return [] }
        return meals.filter {
            search.isEmpty || [$0.name,$0.diet,$0.collection].contains {
                $0.localizedCaseInsensitiveContains(search)
            }
        }
    }

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack {
                List {
                    Section("Pickup gym") {
                        Picker("Gym", selection: $selection) {
                            Text("Select a gym").tag("")
                            ForEach(gyms) { gym in Text(gym.name).tag(gym.id) }
                        }
                        if let gym = gyms.first(where: { $0.id == selection }) {
                            Text(gym.address)
                            Text(gym.hours)
                            Text(gym.membersOnly ? "Members only" : "Open to visitors")
                            if gym.paused { Text("Pickup paused").foregroundStyle(.secondary) }
                        }
                    }
                    if loading { ProgressView() }
                    if !error.isEmpty { Text(error).foregroundStyle(.red) }
                    if !selection.isEmpty && !loading && visibleMeals.isEmpty {
                        Text("No meals found")
                    }
                    ForEach(Array(Set(visibleMeals.map(\.collection))).sorted(), id: \.self) { group in
                        Section(group) {
                            ForEach(visibleMeals.filter { $0.collection == group }) { meal in
                                NavigationLink {
                                    VStack(alignment: .leading, spacing: 16) {
                                        Text(meal.name).font(.largeTitle.bold())
                                        Text(meal.diet)
                                        if let grams = meal.portionGrams { Text("\(grams) g per pack") }
                                        Text(price(meal.pricePaise))
                                        Button(meal.available > 0 ? "Add to cart" : "Sold out") {
                                            cart = meal
                                            quantity = 1
                                            pickup = Date().addingTimeInterval(900)
                                            attempt = nil
                                            tab = 1
                                        }
                                        .buttonStyle(.borderedProminent)
                                        .disabled(meal.available == 0)
                                        Spacer()
                                    }.padding()
                                } label: {
                                    VStack(alignment: .leading) {
                                        Text(meal.name).font(.headline)
                                        Text(meal.available > 0 ? price(meal.pricePaise) : "Sold out")
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
                .navigationTitle("Fresh food")
                .searchable(text: $search, prompt: "Find a meal or dietary category")
                .refreshable { await load() }
                .task(id: selection) { await load() }
                .onChange(of: selection) { _ in cart = nil; attempt = nil }
            }
            .tabItem { Label("Menu", systemImage: "fork.knife") }.tag(0)
            NavigationStack {
                Form {
                    if let meal = cart {
                        Text(meal.name).font(.headline)
                        Stepper("Quantity: \(quantity)", value: $quantity, in: 1...max(1,min(20,meal.available)))
                        DatePicker("Requested pickup", selection: $pickup,
                            in: Date()...Date().addingTimeInterval(86400), displayedComponents: [.date,.hourAndMinute])
                        Text(price(meal.pricePaise * quantity))
                        Button("Open payment checkout") { Task { await checkout(meal) } }
                            .disabled(checkingOut)
                        Button("Remove meal", role: .destructive) { cart = nil; attempt = nil }
                            .disabled(checkingOut)
                    } else { Text("Your cart is empty") }
                    if !error.isEmpty { Text(error).foregroundStyle(.red) }
                }.navigationTitle("Cart")
            }.tabItem { Label("Cart",systemImage:"basket") }.tag(1)
            NavigationStack {
                List {
                    if !error.isEmpty { Text(error).foregroundStyle(.red) }
                    if orders.isEmpty { Text("No orders to show") }
                    ForEach(orders) { order in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(order.status.replacingOccurrences(of:"_",with:" ").capitalized).font(.headline)
                            Text(price(order.totalPaise))
                            if let date = ISO8601DateFormatter().date(from: order.pickupAt)
                                ?? fractionalDate.date(from: order.pickupAt) {
                                Text(date.formatted())
                            }
                            if let code = order.pickupCode { PickupCode(value: code) }
                        }
                    }
                }
                .navigationTitle("Orders")
                .refreshable { await loadOrders() }
                .task(id: api.token) { await loadOrders() }
            }.tabItem { Label("Orders",systemImage:"bag") }.tag(2)
        }.onChange(of: tab) { value in
            error = ""
            if value == 2 { Task { await loadOrders() } }
        }
    }

    private var fractionalDate: ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime,.withFractionalSeconds]
        return formatter
    }

    private func price(_ paise: Int) -> String {
        (Decimal(paise) / 100).formatted(.currency(code: "INR").locale(Locale(identifier: "en_IN")))
    }

    @MainActor private func load() async {
        let target = selection
        let span = OSSignpostID(log: telemetry)
        os_signpost(.begin, log: telemetry, name: "Gym menu", signpostID: span)
        defer { os_signpost(.end, log: telemetry, name: "Gym menu", signpostID: span) }
        loading = true
        error = ""
        do {
            let incoming: [Gym] = try await api.request("v1/gyms")
            guard !Task.isCancelled, target == selection else { return }
            gyms = incoming
            if target.isEmpty {
                loading = false
                return
            }
            guard incoming.contains(where: { $0.id == target }) else {
                selection = ""
                loading = false
                return
            }
            let incomingMeals: [Meal] = try await api.request("v1/gyms/\(target)/menu")
            guard !Task.isCancelled, target == selection else { return }
            meals = incomingMeals
            menuGym = target
            loading = false
        } catch {
            guard !Task.isCancelled, target == selection else { return }
            menuGym = ""
            self.error = error.localizedDescription
            loading = false
        }
    }

    @MainActor private func checkout(_ meal: Meal) async {
        guard !checkingOut, !selection.isEmpty else { return }
        checkingOut = true
        defer { checkingOut = false }
        let span = OSSignpostID(log: telemetry)
        os_signpost(.begin, log: telemetry, name: "Checkout", signpostID: span)
        defer { os_signpost(.end, log: telemetry, name: "Checkout", signpostID: span) }
        let date = ISO8601DateFormatter().string(from: pickup)
        let previous = attempt
        let key = previous?.gym == selection && previous?.recipe == meal.id
            && previous?.quantity == quantity && previous?.pickupAt == date ? previous!.key : UUID()
        let reservation = Reservation(gym:selection,recipe:meal.id,pickupAt:date,quantity:quantity,key:key)
        attempt = reservation
        do {
            let checkout: Checkout = try await api.request("v1/reservations",body:JSONEncoder().encode(reservation))
            cart = nil
            tab = 2
            openURL(checkout.checkoutUrl)
        } catch { self.error = error.localizedDescription }
    }

    @MainActor private func loadOrders() async {
        guard !api.token.isEmpty else { orders = []; return }
        do { orders = try await api.request("v1/orders") }
        catch { self.error = error.localizedDescription }
    }
}

struct PickupCode: View {
    let value: String

    var body: some View {
        VStack(alignment: .leading) {
            if let qr = image() {
                Image(uiImage: qr).interpolation(.none).resizable()
                    .frame(width: 140,height: 140).accessibilityHidden(true)
            }
            Text(value).font(.system(.footnote,design:.monospaced)).textSelection(.enabled)
                .accessibilityLabel("Pickup code \(value)")
        }
    }

    private func image() -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(value.utf8)
        guard let output = filter.outputImage,
              let image = CIContext().createCGImage(output,from:output.extent) else { return nil }
        return UIImage(cgImage:image)
    }
}
#else
struct OperationsView: View {
    let api: API
    @State private var stock: [Stock] = []
    @State private var query = ""
    @State private var receiving = false
    @State private var error = ""
    @State private var loading = false

    var body: some View {
        NavigationSplitView {
            List { Label("Inventory",systemImage:"shippingbox") }
                .navigationTitle("Operations")
        } detail: {
            VStack(alignment: .leading) {
                if loading { ProgressView() }
                if !error.isEmpty { Text(error).foregroundStyle(.red) }
                Table(stock.filter { query.isEmpty || "\($0.gym) \($0.meal) \($0.lot)".localizedCaseInsensitiveContains(query) }) {
                    TableColumn("Gym",value:\.gym)
                    TableColumn("Meal",value:\.meal)
                    TableColumn("Lot",value:\.lot)
                    TableColumn("On hand") { Text(String($0.onHand)) }
                    TableColumn("Reserved") { Text(String($0.held)) }
                }
            }
            .navigationTitle("Gym inventory")
            .searchable(text:$query)
            .toolbar {
                Button("Receive stock") { receiving = true }.disabled(api.token.isEmpty)
                Button("Refresh") { Task { await load() } }.disabled(loading)
            }
            .sheet(isPresented: $receiving) {
                ReceiveStockView(api: api) { await load() }
            }
            .task(id:api.token) { await load() }
        }
    }

    @MainActor private func load() async {
        let span = OSSignpostID(log: telemetry)
        os_signpost(.begin, log: telemetry, name: "Inventory refresh", signpostID: span)
        defer { os_signpost(.end, log: telemetry, name: "Inventory refresh", signpostID: span) }
        loading = true
        defer { loading = false }
        do { stock = try await api.request("v1/ops/stock"); error = "" }
        catch { stock = []; self.error = error.localizedDescription }
    }
}
struct ReceiveStockView: View {
    let api: API
    let refresh: () async -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var gym = ""
    @State private var recipe = ""
    @State private var lot = ""
    @State private var useBy = Date().addingTimeInterval(3600)
    @State private var quantity = 1
    @State private var error = ""
    @State private var saving = false

    var body: some View {
        Form {
            TextField("Gym ID", text: $gym)
            TextField("Approved recipe ID", text: $recipe)
            TextField("Lot ID", text: $lot)
            DatePicker("Use by", selection: $useBy)
            Stepper("Packs: \(quantity)", value: $quantity, in: 1...10000)
            if !error.isEmpty { Text(error).foregroundStyle(.red) }
            HStack {
                Button("Cancel") { dismiss() }.disabled(saving)
                Button("Receive stock") { Task { await save() } }
                    .disabled(saving || gym.isEmpty || recipe.isEmpty || lot.isEmpty)
            }
        }.padding().frame(minWidth: 420)
    }

    @MainActor private func save() async {
        saving = true
        defer { saving = false }
        let delivery = StockDelivery(gym:gym,recipe:recipe,lot:lot,
            useBy:ISO8601DateFormatter().string(from:useBy),quantity:quantity)
        do {
            let _: StockReceipt = try await api.request("v1/ops/stock",body:JSONEncoder().encode(delivery))
            await refresh()
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}
#endif
