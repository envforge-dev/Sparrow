import SwiftUI
import PhotosUI
import Vision
import UIKit

@main struct MathForgeApp: App {
 var body: some Scene { WindowGroup { Workspace().tint(.purple) } }
}
struct Workspace: View {
 @State private var expression = ""
 @State private var answer = ""
 @State private var steps: [String] = []
 @State private var degrees = false
 @State private var photo: PhotosPickerItem?
 @State private var recognized = ""
 @State private var scanStatus = ""
 @AppStorage("history") private var history = ""
 let keys = ["sin","cos","tan","sqrt","log","ln","π","e","(",")","^","abs","7","8","9","÷","4","5","6","×","1","2","3","−","AC","0",".","+","⌫","="]
 var body: some View {
  TabView {
   NavigationStack {
    ScrollView {
     VStack(alignment: .trailing, spacing: 16) {
      Toggle("Degrees", isOn: $degrees)
      TextField("Enter expression", text: $expression).font(.title2.monospaced()).multilineTextAlignment(.trailing).autocorrectionDisabled().textInputAutocapitalization(.never)
      Text(answer.isEmpty ? "0" : answer).font(.system(size: 48, weight: .light, design: .monospaced)).minimumScaleFactor(0.4).lineLimit(2).accessibilityLabel("Result " + answer)
      LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 9) {
       ForEach(keys, id: \.self) { key in
        Button { press(key) } label: {
         Text(key).font(.title3.weight(.medium)).frame(maxWidth: .infinity, minHeight: 48)
          .background(key == "=" ? Color.purple : Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 19))
          .foregroundStyle(key == "=" ? Color.white : Color.primary)
        }.buttonStyle(.plain)
       }
      }
      if !steps.isEmpty {
       VStack(alignment: .leading, spacing: 12) {
        Text("Explanation").font(.headline)
        ForEach(Array(steps.enumerated()), id: \.offset) { item in Text("\(item.offset + 1). \(item.element)").font(.body.monospaced()) }
       }.frame(maxWidth: .infinity, alignment: .leading)
      }
     }.padding()
    }.navigationTitle("Calculator")
   }.tabItem { Label("Calculate", systemImage: "plus.forwardslash.minus") }
   SolverView().tabItem { Label("Solver", systemImage: "function") }
   NavigationStack {
    Form {
     PhotosPicker(selection: $photo, matching: .images) { Label("Upload problem", systemImage: "photo") }
     Text(scanStatus).foregroundStyle(.secondary)
     TextField("Review recognized expression", text: $recognized, axis: .vertical)
     Button("Solve") { expression = recognized; calculate() }
     Text(answer).font(.title2)
     ForEach(Array(steps.enumerated()), id: \.offset) { item in Text(item.element) }
    }.navigationTitle("Scan Math")
     .task(id: photo) {
      guard let photo = photo else { return }
      do {
       guard let data = try await photo.loadTransferable(type: Data.self), let image = UIImage(data: data)?.cgImage else { throw MathError.invalid }
       let request = VNRecognizeTextRequest()
       request.recognitionLevel = .accurate
       try VNImageRequestHandler(cgImage: image).perform([request])
       recognized = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ")
       scanStatus = recognized.isEmpty ? "No text detected." : "Review the recognized text before solving."
      } catch { scanStatus = error.localizedDescription }
     }
   }.tabItem { Label("Scan", systemImage: "viewfinder") }
   NavigationStack {
    VStack {
     TextField("Function of x, e.g. x^2", text: $expression).textFieldStyle(.roundedBorder).padding()
     Canvas { context, size in
      let cx = size.width / 2, cy = size.height / 2
      var axes = Path(); axes.move(to: CGPoint(x: 0,y: cy)); axes.addLine(to: CGPoint(x: size.width,y: cy)); axes.move(to: CGPoint(x: cx,y: 0)); axes.addLine(to: CGPoint(x: cx,y: size.height))
      context.stroke(axes, with: .color(.secondary))
      var curve = Path(); var previous: CGPoint?
      for pixel in 0..<max(0, Int(size.width)) {
       let x = Double((CGFloat(pixel)-cx)/30)
       guard let y = try? Engine.solve(expression, degrees: degrees, x: x).value, abs(y) < 10000 else { previous = nil; continue }
       let point = CGPoint(x: CGFloat(pixel), y: cy-CGFloat(y)*30)
       if let last = previous, abs(last.y-point.y) < size.height { curve.addLine(to: point) } else { curve.move(to: point) }
       previous = point
      }
      context.stroke(curve, with: .color(.purple), lineWidth: 2)
     }.padding()
     Text("30 points per unit · real-valued functions").font(.caption)
    }.navigationTitle("Graph")
   }.tabItem { Label("Graph", systemImage: "chart.xyaxis.line") }
   NavigationStack {
    List {
     ForEach(Array(history.split(separator: "\n").enumerated()), id: \.offset) { item in Text(String(item.element)) }
     Button("Clear history", role: .destructive) { history = "" }
    }.navigationTitle("History")
   }.tabItem { Label("History", systemImage: "clock") }
  }
 }
 func press(_ key: String) {
  switch key {
  case "AC": expression = ""; answer = ""; steps = []
  case "⌫": if !expression.isEmpty { expression.removeLast() }
  case "=": calculate()
  case "sin","cos","tan","sqrt","log","ln","abs": expression += key + "("
  default: expression += key
  }
 }
 func calculate() {
  do {
   let result = try Engine.solve(expression, degrees: degrees)
   answer = String(format: "%.12g", result.value)
   steps = result.steps
   history = String((expression + " = " + answer + "\n" + history).prefix(20000))
  } catch { answer = error.localizedDescription; steps = [] }
 }
}
