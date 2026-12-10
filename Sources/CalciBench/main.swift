import Foundation
import MathCore

// Fixed workloads. Wall-clock timings are informational, never correctness gates.
struct Sample:Codable {
 let workload:String
 let iterations:Int
 let medianMilliseconds:Double
 let minimumMilliseconds:Double
 let checksum:Double
}
func measure(_ name:String,iterations:Int,work:()throws->Double)throws->Sample{
 _=try work()
 var durations:[Double]=[]
 var checksum=0.0
 for _ in 0..<5{
  let start=ProcessInfo.processInfo.systemUptime
  for _ in 0..<iterations{checksum += try work()}
  durations.append((ProcessInfo.processInfo.systemUptime-start)*1000)
 }
 guard checksum.isFinite else{throw MathError.domain}
 durations.sort()
 return Sample(workload:name,iterations:iterations,medianMilliseconds:durations[2],minimumMilliseconds:durations[0],checksum:checksum)
}
let expression="sin(x)+cos(x)^2+sqrt(x^2+1)"
let prepared=try Engine.prepare(expression)
let samples=try [
 measure("worked evaluator",iterations:500){try Engine.solve(expression,x:0.75).value},
 measure("prepared evaluator",iterations:500){try prepared.evaluate(x:0.75)},
 measure("graph 640 points",iterations:10){let points=try GraphSampler.sample(expression,lower:-10,upper:10,count:640);return points.compactMap(\.y).reduce(0,+)},
 measure("Simpson integral",iterations:10){let result=try Advanced.integral("sin(x)",from:0,to:Double.pi);guard let value=Double(result.answer.replacingOccurrences(of:"≈ ",with:"")),abs(value-2)<1e-7 else{throw MathError.domain};return value},
 measure("bisection root",iterations:100){let result=try Numerical.root("x^2-2",lower:1,upper:2);guard let value=Double(result.answer.replacingOccurrences(of:"x ≈ ",with:"")),abs(value*value-2)<1e-7 else{throw MathError.domain};return value}
]
let encoder=JSONEncoder()
encoder.outputFormatting=[.prettyPrinted,.sortedKeys]
let data=try encoder.encode(samples)
print(String(decoding:data,as:UTF8.self))
