extends Node2D

# Signals
signal tap_evaluated(result: String, points: int)
signal set_complete

# Game states
enum GameState {
	READY,
	TUTORIAL,
	COUNTDOWN,
	PLAYING,
	CLIMAX,
	SET_COMPLETE
}

# Timing windows (in seconds) - adjusted for visual reaction time
# Allows hits AFTER the beat to account for ~200ms reaction time
const TIMING_PERFECT_EARLY = 0.05  # Can be slightly early
const TIMING_PERFECT_LATE = 0.25   # Accepts reaction time
const TIMING_GOOD_EARLY = 0.10
const TIMING_GOOD_LATE = 0.35
const TIMING_OK_EARLY = 0.15
const TIMING_OK_LATE = 0.45

# Scoring (rebalanced - hitting the beat at all is rewarded)
const POINTS_PERFECT = 100
const POINTS_GOOD = 85
const POINTS_OK = 65

# Beat timing
var bpm: float = 100.0
var beat_interval: float = 0.0
var beat_timer: float = 0.0
var time_elapsed: float = 0.0

# Rhythm patterns
# DEMO: Simple 4-beat pattern to teach mechanic
# PLAY: Full "AGDG GAME JAM" in morse code (~83 beats = 49.8s at 100 BPM)
# 0 = rest, 1 = tap

# Tutorial pattern: 4 beats for interactive learning
var tutorial_pattern: Array = [1, 1, 1, 1]  # 4 simple taps

# Play pattern: "AGDG GAME JAM" morse code
# A=.- G=--. D=-.. (space=3 rests between letters, 7 between words)
# AGDG: .- / --. / -.. / --.
# GAME: --. / .- / -- / .
# JAM: .--- / .- / --
var play_pattern: Array = [
	# A (.- = tap rest tap)
	1,0,1, 0,0,0,
	# G (--. = tap rest tap rest tap)
	1,0,1,0,1, 0,0,0,
	# D (-.. = tap rest tap rest tap)
	1,0,1,0,1, 0,0,0,
	# G (--. = tap rest tap rest tap)
	1,0,1,0,1,
	# Word space (7 rests)
	0,0,0,0,0,0,0,
	# G (--.  = tap rest tap rest tap)
	1,0,1,0,1, 0,0,0,
	# A (.- = tap rest tap)
	1,0,1, 0,0,0,
	# M (-- = tap rest tap)
	1,0,1, 0,0,0,
	# E (. = tap)
	1,
	# Word space (7 rests)
	0,0,0,0,0,0,0,
	# J (.--- = tap rest tap rest tap rest tap)
	1,0,1,0,1,0,1, 0,0,0,
	# A (.- = tap rest tap)
	1,0,1, 0,0,0,
	# M (-- = tap rest tap)
	1,0,1
]

var npc_pattern: Array = []  # Will be set to tutorial_pattern or play_pattern
var player_pattern: Array = []  # Player responds one beat after NPC
var beat_pattern: Array = []  # Will hold beat indices to tap (for player during PLAY)
var pattern_index: int = 0
var total_beats_in_pattern: int = 0

# Tutorial state
var tutorial_step: int = 0  # Current beat in tutorial (0-3 for 4 beats)
var tutorial_waiting_for_player: bool = false
var tutorial_wait_start_time: float = 0.0
var tutorial_timeout: float = 5.0  # 5 seconds timeout

# Game duration (in seconds)
var tutorial_duration: float = 20.0  # Max duration for tutorial (with timeouts)
var countdown_duration: float = 0.0  # Will be 4 beats (calculated in _ready)
var game_duration: float = 48.6  # 81 beats at 100 BPM (0.6s per beat)
var climax_duration: float = 6.0  # Extended spam to fill silence
var current_beat_in_pattern: int = 0
var countdown_timer: float = 0.0
var countdown_step: int = 3  # 3, 2, 1, GO
var last_npc_beat: int = -1  # Track last beat NPC lifted on
var climax_taps: int = 0  # Count taps during climax

# Game state
var current_state: GameState = GameState.READY
var tap_results: Array = []  # Track timing quality for each tap

# UI references
@onready var instruction_label = $UI/InstructionLabel
@onready var timing_feedback_label = $UI/TimingFeedbackLabel
@onready var npc_character = $GameArea/NPCCharacter
@onready var player_character = $GameArea/PlayerCharacter

# Results screen references
@onready var results_screen = $UI/ResultsScreen
@onready var form_label = $UI/ResultsScreen/ResultsContainer/FormLabel
@onready var symbols_label = $UI/ResultsScreen/ResultsContainer/SymbolsLabel
@onready var percentage_label = $UI/ResultsScreen/ResultsContainer/PercentageLabel
@onready var breakdown_label = $UI/ResultsScreen/ResultsContainer/BreakdownLabel

# Audio references
@onready var success_player = $Audio/SuccessPlayer
@onready var fail_player = $Audio/FailPlayer
@onready var npc_cue_player = $Audio/NPCCuePlayer  # Lower-pitched for NPC cues during PLAY

func _ready():
	beat_interval = 60.0 / bpm
	countdown_duration = beat_interval * 4  # 4 beats for countdown (3, 2, 1, GO)

	# Use tutorial pattern for TUTORIAL phase, play pattern for PLAY phase
	# NPC pattern will switch between them
	npc_pattern = tutorial_pattern  # Start with tutorial pattern

	# Player pattern is same as play pattern (synchronized)
	player_pattern = play_pattern.duplicate()

	# Generate beat pattern from play pattern for PLAY phase
	# Offset by tutorial + countdown beats since player only plays after those
	var tutorial_beats = 8  # Tutorial uses call-and-response, so ~8 beats total
	var countdown_beats = 4  # 3, 2, 1, GO
	var pattern_length = play_pattern.size()
	var play_beats = int(game_duration / beat_interval)

	for i in range(play_beats):
		var absolute_beat = tutorial_beats + countdown_beats + i
		var pattern_pos = i % pattern_length
		if play_pattern[pattern_pos] == 1:
			beat_pattern.append(absolute_beat)

	total_beats_in_pattern = beat_pattern.size()

	# Connect signals
	tap_evaluated.connect(_on_tap_evaluated)
	set_complete.connect(_on_set_complete)

	results_screen.visible = false
	instruction_label.text = "PRESS SPACE TO START"

func _process(delta: float):
	match current_state:
		GameState.TUTORIAL:
			process_tutorial(delta)
		GameState.COUNTDOWN:
			process_countdown(delta)
		GameState.PLAYING:
			process_playing(delta)
		GameState.CLIMAX:
			process_climax(delta)

func process_tutorial(delta: float):
	# Update timers
	beat_timer += delta
	time_elapsed += delta

	# Check for timeout if waiting for player
	if tutorial_waiting_for_player:
		if time_elapsed - tutorial_wait_start_time > tutorial_timeout:
			# Timeout - move to next step or finish
			tutorial_step += 1
			if tutorial_step >= tutorial_pattern.size():
				start_countdown()
			else:
				tutorial_waiting_for_player = false

	# Check if tutorial is completely finished
	if tutorial_step >= tutorial_pattern.size() and not tutorial_waiting_for_player:
		start_countdown()

func process_countdown(delta: float):
	# Update timers
	beat_timer += delta
	time_elapsed += delta

	countdown_timer += delta

	# Each step lasts 0.6 seconds (one beat at 100 BPM)
	if countdown_timer >= beat_interval:
		countdown_timer = 0.0
		countdown_step -= 1

		if countdown_step > 0:
			instruction_label.text = str(countdown_step)
		elif countdown_step == 0:
			instruction_label.text = "GO!"
		else:
			# Countdown complete, start playing
			start_playing()

func process_playing(delta: float):
	# Update timers
	beat_timer += delta
	time_elapsed += delta

	# Check for beats to auto-lift NPC (visual guide)
	check_npc_auto_lift()

	# Check if game duration is over - transition to climax
	if time_elapsed >= tutorial_duration + countdown_duration + game_duration:
		start_climax()
		return

func process_climax(delta: float):
	# Update timers
	beat_timer += delta
	time_elapsed += delta

	# Check if climax duration is over
	if time_elapsed >= tutorial_duration + countdown_duration + game_duration + climax_duration:
		end_set()
		return

func _input(event: InputEvent):
	if event.is_action_pressed("lift"):
		handle_tap()
	elif event.is_action_pressed("restart"):
		handle_restart()

func handle_restart():
	# Restart only on SET_COMPLETE screen
	if current_state == GameState.SET_COMPLETE:
		results_screen.visible = false
		instruction_label.visible = true
		get_tree().reload_current_scene()

func handle_tap():
	if current_state == GameState.READY:
		# Start the game
		start_game()
		return

	if current_state == GameState.TUTORIAL:
		# Handle tutorial response
		if tutorial_waiting_for_player:
			# Player responded!
			animate_character_lift()
			if success_player.stream:
				success_player.play()

			# Move to next tutorial step
			tutorial_step += 1
			tutorial_waiting_for_player = false

			# Wait a beat, then NPC demonstrates next (or finish)
			if tutorial_step < tutorial_pattern.size():
				await get_tree().create_timer(beat_interval).timeout
				do_npc_tutorial_lift()
		return

	if current_state == GameState.CLIMAX:
		# Climax spam mode - count every tap!
		climax_taps += 1
		animate_character_lift()
		if success_player.stream:
			success_player.play()
		return

	if current_state != GameState.PLAYING:
		return

	# Evaluate tap timing with asymmetric windows (more lenient for late/reaction time)
	var timing_result = get_timing_error_detailed()
	var timing_error = timing_result.error
	var is_late = timing_result.is_late
	var rating = ""
	var points = 0

	# Check against appropriate window (early vs late)
	var perfect_window = TIMING_PERFECT_LATE if is_late else TIMING_PERFECT_EARLY
	var good_window = TIMING_GOOD_LATE if is_late else TIMING_GOOD_EARLY
	var ok_window = TIMING_OK_LATE if is_late else TIMING_OK_EARLY

	if timing_error <= perfect_window:
		rating = "PERFECT"
		points = POINTS_PERFECT
	elif timing_error <= good_window:
		rating = "GOOD"
		points = POINTS_GOOD
	elif timing_error <= ok_window:
		rating = "OK"
		points = POINTS_OK
	else:
		rating = "MISS"
		points = 0

	# Record result
	tap_results.append({"rating": rating, "points": points})

	# Show feedback
	show_timing_feedback(rating, points)

	# Play sound
	if points > 0 and success_player.stream:
		success_player.play()
	elif points == 0 and fail_player.stream:
		fail_player.play()

	# Animate character (up pose briefly)
	animate_character_lift()

	# Emit signal
	tap_evaluated.emit(rating, points)

	# Move to next beat in pattern
	pattern_index += 1

func start_game():
	# Start with interactive tutorial
	current_state = GameState.TUTORIAL
	beat_timer = 0.0
	time_elapsed = 0.0
	pattern_index = 0
	current_beat_in_pattern = 0
	last_npc_beat = -1
	tutorial_step = 0
	tutorial_waiting_for_player = false
	climax_taps = 0
	tap_results.clear()
	results_screen.visible = false
	instruction_label.text = "Follow my lead! I'm on 1, you're on 2"

	# Start first NPC demonstration after a brief moment
	await get_tree().create_timer(0.5).timeout
	do_npc_tutorial_lift()

func start_countdown():
	current_state = GameState.COUNTDOWN
	countdown_timer = 0.0
	countdown_step = 3
	instruction_label.text = "READY?"

func start_playing():
	current_state = GameState.PLAYING
	# Switch NPC to play pattern
	npc_pattern = play_pattern
	# Reset pattern index for player's turn
	pattern_index = 0
	# Continue from where demo left off in time
	instruction_label.text = "YOUR TURN!"

func start_climax():
	current_state = GameState.CLIMAX
	climax_taps = 0
	instruction_label.text = "FINISH STRONG! SPAM SPACE!"

func end_set():
	current_state = GameState.SET_COMPLETE

	# Calculate stats
	var total_points = 0
	var perfect_count = 0
	var good_count = 0
	var ok_count = 0
	var miss_count = 0

	for result in tap_results:
		total_points += result.points
		match result.rating:
			"PERFECT": perfect_count += 1
			"GOOD": good_count += 1
			"OK": ok_count += 1
			"MISS": miss_count += 1

	var max_points = total_beats_in_pattern * POINTS_PERFECT
	var percentage = (float(total_points) / float(max_points)) * 100.0

	# Determine form rating and symbol count (flexing arms)
	var form_text = ""
	var symbol_count = 0

	if percentage >= 95:
		form_text = "PERFECT FORM"
		symbol_count = 5
	elif percentage >= 85:
		form_text = "GREAT FORM"
		symbol_count = 4
	elif percentage >= 70:
		form_text = "GOOD FORM"
		symbol_count = 3
	elif percentage >= 50:
		form_text = "NEEDS WORK"
		symbol_count = 2
	elif percentage >= 30:
		form_text = "SLOPPY FORM"
		symbol_count = 1
	else:
		form_text = "SORRY SHAPE"
		symbol_count = 0

	# Build symbol string
	var symbols = ""
	for i in range(symbol_count):
		symbols += "💪 "
	if symbols == "":
		symbols = "- - - - -"

	# Update results screen
	form_label.text = form_text
	symbols_label.text = symbols
	percentage_label.text = "%.0f%%" % percentage

	# Include climax taps in breakdown
	var breakdown_text = "Perfect: %d | Good: %d | OK: %d | Miss: %d" % [perfect_count, good_count, ok_count, miss_count]
	if climax_taps > 0:
		breakdown_text += "\nFinish Spam: %d taps!" % climax_taps
	breakdown_label.text = breakdown_text

	# Show results screen
	results_screen.visible = true
	instruction_label.visible = false

	set_complete.emit()

func get_timing_error() -> float:
	# Simple version for debug display
	var result = get_timing_error_detailed()
	return result.error

func get_timing_error_detailed() -> Dictionary:
	# Calculate distance to the expected beat
	if pattern_index >= beat_pattern.size():
		return {"error": 999.0, "is_late": false}

	var expected_beat = beat_pattern[pattern_index]
	var expected_time = expected_beat * beat_interval

	# Calculate how far we are from the expected beat
	var time_since_beat = fmod(beat_timer, beat_interval)
	var time_to_next_beat = beat_interval - time_since_beat
	var error = min(time_since_beat, time_to_next_beat)

	# Determine if late or early based on which is closer
	var is_late = time_since_beat < time_to_next_beat

	return {"error": error, "is_late": is_late}

func do_npc_tutorial_lift():
	# NPC demonstrates a lift during tutorial
	animate_npc_lift()
	if success_player.stream:
		success_player.play()

	# Now wait for player response
	tutorial_waiting_for_player = true
	tutorial_wait_start_time = time_elapsed

func check_npc_auto_lift():
	# Determine current beat
	var current_beat = int(beat_timer / beat_interval)

	# Only auto-lift during PLAYING state (not during tutorial)
	if current_state != GameState.PLAYING:
		return

	# Check if this is a new beat
	if current_beat != last_npc_beat:
		# Calculate pattern position relative to when PLAYING started
		# Subtract tutorial and countdown beats to get position in play pattern
		var tutorial_beats = 8
		var countdown_beats = 4
		var beats_into_play = current_beat - tutorial_beats - countdown_beats

		# Check if pattern has ended - trigger climax immediately
		if beats_into_play >= npc_pattern.size():
			if current_state == GameState.PLAYING:
				start_climax()
			return

		# Only process if within pattern bounds
		if beats_into_play >= 0 and beats_into_play < npc_pattern.size():
			if npc_pattern[beats_into_play] == 1:
				# This is a tap beat - NPC lifts with bright glow
				animate_npc_lift()

				# PLAY: Lower-pitched cue sound (tells player WHEN to tap)
				if npc_cue_player.stream:
					npc_cue_player.play()
			else:
				# This is a rest beat - show grey glow
				animate_rest_beat()

		last_npc_beat = current_beat

func animate_character_lift():
	# Swap to "up" pose, then back to "down" after a delay
	var down_pose = player_character.get_node("DownPose")
	var up_pose = player_character.get_node("UpPose")
	var glow = player_character.get_node("BeatGlow")

	# Ensure color is correct blue (not grey from rest beat)
	glow.color = Color(0.2, 0.6, 1, 0.3)

	# Show glow and up pose
	glow.visible = true
	down_pose.visible = false
	up_pose.visible = true

	await get_tree().create_timer(0.2).timeout

	# Hide glow and return to down pose
	glow.visible = false
	if current_state == GameState.PLAYING or current_state == GameState.TUTORIAL:
		down_pose.visible = true
		up_pose.visible = false

func animate_npc_lift():
	# Swap NPC to "up" pose, then back to "down" after a delay
	var down_pose = npc_character.get_node("DownPose")
	var up_pose = npc_character.get_node("UpPose")
	var glow = npc_character.get_node("BeatGlow")

	# Ensure color is correct orange (not grey from rest beat)
	glow.color = Color(1, 0.8, 0.2, 0.3)

	# Show glow and up pose
	glow.visible = true
	down_pose.visible = false
	up_pose.visible = true

	await get_tree().create_timer(0.2).timeout

	# Hide glow and return to down pose
	glow.visible = false
	if current_state == GameState.TUTORIAL or current_state == GameState.PLAYING:
		down_pose.visible = true
		up_pose.visible = false

func animate_rest_beat():
	# Show grey glow briefly for both characters on rest beats
	var npc_glow = npc_character.get_node("BeatGlow")
	var player_glow = player_character.get_node("BeatGlow")

	# Store original colors
	var npc_original_color = npc_glow.color
	var player_original_color = player_glow.color

	# Change to grey and show
	npc_glow.color = Color(0.5, 0.5, 0.5, 0.2)
	player_glow.color = Color(0.5, 0.5, 0.5, 0.2)
	npc_glow.visible = true
	player_glow.visible = true

	await get_tree().create_timer(0.15).timeout

	# Hide and restore colors
	npc_glow.visible = false
	player_glow.visible = false
	npc_glow.color = npc_original_color
	player_glow.color = player_original_color

func show_timing_feedback(text: String, points: int):
	if points > 0:
		timing_feedback_label.text = "%s\n+%d" % [text, points]
	else:
		timing_feedback_label.text = text

	# Fade out after a moment
	timing_feedback_label.modulate.a = 1.0
	var tween = create_tween()
	tween.tween_property(timing_feedback_label, "modulate:a", 0.0, 1.0)


func _on_tap_evaluated(result: String, points: int):
	pass  # Already handled in handle_tap

func _on_set_complete():
	pass  # Results already displayed in end_set()
