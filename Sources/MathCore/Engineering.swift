import Foundation

public enum Engineering {
 public enum Category:String,CaseIterable {case length="Length",mass="Mass",temperature="Temperature",speed="Speed",area="Area",volume="Volume",energy="Energy",pressure="Pressure",time="Time",data="Digital storage"}
 public struct Unit:Identifiable,Hashable{
  public let id:String
  public let factor:Double
  public let offset:Double
  init(_ id:String,_ factor:Double,_ offset:Double=0){self.id=id;self.factor=factor;self.offset=offset}
 }
 public static func units(_ category:Category)->[Unit]{
  switch category {
  case .length:return [.init("m",1),.init("km",1000),.init("cm",0.01),.init("mm",0.001),.init("in",0.0254),.init("ft",0.3048),.init("mi",1609.344)]
  case .mass:return [.init("kg",1),.init("g",0.001),.init("mg",0.000001),.init("lb",0.45359237),.init("oz",0.028349523125)]
  case .temperature:return [.init("K",1),.init("°C",1,273.15),.init("°F",5.0/9,459.67*5.0/9)]
  case .speed:return [.init("m/s",1),.init("km/h",1.0/3.6),.init("mph",0.44704),.init("kn",1852.0/3600)]
  case .area:return [.init("m²",1),.init("km²",1e6),.init("ft²",0.09290304),.init("ha",10000),.init("acre",4046.8564224)]
  case .volume:return [.init("L",1),.init("mL",0.001),.init("m³",1000),.init("US gal",3.785411784),.init("US fl oz",0.0295735295625)]
  case .energy:return [.init("J",1),.init("kJ",1000),.init("kWh",3.6e6),.init("kcal",4184),.init("eV",1.602176634e-19)]
  case .pressure:return [.init("Pa",1),.init("kPa",1000),.init("bar",100000),.init("atm",101325)]
  case .time:return [.init("s",1),.init("min",60),.init("h",3600),.init("day",86400)]
  case .data:return [.init("B",1),.init("kB",1000),.init("MB",1e6),.init("GB",1e9),.init("KiB",1024),.init("MiB",1048576),.init("GiB",1073741824)]
  }
 }
 public static func convert(_ value:Double,category:Category,from:String,to:String)throws->Double{
  let options=units(category)
  guard value.isFinite,let a=options.first(where:{$0.id==from}),let b=options.first(where:{$0.id==to}) else{throw MathError.invalid}
  var base=value*a.factor+a.offset
  if category == .temperature{
   guard base>=(-1e-12) else{throw MathError.domain}
   base=max(0,base)
  }
  let result=(base-b.offset)/b.factor
  guard result.isFinite else{throw MathError.domain}
  return result
 }
 public struct Constant:Identifiable{
  public let id:String
  public let name:String
  public let value:String
  public let unit:String
 }
 public static let constants:[Constant]=[
  .init(id:"c",name:"Speed of light in vacuum",value:"299792458",unit:"m/s"),
  .init(id:"h",name:"Planck constant",value:"6.62607015e-34",unit:"J·s"),
  .init(id:"e",name:"Elementary charge",value:"1.602176634e-19",unit:"C"),
  .init(id:"k",name:"Boltzmann constant",value:"1.380649e-23",unit:"J/K"),
  .init(id:"Nₐ",name:"Avogadro constant",value:"6.02214076e23",unit:"mol⁻¹"),
  .init(id:"g₀",name:"Standard gravity (conventional)",value:"9.80665",unit:"m/s²")
 ]
}
