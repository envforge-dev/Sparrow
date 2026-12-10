-- Explicit development fixture. Never run against production.
BEGIN;
INSERT INTO gyms VALUES
 ('indiranagar','Indiranagar Demo Gym','Indiranagar, Bengaluru','06:00–22:00 IST',false,false),
 ('koramangala','Koramangala Demo Gym','Koramangala, Bengaluru','06:00–21:00 IST',true,false);
INSERT INTO gym_pickup_hours(gym_id,weekday,open_minute,close_minute)
SELECT gym_id,day,360,close_minute
FROM (VALUES ('indiranagar',1320),('koramangala',1260)) AS demo(gym_id,close_minute)
CROSS JOIN generate_series(1,7) AS days(day);
INSERT INTO recipes(id,name,collection,diet,portion_grams,price_paise,approved,family_id) VALUES
 ('paneer','Chilli Paneer & Rice Bowl','Everyday Meals','Veg',315,24900,true,'paneer'),
 ('chicken','Lemon Chicken & Veg Bowl','Lighter Meals','Non-Veg',294,26900,true,'chicken'),
 ('chana','Chicken, Chana & Rice Bowl','Bigger Portions','Non-Veg',516,34900,true,'chana'),
 ('oats','Banana Chia Overnight Oats','Breakfast','Veg',263,14900,true,'oats'),
 ('chaas','Plain Chaas','Drinks','Veg',250,6900,true,'chaas');
INSERT INTO stock(gym_id,recipe_id,lot,use_by,on_hand) VALUES
 ('indiranagar','paneer','DEMO-1',now()+interval '1 day',1),
 ('koramangala','paneer','DEMO-2',now()+interval '1 day',4),
 ('indiranagar','oats','DEMO-3',now()+interval '1 day',3);
COMMIT;
