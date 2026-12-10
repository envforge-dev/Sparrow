import SwiftUI
struct SolverView: View {
 enum Mode: String, CaseIterable { case quadratic = "Quadratic", linear = "Linear system", matrix = "Square matrix", fraction = "Exact fractions", stats = "Statistics", derivative = "Derivative", integral = "Integral", equation = "Equation", expand = "Expand polynomial", symbolicDerivative = "Symbolic derivative", antiderivative = "Antiderivative", factor = "Quadratic factorization", complex = "Complex numbers", binomial = "Binomial probability", normal = "Normal distribution", root = "Numerical root", secondDerivative = "Second derivative" }
 @State private var mode = Mode.quadratic
 @State private var input = "1,-5,6"
 @State private var function = "x^2"
 @State private var result: WorkedResult?
 @State private var complexOperation = ComplexMath.Operation.add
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
  case .root: return "Lower,upper bounds with opposite function signs"
  case .secondDerivative: return "Evaluation point x"
  case .factor: return "Quadratic polynomial with integer coefficients, e.g. 2x^2+5x+2"
  case .complex: return "Two complex numbers: a,b,c,d represents a+bi and c+di"
  case .binomial: return "Trials n, successes k, probability p (0 to 1)"
  case .normal: return "Mean, standard deviation, observed value"
  case .equation: return "Equation in x, degree at most two"
  case .symbolicDerivative: return "Expression in x, e.g. x*sin(x), sin(exp(x)), (x+1)/(x-1). Radians."
  case .expand,.antiderivative: return "Polynomial in x, e.g. (x+2)^2"
  }
 }
 var body: some View {
  NavigationStack {
   Form {
    Section("Reference tools") {
     NavigationLink { EngineeringView() } label: { Label("Unit conversion",systemImage:"arrow.left.arrow.right") }
     NavigationLink { ConstantsView() } label: { Label("Scientific constants",systemImage:"book") }
     NavigationLink { PrivacyView() } label: { Label("Privacy and local data",systemImage:"hand.raised") }
    }
    Section("Method") {
     Picker("Operation",selection:$mode) { ForEach(Mode.allCases,id:\.self) { Text($0.rawValue).tag($0) } }
     Text(hint).font(.subheadline).foregroundStyle(.secondary)
     if mode == .complex { Picker("Complex operation",selection:$complexOperation){ForEach(ComplexMath.Operation.allCases,id:\.self){Text($0.rawValue).tag($0)}}.onChange(of:complexOperation){_ in result=nil;error=""} }
     if [.derivative,.integral,.root,.secondDerivative].contains(mode) { TextField("Function of x (radians)",text:$function).autocorrectionDisabled().onChange(of:function){_ in result=nil;error=""} }
     TextField("Values",text:$input,axis:.vertical).accessibilityLabel("Problem values").accessibilityHint(hint).autocorrectionDisabled().textInputAutocapitalization(.never).onChange(of:input){_ in result=nil;error=""}
     Button("Solve",action:solve).disabled(input.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
    }
    if let result = result {
     Section("Result") { Text(result.answer).font(.title2).textSelection(.enabled).accessibilityLabel("Solution: "+result.answer); ShareLink(item: input+"\n"+result.answer+"\n"+result.steps.joined(separator:"\n")) }
     Section("Explanation") { ForEach(Array(result.steps.enumerated()),id:\.offset) { item in Text("\(item.offset+1). \(item.element)").textSelection(.enabled) } }
    }
    if !error.isEmpty { Section("Unable to solve") { Text(error).foregroundStyle(.secondary) } }
   }.navigationTitle("Solver").onChange(of:mode) { _ in result = nil; error = ""; input = "" }
  }
 }
 func solve() {
  result = nil; error = ""
  do {
   switch mode {
   case .factor: result = try QuadraticFactor.solve(input); return
   case .fraction: result = try ExactFractions.solve(input); return
   case .equation: result = try Equation.solve(input); return
   case .expand: result = try Symbolic.expand(input); return
   case .symbolicDerivative: result = try ExpressionDerivative.solve(input); return
   case .antiderivative: result = try Symbolic.antiderivative(input); return
   default: break
   }
   let values=try InputLimits.numericList(input,maxValues:mode == .stats ? 10000 : mode == .matrix ? 36 : 6)
   switch mode {
   case .quadratic: guard values.count == 3 else { throw MathError.invalid }; result = try Advanced.quadratic(values[0],values[1],values[2])
   case .linear: guard values.count == 6 else { throw MathError.invalid }; result = try Advanced.linear(values[0],values[1],values[2],values[3],values[4],values[5])
   case .matrix: result = try SquareMatrix.solve(values)
   case .complex: guard values.count==4 else{throw MathError.invalid};result=try ComplexMath.solve(values,operation:complexOperation)
   case .binomial: guard values.count==3 else{throw MathError.invalid};result=try Probability.binomial(values[0],values[1],values[2])
   case .normal: guard values.count==3 else{throw MathError.invalid};result=try Probability.normal(values[0],values[1],values[2])
   case .factor,.fraction,.equation,.expand,.symbolicDerivative,.antiderivative: throw MathError.invalid
   case .stats: result = try Advanced.statistics(values)
   case .root: guard values.count==2 else{throw MathError.invalid};result=try Numerical.root(function,lower:values[0],upper:values[1])
   case .secondDerivative: guard values.count==1 else{throw MathError.invalid};result=try Numerical.secondDerivative(function,at:values[0])
   case .derivative: guard values.count == 1 else { throw MathError.invalid }; result = try Advanced.derivative(function,at:values[0])
   case .integral: guard values.count == 2 else { throw MathError.invalid }; result = try Advanced.integral(function,from:values[0],to:values[1])
   }
  } catch { self.error = error.localizedDescription }
 }
}
