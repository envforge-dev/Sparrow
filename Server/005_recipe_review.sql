BEGIN;
ALTER TABLE recipes
  ADD COLUMN family_id text,
  ADD COLUMN version integer NOT NULL DEFAULT 1 CHECK(version>0),
  ADD COLUMN pilot boolean NOT NULL DEFAULT false,
  ADD COLUMN ingredients text,
  ADD COLUMN allergens text,
  ADD COLUMN storage_instructions text,
  ADD COLUMN nutrition_source text,
  ADD COLUMN nutrition jsonb NOT NULL DEFAULT '{}',
  ADD COLUMN approved_by text,
  ADD COLUMN approved_at timestamptz;
UPDATE recipes SET family_id=id;
ALTER TABLE recipes ALTER COLUMN family_id SET NOT NULL;
ALTER TABLE recipes ADD UNIQUE(family_id,version);

CREATE FUNCTION protect_approved_recipe() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF OLD.approved THEN
    RAISE EXCEPTION 'Approved recipe versions are immutable' USING ERRCODE='P0001';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER recipes_immutable BEFORE UPDATE ON recipes
 FOR EACH ROW EXECUTE FUNCTION protect_approved_recipe();

CREATE FUNCTION approve_recipe(p_id text, p_actor text) RETURNS recipes LANGUAGE plpgsql AS $$
DECLARE item recipes; nutrient text;
BEGIN
  SELECT * INTO item FROM recipes WHERE id=p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Recipe not found' USING ERRCODE='P0001'; END IF;
  IF item.approved THEN RETURN item; END IF;
  IF COALESCE(item.portion_grams,0)<1 OR NULLIF(trim(item.ingredients),'') IS NULL
     OR NULLIF(trim(item.allergens),'') IS NULL OR NULLIF(trim(item.storage_instructions),'') IS NULL
     OR NULLIF(trim(item.nutrition_source),'') IS NULL THEN
    RAISE EXCEPTION 'Complete the portion, ingredients, allergens, storage and nutrition source' USING ERRCODE='P0001';
  END IF;
  FOREACH nutrient IN ARRAY ARRAY['calories','protein','carbs','total_sugar','added_sugar','fat','fibre','sodium']
  LOOP
    IF jsonb_typeof(item.nutrition->nutrient) IS DISTINCT FROM 'number' THEN
      RAISE EXCEPTION 'Complete all nutrition values before approval' USING ERRCODE='P0001';
    END IF;
    IF (item.nutrition->>nutrient)::numeric < 0 THEN
      RAISE EXCEPTION 'Nutrition values cannot be negative' USING ERRCODE='P0001';
    END IF;
  END LOOP;
  IF (item.nutrition->>'added_sugar')::numeric>(item.nutrition->>'total_sugar')::numeric THEN
    RAISE EXCEPTION 'Added sugar cannot exceed total sugar' USING ERRCODE='P0001';
  END IF;
  UPDATE recipes SET approved=true,approved_by=p_actor,approved_at=now()
   WHERE id=p_id RETURNING * INTO item;
  RETURN item;
END $$;
COMMIT;
