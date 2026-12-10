import XCTest
@testable import MathCore
final class SymbolicTests:XCTestCase {
 func testExpansion() throws {
  XCTAssertEqual(try Symbolic.expand("(x+2)^2").answer,"x^2 + 4x + 4")
  XCTAssertEqual(try Symbolic.expand("2(x-3)").answer,"2x - 6")
  XCTAssertEqual(try Symbolic.expand("-x^2").answer,"-x^2")
  XCTAssertEqual(try Symbolic.derivative("3x^3-2x+1").answer,"9x^2 - 2")
  XCTAssertEqual(try Symbolic.antiderivative("2x+3").answer,"x^2 + 3x + C")
  XCTAssertEqual(try Equation.solve("x/2=1").answer,"x = 2")
  XCTAssertEqual(try Equation.solve("(x+2)(x-3)=0").answer,"x = 3, -2")
 }
 func testUnsupported() {
  for input in ["x/(x+1)","x^13","x^-1","xx","(x+1","1/0","sin(x)"] { XCTAssertThrowsError(try Symbolic.expand(input)) }
 }
 func testScientific() throws {
  XCTAssertEqual(try Engine.solve("5!").value,120)
  XCTAssertEqual(try Engine.solve("asin(0.5)",degrees:true).value,30,accuracy:1e-10)
  XCTAssertEqual(try Engine.solve("cbrt(-8)").value,-2,accuracy:1e-10)
  XCTAssertThrowsError(try Engine.solve("171!"))
 }
}
