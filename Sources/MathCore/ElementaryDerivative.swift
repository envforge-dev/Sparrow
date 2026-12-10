import Foundation

// A deliberately bounded symbolic chain-rule solver. Supports one outer
// elementary function of a polynomial, or a polynomial on its own.
public enum ElementaryDerivative {
 public static func solve(_ input:String)throws->WorkedResult {
  try InputLimits.validate(input)
  guard input.range(of:#"[0-9.]\s+[0-9.]|[a-zA-Z]\s+[a-zA-Z]"#,options:.regularExpression)==nil else{throw MathError.invalid}
  if let polynomial=try? Symbolic.derivative(input){return polynomial}
  let text=Equation.normalize(input)
  guard let open=text.firstIndex(of:"("),text.last==")" else{throw MathError.invalid}
  let name=String(text[..<open])
  let argument=String(text[text.index(after:open)..<text.index(before:text.endIndex)])
  let p=try Symbolic.coefficients(argument)
  let u=Symbolic.render(p)
  // Render polynomial derivatives using the existing bounded engine.
  let inner=try Symbolic.derivative(argument).answer
  let factor:String,domain:String
  switch name {
  case "sin":factor="cos(\(u))";domain="All real x."
  case "cos":factor="-sin(\(u))";domain="All real x."
  case "tan":factor="1/(cos(\(u))^2)";domain="Where cos(u) is nonzero."
  case "exp":factor="exp(\(u))";domain="All real x."
  case "ln":factor="1/(\(u))";domain="Where u > 0."
  case "log":factor="1/((\(u))*ln(10))";domain="Where u > 0."
  case "sqrt":factor="1/(2*sqrt(\(u)))";domain="Formula applies where u > 0."
  case "sinh":factor="cosh(\(u))";domain="All real x."
  case "cosh":factor="sinh(\(u))";domain="All real x."
  case "tanh":factor="1/(cosh(\(u))^2)";domain="All real x."
  default:throw MathError.invalid
  }
  // Constant inputs still need to be in the real function's domain.
  if p.count==1 {
   _=try Engine.solve(name+"("+String(p[0])+")")
   return WorkedResult(answer:"0",steps:["The inner expression is constant.","The derivative of a defined constant function is zero."])
  }
  let answer=inner=="1" ? factor : "(\(inner))*(\(factor))"
  return WorkedResult(answer:answer,steps:["Let u = \(u).","Differentiate the inner polynomial: u′ = \(inner).","Differentiate the outer function with respect to u: \(factor).","Apply the chain rule d(f(u))/dx = f′(u)·u′.","Angles are in radians. "+domain])
 }
}
