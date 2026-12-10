import Foundation

public struct AdaptivePractice:Codable{
 public struct Stats:Codable,Equatable{
  public fileprivate(set) var attempts=0
  public fileprivate(set) var correct=0
  public fileprivate(set) var level=1
  public fileprivate(set) var streak=0
 }
 private var topics:[String:Stats]=[:]
 public init(){}
 public func stats(_ topic:PracticeTopic)->Stats{
  let stored=topics[topic.rawValue] ?? Stats()
  var s=stored
  s.attempts=max(0,min(1_000_000,stored.attempts))
  s.correct=max(0,min(s.attempts,stored.correct))
  s.level=max(1,min(3,stored.level))
  s.streak=max(0,min(2,stored.streak))
  return s
 }
 public mutating func record(topic:PracticeTopic,correct:Bool,usedHint:Bool){
  var s=stats(topic)
  if s.attempts<1_000_000{s.attempts+=1;if correct{s.correct+=1}}
  if correct && !usedHint{
   s.streak+=1
   if s.streak>=2{s.level=min(3,s.level+1);s.streak=0}
  }else{
   s.streak=0
   if !correct{s.level=max(1,s.level-1)}
  }
  topics[topic.rawValue]=s
 }
 public func encoded()->String{
  guard let data=try? JSONEncoder().encode(self),let value=String(data:data,encoding:.utf8) else{return ""}
  return value
 }
 public static func decode(_ value:String)->AdaptivePractice{
  guard value.utf8.count<=16384,let data=value.data(using:.utf8),let profile=try? JSONDecoder().decode(Self.self,from:data) else{return Self()}
  return profile
 }
}
