import Foundation
public enum Symbolic {
 public static func coefficients(_ input:String) throws -> [Double] {
  try InputLimits.validate(input)
  guard input.range(of: #"[0-9.]\s+[0-9.]|[a-zA-Z]\s+[a-zA-Z]"#, options:.regularExpression) == nil else { throw MathError.invalid }
  var parser = PolynomialParser(chars:Array(Equation.normalize(input)))
  let p = try parser.sum()
  guard parser.current == nil else { throw MathError.invalid }
  return p
 }
 static func checked(_ p:[Double]) throws -> [Double] {
  guard p.allSatisfy({$0.isFinite}) else { throw MathError.domain }
  var p = p
  while p.count > 1 && p.last == 0 { p.removeLast() }
  guard p.count <= 13 else { throw MathError.invalid }
  return p
 }
 static func add(_ a:[Double],_ b:[Double], sign:Double = 1) throws -> [Double] {
  var c = Array(repeating:0.0,count:max(a.count,b.count))
  for i in a.indices { c[i] += a[i] }
  for i in b.indices { c[i] += sign*b[i] }
  return try checked(c)
 }
 static func multiply(_ a:[Double],_ b:[Double]) throws -> [Double] {
  var c = Array(repeating:0.0,count:a.count+b.count-1)
  for i in a.indices { for j in b.indices { c[i+j] += a[i]*b[j] } }
  return try checked(c)
 }
 static func render(_ p:[Double])->String {
  var out = ""
  for i in p.indices.reversed() where p[i] != 0 {
   let v = p[i], magnitude = abs(v)
   let term = (i == 0 || magnitude != 1 ? Advanced.fmt(magnitude) : "") + (i == 0 ? "" : i == 1 ? "x" : "x^\(i)")
   out += out.isEmpty ? (v < 0 ? "-" : "") + term : (v < 0 ? " - " : " + ") + term
  }
  return out.isEmpty ? "0" : out
 }
 public static func expand(_ input:String) throws -> WorkedResult {
  let p = try coefficients(input)
  return WorkedResult(answer:render(p),steps:["Distribute products and evaluate integer powers.","Combine coefficients of matching powers of x."])
 }
 public static func derivative(_ input:String) throws -> WorkedResult {
  let p = try coefficients(input)
  let d = try checked(p.count == 1 ? [0] : (1..<p.count).map{Double($0)*p[$0]})
  return WorkedResult(answer:render(d),steps:["Expanded polynomial: "+render(p),"Apply the power rule d(ax^n)/dx = nax^(n−1).","Constant terms differentiate to zero."])
 }
 public static func antiderivative(_ input:String) throws -> WorkedResult {
  let p = try coefficients(input)
  let q = [0.0]+p.enumerated().map{$0.element/Double($0.offset+1)}
  return WorkedResult(answer:render(q)+" + C",steps:["Expanded polynomial: "+render(p),"Integrate each ax^n as ax^(n+1)/(n+1).","Add the arbitrary constant C."])
 }
}
private struct PolynomialParser {
 let chars:[Character]
 var i = 0
 var current:Character? { i < chars.count ? chars[i] : nil }
 mutating func take(_ c:Character)->Bool { if current == c { i += 1; return true }; return false }
 mutating func sum() throws -> [Double] {
  var p = try product()
  while true {
   if take("+") { let q = try product(); p = try Symbolic.add(p,q) }
   else if take("-") { let q = try product(); p = try Symbolic.add(p,q,sign:-1) }
   else { return p }
  }
 }
 mutating func product() throws -> [Double] {
  var p = try unary()
  while true {
   if take("*") { let q = try unary(); p = try Symbolic.multiply(p,q) }
   else if take("/") {
    let q = try unary()
    guard q.count == 1, q[0] != 0 else { throw MathError.invalid }
    p = try Symbolic.checked(p.map{$0/q[0]})
   } else if current == "(" || (current == "x" && i > 0 && (chars[i-1].isNumber || chars[i-1] == ")")) {
    let q = try unary(); p = try Symbolic.multiply(p,q)
   } else { return p }
  }
 }
 mutating func unary() throws -> [Double] {
  if take("-") { let p = try unary(); return try Symbolic.checked(p.map{-$0}) }
  if take("+") { return try unary() }
  return try power()
 }
 mutating func power() throws -> [Double] {
  let p = try atom()
  if !take("^") { return p }
  let q = try unary()
  guard q.count == 1, q[0] >= 0, q[0] <= 12, q[0].rounded() == q[0] else { throw MathError.invalid }
  var r = [1.0]
  for _ in 0..<Int(q[0]) { r = try Symbolic.multiply(r,p) }
  return r
 }
 mutating func atom() throws -> [Double] {
  if take("(") { let p = try sum(); guard take(")") else { throw MathError.invalid }; return p }
  if take("x") { return [0,1] }
  let start = i
  while let c = current, c.isNumber || c == "." { i += 1 }
  guard i > start, let value = Double(String(chars[start..<i])), value.isFinite else { throw MathError.invalid }
  return [value]
 }
}
