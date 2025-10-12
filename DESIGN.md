# LIFT - Rhythm Gym Game Design Document

**Game Jam:** New Mexico Game Jam 2025
**Theme:** Lift
**Submission Deadline:** Tuesday 6pm
**Engine:** Godot 4.x
**Genre:** Rhythm/Arcade
**Target Scope:** Solo dev, 3-4 day project

---

## High Concept

A single-screen rhythm game where players time button presses to successfully complete weightlifting reps. Think Rhythm Heaven meets the gym - simple, satisfying, and arcade-focused.

---

## Core Mechanic

### The Deadlift Timing System
- **Press & Hold:** Player presses input key on the beat to initiate the lift
- **Strain Phase:** Hold the key while the barbell rises (visual and audio feedback)
- **Release:** Release on the next beat to complete the rep successfully
- **Failure State:** Missing the timing window fails the lift and breaks the combo

### Timing Windows (from most to least precise)
```
PERFECT: ±0.02 seconds (100 points)
GOOD:    ±0.05 seconds (50 points)
OK:      ±0.08 seconds (25 points)
MISS:    Outside window (0 points, combo break)
```

---

## Progression & Difficulty

### Escalating Challenge
1. **Starting BPM:** 80 (slow, forgiving)
2. **Increment:** Every 5 successful lifts, BPM increases by 15-20
3. **Visual Feedback:** Barbell plates increase with difficulty (aesthetic only)
4. **Game Over:** First failed lift ends the run

### Score System
- Points per successful lift (based on timing accuracy)
- Combo multiplier (consecutive successful lifts)
- High score tracking
- Optional: Streak counter display

---

## Visual Design

### Art Style
- **Aesthetic:** Bold, flat colors with thick outlines (arcade cabinet style)
- **Simplicity:** Geometric shapes acceptable - prioritize readability
- **Animation:** Minimal but satisfying - focus on the lift motion and timing indicator

### Screen Layout
```
┌─────────────────────────────────┐
│  SCORE: 1250    COMBO: x5       │
├─────────────────────────────────┤
│                                 │
│      [Character Sprite]         │
│          ═══════                │ ← Barbell
│                                 │
│                                 │
│    [Timing Indicator Bar]       │ ← Visual beat guide
│                                 │
│    PRESS ON BEAT / RELEASE      │ ← Instruction text
└─────────────────────────────────┘
```

### Required Assets (Minimal)
1. **Character sprite** - Simple figure in lifting position (can be stick figure or geometric)
2. **Barbell sprite** - Simple bar with circular weight plates
3. **Background** - Solid color or simple gradient (gym floor line optional)
4. **UI elements** - Score text, combo counter, timing indicator
5. **Timing indicator** - Visual metronome (bouncing ball, pulsing circle, or bar)

---

## Audio Design

### Essential Sounds (4 total)
1. **Metronome tick** - Beat guide (plays throughout)
2. **Lift success** - Satisfying metal clang/thud
3. **Lift failure** - Buzzer or dull thunk
4. **Background music** - Simple looping beat (optional but recommended)

### Audio Implementation Notes
- Use `AudioStreamPlayer` nodes in Godot
- Sync metronome with game timer (critical for rhythm games)
- Consider using Godot's built-in audio bus system for mixing
- Account for audio latency (see Godot's audio sync documentation)

---

## Technical Implementation

### Core Systems

#### 1. Beat/Timing System
**Approach A: Timer-based (simpler)**
```gdscript
var bpm = 80
var beat_interval = 60.0 / bpm
var current_beat = 0
var beat_timer = 0.0

func _process(delta):
    beat_timer += delta
    if beat_timer >= beat_interval:
        beat_timer -= beat_interval
        current_beat += 1
        emit_beat_signal()
```

**Approach B: AudioStreamPlayer sync (more accurate)**
- Use Godot's audio playback position
- Calculate beats based on song position and BPM
- Better for music synchronization

**Recommended for Game Jam:** Start with Approach A, switch to B if time permits.

#### 2. Input Detection
```gdscript
var input_pressed_time = 0.0
var is_holding = false

func _input(event):
    if event.is_action_pressed("lift"):
        input_pressed_time = current_time
        check_timing_accuracy(input_pressed_time)

    if event.is_action_released("lift"):
        check_release_timing()
```

#### 3. State Machine
**Game States:**
- `READY` - Waiting for first input
- `LIFTING` - Player holding, barbell rising
- `EVALUATING` - Checking if release timing was correct
- `SUCCESS` - Successful rep, brief pause before next
- `FAILED` - Failed rep, game over

---

## Godot-Specific Notes

### Useful Nodes
- `Node2D` - Main game node
- `Timer` - Beat timing
- `AudioStreamPlayer` - All sounds
- `Sprite2D` - Character and barbell
- `AnimationPlayer` - Lift animation
- `Label` - Score and UI text
- `ColorRect` - Timing indicator

### Helpful Addons (Optional)
- **RhythmNotifier** - Advanced beat synchronization (may be overkill for jam)
- Consider vanilla Godot first, add complexity only if needed

### Key Godot Concepts
- `delta` time for frame-independent timing
- Signals for beat events
- `Input.is_action_just_pressed()` for input detection
- `AudioServer.get_output_latency()` for latency compensation (advanced)

---

## Asset Resources

### 2D Art (Free/CC0)
- **Kenney.nl** - 30,000+ CC0 assets, clean style: https://kenney.nl/assets
- **OpenGameArt.org** - CC0 filter: https://opengameart.org/content/cc0-resources
- **itch.io CC0 sprites** - https://itch.io/game-assets/free/tag-cc0/tag-pixel-art
- **Pixel Art generators** - Can create simple character sprites if needed

### Audio (Free)
- **Freesound.org** - Search "gym weights" "metal clang" "metronome"
  - https://freesound.org/ (CC-licensed, attribution may be required)
- **Pixabay Audio** - Royalty-free, no attribution: https://pixabay.com/sound-effects/
- **Zapsplat** - Free tier available: https://www.zapsplat.com/
- **ElevenLabs SFX Generator** - AI-generated sounds (experimental)

### Music
- **Incompetech.com** - Royalty-free music by Kevin MacLeod
- **Pixabay Music** - No attribution required
- **Simple drum loops** - Search for "80 BPM drum loop free"

---

## Development Roadmap

### Day 1 (Friday evening)
- [ ] Set up Godot project
- [ ] Implement basic beat timer system
- [ ] Create input detection with timing windows
- [ ] Get SOMETHING on screen (even just a rectangle)

### Day 2 (Saturday)
- [ ] Implement full game loop (ready → lift → evaluate → next)
- [ ] Add scoring system
- [ ] Source/create basic audio (metronome + 2 SFX minimum)
- [ ] Create or source minimal art assets

### Day 3 (Sunday)
- [ ] Implement BPM progression
- [ ] Add visual timing indicator
- [ ] Polish animations and feedback
- [ ] High score system

### Day 4 (Monday/Tuesday morning)
- [ ] Final polish and juice (screen shake, particles IF time)
- [ ] Playtest and balance
- [ ] Build and upload to itch.io
- [ ] Write game description

---

## Success Criteria

### Minimum Viable Product (MVP)
- [ ] Beat plays at consistent tempo
- [ ] Player can press/hold/release with timing feedback
- [ ] Score increases on successful lifts
- [ ] Game ends on failed lift
- [ ] Basic visual representation of character + barbell
- [ ] At least 2 sound effects (success + fail)

### Stretch Goals (if time permits)
- [ ] Animated barbell lift
- [ ] Particle effects on successful lift
- [ ] Screen shake/camera effects
- [ ] Multiple difficulty modes
- [ ] Background music that syncs with beats
- [ ] Visual feedback for timing quality (PERFECT/GOOD/OK text)
- [ ] Persistent high score

---

## Theme Integration

**"Lift" is interpreted as:**
1. **Literal** - Weightlifting/gym setting
2. **Mechanical** - The rising motion of the barbell
3. **Progression** - Lifting yourself to higher scores/speeds

---

## Technical Considerations

### Rhythm Game Challenges
1. **Audio latency** - Can vary by platform (test on target system)
2. **Frame rate independence** - Use `delta` time, not frame counts
3. **Input buffering** - May need to account for early inputs
4. **Visual feedback** - Must be clear and immediate

### Godot 4 Specifics
- Ensure you're following Godot 4 syntax (not Godot 3)
- Use `_input()` for input detection, not `_process()` checks
- Leverage signals for beat events (decoupled architecture)
- Test audio sync early and often

---

## References & Inspiration

### Similar Games
- **Rhythm Heaven** - Gold standard for simple rhythm mechanics
- **Crypt of the NecroDancer** - Beat-based gameplay
- **Hi-Fi Rush** - Modern rhythm action
- **WarioWare** - Single-screen, focused microgames

### Godot Resources
- Official Godot Docs - Audio Sync: https://docs.godotengine.org/en/stable/tutorials/audio/sync_with_audio.html
- Godot Forum - Rhythm game discussions
- Medium Tutorial Series by Sergej Moor (Godot 4 rhythm game)

---

## Notes & Reminders

- **Keep it simple!** A polished single mechanic beats a messy multi-mechanic game
- **Test early, test often** - Rhythm feel is everything
- **Audio is crucial** - Even placeholder sounds are better than silence
- **Playtest with others** - What feels right to you may not feel right to players
- **Don't over-scope** - Get the core loop working first, everything else is bonus

---

**Good luck! Remember: A complete, simple game is better than an incomplete ambitious one!**
