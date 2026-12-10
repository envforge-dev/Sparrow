BEGIN;
DO $$
DECLARE draft recipes;
BEGIN
 INSERT INTO recipes(id,family_id,name,collection,diet,portion_grams,price_paise)
 VALUES('test-meal-v1','test-meal','Test Meal','Everyday Meals','Veg',300,20000)
 RETURNING * INTO draft;
 BEGIN
   PERFORM approve_recipe(draft.id,'reviewer');
   RAISE EXCEPTION 'Incomplete recipe approved' USING ERRCODE='XX000';
 EXCEPTION WHEN SQLSTATE 'P0001' THEN NULL;
 END;
 UPDATE recipes SET ingredients='Test ingredients',allergens='Milk',
  storage_instructions='Keep refrigerated',nutrition_source='Test source',
  nutrition='{"calories":400,"protein":20,"carbs":45,"total_sugar":5,"added_sugar":0,"fat":10,"fibre":3,"sodium":220}'
  WHERE id=draft.id;
 draft:=approve_recipe(draft.id,'reviewer');
 IF NOT draft.approved OR draft.approved_by<>'reviewer' THEN
   RAISE EXCEPTION 'Approval did not retain audit details';
 END IF;
 BEGIN
   UPDATE recipes SET price_paise=25000 WHERE id=draft.id;
   RAISE EXCEPTION 'Approved version allowed edits' USING ERRCODE='XX000';
 EXCEPTION WHEN SQLSTATE 'P0001' THEN NULL;
 END;
END $$;
ROLLBACK;
