import SwiftUI
import Security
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
    @State private var draftEndpoint = ""
    @State private var draftStaffToken = ""
    #if os(iOS)
    @State private var showAccount = false
    #endif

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
                #if os(iOS)
                if let api = api {
                    Button(api.token.isEmpty ? "Sign in" : "Account") { showAccount = true }
                }
                #endif
                Button("Connection") { openConfiguration() }
            }
            .padding()
            .background(ivory)
            if let api = api {
                #if os(macOS)
                OperationsView(api: api).id(endpoint)
                #else
                ShopView(api: api, requestSignIn: { showAccount = true }).id(endpoint)
                #endif
            } else {
                Spacer()
                Button("Connect to Sparrowspoon") { openConfiguration() }
                Spacer()
            }
        }
        .sheet(isPresented: $showConfiguration) {
            VStack(alignment: .leading, spacing: 16) {
                Text("API connection").font(.title2)
                TextField("https://your-staging-host", text: $draftEndpoint)
                #if os(macOS)
                SecureField("Staff access token", text: $draftStaffToken)
                #endif
                Text("Browsing is public. Staff and order actions require access.")
                    .font(.footnote)
                Button("Done") {
                    let updated = draftEndpoint.trimmingCharacters(in: .whitespacesAndNewlines)
                    #if os(macOS)
                    token = draftStaffToken
                    #else
                    if endpoint != updated { token = CustomerCredentials.read(endpoint: updated) }
                    #endif
                    endpoint = updated
                    showConfiguration = false
                }
            }
            .padding(24)
            #if os(macOS)
            .frame(minWidth: 380)
            #endif
        }
        #if os(iOS)
        .task(id: endpoint) { token = CustomerCredentials.read(endpoint: endpoint) }
        .sheet(isPresented: $showAccount) {
            if let api = api {
                CustomerAccountView(api: api) { newToken in
                    try CustomerCredentials.store(newToken, endpoint: endpoint)
                    token = newToken
                }
            }
        }
        #endif
    }

    private func openConfiguration() {
        draftEndpoint = endpoint
        draftStaffToken = ""
        showConfiguration = true
    }
}

#if os(iOS)
import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins

struct ShopView: View {
    let api: API
    let requestSignIn: () -> Void
    @AppStorage("selected-gym") private var selection = ""
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var gyms: [Gym] = []
    @State private var meals: [Meal] = []
    @State private var orders: [Order] = []
    @State private var menuGym = ""
    @State private var loading = false
    @State private var search = ""
    @State private var error = ""
    @State private var tab = 0
    @State private var cart: [CartLine] = []
    @State private var pickup = ""
    @State private var slots: [PickupSlot] = []
    @State private var attempt: Reservation?
    @State private var checkingOut = false

    private struct CartLine: Identifiable {
        let meal: Meal
        var quantity: Int
        var id: String { meal.id }
    }

    private var packCount: Int { cart.reduce(0) { $0 + $1.quantity } }

    private func currentMeal(_ id: String) -> Meal? {
        guard menuGym == selection else { return nil }
        return meals.first { $0.id == id }
    }

    private var cartReady: Bool {
        !selection.isEmpty && menuGym == selection && !loading && !cart.isEmpty
            && cart.allSatisfy { (currentMeal($0.id)?.available ?? 0) >= $0.quantity }
    }

    private func add(_ meal: Meal) {
        guard packCount < 20, !checkingOut, currentMeal(meal.id) != nil else { return }
        if let index = cart.firstIndex(where: { $0.id == meal.id }) {
            guard cart[index].quantity < meal.available else { return }
            cart[index].quantity += 1
        } else {
            cart.append(CartLine(meal:meal,quantity:1))
        }
        tab = 1
    }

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
                        }.disabled(checkingOut)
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
                                        if let value = meal.ingredients { Text("Ingredients: \(value)") }
                                        if let value = meal.allergens { Text("Allergens: \(value)") }
                                        if let value = meal.storageInstructions { Text(value) }
                                        if let nutrients = meal.nutrition {
                                            ForEach(nutrientFields, id: \.key) { field in
                                                if let value = nutrients[field.key] ?? nutrients[field.camelKey] {
                                                    Text("\(field.label): \(value.formatted()) \(field.unit)")
                                                }
                                            }
                                        }
                                        Button(meal.available > 0 ? "Add to cart" : "Sold out") { add(meal) }
                                            .buttonStyle(.borderedProminent)
                                            .disabled(checkingOut || packCount >= 20 || meal.available <=
                                                (cart.first { $0.id == meal.id }?.quantity ?? 0))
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
            }
            .tabItem { Label("Menu", systemImage: "fork.knife") }.tag(0)
            NavigationStack {
                Form {
                    if cart.isEmpty {
                        Text("Your cart is empty")
                    } else {
                        if let gym = gyms.first(where: { $0.id == selection }) { Text(gym.name).font(.headline) }
                        if !cartReady { Text("Review availability at the selected gym before checking out.") }
                        ForEach(cart) { line in
                            let current = currentMeal(line.id)
                            VStack(alignment: .leading, spacing: 8) {
                                Text(line.meal.name).font(.headline)
                                Text(price((current?.pricePaise ?? line.meal.pricePaise) * line.quantity))
                                if (current?.available ?? 0) < line.quantity {
                                    Text("Only \(current?.available ?? 0) available here").foregroundStyle(.red)
                                }
                                HStack {
                                    Button { adjust(line.id, by: -1) } label: { Label("Fewer", systemImage:"minus") }
                                        .disabled(checkingOut || line.quantity <= 1)
                                    Text("\(line.quantity)")
                                    Button { adjust(line.id, by: 1) } label: { Label("More", systemImage:"plus") }
                                        .disabled(checkingOut || packCount >= 20 || (current?.available ?? 0) <= line.quantity)
                                    Spacer()
                                    Button("Remove", role: .destructive) { cart.removeAll { $0.id == line.id } }
                                        .disabled(checkingOut)
                                }.buttonStyle(.borderless)
                            }
                        }
                        if menuGym == selection && !slots.isEmpty {
                            Picker("Pickup window (IST)", selection: $pickup) {
                                Text("Choose a time").tag("")
                                ForEach(slots) { slot in Text(slotLabel(slot)).tag(slot.startAt) }
                            }.disabled(checkingOut)
                        } else {
                            Text("No pickup windows available")
                            Button("Refresh pickup windows") { Task { await load() } }.disabled(checkingOut)
                        }
                        Text("Estimated total: \(price(cart.reduce(0) { $0 + (currentMeal($1.id)?.pricePaise ?? $1.meal.pricePaise) * $1.quantity }))")
                        Button(api.token.isEmpty ? "Sign in to checkout" : "Open payment checkout") {
                            if api.token.isEmpty { requestSignIn() }
                            else { Task { await checkout() } }
                        }.disabled(checkingOut || !cartReady || !slots.contains(where: { $0.startAt == pickup }))
                    }
                    if !error.isEmpty { Text(error).foregroundStyle(.red) }
                }.navigationTitle("Cart")
            }.tabItem { Label("Cart",systemImage:"basket") }.tag(1)
            NavigationStack {
                List {
                    if !error.isEmpty { Text(error).foregroundStyle(.red) }
                    if api.token.isEmpty { Button("Sign in to see orders", action: requestSignIn) }
                    else if orders.isEmpty { Text("No orders to show") }
                    ForEach(orders) { order in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(order.status.replacingOccurrences(of:"_",with:" ").capitalized).font(.headline)
                            if let refund = order.refundStatus { Text("Refund: \(refund.capitalized)") }
                            Text(price(order.totalPaise))
                            ForEach(order.lines) { line in
                                Text("\(line.quantity) × \(line.name)")
                            }
                            if let url = order.checkoutUrl { Link("Continue payment", destination:url) }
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
        .onChange(of: scenePhase) { phase in
            if phase == .active && tab == 2 { Task { await loadOrders() } }
        }
    }

    private func slotLabel(_ slot: PickupSlot) -> String {
        let parser = ISO8601DateFormatter()
        guard let start = parser.date(from: slot.startAt) ?? fractionalDate.date(from: slot.startAt),
            let end = parser.date(from: slot.endAt) ?? fractionalDate.date(from: slot.endAt) else {
            return slot.startAt
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier:"en_IN")
        formatter.timeZone = TimeZone(identifier:"Asia/Kolkata")
        formatter.dateFormat = "EEE d MMM, h:mm a"
        let startLabel = formatter.string(from:start)
        formatter.dateFormat = "h:mm a"
        return startLabel + " – " + formatter.string(from:end)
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
            async let menuRequest: [Meal] = api.request("v1/gyms/\(target)/menu")
            async let slotRequest: [PickupSlot] = api.request("v1/gyms/\(target)/pickup-slots")
            let (incomingMeals,incomingSlots) = try await (menuRequest,slotRequest)
            guard !Task.isCancelled, target == selection else { return }
            if menuGym != target || !incomingSlots.contains(where: { $0.startAt == pickup }) { pickup = "" }
            slots = incomingSlots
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

    private func adjust(_ id: String, by delta: Int) {
        guard !checkingOut, let index = cart.firstIndex(where: { $0.id == id }) else { return }
        let next = cart[index].quantity + delta
        guard next >= 1, delta < 0 || (packCount < 20 && next <= (currentMeal(id)?.available ?? 0)) else { return }
        cart[index].quantity = next
    }

    @MainActor private func checkout() async {
        guard !checkingOut, cartReady, slots.contains(where: { $0.startAt == pickup }) else { return }
        checkingOut = true
        defer { checkingOut = false }
        let span = OSSignpostID(log: telemetry)
        os_signpost(.begin, log: telemetry, name: "Checkout", signpostID: span)
        defer { os_signpost(.end, log: telemetry, name: "Checkout", signpostID: span) }
        let date = pickup
        let items = Dictionary(uniqueKeysWithValues:cart.map { ($0.id,$0.quantity) })
        let key: UUID
        if let previous = attempt, previous.gym == selection, previous.items == items, previous.pickupAt == date {
            key = previous.key
        } else { key = UUID() }
        let reservation = Reservation(gym:selection,pickupAt:date,items:items,key:key)
        attempt = reservation
        do {
            let checkout: Checkout = try await api.request("v1/reservations",body:JSONEncoder().encode(reservation))
            cart = []
            tab = 2
            openURL(checkout.checkoutUrl)
        } catch { self.error = error.localizedDescription }
    }

    @MainActor private func loadOrders() async {
        guard !api.token.isEmpty else { orders = []; return }
        do {
            let incoming: [Order] = try await api.request("v1/orders")
            guard !Task.isCancelled else { return }
            orders = incoming
        } catch {
            guard !Task.isCancelled else { return }
            orders = []
            self.error = error.localizedDescription
        }
    }
}

enum CustomerCredentials {
    private static func query(endpoint: String) -> [String: Any] {
        [kSecClass as String:kSecClassGenericPassword,
         kSecAttrService as String:"in.sparrowspoon.customer",
         kSecAttrAccount as String:endpoint]
    }

    static func read(endpoint: String) -> String {
        var item = query(endpoint: endpoint)
        item[kSecReturnData as String] = true
        var value: CFTypeRef?
        guard SecItemCopyMatching(item as CFDictionary, &value) == errSecSuccess,
              let data = value as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    static func store(_ token: String, endpoint: String) throws {
        var item = query(endpoint: endpoint)
        let result: OSStatus
        if token.isEmpty {
            result = SecItemDelete(item as CFDictionary)
            if result == errSecItemNotFound { return }
        } else {
            let data = Data(token.utf8)
            let updated = SecItemUpdate(item as CFDictionary, [kSecValueData as String:data] as CFDictionary)
            if updated == errSecItemNotFound {
                item[kSecValueData as String] = data
                item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
                result = SecItemAdd(item as CFDictionary,nil)
            } else {
                result = updated
            }
        }
        guard result == errSecSuccess else {
            throw APIError(message:"Could not update the saved sign-in on this device.")
        }
    }
}

struct CustomerAccountView: View {
    let api: API
    let onSession: (String) throws -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var password = ""
    @State private var registering = false
    @State private var busy = false
    @State private var message = ""

    var body: some View {
        NavigationStack {
            Form {
                if api.token.isEmpty {
                    TextField("Email", text: $email)
                        .keyboardType(.emailAddress).textContentType(.emailAddress)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField("Password", text: $password)
                        .textContentType(registering ? .newPassword : .password)
                    Button(registering ? "Create account" : "Sign in") {
                        Task { await submit() }
                    }.disabled(busy || email.isEmpty || password.count < 12)
                    Button(registering ? "Use an existing account" : "Create an account") {
                        registering.toggle()
                        message = ""
                    }.disabled(busy)
                } else {
                    Button("Sign out", role: .destructive) { Task { await submit() } }
                        .disabled(busy)
                }
                if busy { ProgressView() }
                if !message.isEmpty { Text(message).foregroundStyle(.red) }
            }
            .navigationTitle("Account")
            .toolbar { Button("Done") { dismiss() }.disabled(busy) }
        }
    }

    @MainActor private func submit() async {
        busy = true
        message = ""
        defer { busy = false }
        do {
            if api.token.isEmpty {
                let endpoint = registering ? "register" : "sign-in"
                let credentials = try JSONEncoder().encode(["email":email,"password":password])
                let session: CustomerSession = try await api.request("v1/account/\(endpoint)",body:credentials)
                try onSession(session.token)
            } else {
                let _: [String:String] = try await api.request("v1/account/sign-out",body:Data("{}".utf8))
                try onSession("")
            }
            dismiss()
        } catch { message = error.localizedDescription }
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
    @State private var selection: Stock.ID?
    @State private var controlBatch: Stock?
    @State private var showRecipes = false
    @State private var showPickupHours = false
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
                Table(stock.filter { query.isEmpty || "\($0.gym) \($0.meal) \($0.lot)".localizedCaseInsensitiveContains(query) }, selection: $selection) {
                    TableColumn("Gym",value:\.gym)
                    TableColumn("Meal",value:\.meal)
                    TableColumn("Lot",value:\.lot)
                    TableColumn("On hand") { Text(String($0.onHand)) }
                    TableColumn("Reserved") { Text(String($0.held)) }
                    TableColumn("Status") { Text($0.quarantined ? "Recalled" : "In stock") }
                }
            }
            .navigationTitle("Gym inventory")
            .searchable(text:$query)
            .toolbar {
                Button("Recipes") { showRecipes = true }.disabled(api.token.isEmpty)
                Button("Pickup hours") { showPickupHours = true }.disabled(api.token.isEmpty)
                Button("Receive stock") { receiving = true }.disabled(api.token.isEmpty)
                Button("Batch controls") { controlBatch = stock.first { $0.id == selection } }
                    .disabled(selection == nil)
                Button("Refresh") { Task { await load() } }.disabled(loading)
            }
            .sheet(isPresented: $receiving) {
                ReceiveStockView(api: api) { await load() }
            }
            .sheet(isPresented: $showRecipes) { RecipeReviewView(api:api) }
            .sheet(isPresented: $showPickupHours) { PickupHoursView(api:api) }
            .sheet(item: $controlBatch) { batch in
                StockControlsView(api: api, batch: batch) { await load() }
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
struct StockControlsView: View {
    let api: API
    let batch: Stock
    let refresh: () async -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var reason = ""
    @State private var quantity = 1
    @State private var orders: [AffectedOrder] = []
    @State private var error = ""
    @State private var busy = false
    @State private var showRecall = false

    var body: some View {
        Form {
            Text(batch.meal).font(.headline)
            Text("\(batch.gym) · \(batch.lot)")
            TextField("Audit reason", text: $reason)
            if batch.onHand > batch.held {
                Stepper("Waste packs: \(quantity)", value: $quantity, in: 1...min(10000,batch.onHand-batch.held))
                Button("Record waste") { Task { await change("waste") } }
                    .disabled(busy || reason.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            }
            if !batch.quarantined {
                Button("Recall batch", role: .destructive) { showRecall = true }
                    .disabled(busy || reason.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            }
            Section("Affected orders") {
                if orders.isEmpty { Text("No orders to display") }
                ForEach(orders) { order in
                    Text("\(order.id) · \(order.status) · \(order.quantity)")
                        .font(.caption).textSelection(.enabled)
                }
            }
            if !error.isEmpty { Text(error).foregroundStyle(.red) }
            Button("Done") { dismiss() }.disabled(busy)
        }
        .padding().frame(minWidth: 500)
        .confirmationDialog("Recall this batch?", isPresented:$showRecall, titleVisibility:.visible) {
            Button("Block batch sales and pickup", role:.destructive) { Task { await change("recall") } }
        }
        .task {
            do { orders = try await api.request("v1/ops/stock/\(batch.id)/affected-orders") }
            catch { self.error = error.localizedDescription }
        }
    }

    @MainActor private func change(_ action: String) async {
        busy = true
        defer { busy = false }
        do {
            let details = StockControl(reason:reason,quantity:quantity)
            let _: StockReceipt = try await api.request("v1/ops/stock/\(batch.id)/\(action)",
                body:JSONEncoder().encode(details))
            await refresh()
            dismiss()
        } catch { self.error = error.localizedDescription }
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
