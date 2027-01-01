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
  ExerciseInfo(
    name: 'Incline Dumbbell Press',
    category: 'Chest',
    muscleGroups: 'Upper Chest, Triceps, Front Delts',
    description: 'Set bench to 30-45° incline. Press dumbbells up over upper chest and lower slowly with elbows at ~45°.',
  ),
  ExerciseInfo(
    name: 'Decline Dumbbell Press',
    category: 'Chest',
    muscleGroups: 'Lower Chest, Triceps',
    description: 'Lie on a decline bench with dumbbells. Press up over the lower chest and control the descent.',
  ),
  ExerciseInfo(
    name: 'Incline Dumbbell Flyes',
    category: 'Chest',
    muscleGroups: 'Upper Chest, Front Delts',
    description: 'On a 30° incline, open arms wide with a slight elbow bend until stretched, then squeeze dumbbells together.',
  ),
  ExerciseInfo(
    name: 'Cable Chest Press',
    category: 'Chest',
    muscleGroups: 'Chest, Triceps, Front Delts',
    description: 'Step forward between mid-height cables. Press handles straight forward and slowly return under tension.',
  ),
  ExerciseInfo(
    name: 'Diamond Push-Up',
    category: 'Chest',
    muscleGroups: 'Inner Chest, Triceps, Core',
    description: 'Form a diamond with thumbs and index fingers under your chest. Lower cleanly and press to lockout.',
  ),
  ExerciseInfo(
    name: 'Svend Press',
    category: 'Chest',
    muscleGroups: 'Chest, Front Delts',
    description: 'Press two plates together at chest height, extend arms straight forward while squeezing continuously, and pull back.',
  ),
  ExerciseInfo(
    name: 'Landmine Press',
    category: 'Chest',
    muscleGroups: 'Upper Chest, Front Delts, Core',
    description: 'Press the sleeve of a landmine barbell upward and forward in an arc while bracing your core.',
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
  ExerciseInfo(
    name: 'Pendlay Row',
    category: 'Back',
    muscleGroups: 'Upper Back, Lats, Lower Back',
    description: 'With torso parallel to the floor, pull the barbell explosively from the ground to your lower chest each rep.',
  ),
  ExerciseInfo(
    name: 'Chest-Supported Row',
    category: 'Back',
    muscleGroups: 'Mid Back, Lats, Rear Delts',
    description: 'Lie chest-down on an incline bench and row dumbbells toward your hips without lower-back momentum.',
  ),
  ExerciseInfo(
    name: 'Single-Arm Cable Row',
    category: 'Back',
    muscleGroups: 'Lats, Mid Back, Obliques',
    description: 'Pull a single cable handle to your waist while keeping hips square and squeezing your lat.',
  ),
  ExerciseInfo(
    name: 'Inverted Row',
    category: 'Back',
    muscleGroups: 'Upper Back, Lats, Biceps',
    description: 'Hang beneath a low bar with body straight. Pull chest up to the bar and lower under control.',
  ),
  ExerciseInfo(
    name: 'Straight-Arm Pulldown',
    category: 'Back',
    muscleGroups: 'Lats, Core, Rear Delts',
    description: 'With arms nearly straight, sweep a high cable bar down in an arc to your thighs using your lats.',
  ),
  ExerciseInfo(
    name: 'Rack Pull',
    category: 'Back',
    muscleGroups: 'Upper Back, Traps, Glutes, Lower Back',
    description: 'Pull a barbell from knee-height safety pins to lockout, emphasizing upper-back and trap strength.',
  ),
  ExerciseInfo(
    name: 'Good Morning',
    category: 'Back',
    muscleGroups: 'Lower Back, Hamstrings, Glutes',
    description: 'With a barbell on your upper back, hinge smoothly at the hips until feeling a hamstring stretch, then stand tall.',
  ),
  ExerciseInfo(
    name: 'Superman Hold',
    category: 'Back',
    muscleGroups: 'Lower Back, Glutes, Upper Back',
    description: 'Lie face down and lift chest, arms, and legs slightly off the floor, squeezing glutes and lower back.',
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
  ExerciseInfo(
    name: 'Seated Barbell Press',
    category: 'Shoulders',
    muscleGroups: 'Front Delts, Side Delts, Triceps',
    description: 'Seated with back supported, press barbell vertically from collarbone to overhead lockout.',
  ),
  ExerciseInfo(
    name: 'Barbell Shrug',
    category: 'Shoulders',
    muscleGroups: 'Traps, Upper Back',
    description: 'Hold barbell at arm’s length. Elevate shoulders straight toward ears, pause, and lower slowly.',
  ),
  ExerciseInfo(
    name: 'Dumbbell Shrug',
    category: 'Shoulders',
    muscleGroups: 'Traps, Upper Back',
    description: 'Hold dumbbells at sides, shrug straight upward without rolling shoulders, and control the descent.',
  ),
  ExerciseInfo(
    name: 'Reverse Pec Deck',
    category: 'Shoulders',
    muscleGroups: 'Rear Delts, Upper Back',
    description: 'Face the pec deck pad and sweep handles wide behind your torso, squeezing the rear delts.',
  ),
  ExerciseInfo(
    name: 'Cable Front Raise',
    category: 'Shoulders',
    muscleGroups: 'Front Delts',
    description: 'Face away from a low cable and lift the handle straight forward to eye level under constant tension.',
  ),
  ExerciseInfo(
    name: 'Y-Raise',
    category: 'Shoulders',
    muscleGroups: 'Rear Delts, Side Delts, Lower Traps',
    description: 'Hinged forward or on an incline bench, lift light dumbbells in a Y-shape with thumbs pointing up.',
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
  ExerciseInfo(
    name: 'Incline Dumbbell Curl',
    category: 'Arms',
    muscleGroups: 'Biceps',
    description: 'Lie back on a 45° bench letting arms hang straight down. Curl dumbbells without swinging elbows.',
  ),
  ExerciseInfo(
    name: 'Cable Bicep Curl',
    category: 'Arms',
    muscleGroups: 'Biceps',
    description: 'Stand facing a low cable bar. Curl smoothly to shoulders while keeping constant tension on the biceps.',
  ),
  ExerciseInfo(
    name: 'EZ-Bar Curl',
    category: 'Arms',
    muscleGroups: 'Biceps, Forearms',
    description: 'Use an angled EZ bar to ease wrist strain while curling to full peak contraction.',
  ),
  ExerciseInfo(
    name: 'Spider Curl',
    category: 'Arms',
    muscleGroups: 'Biceps',
    description: 'Lean chest-first over an incline bench and curl weights straight up with arms perpendicular to floor.',
  ),
  ExerciseInfo(
    name: 'Reverse Curl',
    category: 'Arms',
    muscleGroups: 'Forearms, Brachialis, Biceps',
    description: 'Grip bar overhand and curl with elbows pinned to build forearm and brachioradialis strength.',
  ),
  ExerciseInfo(
    name: 'Tricep Kickback',
    category: 'Arms',
    muscleGroups: 'Triceps',
    description: 'Hinge forward with upper arm parallel to floor. Extend elbow back fully and squeeze the tricep.',
  ),
  ExerciseInfo(
    name: 'Rope Tricep Pushdown',
    category: 'Arms',
    muscleGroups: 'Triceps',
    description: 'Push a cable rope downward, flaring the ends outward at the bottom for a strong lockout.',
  ),
  ExerciseInfo(
    name: 'Reverse Wrist Curl',
    category: 'Arms',
    muscleGroups: 'Forearms',
    description: 'Forearms supported with palms down. Extend wrists upward smoothly and lower with control.',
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
  ExerciseInfo(
    name: 'Sumo Deadlift',
    category: 'Legs',
    muscleGroups: 'Glutes, Quads, Hamstrings, Lower Back',
    description: 'Take a wide stance with toes angled out, grip bar inside knees, and drive floor away to lockout.',
  ),
  ExerciseInfo(
    name: 'Stiff-Leg Deadlift',
    category: 'Legs',
    muscleGroups: 'Hamstrings, Glutes, Lower Back',
    description: 'Lower bar along shins keeping legs nearly straight to maximize hamstring stretch.',
  ),
  ExerciseInfo(
    name: 'Sumo Squat',
    category: 'Legs',
    muscleGroups: 'Glutes, Quads, Adductors',
    description: 'Wide stance with toes flared out. Squat vertically keeping chest tall and squeeze glutes at top.',
  ),
  ExerciseInfo(
    name: 'Reverse Lunges',
    category: 'Legs',
    muscleGroups: 'Glutes, Quads, Hamstrings',
    description: 'Step backward softly into a lunge, keep front shin vertical, and drive back up through front heel.',
  ),
  ExerciseInfo(
    name: 'Walking Lunges',
    category: 'Legs',
    muscleGroups: 'Quads, Glutes, Hamstrings, Balance',
    description: 'Alternate continuous forward lunges across the floor with controlled knee lowering.',
  ),
  ExerciseInfo(
    name: 'Step-Ups',
    category: 'Legs',
    muscleGroups: 'Quads, Glutes, Balance',
    description: 'Place one foot on a sturdy box or bench and drive straight up without pushing off the back leg.',
  ),
  ExerciseInfo(
    name: 'Glute Bridge',
    category: 'Legs',
    muscleGroups: 'Glutes, Hamstrings, Core',
    description: 'Lie flat on your back with knees bent. Drive hips straight up squeezing glutes hard at the top.',
  ),
  ExerciseInfo(
    name: 'Cable Glute Kickback',
    category: 'Legs',
    muscleGroups: 'Glutes, Hamstrings',
    description: 'Attach ankle strap to low cable. Kick working leg smoothly backward and squeeze the glute.',
  ),
  ExerciseInfo(
    name: 'Hip Abduction',
    category: 'Legs',
    muscleGroups: 'Glutes, Outer Thighs',
    description: 'Press knees outward against the machine pads or band to strengthen the glute medius.',
  ),
  ExerciseInfo(
    name: 'Seated Calf Raise',
    category: 'Legs',
    muscleGroups: 'Calves',
    description: 'Seated with pad across lower thighs. Press through balls of feet and pause at peak contraction.',
  ),
  ExerciseInfo(
    name: 'Nordic Hamstring Curl',
    category: 'Legs',
    muscleGroups: 'Hamstrings, Glutes',
    description: 'Kneel with ankles anchored and lower torso slowly toward the floor using hamstring strength.',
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
  ExerciseInfo(
    name: 'Hanging Knee Raise',
    category: 'Core',
    muscleGroups: 'Lower Abs, Hip Flexors',
    description: 'Hang cleanly from a pull-up bar and tuck knees smoothly up toward your chest without swinging.',
  ),
  ExerciseInfo(
    name: 'Cable Crunch',
    category: 'Core',
    muscleGroups: 'Abs',
    description: 'Kneel below a high cable rope and crunch ribcage down toward pelvis, keeping hips stationary.',
  ),
  ExerciseInfo(
    name: 'V-Up',
    category: 'Core',
    muscleGroups: 'Abs, Hip Flexors',
    description: 'Lie flat and lift torso and straight legs simultaneously to touch hands to toes in a V shape.',
  ),
  ExerciseInfo(
    name: 'Hollow Body Hold',
    category: 'Core',
    muscleGroups: 'Abs, Core Stability',
    description: 'Press lower back firmly into the floor with shoulders and legs hovering slightly off the ground.',
  ),
  ExerciseInfo(
    name: 'Flutter Kicks',
    category: 'Core',
    muscleGroups: 'Lower Abs, Hip Flexors',
    description: 'Lie flat with legs slightly elevated and alternate quick, controlled small scissor kicks.',
  ),
  ExerciseInfo(
    name: 'Bird Dog',
    category: 'Core',
    muscleGroups: 'Core Stability, Lower Back, Glutes',
    description: 'On hands and knees, extend opposite arm and leg straight out while keeping hips completely level.',
  ),
  ExerciseInfo(
    name: 'Pallof Press',
    category: 'Core',
    muscleGroups: 'Obliques, Core Stability',
    description: 'Stand sideways to a chest-height cable and press handle straight out, resisting rotation.',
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
  ExerciseInfo(
    name: 'Jumping Jacks',
    category: 'Full Body',
    muscleGroups: 'Full Body, Cardio, Calves, Shoulders',
    description: 'Jump feet wide while sweeping arms overhead, then return swiftly to standing.',
  ),
  ExerciseInfo(
    name: 'Jump Rope',
    category: 'Full Body',
    muscleGroups: 'Calves, Cardio, Shoulders, Core',
    description: 'Stay light on the balls of your feet turning wrists smoothly with compact, rhythmic hops.',
  ),
  ExerciseInfo(
    name: 'High Knees',
    category: 'Full Body',
    muscleGroups: 'Core, Hip Flexors, Quads, Cardio',
    description: 'Drive knees briskly above hip height in place while pumping arms and bracing core.',
  ),
  ExerciseInfo(
    name: 'Power Clean',
    category: 'Full Body',
    muscleGroups: 'Full Body, Traps, Glutes, Quads',
    description: 'Explosively extend hips and knees to pull barbell from floor and catch cleanly at shoulders.',
  ),
  ExerciseInfo(
    name: 'Man Maker',
    category: 'Full Body',
    muscleGroups: 'Full Body, Chest, Back, Shoulders, Legs',
    description: 'Combine push-up, renegade rows, squat clean, and overhead thruster with dumbbells.',
  ),
  ExerciseInfo(
    name: 'Turkish Get-Up',
    category: 'Full Body',
    muscleGroups: 'Full Body, Core, Shoulders, Glutes',
    description: 'Transition deliberately from lying down to standing while keeping one arm locked overhead.',
  ),
  ExerciseInfo(
    name: 'Rowing Machine',
    category: 'Full Body',
    muscleGroups: 'Back, Quads, Glutes, Arms, Cardio',
    description: 'Drive through legs first, lean slightly back, then pull handle to ribs in one smooth stroke.',
  ),
];

final List<String> _cachedExerciseCategories = List<String>.unmodifiable(
  exerciseDatabase.map((e) => e.category).toSet().toList()..sort(),
);

/// Get all unique categories from the database
List<String> getExerciseCategories() => _cachedExerciseCategories;

/// Search exercises by name, category, or muscle groups with typo-tolerant
/// word similarity ranking so closest matches always appear on top.
List<ExerciseInfo> searchExercises(String query) {
  final String raw = query.trim().toLowerCase();
  if (raw.isEmpty) return exerciseDatabase;
  final List<String> qTokens =
      raw.split(RegExp(r'[^a-z0-9]+')).where((w) => w.isNotEmpty).toList();
  final List<({ExerciseInfo info, int score})> scored = [];

  for (final e in exerciseDatabase) {
    final String name = e.name.toLowerCase();
    final String cat = e.category.toLowerCase();
    final String muscles = e.muscleGroups.toLowerCase();
    int score = 0;

    if (name == raw) {
      score = 1000;
    } else if (name.startsWith(raw)) {
      score = 860 - (name.length - raw.length).clamp(0, 60);
    } else if (name.contains(raw)) {
      score = 720;
    } else if (qTokens.isNotEmpty) {
      final List<String> nameTokens = name
          .split(RegExp(r'[^a-z0-9]+'))
          .where((w) => w.length >= 2)
          .toList();
      int matchedTokens = 0;
      int tokenScore = 0;
      for (final qt in qTokens) {
        int bestTok = 0;
        for (final nt in nameTokens) {
          if (nt == qt) {
            bestTok = 220;
            break;
          } else if (nt.startsWith(qt) ||
              (qt.length >= 3 && nt.length >= 2 && qt.startsWith(nt))) {
            if (175 > bestTok) bestTok = 175;
          } else if (qt.length >= 3 && nt.contains(qt)) {
            if (135 > bestTok) bestTok = 135;
          } else if (qt.length >= 3 && nt.length >= 3) {
            final int maxDist = qt.length >= 6 ? 2 : 1;
            if (_editDistance(qt, nt) <= maxDist && 120 > bestTok) {
              bestTok = 120;
            }
          }
        }
        if (bestTok > 0) {
          matchedTokens++;
          tokenScore += bestTok;
        }
      }
      if (matchedTokens == qTokens.length) {
        score = 520 + (tokenScore ~/ qTokens.length);
      } else if (matchedTokens > 0) {
        score = 260 + tokenScore ~/ 2;
      }
    }

    if (score == 0 && (cat.contains(raw) || muscles.contains(raw))) {
      score = 150;
    } else if (score > 0 && (cat.contains(raw) || muscles.contains(raw))) {
      score += 20;
    }

    if (score > 0) {
      scored.add((info: e, score: score));
    }
  }

  scored.sort((a, b) => b.score.compareTo(a.score));
  return scored.map((e) => e.info).toList(growable: false);
}

/// Computes fuzzy similarity score (higher = closer) between [query] and any
/// arbitrary exercise name (used for user history items as well as database).
int scoreExerciseNameMatch(String candidateName, String query) {
  final String raw = query.trim().toLowerCase();
  final String name = candidateName.trim().toLowerCase();
  if (name.isEmpty) return 0;
  if (raw.isEmpty) return 100;
  if (name == raw) return 1000;
  if (name.startsWith(raw)) return 860 - (name.length - raw.length).clamp(0, 60);
  if (name.contains(raw)) return 720;

  final List<String> qTokens =
      raw.split(RegExp(r'[^a-z0-9]+')).where((w) => w.isNotEmpty).toList();
  final List<String> nTokens =
      name.split(RegExp(r'[^a-z0-9]+')).where((w) => w.length >= 2).toList();
  if (qTokens.isEmpty || nTokens.isEmpty) return 0;

  int matched = 0;
  int total = 0;
  for (final qt in qTokens) {
    int best = 0;
    for (final nt in nTokens) {
      if (nt == qt) {
        best = 220;
        break;
      } else if (nt.startsWith(qt) ||
          (qt.length >= 3 && nt.length >= 2 && qt.startsWith(nt))) {
        if (175 > best) best = 175;
      } else if (qt.length >= 3 && nt.contains(qt)) {
        if (135 > best) best = 135;
      } else if (qt.length >= 3 && nt.length >= 3) {
        final int maxDist = qt.length >= 6 ? 2 : 1;
        if (_editDistance(qt, nt) <= maxDist && 120 > best) {
          best = 120;
        }
      }
    }
    if (best > 0) {
      matched++;
      total += best;
    }
  }
  if (matched == 0) return 0;
  return matched == qTokens.length
      ? 520 + (total ~/ qTokens.length)
      : 220 + total ~/ 2;
}

int _editDistance(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  List<int> prev = List<int>.generate(b.length + 1, (i) => i);
  List<int> curr = List<int>.filled(b.length + 1, 0);
  for (int i = 0; i < a.length; i++) {
    curr[0] = i + 1;
    for (int j = 0; j < b.length; j++) {
      final int cost = a.codeUnitAt(i) == b.codeUnitAt(j) ? 0 : 1;
      final int del = prev[j + 1] + 1;
      final int ins = curr[j] + 1;
      final int sub = prev[j] + cost;
      curr[j + 1] = del < ins ? (del < sub ? del : sub) : (ins < sub ? ins : sub);
    }
    final tmp = prev;
    prev = curr;
    curr = tmp;
  }
  return prev[b.length];
}

/// Get exercises by category
List<ExerciseInfo> getExercisesByCategory(String category) {
  return exerciseDatabase.where((e) => e.category == category).toList();
}
