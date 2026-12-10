import XCTest
@testable import MathCore
final class NumericalEngineeringTests:XCTestCase{
 func testRoot()throws{
  XCTAssertEqual(try Numerical.root("x^2-2",lower:1,upper:2).answer,"x ≈ 1.414213562")
  XCTAssertEqual(try Numerical.root("x-1",lower:1,upper:2).answer,"x ≈ 1")
  XCTAssertThrowsError(try Numerical.root("x^2+1",lower:-1,upper:1))
  XCTAssertThrowsError(try Numerical.root("1/(x-0.3)",lower:0,upper:1))
 }
 func testSecondDerivative()throws{
  let output=try Numerical.secondDerivative("x^2",at:0).answer
  XCTAssertEqual(output,"≈ 2")
  XCTAssertThrowsError(try Numerical.secondDerivative("abs(x)",at:0))
 }
 func testConversions()throws{
  XCTAssertEqual(try Engineering.convert(1,category:.length,from:"mi",to:"km"),1.609344,accuracy:1e-12)
  XCTAssertEqual(try Engineering.convert(32,category:.temperature,from:"°F",to:"°C"),0,accuracy:1e-10)
  XCTAssertEqual(try Engineering.convert(1,category:.data,from:"KiB",to:"B"),1024)
  XCTAssertEqual(try Engineering.convert(1,category:.energy,from:"kWh",to:"J"),3600000)
  XCTAssertThrowsError(try Engineering.convert(-300,category:.temperature,from:"°C",to:"K"))
  XCTAssertThrowsError(try Engineering.convert(1,category:.length,from:"kg",to:"m"))
 }
 func testPractice(){
  XCTAssertTrue(Practice.question(.fractions,a:2,b:3).accepts("4/3"))
  XCTAssertTrue(Practice.question(.percentage,a:2,b:3).accepts("6"))
  XCTAssertTrue(Practice.question(.derivatives,a:2,b:3).accepts("12"))
 }
}
