import '../models/workout_models.dart';

/// Built-in exercise database organized by muscle group category.
/// Users can search and pick from this when adding exercises.
const List<ExerciseInfo> exerciseDatabase = [
  // ─── CHEST ───
  ExerciseInfo(
    name: 'Bench Press',
    category: 'Chest',
    muscleGroups: 'Chest, Triceps, Front Delts',
    description: 'Lie on a flat bench, grip the bar slightly wider than shoulder-width. Lower to mid-chest, press back up to full lockout.',
  ),
  ExerciseInfo(
    name: 'Incline Bench Press',
    category: 'Chest',
    muscleGroups: 'Upper Chest, Triceps, Front Delts',
    description: 'Set bench to 30-45° incline. Press the bar from upper chest to lockout, emphasizing the upper pecs.',
  ),
  ExerciseInfo(
    name: 'Decline Bench Press',
    category: 'Chest',
    muscleGroups: 'Lower Chest, Triceps',
    description: 'Lie on a decline bench. Lower the bar to the lower chest and press up, targeting the lower pecs.',
  ),
  ExerciseInfo(
    name: 'Dumbbell Chest Press',
    category: 'Chest',
    muscleGroups: 'Chest, Triceps, Front Delts',
    description: 'Lie flat with a dumbbell in each hand. Press up and slightly inward, squeezing the chest at the top.',
  ),
  ExerciseInfo(
    name: 'Dumbbell Flyes',
    category: 'Chest',
    muscleGroups: 'Chest, Front Delts',
    description: 'Lie flat, hold dumbbells above chest with arms slightly bent. Lower in a wide arc until you feel a stretch, then squeeze back up.',
  ),
  ExerciseInfo(
    name: 'Cable Crossover',
    category: 'Chest',
    muscleGroups: 'Chest, Front Delts',
    description: 'Stand between cable towers. Pull handles down and together in front of your hips, squeezing the chest.',
  ),
  ExerciseInfo(
    name: 'Push-Up',
    category: 'Chest',
    muscleGroups: 'Chest, Triceps, Core',
    description: 'Hands shoulder-width apart, body straight. Lower chest to floor, push back up. Scale with knees or elevate feet for difficulty.',
  ),
  ExerciseInfo(
    name: 'Chest Dip',
    category: 'Chest',
    muscleGroups: 'Lower Chest, Triceps, Front Delts',
    description: 'On parallel bars, lean forward slightly. Lower body until upper arms are parallel to floor, push back up.',
  ),
  ExerciseInfo(
    name: 'Machine Chest Press',
    category: 'Chest',
    muscleGroups: 'Chest, Triceps',
    description: 'Sit in the chest press machine, grip handles at chest height. Push forward to full extension and return slowly.',
  ),
  ExerciseInfo(
    name: 'Pec Deck Fly',
    category: 'Chest',
    muscleGroups: 'Chest',
    description: 'Sit in the pec deck machine, forearms on pads. Squeeze arms together in front, slowly return.',
  ),

  // ─── BACK ───
  ExerciseInfo(
    name: 'Deadlift',
    category: 'Back',
    muscleGroups: 'Lower Back, Glutes, Hamstrings, Traps',
    description: 'Stand over bar, hinge at hips, grip bar. Drive through feet and extend hips and knees to standing. Keep back neutral.',
  ),
  ExerciseInfo(
    name: 'Barbell Row',
    category: 'Back',
    muscleGroups: 'Upper Back, Lats, Biceps',
    description: 'Hinge forward ~45°, grip bar overhand. Pull bar to lower chest/upper abdomen, squeezing shoulder blades.',
  ),
  ExerciseInfo(
    name: 'Pull-Up',
    category: 'Back',
    muscleGroups: 'Lats, Biceps, Rear Delts',
    description: 'Hang from bar with overhand grip. Pull chin above bar by driving elbows down, lower with control.',
  ),
  ExerciseInfo(
    name: 'Chin-Up',
    category: 'Back',
    muscleGroups: 'Lats, Biceps',
    description: 'Hang with underhand (supinated) grip. Pull chin over bar, emphasizing bicep engagement. Lower slowly.',
  ),
  ExerciseInfo(
    name: 'Lat Pulldown',
    category: 'Back',
    muscleGroups: 'Lats, Biceps, Rear Delts',
    description: 'Sit at lat pulldown machine. Pull bar to upper chest while leaning back slightly, squeezing lats.',
  ),
  ExerciseInfo(
    name: 'Seated Cable Row',
    category: 'Back',
    muscleGroups: 'Mid Back, Lats, Biceps',
    description: 'Sit upright, pull handle to lower ribs. Squeeze shoulder blades, extend arms slowly on return.',
  ),
  ExerciseInfo(
    name: 'T-Bar Row',
    category: 'Back',
    muscleGroups: 'Mid Back, Lats, Biceps',
    description: 'Straddle the T-bar, hinge forward. Pull weight toward chest, squeeze back at top.',
  ),
  ExerciseInfo(
    name: 'Dumbbell Row',
    category: 'Back',
    muscleGroups: 'Lats, Biceps, Rear Delts',
    description: 'One knee and hand on bench, row dumbbell to hip with opposite arm. Keep elbow close to body.',
  ),
  ExerciseInfo(
    name: 'Face Pull',
    category: 'Back',
    muscleGroups: 'Rear Delts, Upper Back, Rotator Cuff',
    description: 'Cable at face height with rope. Pull toward face, flaring elbows out and squeezing rear delts.',
  ),
  ExerciseInfo(
    name: 'Hyperextension',
    category: 'Back',
    muscleGroups: 'Lower Back, Glutes, Hamstrings',
    description: 'Position hips on pad, cross arms over chest. Lower torso, then extend back up to neutral spine.',
  ),

  // ─── SHOULDERS ───
  ExerciseInfo(
    name: 'Overhead Press',
    category: 'Shoulders',
    muscleGroups: 'Front Delts, Side Delts, Triceps',
    description: 'Standing or seated, press barbell from shoulders to overhead lockout. Keep core tight.',
  ),
  ExerciseInfo(
    name: 'Dumbbell Shoulder Press',
    category: 'Shoulders',
    muscleGroups: 'Front Delts, Side Delts, Triceps',
    description: 'Seated or standing, press dumbbells from shoulder height to overhead. Lower with control.',
  ),
  ExerciseInfo(
    name: 'Lateral Raise',
    category: 'Shoulders',
    muscleGroups: 'Side Delts',
    description: 'Standing with dumbbells at sides, raise arms out to the sides until parallel to floor. Lower slowly.',
  ),
  ExerciseInfo(
    name: 'Front Raise',
    category: 'Shoulders',
    muscleGroups: 'Front Delts',
    description: 'Hold dumbbells in front of thighs. Raise one or both arms straight forward to shoulder height.',
  ),
  ExerciseInfo(
    name: 'Rear Delt Fly',
    category: 'Shoulders',
    muscleGroups: 'Rear Delts, Upper Back',
    description: 'Bent over or on incline bench, raise dumbbells out to sides, squeezing rear delts at top.',
  ),
  ExerciseInfo(
    name: 'Arnold Press',
    category: 'Shoulders',
    muscleGroups: 'Front Delts, Side Delts, Triceps',
    description: 'Start with palms facing you at chest. Rotate palms outward as you press overhead. Reverse on the way down.',
  ),
  ExerciseInfo(
    name: 'Upright Row',
    category: 'Shoulders',
    muscleGroups: 'Side Delts, Traps',
    description: 'Hold barbell or dumbbells with narrow grip. Pull straight up along body to chin height, elbows leading.',
  ),
  ExerciseInfo(
    name: 'Cable Lateral Raise',
    category: 'Shoulders',
    muscleGroups: 'Side Delts',
    description: 'Stand sideways to low cable. Raise arm out to the side to shoulder height. Return slowly.',
  ),

  // ─── ARMS ───
  ExerciseInfo(
    name: 'Barbell Curl',
    category: 'Arms',
    muscleGroups: 'Biceps',
    description: 'Stand with barbell, underhand grip. Curl bar to shoulders keeping elbows at sides. Lower with control.',
  ),
  ExerciseInfo(
    name: 'Dumbbell Curl',
    category: 'Arms',
    muscleGroups: 'Biceps',
    description: 'Alternating or simultaneous curls with dumbbells. Supinate wrist at top for peak contraction.',
  ),
  ExerciseInfo(
    name: 'Hammer Curl',
    category: 'Arms',
    muscleGroups: 'Biceps, Brachialis, Forearms',
    description: 'Neutral grip (palms facing each other). Curl dumbbells to shoulder, targeting brachialis and forearms.',
  ),
  ExerciseInfo(
    name: 'Preacher Curl',
    category: 'Arms',
    muscleGroups: 'Biceps',
    description: 'Rest upper arms on preacher pad. Curl weight from full extension to peak contraction.',
  ),
  ExerciseInfo(
    name: 'Concentration Curl',
    category: 'Arms',
    muscleGroups: 'Biceps',
    description: 'Seated, brace elbow against inner thigh. Curl dumbbell slowly, focusing on the squeeze.',
  ),
  ExerciseInfo(
    name: 'Tricep Pushdown',
    category: 'Arms',
    muscleGroups: 'Triceps',
    description: 'Cable with straight bar or rope. Push down from chest level to full arm extension, squeezing triceps.',
  ),
  ExerciseInfo(
    name: 'Overhead Tricep Extension',
    category: 'Arms',
    muscleGroups: 'Triceps (Long Head)',
    description: 'Hold dumbbell or cable overhead. Lower behind head by bending elbows, extend back up.',
  ),
  ExerciseInfo(
    name: 'Skull Crusher',
    category: 'Arms',
    muscleGroups: 'Triceps',
    description: 'Lie flat, hold EZ bar above chest. Lower to forehead by bending elbows only, then extend.',
  ),
  ExerciseInfo(
    name: 'Close-Grip Bench Press',
    category: 'Arms',
    muscleGroups: 'Triceps, Chest',
    description: 'Bench press with hands shoulder-width or narrower. Emphasizes tricep activation over chest.',
  ),
  ExerciseInfo(
    name: 'Tricep Dip',
    category: 'Arms',
    muscleGroups: 'Triceps, Chest',
    description: 'On parallel bars or bench, lower body by bending elbows. Keep torso upright for tricep focus.',
  ),
  ExerciseInfo(
    name: 'Wrist Curl',
    category: 'Arms',
    muscleGroups: 'Forearms',
    description: 'Seated, forearms on thighs, palms up. Curl weight by flexing wrists, lower slowly.',
  ),

  // ─── LEGS ───
  ExerciseInfo(
    name: 'Barbell Squat',
    category: 'Legs',
    muscleGroups: 'Quads, Glutes, Hamstrings, Core',
    description: 'Bar on upper back, feet shoulder-width. Squat to parallel or below, drive up through heels.',
  ),
  ExerciseInfo(
    name: 'Front Squat',
    category: 'Legs',
    muscleGroups: 'Quads, Core, Glutes',
    description: 'Bar in front rack position on shoulders. Squat deep, keeping torso upright. Emphasizes quads.',
  ),
  ExerciseInfo(
    name: 'Leg Press',
    category: 'Legs',
    muscleGroups: 'Quads, Glutes, Hamstrings',
    description: 'Seated in leg press machine. Push platform away, lower until knees approach 90°.',
  ),
  ExerciseInfo(
    name: 'Romanian Deadlift',
    category: 'Legs',
    muscleGroups: 'Hamstrings, Glutes, Lower Back',
    description: 'Hold bar, hinge at hips with slight knee bend. Lower bar along legs, feel hamstring stretch, drive hips forward.',
  ),
  ExerciseInfo(
    name: 'Leg Extension',
    category: 'Legs',
    muscleGroups: 'Quads',
    description: 'Seated on machine, extend legs to full lockout. Squeeze quads at top, lower with control.',
  ),
  ExerciseInfo(
    name: 'Leg Curl',
    category: 'Legs',
    muscleGroups: 'Hamstrings',
    description: 'Lying or seated, curl weight toward glutes by bending knees. Control the eccentric.',
  ),
  ExerciseInfo(
    name: 'Bulgarian Split Squat',
    category: 'Legs',
    muscleGroups: 'Quads, Glutes, Balance',
    description: 'Rear foot elevated on bench. Lower front knee to 90°, drive up. Great for unilateral strength.',
  ),
  ExerciseInfo(
    name: 'Lunges',
    category: 'Legs',
    muscleGroups: 'Quads, Glutes, Hamstrings',
    description: 'Step forward, lower back knee toward floor. Push off front foot to return or continue walking.',
  ),
  ExerciseInfo(
    name: 'Hip Thrust',
    category: 'Legs',
    muscleGroups: 'Glutes, Hamstrings',
    description: 'Upper back on bench, barbell across hips. Drive hips up squeezing glutes, lower with control.',
  ),
  ExerciseInfo(
    name: 'Calf Raise',
    category: 'Legs',
    muscleGroups: 'Calves',
    description: 'Standing or seated, raise heels as high as possible. Pause at top, lower slowly for full stretch.',
  ),
  ExerciseInfo(
    name: 'Hack Squat',
    category: 'Legs',
    muscleGroups: 'Quads, Glutes',
    description: 'In hack squat machine, lower body until thighs are parallel. Press up through heels.',
  ),
  ExerciseInfo(
    name: 'Goblet Squat',
    category: 'Legs',
    muscleGroups: 'Quads, Glutes, Core',
    description: 'Hold dumbbell or kettlebell at chest. Squat deep with upright torso. Great for beginners.',
  ),

  // ─── CORE ───
  ExerciseInfo(
    name: 'Plank',
    category: 'Core',
    muscleGroups: 'Abs, Obliques, Lower Back',
    description: 'Hold push-up position on forearms. Keep body straight, engage core. Hold for time.',
  ),
  ExerciseInfo(
    name: 'Crunches',
    category: 'Core',
    muscleGroups: 'Abs',
    description: 'Lie on back, knees bent. Curl shoulders off floor, squeezing abs. Lower with control.',
  ),
  ExerciseInfo(
    name: 'Hanging Leg Raise',
    category: 'Core',
    muscleGroups: 'Lower Abs, Hip Flexors',
    description: 'Hang from bar, raise legs to parallel or higher. Lower slowly without swinging.',
  ),
  ExerciseInfo(
    name: 'Russian Twist',
    category: 'Core',
    muscleGroups: 'Obliques, Abs',
    description: 'Seated, lean back slightly, feet off floor. Rotate torso side to side, touching floor each side.',
  ),
  ExerciseInfo(
    name: 'Ab Wheel Rollout',
    category: 'Core',
    muscleGroups: 'Abs, Core Stability',
    description: 'Kneel with ab wheel. Roll forward, extending body. Pull back using core. Keep hips from sagging.',
  ),
  ExerciseInfo(
    name: 'Cable Woodchop',
    category: 'Core',
    muscleGroups: 'Obliques, Core',
    description: 'Cable from high or low pulley. Rotate torso diagonally, keeping arms extended. Control the return.',
  ),
  ExerciseInfo(
    name: 'Dead Bug',
    category: 'Core',
    muscleGroups: 'Abs, Core Stability',
    description: 'Lie on back, arms up, knees at 90°. Extend opposite arm and leg, keeping lower back pressed to floor.',
  ),
  ExerciseInfo(
    name: 'Mountain Climbers',
    category: 'Core',
    muscleGroups: 'Abs, Hip Flexors, Cardio',
    description: 'Push-up position. Alternate driving knees to chest rapidly. Keep hips level.',
  ),
  ExerciseInfo(
    name: 'Side Plank',
    category: 'Core',
    muscleGroups: 'Obliques, Core',
    description: 'Lie on side, prop up on forearm. Lift hips, keeping body straight. Hold for time.',
  ),
  ExerciseInfo(
    name: 'Bicycle Crunch',
    category: 'Core',
    muscleGroups: 'Abs, Obliques',
    description: 'Lie on back, hands behind head. Bring opposite elbow to knee in pedaling motion.',
  ),

  // ─── FULL BODY / COMPOUND ───
  ExerciseInfo(
    name: 'Clean and Press',
    category: 'Full Body',
    muscleGroups: 'Full Body, Shoulders, Legs',
    description: 'Clean barbell from floor to shoulders, then press overhead. Full-body power movement.',
  ),
  ExerciseInfo(
    name: 'Thruster',
    category: 'Full Body',
    muscleGroups: 'Quads, Shoulders, Core',
    description: 'Front squat into overhead press in one fluid movement. Great for conditioning.',
  ),
  ExerciseInfo(
    name: 'Burpee',
    category: 'Full Body',
    muscleGroups: 'Full Body, Cardio',
    description: 'Drop to push-up, perform push-up, jump feet forward, jump up with hands overhead.',
  ),
  ExerciseInfo(
    name: 'Kettlebell Swing',
    category: 'Full Body',
    muscleGroups: 'Glutes, Hamstrings, Core, Shoulders',
    description: 'Hinge at hips, swing kettlebell between legs. Drive hips forward to swing bell to chest height.',
  ),
  ExerciseInfo(
    name: 'Farmer\'s Walk',
    category: 'Full Body',
    muscleGroups: 'Grip, Core, Traps, Full Body',
    description: 'Hold heavy dumbbells or farmer handles at sides. Walk for distance or time, maintaining posture.',
  ),
  ExerciseInfo(
    name: 'Battle Ropes',
    category: 'Full Body',
    muscleGroups: 'Shoulders, Core, Cardio',
    description: 'Alternating or simultaneous waves with heavy ropes. Maintain athletic stance and core engagement.',
  ),
  ExerciseInfo(
    name: 'Box Jump',
    category: 'Full Body',
    muscleGroups: 'Quads, Glutes, Calves, Power',
    description: 'Stand facing box. Jump onto box landing softly with both feet. Step or jump down and repeat.',
  ),
];

final List<String> _cachedExerciseCategories = List<String>.unmodifiable(
  exerciseDatabase.map((e) => e.category).toSet().toList()..sort(),
);

/// Get all unique categories from the database
List<String> getExerciseCategories() => _cachedExerciseCategories;

/// Search exercises by name or category
List<ExerciseInfo> searchExercises(String query) {
  if (query.trim().isEmpty) return exerciseDatabase;
  final q = query.toLowerCase();
  return exerciseDatabase.where((e) =>
    e.name.toLowerCase().contains(q) ||
    e.category.toLowerCase().contains(q) ||
    e.muscleGroups.toLowerCase().contains(q)
  ).toList();
}

/// Get exercises by category
List<ExerciseInfo> getExercisesByCategory(String category) {
  return exerciseDatabase.where((e) => e.category == category).toList();
}
