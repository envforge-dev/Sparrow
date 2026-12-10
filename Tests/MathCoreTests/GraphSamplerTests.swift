import XCTest
@testable import MathCore

final class GraphSamplerTests:XCTestCase{
 func testPreparedMatchesWorkedEvaluation()throws{
  for expression in ["2+3*4","sin(x)","x^2+2*x-1","gcd(48,18)","sqrt(x+4)","5!"]{
   let prepared=try Engine.prepare(expression)
   for x in [-2.0,0,2]{
    XCTAssertEqual(try prepared.evaluate(x:x),try Engine.solve(expression,x:x).value,accuracy:1e-12)
   }
  }
  XCTAssertFalse(try Engine.solve("2+3").steps.isEmpty)
 }
 func testSamplingAndDomainBreaks()throws{
  let p=try GraphSampler.sample("1/x",lower:-1,upper:1,count:5)
  XCTAssertEqual(p.map(\.x),[-1,-0.5,0,0.5,1])
  XCTAssertEqual(p[0].y,-1)
  XCTAssertNil(p[2].y)
  XCTAssertEqual(p[4].y,1)
  let q=try GraphSampler.sample("sqrt(x)",lower:-1,upper:1,count:3)
  XCTAssertNil(q[0].y)
  XCTAssertEqual(q[1].y,0)
  XCTAssertEqual(q[2].y,1)
 }
 func testLimitsAndCancellation(){
  XCTAssertThrowsError(try GraphSampler.sample("x",lower:0,upper:1,count:2049))
  XCTAssertThrowsError(try GraphSampler.sample("x",lower:1,upper:0))
  XCTAssertThrowsError(try GraphSampler.sample("x",lower:0,upper:1,cancelled:{true})){
   XCTAssertTrue($0 is CancellationError)
  }
 }
}
