-- Development reference data only. Values are draft recipe estimates.
INSERT INTO recipes(id,family_id,name,collection,diet,portion_grams,price_paise,pilot,nutrition)
SELECT id,id,name,collection,diet,grams,price,pilot,jsonb_build_object('calories',kcal,'protein',protein)
FROM (VALUES
 ('lemon-chicken','Lemon Chicken & Veg Bowl','Lighter Meals','Non-Veg',294,26900,true,342,36),
 ('moong-dahi','Moong, Veg & Dahi Bowl','Lighter Meals','Veg',304,19900,true,260,14),
 ('egg-chana','Egg & Chana Crunch Bowl','Lighter Meals','Egg',313,22900,false,359,22),
 ('chicken-rice','Chicken & Rice Bowl','Everyday Meals','Non-Veg',365,29900,true,447,40),
 ('chilli-paneer','Chilli Paneer & Rice Bowl','Everyday Meals','Veg',315,24900,true,501,23),
 ('egg-rice','Egg & Veg Rice Bowl','Everyday Meals','Egg',360,22900,false,418,19),
 ('big-chicken','Chicken, Chana & Rice Bowl','Bigger Portions','Non-Veg',516,34900,true,691,61),
 ('big-paneer','Paneer, Chana & Rice Bowl','Bigger Portions','Veg',471,32900,true,798,38),
 ('banana-oats','Banana Chia Overnight Oats','Breakfast','Veg',263,14900,true,325,12),
 ('mango-oats','Mango Chia Overnight Oats','Breakfast','Veg',288,16900,false,341,13),
 ('apple-cup','Apple, Almond & Dahi Cup','Breakfast','Veg',260,15900,true,252,11),
 ('chana-cup','Crunchy Chana Cup','Snacks','Veg',205,11900,true,173,9),
 ('egg-snack','Egg & Carrot Snack Box','Snacks','Egg',205,12900,false,205,15),
 ('plain-chaas','Plain Chaas','Drinks','Veg',250,6900,true,62,4),
 ('peanut-lassi','Banana Peanut Lassi','Drinks','Veg',300,14900,false,252,11),
 ('lemon-cooler','Lemon Ginger Cooler','Drinks','Veg',269,7900,false,27,0)
) AS concepts(id,name,collection,diet,grams,price,pilot,kcal,protein)
ON CONFLICT(id) DO NOTHING;
