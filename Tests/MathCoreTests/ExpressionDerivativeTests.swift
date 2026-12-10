import XCTest
@testable import MathCore
final class ExpressionDerivativeTests:XCTestCase{
 func testRules()throws{
  for (source,x,expected) in [
   ("x*sin(x)",1.0,sin(1.0)+cos(1.0)),
   ("sin(exp(x))",0.0,cos(1.0)),
   ("(x+1)/(x-1)",2.0,-2.0),
   ("x^3+2*x",2.0,14.0),
   ("ln(x^2+1)",1.0,1.0),
   ("atan(x)",1.0,0.5),
   ("sqrt(x)",4.0,0.25),
   ("x^-2",2.0,-0.25)
  ]{
   let result=try ExpressionDerivative.solve(source)
   XCTAssertEqual(try Engine.solve(result.answer,x:x).value,expected,accuracy:1e-9,source)
   XCTAssertGreaterThanOrEqual(result.steps.count,3)
  }
 }
 func testRejectUnsupported(){
  for source in ["abs(x)","x^x","sin(","ln(-1)","2 3","x!"]{XCTAssertThrowsError(try ExpressionDerivative.solve(source),source)}
 }
 func testProductAndQuotientExplanations()throws{
  XCTAssertTrue(try ExpressionDerivative.solve("x*sin(x)").steps.contains{$0.contains("Product rule")})
  XCTAssertTrue(try ExpressionDerivative.solve("x/(x+1)").steps.contains{$0.contains("Quotient rule")})
 }
}
