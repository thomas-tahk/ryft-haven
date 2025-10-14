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

## DESIGN PIVOT - CURRENT IMPLEMENTATION

**The design has been simplified from the original concept below.** Here's what changed:

### Original Plan (Not Implemented)
- Press/hold/release mechanic
- Endless mode with BPM progression
- Live score and combo display
- Game over on first miss

### Current Implementation (What's Actually Built)
- **Single tap mechanic** - Just press SPACE on beat (no hold/release)
- **8-beat rhythm pattern** - tap-tap-rest-tap-rest-rest-tap-rest (loops 4 times)
- **~32 second duration** - Short, focused session
- **Hidden scoring** - No live score, graded at end with flexing arm symbols (💪 0-5)
- **Two-pose animation** - Character swaps between down/up poses
- **Fixed BPM** - 100 BPM, no progression
- **Widened timing windows** - More forgiving (OK: 0.20s, GOOD: 0.12s, PERFECT: 0.05s)
- **Web-export optimized** - Delta-based timing (not audio sync)

**Why?** Simpler = better for game jam. Rhythm feel matters more than complexity.

See PROJECT_SUMMARY.md for full development history.

---

## Core Mechanic (CURRENT)

### Single-Tap Rhythm System
- **Rhythm pattern:** 8-beat loop (tap-tap-rest-tap-rest-rest-tap-rest) repeats 4 times
- **Tap on "tap beats":** Player presses SPACE only on specific beats (16 total across ~32 seconds)
- **Character animates:** Swaps from "down" pose to "up" pose briefly
- **Timing evaluated:** PERFECT/GOOD/OK/MISS based on timing precision
- **Continue until time runs out:** Game ends after ~32 seconds, shows results

### Timing Windows (WIDENED - from most to least precise)
```
PERFECT: ±0.05 seconds (100 points)
GOOD:    ±0.12 seconds (85 points)
OK:      ±0.20 seconds (65 points)
MISS:    Outside window (0 points)
```

---

## Progression & Difficulty (CURRENT)

### Single-Set Structure
1. **Fixed BPM:** 100 (moderate tempo)
2. **8-beat pattern:** tap-tap-rest-tap-rest-rest-tap-rest (loops 4 times)
3. **Duration:** ~32 seconds (4 pattern loops)
4. **Total taps:** 16 tap opportunities
5. **No progression:** Same difficulty throughout
6. **Set completes** after time runs out - all taps are evaluated

### Grading System - Flexing Arms 💪 (End of Set)
- **5 Arms (95%+):** PERFECT FORM
- **4 Arms (85-94%):** GREAT FORM
- **3 Arms (70-84%):** GOOD FORM
- **2 Arms (50-69%):** NEEDS WORK
- **1 Arm (30-49%):** SLOPPY FORM
- **0 Arms (<30%):** SORRY SHAPE

**Displayed stats:**
- Form rating text (e.g., "PERFECT FORM")
- Flexing arm symbols (0-5 💪)
- Percentage score
- Perfect / Good / OK / Miss breakdown
- Option to retry immediately

---

## Visual Design

### Art Style
- **Aesthetic:** Bold, flat colors with thick outlines (arcade cabinet style)
- **Simplicity:** Geometric shapes acceptable - prioritize readability
- **Animation:** Minimal but satisfying - focus on the lift motion and timing indicator

### Screen Layout (CURRENT)
```
┌─────────────────────────────────┐
│  (No beat counter)              │
├─────────────────────────────────┤
│                                 │
│      [Character Sprite]         │ ← Swaps down/up on tap
│        (2-pose animation)       │
│                                 │
│                                 │
│    [Timing Indicator Bar]       │ ← Yellow marker slides
│                                 │
│    PRESS SPACE TO START         │ ← Instruction text
└─────────────────────────────────┘

### Results Screen (CURRENT)
```
┌─────────────────────────────────┐
│     WORKOUT SUMMARY             │
│                                 │
│      PERFECT FORM               │
│                                 │
│    💪 💪 💪 💪 💪               │
│                                 │
│         98%                     │
│                                 │
│  Perfect: 15 | Good: 1          │
│  OK: 0 | Miss: 0                │
│                                 │
│  PRESS SPACE TO TRY AGAIN       │
└─────────────────────────────────┘
```

### Required Assets (CURRENT)
1. **Character sprites (2):**
   - Down pose (bent forward, ready to lift)
   - Up pose (standing, barbell overhead)
   - See SPRITE_GUIDE.md for replacement instructions
2. **Audio (3 minimum):**
   - Metronome tick (plays every beat)
   - Success sound (satisfying clang)
   - Fail sound (dull thud or buzz)
3. **Background** - Solid color is fine
4. **Timing indicator** - Sliding bar (already implemented)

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

#### 2. Input Detection (CURRENT)
```gdscript
func _input(event):
    if event.is_action_pressed("lift"):
        handle_tap()  # Single tap only

func handle_tap():
    # Evaluate timing against expected beat
    var timing_error = get_timing_error()
    # Award points based on accuracy
    # Animate character
    # Move to next beat
```

#### 3. State Machine (CURRENT)
**Game States:**
- `READY` - Waiting for player to press SPACE to start
- `PLAYING` - Active gameplay, accepting taps
- `SET_COMPLETE` - Shows grade and stats, awaiting retry

**Much simpler than original 5-state design.**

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

## Development Roadmap (UPDATED)

### Completed (Day 1)
- [x] Set up Godot project
- [x] Implement delta-based beat timer
- [x] Create tap input detection with timing windows
- [x] Full game loop (ready → playing → set complete)
- [x] Set-based grading system
- [x] Visual timing indicator (sliding marker)
- [x] Placeholder character animation (2 poses)

### Completed (Day 1 continued)
- [x] Implement 8-beat rhythm pattern
- [x] Widen timing windows for better feel
- [x] Rebalance scoring to reward hitting beats
- [x] Replace letter grades with flexing arm symbols
- [x] Create full-screen results layout
- [x] Remove beat counter from UI

### Critical Next Steps (Remaining time: ~3-5 hours)
- [ ] **Add audio files** (CRITICAL - makes pattern audible)
  - Metronome tick
  - Success sound
  - Fail sound
- [ ] **Add visual tap cue** (color/glow on tap beats)
- [ ] **Find/create character sprites**
  - Down pose
  - Up pose
  - See SPRITE_GUIDE.md
- [ ] **Playtest with audio/visuals**
  - Ensure pattern is clear
  - Tune timing if needed
- [ ] **Test web export** (if time)

### Final (Day 4)
- [ ] Final playtesting and balance
- [ ] Build for web + desktop
- [ ] Upload to itch.io
- [ ] Write game description and credits

---

## Success Criteria

### Minimum Viable Product (MVP)
- [x] Beat plays at consistent tempo (delta-based, 100 BPM)
- [x] Player can tap with timing feedback
- [x] 8-beat rhythm pattern implementation
- [x] Set-based grading with flexing arm symbols (0-5 💪)
- [x] Set completes after ~32 seconds
- [x] Basic visual representation (placeholder rectangles)
- [x] Visual feedback for timing quality (PERFECT/GOOD/OK text)
- [x] Full-screen results with form ratings
- [x] Widened timing windows and rebalanced scoring
- [ ] **CRITICAL:** Audio files (metronome makes pattern audible)
- [ ] **CRITICAL:** Visual cue for tap vs rest beats
- [ ] **NEEDED:** Character sprites (down/up poses)

### Stretch Goals (if time permits)
- [ ] Additional varied beat patterns
- [ ] Multiple NPC characters (Rhythm Heaven style)
- [ ] Particle effects on successful tap
- [ ] Screen shake/camera effects
- [ ] Background music track
- [ ] Web export testing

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

---

## Additional Documentation

- **PROJECT_SUMMARY.md** - Full development history and current state
- **SPRITE_GUIDE.md** - How to replace placeholder sprites with real assets
- **main.gd** - Core game logic (~244 lines, well-commented)
- **main.tscn** - Main game scene

**Current Status:** Core gameplay complete with 8-beat pattern and flexing arm grading. **CRITICAL MISSING:** Audio files and visual tap cues (pattern is invisible without them). Also needs character sprites for visual polish.

**Last Updated:** After timing/scoring/grading refinements (third iteration)
