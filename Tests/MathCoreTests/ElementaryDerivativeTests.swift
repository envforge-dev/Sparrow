import XCTest
@testable import MathCore
final class ElementaryDerivativeTests:XCTestCase{
 func testChainRule()throws{
  XCTAssertEqual(try ElementaryDerivative.solve("sin(x)").answer,"cos(x)")
  XCTAssertEqual(try ElementaryDerivative.solve("sin(x^2)").answer,"(2x)*(cos(x^2))")
  XCTAssertEqual(try ElementaryDerivative.solve("cos(x)").answer,"-sin(x)")
  XCTAssertEqual(try ElementaryDerivative.solve("exp(3x)").answer,"(3)*(exp(3x))")
  XCTAssertEqual(try ElementaryDerivative.solve("ln(x)").answer,"1/(x)")
  XCTAssertEqual(try ElementaryDerivative.solve("sqrt(x)").answer,"1/(2*sqrt(x))")
  XCTAssertEqual(try ElementaryDerivative.solve("sin(0)").answer,"0")
  XCTAssertEqual(try ElementaryDerivative.solve("x^3").answer,"3x^2")
  XCTAssertThrowsError(try ElementaryDerivative.solve("ln(-1)"))
  XCTAssertThrowsError(try ElementaryDerivative.solve("sin(x)+cos(x)"))
  XCTAssertThrowsError(try ElementaryDerivative.solve("sin(sin(x))"))
 }
}
