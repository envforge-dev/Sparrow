import Foundation
public struct WorkedResult {
 public let answer: String
 public let steps: [String]
}
public enum Advanced {
 static func fmt(_ x: Double) -> String { String(format: "%.10g", x) }
 public static func quadratic(_ a: Double, _ b: Double, _ c: Double) throws -> WorkedResult {
  guard [a,b,c].allSatisfy({ $0.isFinite }), a != 0 else { throw MathError.invalid }
  let scale = max(abs(a), max(abs(b),abs(c)))
  let A = a/scale, B = b/scale, C = c/scale
  let d = B*B-4*A*C
  let steps = ["Normalize coefficients by \(fmt(scale)).", "Discriminant B² − 4AC = \(fmt(d)).", "Apply x = (−B ± √D)/(2A)."]
  guard A != 0 else { throw MathError.domain }
  if d < 0 {
   let real = -B/(2*A), imaginary = abs(sqrt(-d)/(2*A))
   guard real.isFinite, imaginary.isFinite else { throw MathError.domain }
   return WorkedResult(answer: "\(fmt(real)) ± \(fmt(imaginary))i", steps: steps + ["Negative discriminant gives complex conjugate roots."])
  }
  let q = -0.5*(B + (B >= 0 ? sqrt(d) : -sqrt(d)))
  let x1 = q == 0 ? 0 : q/A, x2 = q == 0 ? 0 : C/q
  guard x1.isFinite, x2.isFinite else { throw MathError.domain }
  return WorkedResult(answer: "x = \(fmt(x1)), \(fmt(x2))", steps: steps + ["Evaluate both roots using a cancellation-resistant formula."])
 }
 public static func linear(_ a: Double,_ b: Double,_ c: Double,_ d: Double,_ e: Double,_ f: Double) throws -> WorkedResult {
  guard [a,b,c,d,e,f].allSatisfy({$0.isFinite}) else { throw MathError.invalid }
  let det = a*e-b*d
  guard det.isFinite, det != 0 else { throw MathError.domain }
  let x = (c*e-b*f)/det, y = (a*f-c*d)/det
  guard x.isFinite,y.isFinite else { throw MathError.domain }
  return WorkedResult(answer:"x = \(fmt(x)), y = \(fmt(y))",steps:["Determinant ae − bd = \(fmt(det)).","Cramer's rule: x = (ce − bf)/det.","y = (af − cd)/det."])
 }
 public static func matrix(_ a: Double,_ b: Double,_ c: Double,_ d: Double) throws -> WorkedResult {
  let det = a*d-b*c
  guard det.isFinite else { throw MathError.domain }
  let inv = [d/det,-b/det,-c/det,a/det]
  let answer = det == 0 ? "det = 0; no inverse" : "det = \(fmt(det)); inverse: [\(fmt(inv[0])), \(fmt(inv[1])); \(fmt(inv[2])), \(fmt(inv[3]))]"
  guard det == 0 || inv.allSatisfy({$0.isFinite}) else { throw MathError.domain }
  return WorkedResult(answer:answer,steps:["Compute ad − bc.","For nonzero determinant, swap diagonal entries, negate off-diagonal entries and divide by determinant."])
 }
 public static func statistics(_ values: [Double]) throws -> WorkedResult {
  guard !values.isEmpty, values.count <= 10000, values.allSatisfy({$0.isFinite}) else { throw MathError.invalid }
  let n = Double(values.count), mean = values.reduce(0,+)/n
  let sorted = values.sorted(), mid = sorted.count/2
  let median = sorted.count % 2 == 0 ? sorted[mid-1]/2+sorted[mid]/2 : sorted[mid]
  let variance = values.reduce(0){$0+pow($1-mean,2)}/n
  guard mean.isFinite,variance.isFinite else { throw MathError.domain }
  return WorkedResult(answer:"Mean \(fmt(mean)); median \(fmt(median)); population SD \(fmt(sqrt(variance)))",steps:["Count = \(values.count).","Mean = sum / count.","Sort values to find median.","Population variance = average squared deviation = \(fmt(variance))."])
 }
 public static func derivative(_ expression: String, at x: Double) throws -> WorkedResult {
  guard x.isFinite else { throw MathError.invalid }
  let h = max(1,abs(x))*1e-5
  let evaluator = try Engine.prepare(expression)
  let left = try evaluator.evaluate(x:x-h)
  let center = try evaluator.evaluate(x:x)
  let right = try evaluator.evaluate(x:x+h)
  let l = (center-left)/h, r = (right-center)/h
  guard l.isFinite,r.isFinite,abs(l-r) <= 0.001*max(1,max(abs(l),abs(r))) else { throw MathError.domain }
  let v = (right-left)/(2*h)
  guard v.isFinite else { throw MathError.domain }
  return WorkedResult(answer:"≈ \(fmt(v))",steps:["Use central difference with h = \(fmt(h)).","Evaluate f(x+h) and f(x−h).","Divide their difference by 2h. Numerical estimate, not a symbolic proof."])
 }
 public static func integral(_ expression: String, from a: Double, to b: Double) throws -> WorkedResult {
  guard a.isFinite,b.isFinite else { throw MathError.invalid }
  let n = 512, h = (b-a)/Double(n)
  guard h.isFinite else { throw MathError.domain }
  let evaluator = try Engine.prepare(expression)
  var sum = 0.0
  for i in 0...n {
   let y = try evaluator.evaluate(x:a+Double(i)*h)
   sum += y*Double(i == 0 || i == n ? 1 : (i % 2 == 0 ? 2 : 4))
  }
  let v = sum*h/3
  guard v.isFinite else { throw MathError.domain }
  return WorkedResult(answer:"≈ \(fmt(v))",steps:["Divide interval into 512 equal subintervals.","Apply composite Simpson weights 1, 4, 2, …, 4, 1.","Multiply weighted sum by h/3. Assumes a smooth integrand; singularities may invalidate the estimate."])
 }
}
