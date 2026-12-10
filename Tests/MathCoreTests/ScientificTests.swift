import XCTest
@testable import MathCore
final class ScientificTests:XCTestCase {
 func testFunctions()throws{
  XCTAssertEqual(try Engine.solve("gcd(48,18)").value,6)
  XCTAssertEqual(try Engine.solve("lcm(12,18)").value,36)
  XCTAssertEqual(try Engine.solve("ncr(10,3)").value,120)
  XCTAssertEqual(try Engine.solve("npr(10,3)").value,720)
  XCTAssertEqual(try Engine.solve("logbase(81,3)").value,4,accuracy:1e-12)
  XCTAssertEqual(try Engine.solve("log2(32)").value,5)
  XCTAssertEqual(try Engine.solve("mod(17,5)").value,2)
  XCTAssertEqual(try Engine.solve("ncr(10,0)").value,1)
  XCTAssertEqual(try Engine.solve("gcd(0,0)").value,0)
  XCTAssertEqual(try Engine.solve("gcd(24,ncr(4,2))").value,6)
  XCTAssertEqual(try Engine.solve(String(1.0/3)+"*3").value,1,accuracy:1e-15)
 }
 func testRejectInvalid(){
  for s in ["1 2","1 .2","s in(0)","gcd(1.5,2)","ncr(4,5)","npr(-1,0)","mod(2,0)","logbase(1,1)","gcd(1,2,3)","log2(0)","gcd(1)"]{XCTAssertThrowsError(try Engine.solve(s),s)}
 }
}
