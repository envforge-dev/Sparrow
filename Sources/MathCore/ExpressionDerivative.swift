import Foundation

/// Symbolic differentiation of a bounded real elementary expression tree.
/// Constant powers are supported; variable powers and nonsmooth functions are rejected.
public enum ExpressionDerivative {
 public static func solve(_ input:String)throws->WorkedResult {
  try InputLimits.validate(input,maxCharacters:256)
  guard input.range(of:#"[0-9.]\s+[0-9.]|[a-zA-Z]\s+[a-zA-Z]"#,options:.regularExpression)==nil else{throw MathError.invalid}
  var parser=DerivativeParser(chars:Array(Equation.normalize(input)))
  let tree=try parser.sum()
  guard parser.current==nil,tree.size<=100 else{throw MathError.invalid}
  var steps:[String]=[]
  let derivative=try tree.differentiate(&steps)
  guard derivative.size<=1600 else{throw MathError.invalid}
  let answer=derivative.render
  return WorkedResult(answer:answer,steps:["Differentiate with respect to x. Trigonometric arguments use radians."]+steps+["Final derivative: "+answer,"Valid only where the original expression and differentiation rules are defined. Simplification does not extend the original domain."])
 }
}
private indirect enum DNode {
 case number(Double), variable, constant(String), binary(Character,DNode,DNode), function(String,DNode)
 var size:Int {
  switch self{
  case .binary(_,let a,let b):return 1+a.size+b.size
  case .function(_,let a):return 1+a.size
  default:return 1
  }
 }
 var render:String{
  switch self{
  case .number(let n):return n<0 ? "("+String(n)+")" : String(n)
  case .variable:return "x"
  case .constant(let name):return name
  case .binary(let op,let a,let b):return "("+a.render+String(op)+b.render+")"
  case .function(let name,let a):return name+"("+a.render+")"
  }
 }
 var numeric:Double?{if case .number(let n)=self{return n};return nil}
 static func op(_ op:Character,_ a:DNode,_ b:DNode)->DNode{
  // Keep potentially undefined factors instead of erasing them with 0*x.
  if op=="+" && a.numeric==0{return b}
  if (op=="+" || op=="-") && b.numeric==0{return a}
  if op=="*" && a.numeric==1{return b}
  if (op=="*" || op=="/" || op=="^") && b.numeric==1{return a}
  if let x=a.numeric,let y=b.numeric{
   let v:Double
   switch op{case "+":v=x+y;case "-":v=x-y;case "*":v=x*y;case "/":v=x/y;case "^":v=pow(x,y);default:v=Double.nan}
   if v.isFinite{return .number(v)}
  }
  return .binary(op,a,b)
 }
 func differentiate(_ steps:inout [String])throws->DNode{
  let result:DNode,rule:String
  switch self{
  case .number,.constant:return .number(0)
  case .variable:return .number(1)
  case .binary(let op,let a,let b):
   let da=try a.differentiate(&steps),db=try b.differentiate(&steps)
   switch op{
   case "+","-":result=Self.op(op,da,db);rule="Sum/difference rule: differentiate each term."
   case "*":result=Self.op("+",Self.op("*",da,b),Self.op("*",a,db));rule="Product rule: u′v + uv′."
   case "/":result=Self.op("/",Self.op("-",Self.op("*",da,b),Self.op("*",a,db)),Self.op("^",b,.number(2)));rule="Quotient rule: (u′v − uv′)/v²; v must be nonzero."
   case "^":
    guard let n=b.numeric,n.isFinite,abs(n)<=1000 else{throw MathError.invalid}
    if n==0{result = .number(0)}
    else{result=Self.op("*",Self.op("*",.number(n),Self.op("^",a,.number(n-1))),da)}
    rule="Constant-exponent power rule: n·u^(n−1)·u′, on its valid real domain."
   default:throw MathError.invalid
   }
  case .function(let name,let u):
   let du=try u.differentiate(&steps)
   let outer:DNode
   switch name{
   case "sin":outer = .function("cos",u)
   case "cos":outer=Self.op("*",.number(-1),.function("sin",u))
   case "tan":outer=Self.op("/",.number(1),Self.op("^",.function("cos",u),.number(2)))
   case "exp":outer = .function("exp",u)
   case "ln":outer=Self.op("/",.number(1),u)
   case "log":outer=Self.op("/",.number(1),Self.op("*",u,.function("ln",.number(10))))
   case "sqrt":outer=Self.op("/",.number(1),Self.op("*",.number(2),.function("sqrt",u)))
   case "sinh":outer = .function("cosh",u)
   case "cosh":outer = .function("sinh",u)
   case "tanh":outer=Self.op("/",.number(1),Self.op("^",.function("cosh",u),.number(2)))
   case "atan":outer=Self.op("/",.number(1),Self.op("+",.number(1),Self.op("^",u,.number(2))))
   case "asin","acos":
    outer=Self.op("/",.number(name=="asin" ? 1 : -1),.function("sqrt",Self.op("-",.number(1),Self.op("^",u,.number(2)))))
   default:throw MathError.invalid
   }
   if let value=u.numeric{
    _=try Engine.solve(name+"("+String(value)+")")
    result = .number(0)
   }else{result=Self.op("*",outer,du)}
   rule="Chain rule for \(name): outer derivative × inner derivative."
  }
  guard result.size<=1600 else{throw MathError.invalid}
  steps.append(rule+" "+render+" → "+result.render)
  return result
 }
}
private struct DerivativeParser{
 let chars:[Character]
 var i=0
 var current:Character?{i<chars.count ? chars[i]:nil}
 mutating func take(_ c:Character)->Bool{if current==c{i+=1;return true};return false}
 mutating func sum()throws->DNode{
  var a=try product()
  while let c=current,c=="+" || c=="-"{i+=1;let b=try product();a=DNode.op(c,a,b)}
  return a
 }
 mutating func product()throws->DNode{
  var a=try unary()
  while let c=current{
   if c=="*" || c=="/"{i+=1;let b=try unary();a=DNode.op(c,a,b)}
   else if c=="(" || c=="x" || c=="π" {let b=try unary();a=DNode.op("*",a,b)}
   else{break}
  }
  return a
 }
 mutating func unary()throws->DNode{
  if take("-"){let a=try unary();return DNode.op("*",.number(-1),a)}
  if take("+"){return try unary()}
  return try power()
 }
 mutating func power()throws->DNode{
  let a=try atom()
  if take("^"){let b=try unary();return DNode.op("^",a,b)}
  return a
 }
 mutating func atom()throws->DNode{
  if take("("){let a=try sum();guard take(")") else{throw MathError.invalid};return a}
  if take("x"){return .variable}
  if take("π"){return .constant("pi")}
  if let c=current,c.isLetter{
   let start=i
   while let c=current,c.isLetter{i+=1}
   let name=String(chars[start..<i])
   if name=="e" || name=="pi"{return .constant(name)}
   guard ["sin","cos","tan","exp","ln","log","sqrt","sinh","cosh","tanh","atan","asin","acos"].contains(name),take("(") else{throw MathError.invalid}
   let argument=try sum()
   guard take(")") else{throw MathError.invalid}
   return .function(name,argument)
  }
  let start=i
  while let c=current,c.isNumber || c=="."{i+=1}
  guard i>start,let n=Double(String(chars[start..<i])),n.isFinite else{throw MathError.invalid}
  return .number(n)
 }
}
