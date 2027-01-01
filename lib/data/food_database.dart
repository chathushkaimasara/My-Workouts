import '../models/nutrition_models.dart';

/// Offline built-in food database (~65 everyday gym & household staples).
/// Values are approximate standard USDA averages per stated serving.
const List<FoodItem> builtInFoodDatabase = [
  // ─── Proteins ───
  FoodItem(id: 'f_chicken_breast', name: 'Chicken Breast (cooked)', category: 'Protein', servingLabel: '100g', servingGrams: 100, calories: 165, protein: 31, carbs: 0, fat: 3.6),
  FoodItem(id: 'f_chicken_thigh', name: 'Chicken Thigh (skinless, cooked)', category: 'Protein', servingLabel: '100g', servingGrams: 100, calories: 209, protein: 26, carbs: 0, fat: 10.9),
  FoodItem(id: 'f_turkey_breast', name: 'Turkey Breast (cooked)', category: 'Protein', servingLabel: '100g', servingGrams: 100, calories: 135, protein: 30, carbs: 0, fat: 1.0),
  FoodItem(id: 'f_beef_90', name: 'Lean Ground Beef (90/10, cooked)', category: 'Protein', servingLabel: '100g', servingGrams: 100, calories: 217, protein: 26, carbs: 0, fat: 11.7),
  FoodItem(id: 'f_steak_sirloin', name: 'Beef Sirloin Steak (cooked)', category: 'Protein', servingLabel: '100g', servingGrams: 100, calories: 206, protein: 29, carbs: 0, fat: 9.0),
  FoodItem(id: 'f_salmon', name: 'Salmon (cooked)', category: 'Protein', servingLabel: '100g', servingGrams: 100, calories: 206, protein: 22, carbs: 0, fat: 12.4),
  FoodItem(id: 'f_tuna_can', name: 'Tuna (canned in water, drained)', category: 'Protein', servingLabel: '100g', servingGrams: 100, calories: 116, protein: 26, carbs: 0, fat: 0.8),
  FoodItem(id: 'f_tilapia', name: 'White Fish / Tilapia (cooked)', category: 'Protein', servingLabel: '100g', servingGrams: 100, calories: 128, protein: 26, carbs: 0, fat: 2.7),
  FoodItem(id: 'f_shrimp', name: 'Shrimp (cooked)', category: 'Protein', servingLabel: '100g', servingGrams: 100, calories: 99, protein: 24, carbs: 0.2, fat: 0.3),
  FoodItem(id: 'f_tofu_firm', name: 'Tofu (firm)', category: 'Protein', servingLabel: '100g', servingGrams: 100, calories: 144, protein: 17, carbs: 2.8, fat: 8.7),
  FoodItem(id: 'f_tempeh', name: 'Tempeh', category: 'Protein', servingLabel: '100g', servingGrams: 100, calories: 192, protein: 20, carbs: 7.6, fat: 10.8),
  FoodItem(id: 'f_edamame', name: 'Edamame (shelled)', category: 'Protein', servingLabel: '100g', servingGrams: 100, calories: 121, protein: 12, carbs: 8.9, fat: 5.2),
  FoodItem(id: 'f_whey', name: 'Whey Protein Powder', category: 'Protein', servingLabel: '1 scoop (30g)', servingGrams: 30, calories: 120, protein: 24, carbs: 3, fat: 1.5),
  FoodItem(id: 'f_casein', name: 'Casein Protein Powder', category: 'Protein', servingLabel: '1 scoop (33g)', servingGrams: 33, calories: 120, protein: 24, carbs: 3, fat: 1.0),
  FoodItem(id: 'f_lentils', name: 'Lentils (cooked)', category: 'Protein', servingLabel: '1 cup (198g)', servingGrams: 198, calories: 230, protein: 18, carbs: 40, fat: 0.8),
  FoodItem(id: 'f_chickpeas', name: 'Chickpeas (cooked)', category: 'Protein', servingLabel: '1 cup (164g)', servingGrams: 164, calories: 269, protein: 15, carbs: 45, fat: 4.2),
  FoodItem(id: 'f_black_beans', name: 'Black Beans (cooked)', category: 'Protein', servingLabel: '1 cup (172g)', servingGrams: 172, calories: 227, protein: 15, carbs: 41, fat: 0.9),

  // ─── Eggs & Dairy ───
  FoodItem(id: 'f_egg', name: 'Whole Egg (large)', category: 'Dairy & Eggs', servingLabel: '1 egg (50g)', servingGrams: 50, calories: 72, protein: 6.3, carbs: 0.4, fat: 4.8),
  FoodItem(id: 'f_egg_white', name: 'Egg White (large)', category: 'Dairy & Eggs', servingLabel: '1 white (33g)', servingGrams: 33, calories: 17, protein: 3.6, carbs: 0.2, fat: 0.1),
  FoodItem(id: 'f_greek_yogurt_0', name: 'Greek Yogurt (0% plain)', category: 'Dairy & Eggs', servingLabel: '170g', servingGrams: 170, calories: 100, protein: 17, carbs: 6, fat: 0.7),
  FoodItem(id: 'f_greek_yogurt_full', name: 'Greek Yogurt (whole milk)', category: 'Dairy & Eggs', servingLabel: '170g', servingGrams: 170, calories: 165, protein: 15, carbs: 7, fat: 8.5),
  FoodItem(id: 'f_cottage_cheese', name: 'Cottage Cheese (2% low-fat)', category: 'Dairy & Eggs', servingLabel: '1/2 cup (113g)', servingGrams: 113, calories: 92, protein: 12, carbs: 5, fat: 2.5),
  FoodItem(id: 'f_milk_whole', name: 'Milk (whole)', category: 'Dairy & Eggs', servingLabel: '1 cup (244ml)', servingGrams: 244, calories: 149, protein: 7.7, carbs: 11.7, fat: 7.9),
  FoodItem(id: 'f_milk_skim', name: 'Milk (skim / non-fat)', category: 'Dairy & Eggs', servingLabel: '1 cup (245ml)', servingGrams: 245, calories: 83, protein: 8.3, carbs: 12.2, fat: 0.2),
  FoodItem(id: 'f_cheddar', name: 'Cheddar Cheese', category: 'Dairy & Eggs', servingLabel: '1 slice (28g)', servingGrams: 28, calories: 114, protein: 7, carbs: 0.4, fat: 9.4),
  FoodItem(id: 'f_paneer', name: 'Paneer', category: 'Dairy & Eggs', servingLabel: '100g', servingGrams: 100, calories: 265, protein: 18, carbs: 1.2, fat: 20.8),

  // ─── Carbs & Grains ───
  FoodItem(id: 'f_white_rice', name: 'White Rice (cooked)', category: 'Carbs', servingLabel: '1 cup (158g)', servingGrams: 158, calories: 205, protein: 4.3, carbs: 45, fat: 0.4),
  FoodItem(id: 'f_brown_rice', name: 'Brown Rice (cooked)', category: 'Carbs', servingLabel: '1 cup (195g)', servingGrams: 195, calories: 216, protein: 5, carbs: 45, fat: 1.8),
  FoodItem(id: 'f_oats', name: 'Rolled Oats (dry)', category: 'Carbs', servingLabel: '1/2 cup (40g)', servingGrams: 40, calories: 150, protein: 5, carbs: 27, fat: 2.5),
  FoodItem(id: 'f_bread_ww', name: 'Whole Wheat Bread', category: 'Carbs', servingLabel: '1 slice (30g)', servingGrams: 30, calories: 80, protein: 4, carbs: 14, fat: 1.0),
  FoodItem(id: 'f_bread_white', name: 'White Bread', category: 'Carbs', servingLabel: '1 slice (28g)', servingGrams: 28, calories: 75, protein: 2.5, carbs: 14, fat: 0.9),
  FoodItem(id: 'f_bagel', name: 'Plain Bagel', category: 'Carbs', servingLabel: '1 bagel (105g)', servingGrams: 105, calories: 270, protein: 10, carbs: 53, fat: 1.7),
  FoodItem(id: 'f_pasta', name: 'Pasta (cooked)', category: 'Carbs', servingLabel: '1 cup (140g)', servingGrams: 140, calories: 221, protein: 8.1, carbs: 43, fat: 1.3),
  FoodItem(id: 'f_quinoa', name: 'Quinoa (cooked)', category: 'Carbs', servingLabel: '1 cup (185g)', servingGrams: 185, calories: 222, protein: 8.1, carbs: 39, fat: 3.6),
  FoodItem(id: 'f_sweet_potato', name: 'Sweet Potato (baked)', category: 'Carbs', servingLabel: '100g', servingGrams: 100, calories: 90, protein: 2, carbs: 21, fat: 0.1),
  FoodItem(id: 'f_potato', name: 'White Potato (boiled)', category: 'Carbs', servingLabel: '100g', servingGrams: 100, calories: 87, protein: 1.9, carbs: 20, fat: 0.1),
  FoodItem(id: 'f_tortilla', name: 'Flour Tortilla (medium)', category: 'Carbs', servingLabel: '1 wrap (45g)', servingGrams: 45, calories: 140, protein: 4, carbs: 24, fat: 3.5),
  FoodItem(id: 'f_rice_cake', name: 'Rice Cake (plain)', category: 'Carbs', servingLabel: '1 cake (9g)', servingGrams: 9, calories: 35, protein: 0.7, carbs: 7.3, fat: 0.3),

  // ─── Fruits & Vegetables ───
  FoodItem(id: 'f_banana', name: 'Banana (medium)', category: 'Produce', servingLabel: '1 banana (118g)', servingGrams: 118, calories: 105, protein: 1.3, carbs: 27, fat: 0.4),
  FoodItem(id: 'f_apple', name: 'Apple (medium)', category: 'Produce', servingLabel: '1 apple (182g)', servingGrams: 182, calories: 95, protein: 0.5, carbs: 25, fat: 0.3),
  FoodItem(id: 'f_orange', name: 'Orange (medium)', category: 'Produce', servingLabel: '1 orange (131g)', servingGrams: 131, calories: 62, protein: 1.2, carbs: 15, fat: 0.2),
  FoodItem(id: 'f_blueberries', name: 'Blueberries', category: 'Produce', servingLabel: '1 cup (148g)', servingGrams: 148, calories: 84, protein: 1.1, carbs: 21, fat: 0.5),
  FoodItem(id: 'f_strawberries', name: 'Strawberries', category: 'Produce', servingLabel: '1 cup (152g)', servingGrams: 152, calories: 49, protein: 1.0, carbs: 12, fat: 0.5),
  FoodItem(id: 'f_dates', name: 'Medjool Dates', category: 'Produce', servingLabel: '2 dates (48g)', servingGrams: 48, calories: 133, protein: 0.9, carbs: 36, fat: 0.1),
  FoodItem(id: 'f_broccoli', name: 'Broccoli (steamed)', category: 'Produce', servingLabel: '100g', servingGrams: 100, calories: 35, protein: 2.4, carbs: 7.2, fat: 0.4),
  FoodItem(id: 'f_spinach', name: 'Spinach (raw)', category: 'Produce', servingLabel: '100g', servingGrams: 100, calories: 23, protein: 2.9, carbs: 3.6, fat: 0.4),
  FoodItem(id: 'f_carrots', name: 'Carrots (raw)', category: 'Produce', servingLabel: '100g', servingGrams: 100, calories: 41, protein: 0.9, carbs: 10, fat: 0.2),
  FoodItem(id: 'f_cucumber', name: 'Cucumber (raw)', category: 'Produce', servingLabel: '100g', servingGrams: 100, calories: 15, protein: 0.7, carbs: 3.6, fat: 0.1),
  FoodItem(id: 'f_mixed_salad', name: 'Mixed Green Salad (no dressing)', category: 'Produce', servingLabel: '1 bowl (100g)', servingGrams: 100, calories: 20, protein: 1.5, carbs: 3.5, fat: 0.2),

  // ─── Healthy Fats & Nuts ───
  FoodItem(id: 'f_avocado', name: 'Avocado', category: 'Fats & Nuts', servingLabel: '1/2 fruit (75g)', servingGrams: 75, calories: 120, protein: 1.5, carbs: 6.4, fat: 11.0),
  FoodItem(id: 'f_peanut_butter', name: 'Peanut Butter', category: 'Fats & Nuts', servingLabel: '2 tbsp (32g)', servingGrams: 32, calories: 190, protein: 8, carbs: 6, fat: 16),
  FoodItem(id: 'f_almond_butter', name: 'Almond Butter', category: 'Fats & Nuts', servingLabel: '2 tbsp (32g)', servingGrams: 32, calories: 196, protein: 7, carbs: 6, fat: 18),
  FoodItem(id: 'f_almonds', name: 'Almonds', category: 'Fats & Nuts', servingLabel: '28g (handful)', servingGrams: 28, calories: 164, protein: 6, carbs: 6.1, fat: 14.2),
  FoodItem(id: 'f_walnuts', name: 'Walnuts', category: 'Fats & Nuts', servingLabel: '28g', servingGrams: 28, calories: 185, protein: 4.3, carbs: 3.9, fat: 18.5),
  FoodItem(id: 'f_olive_oil', name: 'Olive Oil', category: 'Fats & Nuts', servingLabel: '1 tbsp (14g)', servingGrams: 14, calories: 119, protein: 0, carbs: 0, fat: 13.5),
  FoodItem(id: 'f_butter', name: 'Butter', category: 'Fats & Nuts', servingLabel: '1 tbsp (14g)', servingGrams: 14, calories: 102, protein: 0.1, carbs: 0, fat: 11.5),
  FoodItem(id: 'f_chia_seeds', name: 'Chia Seeds', category: 'Fats & Nuts', servingLabel: '1 tbsp (12g)', servingGrams: 12, calories: 58, protein: 2, carbs: 5, fat: 3.7),

  // ─── Drinks, Snacks & Extras ───
  FoodItem(id: 'f_honey', name: 'Honey', category: 'Snacks & Drinks', servingLabel: '1 tbsp (21g)', servingGrams: 21, calories: 64, protein: 0.1, carbs: 17, fat: 0),
  FoodItem(id: 'f_dark_choc', name: 'Dark Chocolate (70–85%)', category: 'Snacks & Drinks', servingLabel: '28g', servingGrams: 28, calories: 170, protein: 2.2, carbs: 13, fat: 12),
  FoodItem(id: 'f_protein_bar', name: 'Protein Bar (standard)', category: 'Snacks & Drinks', servingLabel: '1 bar (60g)', servingGrams: 60, calories: 210, protein: 20, carbs: 22, fat: 7),
  FoodItem(id: 'f_black_coffee', name: 'Black Coffee / Americano', category: 'Snacks & Drinks', servingLabel: '1 cup (240ml)', servingGrams: 240, calories: 5, protein: 0.3, carbs: 0, fat: 0),
  FoodItem(id: 'f_almond_milk', name: 'Almond Milk (unsweetened)', category: 'Snacks & Drinks', servingLabel: '1 cup (240ml)', servingGrams: 240, calories: 30, protein: 1, carbs: 1, fat: 2.5),
  FoodItem(id: 'f_oj', name: 'Orange Juice', category: 'Snacks & Drinks', servingLabel: '1 cup (248ml)', servingGrams: 248, calories: 112, protein: 1.7, carbs: 26, fat: 0.5),
  FoodItem(id: 'f_granola', name: 'Granola', category: 'Snacks & Drinks', servingLabel: '1/2 cup (55g)', servingGrams: 55, calories: 240, protein: 5, carbs: 35, fat: 9),
  FoodItem(id: 'f_hummus', name: 'Hummus', category: 'Snacks & Drinks', servingLabel: '2 tbsp (30g)', servingGrams: 30, calories: 70, protein: 2, carbs: 4, fat: 5),
];
