extends Node2D

# Signals
signal beat_hit
signal lift_evaluated(result: String, points: int)

# Game states
enum GameState {
	READY,
	LIFTING,
	EVALUATING,
	SUCCESS,
	FAILED
}

# Timing windows (in seconds)
const TIMING_PERFECT = 0.02
const TIMING_GOOD = 0.05
const TIMING_OK = 0.08

# Scoring
const POINTS_PERFECT = 100
const POINTS_GOOD = 50
const POINTS_OK = 25

# Beat timing
var bpm: float = 80.0
var beat_interval: float = 0.0
var beat_timer: float = 0.0
var current_beat: int = 0
var next_beat_time: float = 0.0

# Game state
var current_state: GameState = GameState.READY
var score: int = 0
var combo: int = 0
var successful_lifts: int = 0

# Input tracking
var press_time: float = 0.0
var press_beat: int = -1
var is_holding: bool = false

# UI references
@onready var score_label = $UI/ScoreLabel
@onready var combo_label = $UI/ComboLabel
@onready var instruction_label = $UI/InstructionLabel
@onready var timing_feedback_label = $UI/TimingFeedbackLabel
@onready var barbell = $GameArea/Barbell
@onready var beat_marker = $GameArea/TimingIndicator/BeatMarker

# Audio references
@onready var metronome_player = $Audio/MetronomePlayer
@onready var success_player = $Audio/SuccessPlayer
@onready var fail_player = $Audio/FailPlayer

func _ready():
	beat_interval = 60.0 / bpm
	next_beat_time = beat_interval
	update_ui()

	# Connect signals
	beat_hit.connect(_on_beat_hit)
	lift_evaluated.connect(_on_lift_evaluated)

	# Set initial barbell position
	barbell.position.y = -40

func _process(delta: float):
	# Update beat timer
	beat_timer += delta

	# Check for beat
	if beat_timer >= next_beat_time:
		current_beat += 1
		next_beat_time += beat_interval
		beat_hit.emit()

	# Update visual timing indicator
	update_timing_indicator()

	# Handle state-specific behavior
	match current_state:
		GameState.LIFTING:
			# Animate barbell rising
			if is_holding:
				var lift_progress = get_time_since_press() / beat_interval
				barbell.position.y = lerp(-40.0, -120.0, lift_progress)

func _input(event: InputEvent):
	if event.is_action_pressed("lift"):
		handle_press()
	elif event.is_action_released("lift"):
		handle_release()

func handle_press():
	if current_state != GameState.READY:
		return

	press_time = beat_timer
	press_beat = current_beat
	is_holding = true

	# Evaluate press timing
	var timing_error = get_timing_error(press_time)

	if timing_error <= TIMING_OK:
		# Valid press - transition to LIFTING
		current_state = GameState.LIFTING
		instruction_label.text = "RELEASE ON BEAT"
	else:
		# Missed the window
		fail_lift("MISS")

func handle_release():
	if current_state != GameState.LIFTING:
		is_holding = false
		return

	is_holding = false
	current_state = GameState.EVALUATING

	# Check if released on the next beat
	var expected_release_beat = press_beat + 1
	var is_correct_beat = current_beat >= expected_release_beat

	if not is_correct_beat:
		# Released too early
		fail_lift("TOO EARLY")
		return

	# Evaluate release timing
	var timing_error = get_timing_error(beat_timer)

	if timing_error <= TIMING_PERFECT:
		complete_lift("PERFECT", POINTS_PERFECT)
	elif timing_error <= TIMING_GOOD:
		complete_lift("GOOD", POINTS_GOOD)
	elif timing_error <= TIMING_OK:
		complete_lift("OK", POINTS_OK)
	else:
		fail_lift("MISS")

func complete_lift(rating: String, points: int):
	successful_lifts += 1
	combo += 1

	# Apply combo multiplier
	var final_points = points * combo
	score += final_points

	# Show feedback
	show_timing_feedback(rating, final_points)

	# Play success sound
	if success_player.stream:
		success_player.play()

	# Emit signal
	lift_evaluated.emit(rating, final_points)

	# Check for BPM increase (every 5 successful lifts)
	if successful_lifts % 5 == 0:
		increase_bpm()

	# Transition to SUCCESS state briefly
	current_state = GameState.SUCCESS
	await get_tree().create_timer(0.3).timeout

	# Reset for next lift
	reset_for_next_lift()

func fail_lift(reason: String):
	combo = 0

	# Show feedback
	show_timing_feedback(reason, 0)

	# Play fail sound
	if fail_player.stream:
		fail_player.play()

	# Emit signal
	lift_evaluated.emit(reason, 0)

	# Game over
	current_state = GameState.FAILED
	instruction_label.text = "GAME OVER - PRESS R TO RESTART"

func reset_for_next_lift():
	current_state = GameState.READY
	instruction_label.text = "PRESS ON BEAT"
	barbell.position.y = -40
	press_beat = -1
	update_ui()

func get_timing_error(time: float) -> float:
	# Calculate distance to nearest beat
	var time_since_beat = fmod(time, beat_interval)
	var time_to_next_beat = beat_interval - time_since_beat
	return min(time_since_beat, time_to_next_beat)

func get_time_since_press() -> float:
	return beat_timer - press_time

func update_timing_indicator():
	# Move beat marker across the timing bar
	var progress = fmod(beat_timer, beat_interval) / beat_interval
	var bar_width = 300.0
	beat_marker.position.x = progress * bar_width - 10

func show_timing_feedback(text: String, points: int):
	if points > 0:
		timing_feedback_label.text = "%s\n+%d" % [text, points]
	else:
		timing_feedback_label.text = text

	# Fade out after a moment
	timing_feedback_label.modulate.a = 1.0
	var tween = create_tween()
	tween.tween_property(timing_feedback_label, "modulate:a", 0.0, 1.0)

func update_ui():
	score_label.text = "SCORE: %d" % score
	combo_label.text = "COMBO: x%d" % max(1, combo)

func increase_bpm():
	bpm += 15
	beat_interval = 60.0 / bpm
	print("BPM increased to: ", bpm)

func _on_beat_hit():
	# Play metronome sound
	if metronome_player.stream:
		metronome_player.play()

	# Visual feedback (optional - could pulse the beat marker)
	pass

func _on_lift_evaluated(result: String, points: int):
	update_ui()

# Restart functionality
func _unhandled_input(event: InputEvent):
	if event.is_action_pressed("ui_accept") and current_state == GameState.FAILED:
		get_tree().reload_current_scene()
