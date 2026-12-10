import Foundation
public enum PracticeTopic: String, CaseIterable {
 case arithmetic = "Arithmetic", linear = "Linear equations", powers = "Powers", fractions = "Fractions", percentage = "Percentages", derivatives = "Derivatives"
}
public struct PracticeQuestion {
 public let prompt:String
 public let answer:Double
 public let hint:String
 public let explanation:[String]
 public func accepts(_ text:String)->Bool {
  guard let value = try? Engine.solve(text).value else { return false }
  return abs(value-answer) <= 1e-8*max(1,abs(answer))
 }
}
public enum Practice {
 public static func question(_ topic:PracticeTopic, a:Int, b:Int)->PracticeQuestion {
  let a = min(topic == .percentage ? 10 : 12,max(1,a)), b = min(12,max(1,b))
  switch topic {
  case .arithmetic:
   return PracticeQuestion(prompt:"\(a) + \(b) × 2",answer:Double(a+b*2),hint:"Multiply before adding.",explanation:["Multiply \(b) × 2 = \(b*2).","Add \(a) + \(b*2) = \(a+b*2)."])
  case .linear:
   let rhs = a*b+3
   return PracticeQuestion(prompt:"\(a)x + 3 = \(rhs)",answer:Double(b),hint:"Subtract 3 on both sides, then divide by the coefficient.",explanation:["Subtract 3: \(a)x = \(rhs-3).","Divide by \(a): x = \(b)."])
  case .fractions:
   return PracticeQuestion(prompt:"\(a)/\(b) + \(a)/\(b)",answer:Double(2*a)/Double(b),hint:"For equal denominators, add the numerators.",explanation:["Keep denominator \(b).","Add numerators: \(a)+\(a)=\(2*a).","The result is \(2*a)/\(b); reduce if possible."])
  case .percentage:
   return PracticeQuestion(prompt:"\(a*10)% of \(b*10)",answer:Double(a*b),hint:"Divide the percentage by 100, then multiply.",explanation:["Convert \(a*10)% to \(a*10)/100.","Multiply by \(b*10) to get \(a*b)."])
  case .derivatives:
   return PracticeQuestion(prompt:"d/dx (\(a)x²) at x = \(b)",answer:Double(2*a*b),hint:"Differentiate using the power rule, then substitute x.",explanation:["d/dx (\(a)x²) = \(2*a)x.","At x = \(b), the value is \(2*a*b)."])
  case .powers:
   return PracticeQuestion(prompt:"\(a)^2 + \(b)",answer:Double(a*a+b),hint:"Square the base before adding.",explanation:["Square \(a): \(a*a).","Add \(b) to obtain \(a*a+b)."])
  }
 }
}
