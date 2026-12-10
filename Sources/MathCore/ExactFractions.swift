import Foundation

// Reduced fractions with bounded integer components. Intermediate arithmetic
// stays within Int64 because both operands are limited to 10^9.
private struct Rational: CustomStringConvertible {
 static let limit:Int64 = 1_000_000_000
 let n:Int64
 let d:Int64
 init(_ n:Int64,_ d:Int64=1) throws {
  guard d != 0 else { throw MathError.domain }
  var a=abs(n), b=abs(d)
  while b != 0 { let r=a%b; a=b;b=r }
  let divisor=max(1,a), sign:Int64=d<0 ? -1 : 1
  let numerator=n/divisor*sign, denominator=abs(d/divisor)
  guard abs(numerator)<=Self.limit,denominator<=Self.limit else {throw MathError.domain}
  self.n=numerator;self.d=denominator
 }
 var description:String {d == 1 ? String(n) : "\(n)/\(d)"}
 func apply(_ op:Character,_ rhs:Rational)throws->Rational {
  switch op {
  case "+":return try Rational(n*rhs.d+rhs.n*d,d*rhs.d)
  case "-":return try Rational(n*rhs.d-rhs.n*d,d*rhs.d)
  case "*":return try Rational(n*rhs.n,d*rhs.d)
  case "/":return try Rational(n*rhs.d,d*rhs.n)
  default:throw MathError.invalid
  }
 }
}
public enum ExactFractions {
 public static func solve(_ text:String)throws->WorkedResult {
  guard text.count<=512 else {throw MathError.invalid}
  var parser=FractionParser(chars:Array(text.replacingOccurrences(of:"×",with:"*").replacingOccurrences(of:"÷",with:"/").replacingOccurrences(of:"−",with:"-")))
  let value=try parser.sum()
  guard parser.current == nil else {throw MathError.invalid}
  return WorkedResult(answer:value.description,steps:parser.steps+["Reduce numerator and denominator by their greatest common divisor. No floating-point arithmetic is used."])
 }
}
private struct FractionParser {
 let chars:[Character]
 var i=0
 var steps:[String]=[]
 mutating func skip(){while i<chars.count,chars[i].isWhitespace{i+=1}}
 var current:Character? {mutating get {skip();return i<chars.count ? chars[i] : nil}}
 mutating func take(_ c:Character)->Bool{if current==c{i+=1;return true};return false}
 mutating func combine(_ lhs:Rational,_ op:Character,_ rhs:Rational)throws->Rational {
  let result=try lhs.apply(op,rhs)
  steps.append("(\(lhs)) \(op) (\(rhs)) = \(result)")
  return result
 }
 mutating func sum()throws->Rational {
  var p=try product()
  while true {
   if take("+"){let q=try product();p=try combine(p,"+",q)}
   else if take("-"){let q=try product();p=try combine(p,"-",q)}
   else{return p}
  }
 }
 mutating func product()throws->Rational {
  var p=try unary()
  while true {
   if take("*"){let q=try unary();p=try combine(p,"*",q)}
   else if take("/"){let q=try unary();p=try combine(p,"/",q)}
   else{return p}
  }
 }
 mutating func unary()throws->Rational {
  if take("-"){let v=try unary();return try Rational(-v.n,v.d)}
  if take("+"){return try unary()}
  return try atom()
 }
 mutating func atom()throws->Rational {
  if take("("){let p=try sum();guard take(")") else {throw MathError.invalid};return p}
  skip()
  let start=i
  while i<chars.count,chars[i].isNumber || chars[i]=="."{i+=1}
  guard i>start else{throw MathError.invalid}
  let parts=String(chars[start..<i]).split(separator:".",omittingEmptySubsequences:false)
  guard parts.count<=2 else{throw MathError.invalid}
  let decimals=parts.count==2 ? String(parts[1]) : ""
  let digits=String(parts[0])+decimals
  guard decimals.count<=9,!digits.isEmpty,let n=Int64(digits),n>=0,n<=Rational.limit else{throw MathError.domain}
  var d:Int64=1
  for _ in decimals{d*=10}
  let result=try Rational(n,d)
  if !decimals.isEmpty {steps.append("Convert decimal \(String(chars[start..<i])) to \(result).")}
  return result
 }
}
