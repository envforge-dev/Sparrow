import SwiftUI

#if os(macOS)
struct PickupHoursView: View {
    let api: API
    @Environment(\.dismiss) private var dismiss
    @State private var gyms: [Gym] = []
    @State private var hours: [PickupHours] = []
    @State private var gym = ""
    @State private var day = 1
    @State private var closed = true
    @State private var opens = 360
    @State private var closes = 1320
    @State private var busy = false
    @State private var loadedGym = ""
    @State private var message = ""
    private let weekdays = ["Monday","Tuesday","Wednesday","Thursday","Friday","Saturday","Sunday"]

    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack {
                Text("Gym pickup hours").font(.title2.bold())
                Spacer()
                Button("Done") { dismiss() }.disabled(busy)
            }
            Form {
                Picker("Gym",selection:$gym) {
                    Text("Choose a gym").tag("")
                    ForEach(gyms) { Text($0.name).tag($0.id) }
                }.disabled(busy)
                if !gym.isEmpty {
                    Picker("Weekday",selection:$day) {
                        ForEach(1...7,id:\.self) { Text(weekdays[$0-1]).tag($0) }
                    }
                    Toggle("Closed for pickup",isOn:$closed)
                    if !closed {
                        Picker("Opens",selection:$opens) {
                            ForEach(0..<96,id:\.self) { Text(clock($0*15)).tag($0*15) }
                        }
                        Picker("Closes",selection:$closes) {
                            ForEach(1...96,id:\.self) { Text(clock($0*15)).tag($0*15) }
                        }
                    }
                    Text("Bengaluru time. Changes apply to new reservations.")
                        .font(.caption).foregroundStyle(.secondary)
                    Button("Save pickup hours") { Task { await save() } }
                        .disabled(busy || loadedGym != gym || (!closed && closes<=opens))
                }
            }.disabled(busy)
            if !message.isEmpty { Text(message) }
        }
        .padding(24).frame(minWidth:470)
        .task {
            do { gyms = try await api.request("v1/gyms") }
            catch { message=error.localizedDescription }
        }
        .task(id:gym) { await fetchHours(gym) }
        .onChange(of:day) { _ in loadDay() }
    }

    private func clock(_ minutes:Int) -> String {
        String(format:"%02d:%02d",minutes/60,minutes%60)
    }

    private func loadDay() {
        let selected=hours.first { $0.weekday == day }
        closed=selected == nil
        opens=selected?.openMinute ?? 360
        closes=selected?.closeMinute ?? 1320
    }

    @MainActor private func fetchHours(_ target:String) async {
        loadedGym=""
        guard !target.isEmpty else { hours=[]; loadDay(); return }
        do {
            let incoming:[PickupHours]=try await api.request("v1/ops/gyms/\(target)/pickup-hours")
            guard !Task.isCancelled, gym==target else { return }
            hours=incoming
            loadedGym=target
            loadDay()
        } catch {
            guard !Task.isCancelled, gym==target else { return }
            message=error.localizedDescription
        }
    }

    @MainActor private func save() async {
        let target=gym
        busy=true
        defer { busy=false }
        let update=PickupHoursUpdate(weekday:day,openMinute:closed ? nil : opens,closeMinute:closed ? nil : closes)
        do {
            let _:[String:String]=try await api.request("v1/ops/gyms/\(target)/pickup-hours",
                body:JSONEncoder().encode(update))
            message="Pickup hours saved."
            await fetchHours(target)
        } catch { message=error.localizedDescription }
    }
}
#endif
