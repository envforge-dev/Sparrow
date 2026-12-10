import Foundation

public enum PhotoProblem {
 public static func normalize(_ text:String)->String {
  var s=text.trimmingCharacters(in:.whitespacesAndNewlines)
  for (from,to) in [("−","-"),("×","*"),("÷","/"),("⁄","/"),("∕","/"),("＝","="),("（","("),("）",")")] {
   s=s.replacingOccurrences(of:from,with:to)
  }
  // A run of superscript digits denotes one exponent, not several powers.
  let digits:[Character:Character]=["⁰":"0","¹":"1","²":"2","³":"3","⁴":"4","⁵":"5","⁶":"6","⁷":"7","⁸":"8","⁹":"9"]
  var normalized="", exponent=""
  func flush(){if !exponent.isEmpty{normalized += "^("+exponent+")";exponent=""}}
  for c in s {
   if let digit=digits[c]{exponent.append(digit)}
   else if c=="⁻" && exponent.isEmpty{exponent="-"}
   else{flush();normalized.append(c)}
  }
  flush()
  // Preserve the existing simple positive exponent representation.
  s=normalized.replacingOccurrences(of:#"\^\(([0-9])\)"#,with:"^$1",options:.regularExpression)
  // Do not guess that O means zero, or that an x is a multiplication sign.
  return s
 }
 public static func solve(_ input:String,degrees:Bool=false)throws->WorkedResult {
  try InputLimits.validate(input)
  let text=normalize(input)
  try InputLimits.validate(text)
  guard !text.isEmpty,text.count<=512,!text.contains("\n"),!text.contains("\r") else{throw MathError.invalid}
  // An arithmetic expression ending in '=' is a common photographed prompt.
  if text.hasSuffix("="),text.filter({$0=="="}).count==1 {
   let expression=String(text.dropLast())
   return try arithmetic(expression,degrees:degrees)
  }
  if text.contains("="){return try Equation.solve(text)}
  return try arithmetic(text,degrees:degrees)
 }
 private static func arithmetic(_ input:String,degrees:Bool)throws->WorkedResult {
  if let exact=try? ExactFractions.solve(input){return exact}
  let result=try Engine.solve(input,degrees:degrees)
  return WorkedResult(answer:Advanced.fmt(result.value),steps:result.steps)
 }
}
