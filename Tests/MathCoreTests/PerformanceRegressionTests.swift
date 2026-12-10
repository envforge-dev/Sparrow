import XCTest
@testable import MathCore

final class PerformanceRegressionTests:XCTestCase{
 func testPreparedEvaluationMatchesWorkedEvaluation()throws{
  let expression="sin(x)+cos(x)^2+sqrt(x^2+1)"
  let prepared=try Engine.prepare(expression)
  for i in -100...100{
   let x=Double(i)/10
   XCTAssertEqual(try prepared.evaluate(x:x),try Engine.solve(expression,x:x).value,accuracy:1e-12)
  }
 }
 func testNumericalWorkloads()throws{
  XCTAssertEqual(try Advanced.integral("sin(x)",from:0,to:Double.pi).answer,"≈ 2")
  XCTAssertEqual(try Advanced.derivative("x^2",at:3).answer,"≈ 6")
  XCTAssertEqual(try Numerical.secondDerivative("x^2",at:0).answer,"≈ 2")
  XCTAssertEqual(try Numerical.root("x^2-2",lower:1,upper:2).answer,"x ≈ 1.414213562")
 }
}
