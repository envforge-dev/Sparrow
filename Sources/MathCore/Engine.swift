import Foundation
public enum MathError: Error, LocalizedError {
 case invalid, domain
 public var errorDescription: String? { self == .invalid ? "Invalid or unsupported expression" : "Result is outside the real finite domain" }
}
public struct Solution {
 public let value: Double
 public let steps: [String]
}
public struct PreparedExpression: Sendable {
 fileprivate let chars: [Character]
 fileprivate let degrees: Bool
 public func evaluate(x: Double? = nil) throws -> Double {
  var p = Parser(chars:chars,degrees:degrees,x:x,trace:false)
  let v = try p.sum()
  guard p.i == p.chars.count else {throw MathError.invalid}
  guard v.isFinite else {throw MathError.domain}
  return v
 }
}
public enum Engine {
 public static func prepare(_ expression:String,degrees:Bool=false)throws->PreparedExpression {
  try InputLimits.validate(expression)
  guard expression.range(of:#"[0-9.]\s+[0-9.]|[a-zA-Z]\s+[a-zA-Z]"#,options:.regularExpression)==nil else {throw MathError.invalid}
  return PreparedExpression(chars:Array(expression.lowercased().replacingOccurrences(of:"×",with:"*").replacingOccurrences(of:"÷",with:"/").replacingOccurrences(of:"−",with:"-").filter{!$0.isWhitespace}),degrees:degrees)
 }
 public static func solve(_ expression:String,degrees:Bool=false,x:Double?=nil)throws->Solution {
  let prepared=try prepare(expression,degrees:degrees)
  var p=Parser(chars:prepared.chars,degrees:prepared.degrees,x:x,trace:true)
  let v=try p.sum()
  guard p.i==p.chars.count else{throw MathError.invalid}
  guard v.isFinite else{throw MathError.domain}
  return Solution(value:v,steps:p.steps)
 }
}
private struct Parser {
 let chars: [Character]
 let degrees: Bool
 let x: Double?
 let trace: Bool
 var i = 0
 var steps: [String] = []
 var current: Character? { i < chars.count ? chars[i] : nil }
 mutating func take(_ c: Character) -> Bool { if current == c { i += 1; return true }; return false }
 mutating func record(_ a: Double, _ op: String, _ b: Double, _ v: Double) throws -> Double {
  guard v.isFinite else { throw MathError.domain }
  if trace { steps.append("\(a) \(op) \(b) = \(v)") }
  return v
 }
 mutating func sum() throws -> Double {
  var v = try product()
  while true {
   if take("+") { let b = try product(); v = try record(v, "+", b, v+b) }
   else if take("-") { let b = try product(); v = try record(v, "−", b, v-b) }
   else { return v }
  }
 }
 mutating func product() throws -> Double {
  var v = try unary()
  while true {
   if take("*") { let b = try unary(); v = try record(v, "×", b, v*b) }
   else if take("/") { let b = try unary(); v = try record(v, "÷", b, v/b) }
   else { return v }
  }
 }
 mutating func unary() throws -> Double {
  if take("-") { return try -unary() }
  if take("+") { return try unary() }
  return try power()
 }
 mutating func power() throws -> Double {
  var v = try atom()
  while take("!") {
   guard v >= 0, v <= 170, v.rounded() == v else { throw MathError.domain }
   let n = Int(v); let f = n < 2 ? 1.0 : (2...n).reduce(1.0){$0*Double($1)}
   if trace { steps.append("\(v)! = \(f)") }; v = f
  }
  if take("^") { let b = try unary(); v = try record(v, "^", b, pow(v,b)) }
  return v
 }
 mutating func atom() throws -> Double {
  if take("(") { let v = try sum(); guard take(")") else { throw MathError.invalid }; return v }
  if take("π") { return .pi }
  if let c = current, c.isLetter {
   let start = i
   while let c = current, c.isLetter { i += 1 }
   if String(chars[start..<i]) == "log", current == "2" { i += 1 }
   let name = String(chars[start..<i])
   if name == "pi" { return .pi }; if name == "e" { return M_E }; if name == "x", let x = x { return x }
   guard take("(") else { throw MathError.invalid }
   let a = try sum()
   if take(",") {
    let b = try sum()
    guard take(")") else { throw MathError.invalid }
    let v = try Scientific.binary(name,a,b)
    if trace { steps.append("\(name)(\(a), \(b)) = \(v)") }
    return v
   }
   guard take(")") else { throw MathError.invalid }
   let angle = degrees ? a * .pi / 180 : a
   let v: Double
   switch name {
   case "sin": v = sin(angle)
   case "cos": v = cos(angle)
   case "tan": guard abs(cos(angle)) > 1e-14 else { throw MathError.domain }; v = tan(angle)
   case "asin": v = asin(a) * (degrees ? 180 / Double.pi : 1)
   case "acos": v = acos(a) * (degrees ? 180 / Double.pi : 1)
   case "atan": v = atan(a) * (degrees ? 180 / Double.pi : 1)
   case "sinh": v = sinh(a)
   case "cosh": v = cosh(a)
   case "tanh": v = tanh(a)
   case "cbrt": v = cbrt(a)
   case "asinh": v = asinh(a)
   case "acosh": v = acosh(a)
   case "atanh": v = atanh(a)
   case "round": v = a.rounded()
   case "log2": v = log2(a)
   case "floor": v = floor(a)
   case "ceil": v = ceil(a)
   case "sqrt": v = sqrt(a)
   case "ln": v = log(a)
   case "log": v = log10(a)
   case "abs": v = abs(a)
   case "exp": v = exp(a)
   default: throw MathError.invalid
   }
   guard v.isFinite else { throw MathError.domain }
   if trace { steps.append("\(name)(\(a)) = \(v)") }
   return v
  }
  let start = i
  while let c = current, c.isNumber || c == "." { i += 1 }
  guard i > start else { throw MathError.invalid }
  if take("e") {
   if !take("+") { _ = take("-") }
   let exponentStart = i
   while let c = current, c.isNumber { i += 1 }
   guard i > exponentStart else { throw MathError.invalid }
  }
  guard let v = Double(String(chars[start..<i])), v.isFinite else { throw MathError.invalid }
  return v
 }
}
