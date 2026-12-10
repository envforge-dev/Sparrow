import SwiftUI
import UIKit

struct EngineeringView:View{
 @State private var category=Engineering.Category.length
 @State private var from="m"
 @State private var to="km"
 @State private var input="1"
 private var options:[Engineering.Unit]{Engineering.units(category)}
 var body:some View{
  Form{
   Section("Measurement"){
    Picker("Category",selection:$category){ForEach(Engineering.Category.allCases,id:\.self){Text($0.rawValue).tag($0)}}
     .onChange(of:category){new in let units=Engineering.units(new);from=units[0].id;to=units[1].id}
    TextField("Value",text:$input).keyboardType(.numbersAndPunctuation)
    Picker("From",selection:$from){ForEach(options){Text($0.id).tag($0.id)}}
    Button {let old=from;from=to;to=old} label:{Label("Swap units",systemImage:"arrow.up.arrow.down")}
    Picker("To",selection:$to){ForEach(options){Text($0.id).tag($0.id)}}
   }
   Section("Converted value"){
    if let value=Double(input.trimmingCharacters(in:.whitespacesAndNewlines)),
       let result=try? Engineering.convert(value,category:category,from:from,to:to){
     let output=String(format:"%.12g",result)
     Text(output+" "+to).font(.title2.monospacedDigit()).textSelection(.enabled)
     ShareLink(item:output+" "+to)
    }else{Text("Enter a valid value in the supported range.").foregroundStyle(.secondary)}
   }
  }.navigationTitle("Conversions")
 }
}
struct ConstantsView:View{
 var body:some View{
  List{
   Section("SI defining constants and standard gravity"){
    ForEach(Engineering.constants){constant in
     VStack(alignment:.leading,spacing:6){
      Text(constant.name).font(.headline)
      Text(constant.id+" = "+constant.value+" "+constant.unit).font(.subheadline.monospaced()).textSelection(.enabled)
      Button {UIPasteboard.general.string=constant.value} label:{Label("Copy value",systemImage:"doc.on.doc")}.buttonStyle(.borderless)
     }.padding(.vertical,4)
    }
   }
  }.navigationTitle("Constants")
 }
}
