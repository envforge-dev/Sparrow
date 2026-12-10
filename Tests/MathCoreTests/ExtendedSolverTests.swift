import XCTest
@testable import MathCore
final class ExtendedSolverTests:XCTestCase {
 func testComplex()throws{
  XCTAssertEqual(try ComplexMath.solve([1,2,3,4],operation:.add).answer,"4 + 6i")
  XCTAssertEqual(try ComplexMath.solve([1,2,3,4],operation:.subtract).answer,"-2 − 2i")
  XCTAssertEqual(try ComplexMath.solve([1,2,3,4],operation:.multiply).answer,"-5 + 10i")
  XCTAssertEqual(try ComplexMath.solve([1,2,3,4],operation:.divide).answer,"0.44 + 0.08i")
  XCTAssertThrowsError(try ComplexMath.solve([1,2,0,0],operation:.divide))
 }
 func testFactorization()throws{
  XCTAssertEqual(try QuadraticFactor.solve("x^2-5x+6").answer,"(x - 3)(x - 2)")
  XCTAssertEqual(try QuadraticFactor.solve("2x^2+5x+2").answer,"(2x + 1)(x + 2)")
  XCTAssertEqual(try QuadraticFactor.solve("x^2-2").answer,"No rational linear factors")
  XCTAssertEqual(try QuadraticFactor.solve("x^2+1").answer,"No real linear factors")
  XCTAssertEqual(try QuadraticFactor.solve("x^2").answer,"(x)(x)")
  XCTAssertThrowsError(try QuadraticFactor.solve("x^3-1"))
 }
 func testProbability()throws{
  XCTAssertEqual(try Probability.binomial(2,1,0.5).answer,"P(X = 1) ≈ 0.5")
  XCTAssertEqual(try Probability.binomial(3,0,0).answer,"P(X = 0) ≈ 1")
  XCTAssertEqual(try Probability.binomial(3,2,1).answer,"P(X = 2) ≈ 0")
  XCTAssertTrue(try Probability.normal(0,1,0).answer.contains("P(X ≤ x) ≈ 0.5"))
  XCTAssertThrowsError(try Probability.normal(0,0,1))
  XCTAssertThrowsError(try Probability.binomial(5,6,0.5))
 }
}
