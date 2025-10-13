extends Node2D

# Signals
signal beat_hit
signal tap_evaluated(result: String, points: int)
signal set_complete

# Game states
enum GameState {
	READY,
	PLAYING,
	SET_COMPLETE
}

# Timing windows (in seconds) - widened for better feel
const TIMING_PERFECT = 0.05
const TIMING_GOOD = 0.12
const TIMING_OK = 0.20

# Scoring (rebalanced - hitting the beat at all is rewarded)
const POINTS_PERFECT = 100
const POINTS_GOOD = 85
const POINTS_OK = 65

# Beat timing
var bpm: float = 100.0
var beat_interval: float = 0.0
var beat_timer: float = 0.0
var time_elapsed: float = 0.0

# Rhythm pattern (8-beat loop that repeats)
# Pattern: tap, tap, rest, tap, rest, rest, tap, rest
# 0 = rest, 1 = tap
var base_pattern: Array = [1, 1, 0, 1, 0, 0, 1, 0]
var beat_pattern: Array = []  # Will hold beat indices to tap
var pattern_index: int = 0
var total_beats_in_pattern: int = 0

# Game duration (in seconds)
var game_duration: float = 32.0  # 8-beat loop x 4 repetitions at 100 BPM
var current_beat_in_pattern: int = 0

# Game state
var current_state: GameState = GameState.READY
var tap_results: Array = []  # Track timing quality for each tap

# UI references
@onready var instruction_label = $UI/InstructionLabel
@onready var timing_feedback_label = $UI/TimingFeedbackLabel
@onready var beat_marker = $GameArea/TimingIndicator/BeatMarker
@onready var player_character = $GameArea/PlayerCharacter

# Results screen references
@onready var results_screen = $UI/ResultsScreen
@onready var form_label = $UI/ResultsScreen/ResultsContainer/FormLabel
@onready var symbols_label = $UI/ResultsScreen/ResultsContainer/SymbolsLabel
@onready var percentage_label = $UI/ResultsScreen/ResultsContainer/PercentageLabel
@onready var breakdown_label = $UI/ResultsScreen/ResultsContainer/BreakdownLabel

# Audio references
@onready var metronome_player = $Audio/MetronomePlayer
@onready var success_player = $Audio/SuccessPlayer
@onready var fail_player = $Audio/FailPlayer

func _ready():
	beat_interval = 60.0 / bpm

	# Generate beat pattern from 8-beat loop, repeat for game duration
	var total_beats = int(game_duration / beat_interval)
	var pattern_length = base_pattern.size()

	for i in range(total_beats):
		var pattern_pos = i % pattern_length
		if base_pattern[pattern_pos] == 1:
			beat_pattern.append(i)

	total_beats_in_pattern = beat_pattern.size()

	# Connect signals
	beat_hit.connect(_on_beat_hit)
	tap_evaluated.connect(_on_tap_evaluated)
	set_complete.connect(_on_set_complete)

	results_screen.visible = false
	instruction_label.text = "PRESS SPACE TO START"

func _process(delta: float):
	if current_state != GameState.PLAYING:
		return

	# Update timers
	beat_timer += delta
	time_elapsed += delta

	# Check if game duration is over
	if time_elapsed >= game_duration:
		end_set()
		return

	# Update visual timing indicator
	update_timing_indicator()

func _input(event: InputEvent):
	if event.is_action_pressed("lift"):
		handle_tap()

func handle_tap():
	if current_state == GameState.READY:
		# Start the game
		start_game()
		return

	if current_state == GameState.SET_COMPLETE:
		# Restart
		results_screen.visible = false
		instruction_label.visible = true
		get_tree().reload_current_scene()
		return

	if current_state != GameState.PLAYING:
		return

	# Evaluate tap timing
	var timing_error = get_timing_error()
	var rating = ""
	var points = 0

	if timing_error <= TIMING_PERFECT:
		rating = "PERFECT"
		points = POINTS_PERFECT
	elif timing_error <= TIMING_GOOD:
		rating = "GOOD"
		points = POINTS_GOOD
	elif timing_error <= TIMING_OK:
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
	current_state = GameState.PLAYING
	beat_timer = 0.0
	time_elapsed = 0.0
	pattern_index = 0
	current_beat_in_pattern = 0
	tap_results.clear()
	results_screen.visible = false
	instruction_label.text = "TAP ON BEAT"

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
	breakdown_label.text = "Perfect: %d | Good: %d | OK: %d | Miss: %d" % [perfect_count, good_count, ok_count, miss_count]

	# Show results screen
	results_screen.visible = true
	instruction_label.visible = false

	set_complete.emit()

func get_timing_error() -> float:
	# Calculate distance to the expected beat
	if pattern_index >= beat_pattern.size():
		return 999.0  # No more beats

	var expected_beat = beat_pattern[pattern_index]
	var expected_time = expected_beat * beat_interval
	var time_diff = abs(beat_timer - expected_time)

	# Also check if we're close to the next cycle (wrapping)
	var time_since_beat = fmod(beat_timer, beat_interval)
	var time_to_next_beat = beat_interval - time_since_beat

	return min(time_since_beat, time_to_next_beat)

func update_timing_indicator():
	# Move beat marker across the timing bar
	var progress = fmod(beat_timer, beat_interval) / beat_interval
	var bar_width = 300.0
	beat_marker.position.x = progress * bar_width - 10

func animate_character_lift():
	# Swap to "up" pose, then back to "down" after a delay
	var down_pose = player_character.get_node("DownPose")
	var up_pose = player_character.get_node("UpPose")

	down_pose.visible = false
	up_pose.visible = true

	await get_tree().create_timer(0.2).timeout

	if current_state == GameState.PLAYING:
		down_pose.visible = true
		up_pose.visible = false

func show_timing_feedback(text: String, points: int):
	if points > 0:
		timing_feedback_label.text = "%s\n+%d" % [text, points]
	else:
		timing_feedback_label.text = text

	# Fade out after a moment
	timing_feedback_label.modulate.a = 1.0
	var tween = create_tween()
	tween.tween_property(timing_feedback_label, "modulate:a", 0.0, 1.0)


func _on_beat_hit():
	# Play metronome sound on beat
	if metronome_player.stream and current_state == GameState.PLAYING:
		metronome_player.play()

func _on_tap_evaluated(result: String, points: int):
	pass  # Already handled in handle_tap

func _on_set_complete():
	pass  # Results already displayed in end_set()
