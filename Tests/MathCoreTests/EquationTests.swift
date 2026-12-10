import XCTest
@testable import MathCore
final class EquationTests:XCTestCase {
 func testEquations() throws {
  XCTAssertEqual(try Equation.solve("x²−5x+6=0").answer,"x = 3, 2")
  XCTAssertEqual(try Equation.solve("2x+3=7").answer,"x = 2")
  XCTAssertEqual(try Equation.solve("x=x").answer,"All real numbers")
  XCTAssertEqual(try Equation.solve("x=x+1").answer,"No solution")
  XCTAssertEqual(try Equation.solve("2×3").answer,"6")
 }
 func testUnsupported() {
  for s in ["x^3=1","sin(x)=0","x x=1","x=1=2","x/2=1"] { XCTAssertThrowsError(try Equation.solve(s)) }
 }
}
