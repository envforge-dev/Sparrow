import SwiftUI
struct SolverView: View {
 enum Mode: String, CaseIterable { case quadratic = "Quadratic", linear = "Linear system", matrix = "Square matrix", fraction = "Exact fractions", stats = "Statistics", derivative = "Derivative", integral = "Integral", equation = "Equation", expand = "Expand polynomial", symbolicDerivative = "Symbolic derivative", antiderivative = "Antiderivative" }
 @State private var mode = Mode.quadratic
 @State private var input = "1,-5,6"
 @State private var function = "x^2"
 @State private var result: WorkedResult?
 @State private var error = ""
 var hint: String {
  switch mode {
  case .quadratic: return "a,b,c for ax² + bx + c = 0"
  case .linear: return "a,b,c,d,e,f for ax+by=c; dx+ey=f"
  case .matrix: return "Enter 4, 9, 16, 25 or 36 numbers in row order (2×2 to 6×6)."
  case .fraction: return "Exact arithmetic, e.g. 1/3 + 1/6"
  case .stats: return "Comma-separated observations"
  case .derivative: return "Evaluation point x"
  case .integral: return "Lower,upper bounds"
  case .equation: return "Equation in x, degree at most two"
  case .expand,.symbolicDerivative,.antiderivative: return "Polynomial in x, e.g. (x+2)^2"
  }
 }
 var body: some View {
  NavigationStack {
   Form {
    Section("Method") {
     Picker("Operation",selection:$mode) { ForEach(Mode.allCases,id:\.self) { Text($0.rawValue).tag($0) } }
     Text(hint).font(.caption).foregroundStyle(.secondary)
     if mode == .derivative || mode == .integral { TextField("Function of x (radians)",text:$function).autocorrectionDisabled().onChange(of:function){_ in result=nil;error=""} }
     TextField("Values",text:$input,axis:.vertical).autocorrectionDisabled().textInputAutocapitalization(.never).onChange(of:input){_ in result=nil;error=""}
     Button("Solve",action:solve)
    }
    if let result = result {
     Section("Result") { Text(result.answer).font(.title2).textSelection(.enabled) }
     Section("Explanation") { ForEach(Array(result.steps.enumerated()),id:\.offset) { item in Text("\(item.offset+1). \(item.element)") } }
    }
    if !error.isEmpty { Section("Unable to solve") { Text(error).foregroundStyle(.secondary) } }
   }.navigationTitle("Solver").onChange(of:mode) { _ in result = nil; error = ""; input = "" }
  }
 }
 func solve() {
  result = nil; error = ""
  do {
   switch mode {
   case .fraction: result = try ExactFractions.solve(input); return
   case .equation: result = try Equation.solve(input); return
   case .expand: result = try Symbolic.expand(input); return
   case .symbolicDerivative: result = try Symbolic.derivative(input); return
   case .antiderivative: result = try Symbolic.antiderivative(input); return
   default: break
   }
   let parts = input.split(separator:",",omittingEmptySubsequences:false)
   let values = try parts.map { part -> Double in
    guard let v = Double(part.trimmingCharacters(in:.whitespacesAndNewlines)),v.isFinite else { throw MathError.invalid }; return v
   }
   switch mode {
   case .quadratic: guard values.count == 3 else { throw MathError.invalid }; result = try Advanced.quadratic(values[0],values[1],values[2])
   case .linear: guard values.count == 6 else { throw MathError.invalid }; result = try Advanced.linear(values[0],values[1],values[2],values[3],values[4],values[5])
   case .matrix: result = try SquareMatrix.solve(values)
   case .fraction,.equation,.expand,.symbolicDerivative,.antiderivative: throw MathError.invalid
   case .stats: result = try Advanced.statistics(values)
   case .derivative: guard values.count == 1 else { throw MathError.invalid }; result = try Advanced.derivative(function,at:values[0])
   case .integral: guard values.count == 2 else { throw MathError.invalid }; result = try Advanced.integral(function,from:values[0],to:values[1])
   }
  } catch { self.error = error.localizedDescription }
 }
}
