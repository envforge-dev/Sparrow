import SwiftUI

struct NutrientField {
    let key, camelKey, label, unit: String
    init(_ key: String, _ label: String, _ unit: String, camelKey: String? = nil) {
        self.key = key
        self.camelKey = camelKey ?? key
        self.label = label
        self.unit = unit
    }
}

let nutrientFields = [
    NutrientField("calories","Calories","kcal"),
    NutrientField("protein","Protein","g"),
    NutrientField("carbs","Total carbohydrates","g"),
    NutrientField("total_sugar","Total sugars","g",camelKey:"totalSugar"),
    NutrientField("added_sugar","Added sugars","g",camelKey:"addedSugar"),
    NutrientField("fat","Fat","g"),
    NutrientField("fibre","Fibre","g"),
    NutrientField("sodium","Sodium","mg")
]

#if os(macOS)
struct RecipeReviewView: View {
    let api: API
    @Environment(\.dismiss) private var dismiss
    @State private var recipes: [RecipeVersion] = []
    @State private var selection: String?
    @State private var draft = RecipeDraft()
    @State private var nutrients: [String:String] = [:]
    @State private var busy = false
    @State private var message = ""
    @State private var confirmApproval = false

    private var selected: RecipeVersion? { recipes.first { $0.id == selection } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Recipe review").font(.title2.bold())
                Spacer()
                Button("Done") { dismiss() }.disabled(busy)
            }
            HStack(alignment:.top) {
                List(selection:$selection) {
                    ForEach(recipes) { recipe in
                        VStack(alignment:.leading) {
                            Text(recipe.name)
                            Text("\(recipe.id) · \(recipe.approved ? "Approved" : "Draft")")
                                .font(.caption).foregroundStyle(.secondary)
                        }.tag(recipe.id)
                    }
                }.frame(minWidth:250)
                ScrollView {
                    Form {
                        Text("New recipe version").font(.headline)
                        Group {
                        TextField("Family ID",text:$draft.family)
                        TextField("Meal name",text:$draft.name)
                        TextField("Collection",text:$draft.collection)
                        Picker("Diet",selection:$draft.diet) {
                            ForEach(["Veg","Non-Veg","Egg"],id:\.self) { Text($0) }
                        }
                        TextField("Portion (grams)",value:$draft.portionGrams,format:.number)
                        TextField("Price (paise)",value:$draft.pricePaise,format:.number)
                        TextField("Ingredients",text:$draft.ingredients)
                        TextField("Allergens or none declared",text:$draft.allergens)
                        TextField("Storage and serving",text:$draft.storageInstructions)
                        TextField("Nutrition source",text:$draft.nutritionSource)
                        }
                        Toggle("Pilot candidate",isOn:$draft.pilot)
                        Section("Nutrition per serving") {
                            ForEach(nutrientFields,id:\.key) { field in
                                TextField("\(field.label) (\(field.unit))",text:
                                    Binding(get:{ nutrients[field.key] ?? "" },
                                            set:{ nutrients[field.key] = $0 }))
                            }
                        }
                        Button("Save new draft version") { Task { await save() } }
                            .disabled(busy || draft.family.isEmpty || draft.name.isEmpty)
                        if let recipe=selected, !recipe.approved {
                            Button("Approve saved version") { confirmApproval=true }.disabled(busy)
                        }
                    }.padding(.horizontal,10)
                }
            }
            if !message.isEmpty { Text(message).textSelection(.enabled) }
        }
        .padding()
        .frame(minWidth:780,minHeight:560)
        .task { await load() }
        .onChange(of:selection) { _ in loadSelection() }
        .confirmationDialog("Approve the saved recipe version?",isPresented:$confirmApproval,titleVisibility:.visible) {
            Button("Approve for stocking") { if let recipe=selected { Task { await approve(recipe) } } }
        } message: {
            Text("Confirm the saved label and nutrition source first. Approval locks this version. Form edits must be saved separately.")
        }
    }

    private func loadSelection() {
        guard let item=selected else { return }
        draft.family=item.familyId
        draft.name=item.name
        draft.collection=item.collection
        draft.diet=item.diet
        draft.portionGrams=item.portionGrams ?? 300
        draft.pricePaise=item.pricePaise
        draft.ingredients=item.ingredients ?? ""
        draft.allergens=item.allergens ?? ""
        draft.storageInstructions=item.storageInstructions ?? ""
        draft.nutritionSource=item.nutritionSource ?? ""
        draft.pilot=item.pilot
        nutrients=[:]
        for field in nutrientFields {
            if let number=item.nutrition[field.key] ?? item.nutrition[field.camelKey] {
                nutrients[field.key]=String(number)
            }
        }
    }

    @MainActor private func load() async {
        do { recipes=try await api.request("v1/ops/recipes") }
        catch { message=error.localizedDescription }
    }

    @MainActor private func save() async {
        busy=true
        defer { busy=false }
        do {
            var output=draft
            output.nutrition=[:]
            for (key,raw) in nutrients {
                let value=raw.trimmingCharacters(in:.whitespacesAndNewlines)
                if value.isEmpty { continue }
                guard let number=Double(value), number.isFinite, number>=0 else {
                    throw APIError(message:"Enter numeric nutrition values or leave draft values blank.")
                }
                output.nutrition[key]=number
            }
            let recipe:RecipeVersion=try await api.request("v1/ops/recipes",body:JSONEncoder().encode(output))
            await load()
            selection=recipe.id
            message="Saved \(recipe.id) as a draft."
        } catch { message=error.localizedDescription }
    }

    @MainActor private func approve(_ recipe: RecipeVersion) async {
        busy=true
        defer { busy=false }
        do {
            let updated:RecipeVersion=try await api.request("v1/ops/recipes/\(recipe.id)/approve",
                body:Data("{}".utf8))
            await load()
            message="Approved \(updated.id)."
        } catch { message=error.localizedDescription }
    }
}
#endif
