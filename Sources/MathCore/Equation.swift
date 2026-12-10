import Foundation
public enum Equation {
 public static func normalize(_ input: String) -> String {
  input.lowercased().replacingOccurrences(of:"²",with:"^2").replacingOccurrences(of:"−",with:"-").replacingOccurrences(of:"×",with:"*").replacingOccurrences(of:"÷",with:"/").filter{ !$0.isWhitespace }
 }
 public static func solve(_ input: String) throws -> WorkedResult {
  let s = normalize(input)
  guard s.count <= 512 else { throw MathError.invalid }
  if !s.contains("=") {
   let r = try Engine.solve(s)
   return WorkedResult(answer: Advanced.fmt(r.value),steps:r.steps)
  }
  let sides = s.split(separator:"=",omittingEmptySubsequences:false)
  guard sides.count == 2 else { throw MathError.invalid }
  let l = try polynomial(String(sides[0])), r = try polynomial(String(sides[1]))
  let a = l[2]-r[2], b = l[1]-r[1], c = l[0]-r[0]
  guard [a,b,c].allSatisfy({$0.isFinite}) else { throw MathError.domain }
  let step = "Collect like terms: \(Advanced.fmt(a))x² + \(Advanced.fmt(b))x + \(Advanced.fmt(c)) = 0."
  if a != 0 {
   let result = try Advanced.quadratic(a,b,c)
   return WorkedResult(answer:result.answer,steps:[step]+result.steps)
  }
  if b == 0 { return WorkedResult(answer:c == 0 ? "All real numbers" : "No solution",steps:[step,"Both variable coefficients are zero."]) }
  let x = -c/b
  guard x.isFinite else { throw MathError.domain }
  return WorkedResult(answer:"x = \(Advanced.fmt(x))",steps:[step,"Move constant to the right: bx = −c.","Divide by b."])
 }
 private static func polynomial(_ s: String) throws -> [Double] {
  guard !s.isEmpty else { throw MathError.invalid }
  let pattern = #"([+-]?)(?:(\d+(?:\.\d+)?|\.\d+)?\*?x(?:\^([12]))?|(\d+(?:\.\d+)?|\.\d+))"#
  let regex = try NSRegularExpression(pattern:pattern)
  let ns = s as NSString
  let matches = regex.matches(in:s,range:NSRange(location:0,length:ns.length))
  var end = 0, coefficients = [0.0,0,0]
  for m in matches {
   guard m.range.location == end else { throw MathError.invalid }
   func group(_ i:Int) -> String? { let r=m.range(at:i); return r.location == NSNotFound ? nil : ns.substring(with:r) }
   let sign = group(1) ?? ""
   guard end == 0 || !sign.isEmpty else { throw MathError.invalid }
   let multiplier = sign == "-" ? -1.0 : 1.0
   if let constant = group(4), let v = Double(constant) { coefficients[0] += multiplier*v }
   else {
    let degree = Int(group(3) ?? "1") ?? 1
    guard let v = Double(group(2) ?? "1") else { throw MathError.invalid }
    coefficients[degree] += multiplier*v
   }
   end = NSMaxRange(m.range)
  }
  guard end == ns.length else { throw MathError.invalid }
  return coefficients
 }
}
