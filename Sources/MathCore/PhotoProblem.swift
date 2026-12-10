import Foundation

public enum PhotoProblem {
 public static func normalize(_ text:String)->String {
  var s=text.trimmingCharacters(in:.whitespacesAndNewlines)
  for (from,to) in [("−","-"),("×","*"),("÷","/"),("²","^2"),("³","^3"),("⁄","/"),("∕","/"),("＝","="),("（","("),("）",")")] {
   s=s.replacingOccurrences(of:from,with:to)
  }
  // Do not guess that O means zero, or that an x is a multiplication sign.
  return s
 }
 public static func solve(_ input:String,degrees:Bool=false)throws->WorkedResult {
  let text=normalize(input)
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
