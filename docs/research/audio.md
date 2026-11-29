# Wheel: audio research and synthesis recipes

Research for the procedural audio of *Wheel*: Tibetan ritual music, how to synthesize each sound with code, a sound palette per realm, the music state machine, safety and accessibility, and cultural sensitivity. A working proof of concept is in `audio_poc/`. It is numpy only, renders six example WAVs, and comes with a spectrogram checker.

**Confidence tags** used throughout:

- **[measured]**: a number taken from a published measurement or figure. I looked at the figure itself where one exists.
- **[published]**: stated in a scholarly or museum source, but not a measurement.
- **[POC]**: verified in our own renders (spectrogram and peak analysis in `audio_poc/out/`).
- **[estimate]**: my engineering estimate. No measured data was found, so tune it by ear against a reference recording (see section 10) before shipping.

---

## 0. Most important findings

1. **Struck bowls are inharmonic, rubbed bowls are harmonic.** Struck, the (n,0) modes sit at about **1 : 2.85 : 5.37 : 8.53 : 11.8** [measured, Terwagne & Bush 2011 fig. 3a]. Rubbed, the (2,0) mode "locks in" and adds exact integer harmonics. Every mode is split into two peaks a few Hz apart, and the beating between them is the bowl's "wah" [measured]. The bowl is not an old Tibetan ritual instrument (section 1.9).
2. **Gyuto low chant has a fundamental of about 55 to 70 Hz.** It uses very narrow formants parked on **harmonic 5 and harmonic 10**, with harmonic 9 also reported. The 5th harmonic sounds a major third two octaves up, and the 10th sounds a major third three octaves up. A fixed resonance sits near **2.2 to 2.5 kHz** [measured: Cosi & Tisato fig. 14; Milstein & Shipp 1994]. Additive synthesis with a formant cascade reproduces this directly: our render has h5 at 0 dB and h10 at -3 dB, against -14 dB for h9 and -23 dB for h11 [POC].
3. **The dungchen plays harmonics 1, 2 and 3 of roughly 58 Hz.** A 1.7 m horn sounds B♭1, B♭2 and F3 [published, Grinnell]. Horns are played **in pairs at slightly different pitches** [published], so the slow beating between them is part of the sound.
4. **The Hell cut is easy to do inside 100 ms.** Our POC fades out over 25 ms with a raised cosine, measured as about 40 dB of drop within one 10 ms analysis frame [POC]. The real risk is engine buffer latency, not the fade (section 4.1).
5. **For the bardo chord, use roughness rather than "scary" intervals.** Plomp and Levelt roughness peaks when two partials are about a quarter of a critical band apart. In practice that means a minor second around 200 to 500 Hz (beats of 12 to 30 Hz) plus a tritone for an absent tonal centre. Every attack should be slow, 300 ms or longer (section 3.7).
6. **Treat the kangling (thighbone trumpet) and chöd damaru as off limits for horror effects.** They are liturgically specific to chöd. Use a generic synthetic horn instead (section 6).

---

## 1. Tibetan ritual music: the instruments

Tibetan monastic music (*mchod rol*, "offering music") is played as an offering and an invitation to deities. It alternates with chant. In practice the ensemble consists of **pairs**:

- two long horns (dungchen)
- two shawms (gyaling)
- conches (dungkar)
- one or two pairs of cymbals (rolmo or silnyen)
- one or more large drums (nga)
- the officiant's hand bell (drilbu) and hand drum (damaru)

The cymbals and drum lead and set the rhythmic direction; the other instruments usually reinforce them [published, Aro Encyclopaedia; Helffer 1994]. Ellingson and Helffer both describe a broad split between music for **peaceful** deities and music for **wrathful** ones. The split affects which cymbal is used and how dense and fast the playing is.

| Instrument | Tibetan (Wylie) | Pitch / range | Role | Confidence |
|---|---|---|---|---|
| Long horn | dung chen / rag dung | B♭1 ≈ 58 Hz, B♭2 ≈ 117 Hz, F3 ≈ 175 Hz for a 1.7 m horn (harmonics 1-2-3); 2 or 3 notes total | Opening and closing calls, roof calls morning and evening, sustained pedal under the ensemble, in pairs | measured pitches [published] |
| Shawm | rgya gling | Melodic, about 1.5 octaves; lowest note probably 300 to 400 Hz | Melody for peaceful deities, invitations, processions; always in pairs; circular breathing | holes and pairs [published]; range [estimate] |
| Thighbone trumpet | rkang gling | One rough note of about 400 to 700 Hz with bends | Chöd practice: summoning spirits to be fed; also in some wrathful rites | role [published]; pitch [estimate] |
| Conch | dung dkar | One note of about 250 to 450 Hz with a scoop up at onset | Call to assembly, opening of rites; one of the eight auspicious symbols | [published] role; pitch [estimate] |
| Large cymbals | rol mo | Broadband; boss "hum" 180 to 420 Hz | Rhythmic leader; wrathful-deity music (heavy, big boss) | [published] association; spectrum [POC/estimate] |
| Thin cymbals | sil snyan | Brighter; small boss | Peaceful-deity music | [published] association |
| Small cymbals | ting shag (tingsha) | Two pure-ish partials of about 2.5 to 4 kHz that beat | Offerings, including the water and food offering to hungry ghosts | [estimate] |
| Large drum | rnga | Fundamental about 50 to 100 Hz | Struck with a curved stick; with cymbals, carries the structure | [estimate] |
| Hand drum | ḍa ma ru | Small (bone or wood): 250 to 500 Hz; large chöd drum: 150 to 250 Hz | Tantric ritual; the large type in chöd | [estimate] |
| Hand bell | dril bu | Strike tone probably 1 to 2.5 kHz, long ring | Held with the vajra (*rdo rje*): wisdom paired with method; rung at set points in a liturgy | role [published]; pitch [estimate] |
| "Singing bowl" | (none traditional) | f(2,0) of 187 to 428 Hz for bowls 12 to 18 cm across | Not a documented ritual instrument (see 1.9) | [measured] |

### 1.1 Dungchen (long horn)

- **Structure.** Three or four telescoping copper or brass sections, 1.5 m to over 6 m long. The Wikipedia article quotes up to 20 ft.
- **Notes.** It plays only two or three notes, which are harmonics 1, 2 and 3 of the tube. A 67.5 in (1.71 m) horn gives about **B♭1, B♭2 and F3** [published, Grinnell College musical instrument collection]. Longer horns go lower.
- **Expression.** Tonal variety comes from wavering the pitch, swelling the volume, and how a note is attacked and released [published, Met Museum].
- **Pairs.** Horns come in pairs played at slightly different pitches. Tradition likens this to a bull elephant calling and the slightly higher answering cow [published, Asian Art Museum].
- **Sound.** Allione describes it as "a long, deep, whirring, haunting wail" [published, via Wikipedia].

### 1.2 Gyaling (shawm, oboe)

- **Construction.** A conical hardwood body with a copper or brass bell. It has seven finger holes and one thumb hole [published, Horniman; Wikipedia].
- **Reed.** A double reed of marsh grass sits on a metal staple. The reed is taken fully into the mouth, the lips rest on a flat disc, and the player circular-breathes so the sound never stops [published].
- **Pairs and style.** Always played in pairs [published, Geidai Koizumi collection]. The style is full of quick neighbour-note ornaments, rather like bagpipe gracing [published, Wikipedia].
- **Ritual use.** Associated with peaceful deities and with inviting deities. It alternates with the dungchen in the roof calls [published, Met].

### 1.3 Kangling (thighbone trumpet)

- **Material.** A human femur or tibia; modern versions are metal or yak bone.
- **Ritual use.** Played in **chöd** (*gcod*, "cutting"), together with the large chöd damaru and the bell, traditionally outdoors and in charnel grounds. The player sounds it as a gesture of fearlessness, to summon hungry spirits and demons so that their hunger may be satisfied with an offering of the practitioner's own (visualised) body [published, Wikipedia; Smithsonian Freer|Sackler chöd set]. See the sensitivity notes in section 6.

### 1.4 Dungkar (conch)

- **Material.** A white conch, often with a metal wing and mouthpiece.
- **Ritual use.** Calls the assembly and opens rites. It is one of the eight auspicious symbols, and a right-turning conch is especially prized.
- **Sound.** One note, breathy, with a lip-driven scoop up to pitch [estimate].

### 1.5 Rolmo and silnyen (cymbals), tingsha

- **Rolmo.** Heavy cymbals with a broad central boss. Rolmo playing uses many "feathering" and "cork-screwing" techniques (rubbing, rotating and damping the plates), which take years to master [published, Aro Encyclopaedia].
- **Silnyen.** Thinner, with a small boss.
- **Which is held how.** Sources conflict on which cymbal is held horizontally and which vertically. The Wikipedia stub says rolmo is "struck vertically, in contrast to silnyen", while other sources state the opposite. Do not depend on this for the visuals without checking photographs.
- **Peaceful and wrathful.** Ellingson associates silnyen with peaceful deities and rolmo with wrathful ones [published, Ellingson 1979].
- **Stroke anatomy.** Descriptions that ultimately go back to Ellingson describe a cymbal "beat" in three parts: an initial stroke, an accelerating pulse, and a concluding hum. The counts of strokes in a piece form symbolic numerical structures [published, secondhand; Ellingson, "The Mathematics of Tibetan Rol Mo", *Ethnomusicology* 23(2), 1979].
- **The accelerating roll.** The signature gesture is the "bouncing ball" accelerando: strokes that get closer together and quieter. Any recording makes it audible, and our POC models it (section 2.5).
- **Tingsha.** Two small thick cymbals joined by a cord, struck edge to edge. Often described as used in offerings to hungry ghosts (*pretas*) [published, popular sources; confirm with an advisor]. This is a good fit for the hungry-ghost realm.

### 1.6 Nga (large drum)

- **Structure.** A two-headed frame drum, often 50 to 90 cm across. It is mounted on a long handle or hung in a frame and struck with a curved (S-shaped) stick.
- **Role.** With the cymbals it marks sections, and it plays the accelerating rolls in unison with them [published, Helffer; CREM recordings list rnga with cymbals throughout].

### 1.7 Damaru (hand drum)

- **Structure.** An hourglass drum with two heads, struck by knotted cords or pellets as the wrist twists. It is the small tantric damaru, traditionally of wood or, rarely, two skull caps.
- **Chöd.** The large wooden **chöd damaru**, about 20 to 30 cm, belongs specifically to chöd.

### 1.8 Drilbu (bell)

- **Structure.** A hand bell with a half-vajra handle, always paired with the vajra held in the other hand.
- **Symbolism.** The bell stands for wisdom (emptiness) and the vajra for method (compassion).
- **Use.** The bell is rung at prescribed points in a liturgy, often in a quick tremolo while the vajra traces gestures. Running a stick around the rim to make it "sing" is mostly a modern practice.

### 1.9 The "singing bowl": how traditional is it?

The scholarly position is that **making and playing bowls to "sing" is a modern development**, and the association with Tibetan ritual was constructed for Western markets from about the 1970s.

- Ritual texts and the ritual music literature do not mention singing bowls.
- Many bowls sold as "Tibetan" were made in Nepal or northern India.
- The ancient Bön or "5th-century BC fire cult" origin story has no evidence behind it.

Sources: [published, Wikipedia "Standing bell"; Savage Minds 2015 on cultural commodification; Tricycle; Frank Perry's survey of ritual music books]. Physics papers still repeat the myth: Terwagne & Bush's introduction states it uncritically.

**Recommendation.** Using a bowl *sound* is fine; it is a lovely modal resonator. Do not present it in-game as an ancient Tibetan ritual object. In the god realm, its "spa-music" connotation can even be a deliberate irony about bliss as a trap.

### 1.10 Chant: Gyuto and Gyume low voice ("one-voice chord")

**Background.**

- The Gelug tantric colleges **Gyume** (Lower, founded 1433) and **Gyuto** (Upper, founded 1474) maintain a chant style with an extremely low fundamental. In it, a single voice produces an audible overtone, which Huston Smith called "one-voice chording". Local names include the deep "dzo-ke" (*mdzo skad*, "voice of the dzo", the yak-cattle hybrid).
- Smith recorded Gyuto monks in 1967 and took the tape to MIT, where acoustic analysis confirmed the phenomenon. The analysis was published as Smith, Stevens & Tomlinson, "On an unusual mode of chanting by certain Tibetan lamas", *JASA* 41:1262 to 1264 (1967). I could not access the original text.

**Numbers.**

| Quantity | Value | Source |
|---|---|---|
| Fundamental | A1 ≈ **56 Hz** in a Gyuto "yang"-style recording; low chanters generally sit around 55 to 75 Hz, at double-bass pitch | [measured] Cosi & Tisato fig. 14; [published] secondary |
| Reinforced partials | Harmonic **5** (and 10) on the vowel /o/. The opening of the recording shows the strongest band at about 550 to 570 Hz (= h10 of 56 Hz), plus h5 at about 280 Hz | [measured] Cosi & Tisato fig. 14, read off the spectrogram |
| Formant locking | Low chanters: F1 and F2 locked to harmonics **5 and 9**. High chanters: harmonics 2 and 4 | [measured] Milstein & Shipp, ASA 1994, 5 monks |
| Fixed upper resonance | About **2200 Hz** (caption); the band in the solo opening reads about 2400 to 2500 Hz | [measured] Cosi & Tisato fig. 14 |
| During text articulation | All harmonics up to about the 30th emerge periodically as the vowels change | [measured] same figure |
| Mechanism | Vocal folds as relaxed as possible, *no* supraglottal (false-fold) vibration, unlike Tuvan kargyraa. Closest Tuvan analogue: borbangnadyr with a low fundamental. The overtone comes only from a very **narrow-bandwidth formant** tuned on a harmonic (LPC resynthesis reproduces it) | [published] Cosi & Tisato |
| Symbolism | The 5th harmonic (major 3rd) and 12th harmonic (5th) are linked to the elements fire and water (per Tran Quang Hai, cited by Cosi) | [published, secondhand] |

**Intervals of the useful harmonics** (relative to f0):

| Harmonic | Interval above f0 | Frequency for f0 = 63 Hz |
|---|---|---|
| 5 | 2 octaves + major 3rd | 315 Hz |
| 6 | 2 octaves + 5th | 378 Hz |
| 8 | 3 octaves | 504 Hz |
| 9 | 3 octaves + major 2nd | 567 Hz |
| 10 | 3 octaves + major 3rd | 630 Hz |
| 12 | 3 octaves + 5th | 756 Hz |

### 1.11 Notation and rhythm

- **Yang-yig** (*dbyangs yig*) are neumatic chant notations. Curved lines guide the voice through the pitch contour, the loudness and the vowel modulation of each syllable, and side annotations cue the instruments. They are **suggestive, not prescriptive**: they assume an oral teacher [published, Aro; Kaufmann 1975 transcribes a Kagyu/Sakya songbook; Ellingson's dissertation analyses the system].
- **Three chant categories.** Ellingson distinguishes recitation (*'don*), "tune" or melodic chant, and the elaborate *dbyangs* [published, Ellingson 1979 "Don rta dbyangs gsum"; title from memory, verify].
- **Rhythm.** Chant is metrically flexible. The cymbals and drum articulate sections with set stroke patterns, and the most recognisable is the accelerating roll. Whole instrumental interludes often accelerate and swell, then the chant resumes slowly.
- **Ritual timing in game terms.** Long, slow chant (minutes) is punctuated by short, loud instrumental interludes (10 to 60 s) that open with conch and horns, accelerate with cymbals and drum, and close with a held horn note.

---

## 2. Synthesis recipes per instrument

Conventions:

- 44.1 kHz, mono sources, spatialised in the engine.
- T60 = time to decay 60 dB, so the amplitude rate is `k = ln(1000)/T60`.
- "Resonance" means the two-pole formant magnitude `H(f) = Fc² / sqrt((Fc² − f²)² + (B·f)²)`, normalised to 1 at DC, as in a Klatt cascade synthesiser.
- All of these are implemented or directly derivable from `audio_poc/synth.py`.

### 2.1 Singing bowl (struck) [measured ratios, POC verified]

**Measured data.** Four antique bowls with radius 5.9 to 8.9 cm and wall thickness 3.1 to 3.8 mm had f(2,0) of **187 to 428 Hz**. Frequency scales as `f ∝ n²·a/R²`, where a is wall thickness and R is radius, so a thicker wall raises the pitch and a wider bowl lowers it [measured, Terwagne & Bush table 1, fig. 4]. Peaks for bowl "Tibet 4" when struck with a wood mallet, read from fig. 3a:

| Mode (n,0) | (2,0) | (3,0) | (4,0) | (5,0) | (6,0) |
|---|---|---|---|---|---|
| Frequency (Hz) | ~428 | ~1220 | ~2300 | ~3650 | ~5050 |
| Ratio to (2,0) | 1 | **2.85** | **5.37** | **8.53** | **11.8** |
| Relative amplitude, wood mallet | 0.04 | 0.13 | 0.075 | 0.03 | 0.073 |

The thin-ring formula `f_n ∝ (n²−1)/sqrt(1+1/n²)` predicts 1 : 2.83 : 5.42 : 8.77 : 12.9, which is a good starting point for any size of bowl. A **wood mallet makes (3,0) the loudest mode**, while a soft or leather mallet favours (2,0).

**Mode splitting.** Bowl asymmetry splits every mode into two peaks a few Hz apart. In the fig. 3b inset they are about 3 Hz apart at 428 Hz, which produces a slow beat [measured].

**Recipe:**

```
for each mode i with ratio r_i, amplitude a_i, T60_i, split s_i:
    two sines at f0·r_i ± s_i/2, each amplitude a_i/2, random phase,
    decaying as exp(−ln(1000)/T60·t)   (second partner ~10% faster)
soft mallet:  a = 1, .55, .28, .12, .07
              T60 = 14, 7, 3.5, 2, 1.2 s
              split = 2.6, 4, 5, 6, 7 Hz
wood mallet:  a = .3, 1, .6, .25, .5 ; tick 1 ms
mallet tick:  4 ms Hann-windowed noise band-passed f0..6·f0, at −16 dB
```

- **T60 values** are [estimate]: real bowls ring 20 to 60 s. Shorten them for game use.
- **Rubbed bowl:** a harmonic series of f(2,0), with h2 at about −15 dB and h3 at −25 dB, plus the split beat. It is driven by slowly varying noise-modulated amplitude (stick-slip) and fades in over 2 to 4 s [measured: the lock-in harmonics in fig. 3b].
- **Water in the bowl** lowers the pitch: `(f0/fH)² ≈ 1 + (α/5)(ρ_l R/ρ_s a)(H/H0)⁴`. Wobbling the water gives a slow pitch wobble, which suits a hungry-ghost water bowl.

The POC render `bowl.wav` is f0 = 220 Hz. Its spectrogram shows peaks at 219/221, 625/629, 1179/1184 and 1873/1879 Hz, i.e. the 2.85 / 5.37 / 8.53 ratios with the splits [POC].

### 2.2 Drilbu (hand bell) [estimate, POC preset]

- **Recipe.** The same modal-pair recipe with f0 ≈ 1250 Hz (somewhere in 1 to 2.5 kHz depending on the bell).
- **Ratios.** Start from the bowl ratios. Bells are taller, so the ratios may be compressed. Randomise ±2% per instance.
- **Decay and splits.** T60 = 6, 3, 1.6, 0.9, 0.5 s. Splits of 3 to 11 Hz give the shimmer.
- **Ritual tremolo.** Strikes at 8 to 12 per second for 0.5 to 2 s, alternating strike positions so the amplitudes vary ±3 dB.
- **Status.** No measured drilbu modal data was found. Verify against a CC0 recording before shipping (section 10, Noted451 "Small Tibetan Bell").

### 2.3 Dungchen (long horn) [published pitches, POC verified]

**Additive recipe (the POC):**

- **Pitch.** f0 = 58.27 Hz (B♭1). Overblowing moves to 2·f0 and 3·f0 with a 20 to 40 ms glide.
- **The pair.** A second voice at +0.5 to 1.5 Hz with gain 0.85, which gives a slow beat.
- **Harmonics.** Amplitude `k^(−p)·bell(k·f0)/(1+(k·f0/4000)⁴)`, where **p = 1.8 − 1.1·env**, so the horn gets brassier as it swells (p 1.8 soft to 0.7 full).
- **Bell formant.** `0.3 + 2·Res(f, 500 Hz, B = 450 Hz)`.
- **Wavering.** Pitch wander ±0.3% at about 1.5 Hz; loudness wander ±6% at about 3 Hz.
- **Breath.** Noise band-passed 400 to 2500 Hz at about −38 dB, following the envelope.
- **Envelope.** Raised-cosine attack 0.8 to 1.5 s, sustain 3 to 20 s, release about 1 s.
- **Result.** Harmonic levels in `dungchen.wav`: h1 0, h2 −8, h3 −11, h4 −13, h6 −16, h8 −19, h10 −23 dB [POC].

**Waveguide alternative**, for real-time and interactive growl (Cook 2002, *Real Sound Synthesis*, brass model):

1. A delay line of length `SR/f0` samples (conical horn approximated as a cylinder).
2. A one-pole low-pass in the loop (cut-off about 2 to 3 kHz), with reflection −0.95.
3. The lip valve is a two-pole resonator tuned to f0·(1 or 2 or 3) with Q of about 5 to 10.
4. The valve output is `(mouth pressure − bore pressure)` passed through the resonator and then squared and clipped (`x²`, `clamp 0..1`) as the lip opening.
5. Selecting the lip resonance selects the "partial", which is how real overblowing works.
6. Add a 2 to 8 Hz random modulation of the lip frequency to get the rough "whirring wail".

**Low-end safety.** At 58 Hz the fundamental is fine. Keep anything below 30 Hz filtered for small speakers and for comfort (section 5).

### 2.4 Gyaling (shawm) [published construction, estimate pitch]

**Source-filter recipe (cheap, convincing):**

- **Source.** A band-limited pulse or sawtooth at f0 with duty cycle 0.3 to 0.4. Conical double-reed spectra contain both odd and even harmonics with a slow roll-off.
- **Formants.** Res(1100 Hz, B = 300) × Res(2800 Hz, B = 500) × Res(4200 Hz, B = 700). They give the nasal "shawm" brightness. A gentle high-pass at 250 Hz takes body out.
- **Pitch set.** Tonic f0 ≈ 330 to 400 Hz [estimate]. Melodies are stepwise within a sixth around the tonic, with **neighbour-note grace ornaments** of 40 to 80 ms, a semitone or tone above the main note, on most note changes.
- **Pair.** Two voices at 3 to 8 cents apart in loose heterophony; ornaments are not synchronised, with 20 to 60 ms offsets.
- **Envelope.** Circular breathing means no breath gaps. Add slow loudness dips of −3 dB every 4 to 8 s, plus 1 to 2% reed-noise flutter (noise band-passed 2 to 6 kHz at −30 dB).
- **Waveguide option.** A reed-table model (Cook/Smith clarinet model) with the bore delay set to a *full* period `SR/f0`. A conical bore supports all harmonics, unlike a clarinet's half-period cylinder.

### 2.5 Rolmo and silnyen (cymbal pair) [POC verified]

**One stroke** = modal bank plus noise:

1. **Shimmer.** 120 modes, log-uniform 250 Hz to 12 kHz. `T60(f) = 3.2 s·(1000/f)^0.6` (high modes die faster). `amp(f) ∝ (1000/f)^0.3 × U(0.3..1)`.
2. **Boss hum.** 6 modes at 180 to 420 Hz with T60 of about 4 s and amplitude about 1.4. This is the long hum that rolmo players draw out by holding the plates close.
3. **Clash.** Noise band-passed 1.5 to 11 kHz (3rd order). Attack 2 ms, decay τ = 120 ms.

Mix (1) + (2) and (3) at about 0.75 : 0.6 after normalising each.

**Silnyen and tingsha.** `size = 0.6–0.7` divides all frequencies, shortens T60 by 30%, and halves the boss hum. For tingsha, replace the bank with 2 or 3 strong partials around 2.5 to 3.5 kHz, 10 to 20 Hz apart (beating), T60 6 to 10 s [estimate].

**Damping techniques.** These are "feathering": multiply the stroke's tail by a fast low-pass sweep (8 kHz to 800 Hz over 150 ms) and a 15 to 25 Hz amplitude "buzz" from loosely touching plates.

**Accelerating roll (the signature).**

- Gaps shrink geometrically: `gap_{i+1} = 0.8·gap_i`, starting at 0.42 s and stopping below about 30 ms (about 15 strokes).
- Loudness `×0.88` per stroke.
- Measured onsets in `rolmo.wav`: gaps of 0.421, 0.335, 0.269, 0.217, 0.172, 0.140 s [POC].
- The **reverse (decelerating) form**, `×1.25`, works as a "gate opening" or "summons" motif.

### 2.6 Nga (large drum) [physics, estimate tuning]

**Membrane modes.** An ideal circular membrane has modes at ratios **1, 1.594, 2.136, 2.296, 2.653, 2.918, 3.156, 3.501** (Bessel zeros (0,1), (1,1), (2,1), (0,2), (3,1), (1,2), (4,1), (2,2)). Air loading on a real drum compresses the upper ones somewhat (Fletcher & Rossing).

**Recipe:**

- **Fundamental.** f0 = 60 to 85 Hz for a 60 to 80 cm drum.
- **Mode levels.** Amplitudes 1, 0.6, 0.45, 0.3, 0.25, 0.2… depending on strike position (centre strikes kill the (1,1)-type modes).
- **Decay.** T60 of 0.8 to 1.5 s for the fundamental, scaled by `(f0/f)^0.5` for the others.
- **Tension modulation.** Pitch falls about 4% over the first 80 ms (`f(t) = f·(1 + 0.04·e^(−t/0.03))`).
- **Two heads.** Duplicate the fundamental at +1.5% for a slow beat.
- **Stick.** A 3 ms noise burst band-passed 800 Hz to 3 kHz at −12 dB.
- **Rolls.** Same geometric accelerando as the cymbals, in unison with them.

### 2.7 Damaru [estimate]

**Small tantric damaru:**

- Each hit: membrane modes at f0 = 300 to 450 Hz (ratios as for the nga), T60 0.12 to 0.2 s, plus a 1 ms click.
- The two heads differ by about a whole tone.
- Hits alternate head A and head B at 6 to 12 Hz, with ±15% timing jitter and ±3 dB amplitude jitter.
- Each burst lasts 0.5 to 2 s.

**Chöd damaru:** f0 of about 150 to 250 Hz, slower (3 to 6 Hz). This is sensitive; see section 6.

### 2.8 Dungkar (conch) [estimate]

- **Pitch.** f0 = 280 to 420 Hz.
- **Harmonics.** Nearly a pure tone: h1 0 dB, h2 −10, h3 −18, h4 −26.
- **Breath.** Noise band-passed 1 to 4 kHz at −24 dB, mostly in the attack.
- **Pitch contour.** Starts −150 to −250 cents and rises to pitch over 200 to 400 ms. Hold 1.5 to 6 s with slight vibrato (5 Hz, ±10 cents). Falls −100 cents over the last 300 ms.
- **Space.** Add a large-hall reverb; it is a calling instrument and should sound distant.

### 2.9 Kangling, if you must [estimate]

- **Recipe.** A lip-buzz pulse train at 400 to 700 Hz with 3 to 5% period jitter. One formant at 1.2 kHz (B = 400) and one at 2.6 kHz (B = 600). Bends of ±200 cents. Raspy envelope with 10 to 20 Hz amplitude roughness.
- **Recommendation.** Do not ship it as a "kangling" (section 6). The same recipe with a lower pitch and no bone association works as a generic "horn of a hell guardian".

### 2.10 Overtone chant [measured targets, POC verified]

**Additive formant chant (the POC):**

- **Pitch.** f0 = 55 to 70 Hz (the POC uses 63 Hz). Jitter ±0.2% at about 5 Hz; shimmer ±5% at about 9 Hz.
- **Source.** Harmonics k = 1 to about 70 with amplitude 1/k (glottal source −12 dB/oct plus lip radiation +6 dB/oct gives −6 dB/oct).
- **Formant cascade**, evaluated per harmonic per sample so it tracks pitch drift:
  - F1 = **5·f0**, B = 60 Hz
  - F2 = **10·f0**, B = **20 Hz** (very narrow: this is the "whistle"); for the alternative tuning use 9·f0
  - F3 = 2300 Hz, B = 120 Hz (fixed ring)
  - F4 = 3300 Hz, B = 250 Hz
  - "nasal" = first-order high-pass at 400 Hz, which damps the lowest partials as nasalisation does
- **Choir.** 3 to 12 voices detuned ±0.3 to 0.5%, each with independent jitter.
- **Overtone melody.** Glide F2 between 8·f0, 9·f0, 10·f0 and 12·f0 over 150 to 300 ms. The vowel change /o/ → /a/ moves F2 from h10 to h12 (the POC does this at 3 s).
- **Measured result** in `chant.wav` (harmonic level re loudest): h1 −12, h4 −10, **h5 0**, h6 −12, h9 −14, **h10 −3**, h11 −23, h12 −32 dB [POC]. That matches the published "harmonics 5 and 10" (or 5 and 9) signature.

**Vowel formant table** for text-like articulation (male averages, Peterson & Barney 1952; F1/F2/F3 in Hz):

| Vowel | F1 | F2 | F3 |
|---|---|---|---|
| /i/ | 270 | 2290 | 3010 |
| /ɪ/ | 390 | 1990 | 2550 |
| /ɛ/ | 530 | 1840 | 2480 |
| /a/ | 730 | 1090 | 2440 |
| /ɔ/ | 570 | 840 | 2410 |
| /ʊ/ | 440 | 1020 | 2240 |
| /u/ | 300 | 870 | 2240 |

For the overtone effect, snap F1 and F2 to the nearest harmonic and make the bandwidths 20 to 60 Hz (normal speech is 50 to 150 Hz).

**Articulation.** Use vowel changes and amplitude dips at a syllable rate of 2 to 4 Hz. During "text" passages, the formant sweeps make all harmonics up to about the 30th flicker in turn [measured, Cosi fig. 14]. **Use vowels, not real mantra syllables** (section 6).

**Real-time option.** A pulse train (Rosenberg glottal pulse, open quotient 0.6) through a cascade of 4 biquad resonators at the same F and B values. With such narrow F2 bandwidths, run in 64-bit floats and recompute the coefficients when f0 changes so F2 stays on the harmonic.

### 2.11 Bat click (echolocation) [published biology, POC verified]

- **Real calls.** Common pipistrelles use frequency-modulated sweeps from about 80 down to 45 kHz over about 5 ms, repeated about 10 times a second while searching. On approach to a target they produce a "terminal buzz" of up to about 150 calls per second with 1 to 2 ms calls (Jones & Holderied 2007).
- **Audible version.** Transpose down about 3 octaves, as a time-expansion bat detector does: an **exponential sweep from 9 kHz to 3.5 kHz over 4 ms** with a Gaussian envelope (peak at 40%, σ = 22% of the duration).
- **Echoes.** Raycast at the moment of the call.
  - Delay = `2·d/343` s.
  - Gain ≈ `(1/d)² × reflectivity`, clamped.
  - Low-pass falling with distance and soft materials: `fc ≈ 9000/(1 + d/5)` Hz.
  - Pan from the hit position.
  - Two echoes (5 m and 9 m, i.e. 29 ms and 52 ms, gains 0.35 and 0.18, low-passed at 4.5 kHz) are what `bat_click.wav` demonstrates. Its first cycles run at about 11 kHz and its last cycles at about 3.7 kHz, a downward sweep as intended [POC].
- **Rates.** 8 to 12 Hz while searching; a buzz at 40 to 80 Hz with 1.5 ms clicks when close to prey or an obstacle.
- **Comfort.** Provide a pitch slider (section 5). Some players find 6 to 9 kHz clicks fatiguing.

### 2.12 Hell riff [POC verified]

- **Tuning.** 7-string low **B1 = 61.74 Hz**. Drop A at 55 Hz is the darker alternative.
- **Tempo.** 150 to 180 BPM. The POC uses 168 BPM (sixteenths of 89 ms).
- **Strings.** Karplus-Strong, vectorised one period at a time.
  - Palm-muted chug: loop gain 0.965, averaging filter b = 0.5, pick burst low-passed at 1.8 kHz, plus an extra exp(−t/60 ms) gate.
  - Open power chord: root + fifth (×1.4983) + octave, loop gain 0.996, b = 0.35, pick low-pass 5 kHz.
  - Tritone stab: root + ×1.4142 + octave.
- **Amp.** Pre-emphasis (high-pass at 90 Hz plus a mid bump around 1 kHz), then `tanh(18·x)`. Then a cabinet curve: band-pass 80 Hz to 5 kHz, +5 dB presence bump at 2.2 kHz (σ = 600 Hz), −3.7 dB scoop at 600 Hz.
- **Drums.**
  - Kick: a sine swept 120 → 45 Hz (τ = 30 ms) with body τ = 180 ms, plus a 2 to 8 kHz click, on every chug.
  - Snare: 190 Hz tone (τ = 50 ms) plus 1.5 to 9 kHz noise (τ = 120 ms), on beats 2 and 4.
- **Pattern** (16 steps per bar; m = muted root, P = power chord, T = tritone, . = rest):

  ```
  m m m . m m P . m m m . m m T .
  m m P . T . P . (2nd half of bar 2)
  ```

- **Spectrum.** The chugging produces sidebands every 11.2 Hz (the 16th-note rate) around the low B. That is the "chug" seen as spectral lines [POC].
- **Production.** For production stems, render separate **riff, drums, and a sub/bass** stem so the cut can also be partial: drop drums only for the "uneasy" state (section 4).

### 2.13 Supporting textures (procedural, short recipes)

All of these are standard procedural-audio techniques; see Farnell 2010.

- **Fire.**
  - Roar: brown noise low-passed at 400 Hz, slowly amplitude-modulated (0.3 to 1 Hz).
  - Hiss: pink noise band-passed 2 to 6 kHz at −20 dB.
  - Crackles: a Poisson process of 5 to 30 per second; each is a 0.5 to 3 ms decaying noise burst band-passed at a random 1 to 5 kHz with a random amplitude (power-law distribution).
- **Wind.**
  - White noise through a band-pass at 300 to 1200 Hz with Q of 2 to 8. The centre and Q are driven by slow random walks (0.1 to 0.5 Hz).
  - Add a whistle: a resonance with Q of about 30, randomly 600 to 1800 Hz, on gusts.
- **Drip.**
  - A decaying sine whose pitch **rises** from about 800 to 2000 Hz over 20 to 40 ms (a cavity bubble), plus a 1 ms click.
  - Intervals: random 0.7 to 3 s, Poisson.
  - Through a cave impulse response (section 10).
- **Hum.**
  - Mains: 50 or 60 Hz plus h2, h3 and h5 at −6, −12 and −20 dB.
  - Transformer buzz: a square-ish 100 or 120 Hz.
  - Fridge compressor: 30 to 60 s on/off cycles with 2 s ramps.
- **Drone.**
  - Two to four sines or saws a few cents apart through a slowly swept low-pass (200 to 800 Hz).
  - Or a single overtone-chant voice with no articulation.

---

## 3. Sound palette per realm

The design principle is that **each realm has one "home" timbre from the ritual ensemble, used against a "worldly" texture.** The player learns that the ritual timbre marks insight.

### 3.1 Hell (wrathful, heat and cold)

| Element | Recipe |
|---|---|
| **Riff stem** | Section 2.12. Low B, 168 BPM, tritone stabs. Kept in its own bus so it can be cut |
| **Drums stem** | Kick and snare as in the POC. Optionally add nga hits at 60 Hz on downbeats to hint at the ritual drum under the metal |
| **Bass and sub stem** | A B0 (30.87 Hz) sine is too low for most speakers. Use a B1 sine with saturation instead |
| **Ambience** | Fire roar and crackles in the hot hells. In the cold hells, wind and ice cracks: a broadband 1 ms click plus a falling chirp from 3 kHz to 300 Hz over 50 ms, the "pew" sound of ice sheets |
| **Hell guardian vocal** | Dungchen-style waveguide, pitched down to 40 to 45 Hz, with growl modulation |
| **The cut (central discovery)** | When the player first holds still facing a demon, the riff, drums and bass all fade over 20 to 30 ms (cut latency budget ≤ 100 ms total). Fire ambience ducks −12 dB over 300 ms |
| **The silence** | It is *filled*, not empty. 150 ms after the cut, one **drilbu** strike at −18 dB relative to the riff (the POC does exactly this), then a single chant drone (f0 ≈ 58 Hz, the same B♭ as the dungchen) fading in over 2 s at −24 dB. The demon's own sounds become quiet breathing. *The music was the player's aggression*: that is the lesson |

### 3.2 Hungry ghosts (pretas)

| Element | Recipe |
|---|---|
| **Whispers** (positional, in walls) | Unvoiced formant "speech": white noise → high-pass 300 Hz → cascade of F1/F2/F3 with B = 80/120/200 Hz. Formants jump between random vowels from the table at syllable rate 4 to 6 Hz (60 to 120 ms glides). Syllable envelopes are 150 to 400 ms; phrases of 3 to 8 syllables, then 1 to 6 s silence. Fricatives: /s/ = noise band-passed 4 to 8 kHz for 80 to 150 ms; /ʃ/ = 2.5 to 5 kHz. Keep words unintelligible. Optionally mix in a few reversed phrases |
| **Placement** | Godot `AudioStreamPlayer3D` inside the wall geometry: `unit_size` about 1 to 2 m, `max_distance` 8 to 12 m, inverse-square attenuation. "Through-wall" low-pass via `attenuation_filter_cutoff_hz` of about 2 to 3 kHz, with `attenuation_filter_db` −18 to −24. As the player puts an ear to the wall, the cutoff rises to 8 kHz |
| **Hunger** | Sub drone at 38 to 45 Hz (stomach), slow beating pair with a 0.3 Hz difference. A "narrow throat" filter: everything band-passed with Q of about 6, which suits the needle-thin necks of pretas |
| **Ritual home timbre** | **Tingsha** (offering to hungry ghosts), plus water poured into a bowl (pitch falls as it fills, per the bowl formula). A completed offering is a tingsha pair strike, and the whispers in that room fall silent for 10 s |
| **Thirst sounds** | Dry clicks: Poisson 1 to 4 per second, 2 ms band-passed 2 to 4 kHz noise. Distant water you can never reach: a drip recipe with an echo but no direct sound |

### 3.3 Animals (bat, dog, moth bodies)

| Body | Palette |
|---|---|
| **Bat** | The echolocation click (2.11) is the primary *sense*. The world is mostly dark visually and lit by echoes (the visual twin). Wing beats: 8 to 15 Hz noise puffs band-passed 200 to 800 Hz. Cave ambience: drips through a cave impulse response, a distant colony chatter of many short 2 to 5 kHz FM chirps, random 20 to 60 per second |
| **Dog** | The world is brighter and wider band: a high-shelf of +4 dB above 4 kHz on world sounds. Hearing detail = distant sounds get *louder* (rolloff exponent 1.5 instead of 2). Scent trails can be a soft tonal hum whose pitch rises as the scent strengthens (sine 200 to 400 Hz with FM sparkle). Panting at 2 to 3 Hz, a band-passed noise envelope. Human voices become unintelligible formant mush (whisper recipe, but voiced: pulse at 100 to 200 Hz) |
| **Moth** | Wing flutter: noise amplitude-modulated at 30 to 50 Hz, band-passed 150 to 600 Hz. A flame or lamp gives a pull hum that **rises in pitch and loudness** as the moth approaches (220 → 440 Hz over the last few metres), with a little tremolo: the fatal attraction rendered as a glissando. Death at the flame: a tiny crackle, then silence |
| **Shared animal realm** | Forest bed. Insects: 3 to 8 kHz stridulation pulse trains at 20 to 60 Hz pulse rate in 0.3 to 1 s chirps. Predators: low growl = 60 to 90 Hz pulse train through formants at 400/1100 Hz with heavy jitter. The ritual home timbre is the **nga** heartbeat, slow at 50 to 60 BPM, for fear and predation |

### 3.4 Asuras (jealous gods, war)

| Element | Recipe |
|---|---|
| **Martial drums** | Several nga (f0 = 55, 65, 80 Hz) in an ostinato at 120 to 140 BPM. **Two meters at once**: a 3-against-2 polyrhythm between two drum groups, so jealousy is heard as two tempos competing. Rolmo crashes on phrase ends, using the *decelerating* roll as a battle-cry flourish |
| **Brass** | Dungchen pairs detuned more than the ritual norm (2 to 4 Hz beating, so they sound aggressive). Stabs of 0.5 to 1 s on harmonics 2 and 3 |
| **Clash of arms** | Short cymbal strokes with `size` 1.5 to 2.5 for metal-on-metal, plus noise transients |
| **Wish-fulfilling tree motif** | The asuras war with the gods over a tree whose roots are in the asura realm and fruit in the god realm. Give it one shared leitmotif: three harmonic-series pitches, h8–h9–h10 of 55 Hz = 440, 495, 550 Hz, as a gyaling-style figure. It appears distorted here and pure in the god realm |

### 3.5 Gods (layered bliss loops that pass for generative)

**Technique** (Eno's *Music for Airports* principle):

- **Loops.** 6 to 10 loops with **mutually prime lengths** in seconds (e.g. 17, 19, 23, 29, 31, 37, 41). They practically never realign, since their combined cycle would be hours.
- **Entries.** Each loop has a random start offset and random silences of 0 to 20 s between repeats.
- **Variation.** Per playback, pitch-shift each loop by 0 or ±a harmonic step from the pitch set.
- **Pitch set.** Just-intonation harmonics 6 to 12 of a 55 Hz drone: **330, 385, 440, 495, 550, 605, 660 Hz**. Everything is consonant with the drone and with the chant, and pentatonic-like if you drop 385 and 605.

**Layers:**

1. Chant drone without articulation (f0 = 55 Hz, F2 on h10).
2. Rubbed-bowl tones (the harmonic lock-in version) on two set pitches.
3. Struck bowl and bell plucks.
4. A soft gyaling-like line without ornaments.
5. High shimmering pads: 3 detuned sines through a slow tremolo.
6. Occasional silnyen roll at −20 dB.

**The decline.** The god realm's fall: a god's merit runs out and the "five signs of decay" appear. Implement this as a `decay` parameter from 0 to 1 that:

- drops layers one by one;
- detunes the survivors (up to ±25 cents, so beating appears);
- sweeps a low-pass from 12 kHz to 1.5 kHz;
- introduces the bardo chord's minor second underneath.

Bliss that sours is the god realm's whole point.

### 3.6 Humans (mundane)

| Element | Recipe |
|---|---|
| **Street** | Traffic bed: pink noise low-passed at 1.2 kHz at −30 dB. Passing cars: a band-passed noise swell (8 s, peaking at −18 dB) with a Doppler pitch drop on the engine tone (sine 80 to 150 Hz, −5% after pass-by). Footsteps, distant voices (whisper recipe but voiced, pulse at 100 to 220 Hz), a dog bark (2.13 pulse with formants). One or two CC0 street recordings are fine as reference |
| **Kitchen** | Fridge: 50 Hz hum with harmonics, compressor cycle 30 to 60 s. Kettle: band-passed noise rising from 200 to 800 Hz over 60 s, then a whistle at 2.2 to 2.8 kHz with ±30 cents wobble. Tap drip; clock tick at 1 Hz (1 ms click at 3 kHz plus a 600 Hz body) |
| **Buzzing phone** | Motor tone: square-ish 150 to 200 Hz (h1, h3, h5). Rattle on the table: noise band-passed 1 to 4 kHz, amplitude-modulated at the motor frequency. Pattern: 400 ms on, 200 ms off, 400 ms on, 1.2 s off. The phone is the human realm's version of distraction and craving: it is what the player must learn to ignore |
| **Ritual home timbre** | The only realm where practice is possible, a "precious human birth". The **chant appears diegetically**: through a wall from a neighbour's radio, low-passed at 3 kHz and band-passed like a small speaker (300 Hz to 3.4 kHz) |

### 3.7 The bardo (between lives)

**The chord, and why:**

- **Sub.** A1 at 55 Hz plus B♭1 at 58.27 Hz. The two beat at 3.3 Hz, a slow "breathing" throb, and evoke the dungchen pair gone wrong.
- **Mid cluster.** A3 220 Hz, B♭3 233.1 Hz, E♭4 311.1 Hz, G♯4 415.3 Hz.
  - **Minor second** (A3–B♭3): partials 13 Hz apart, near the roughness maximum. Plomp & Levelt (1965) put peak dissonance at about 25% of a critical bandwidth; around 220 Hz the critical band is about 100 Hz, so peak roughness is at about a 20 to 30 Hz difference. 13 to 30 Hz beating reads as unsettled, not shrill.
  - **Tritone** (A–E♭): divides the octave symmetrically, so there is no implied root or direction of resolution. That suits a state between lives with no ground.
  - **Major seventh** (A3–G♯4): yearning; it "wants" to move to the octave and never does.
- **Spectra.** Use **sines or very soft timbres** (at most 3 harmonics at −12 dB). Harsh, bright spectra multiply the roughness into harshness.
- **Optional mid voice.** Detune two chant voices by 0.2 to 0.5 Hz at h10 to give a slow "searching" overtone.

**Darkness around it:**

- Brown noise low-passed at 200 Hz at −36 dB.
- A long reverb (T60 8 to 15 s) with pre-delay 80 ms.
- The **"sound of dharmata"**: the Bardo Thödol describes the natural sound of reality as roaring like a thousand thunders. Render it **without transients**: a low noise swell (25 to 80 Hz band-pass, attack 3 to 5 s, peak −12 dB below the bed's maximum level, release 6 s). Never use thunder cracks.

**Resolution.** When the player chooses or drifts toward a rebirth, the cluster collapses over 4 to 8 s onto one realm's "home" tone (each realm gets one chord tone). Its timbre morphs to that realm's home instrument: the drilbu for Hell, tingsha for hungry ghosts, and so on. The Bardo Thödol pairs each realm with a "dull light". If the art direction uses those colours, match one tone to each light, after verifying the colour list against a translation.

### 3.8 Finale: Mara's army at the bodhi tree

1. **Assault.** Every realm's aggressive stem plays at once, out of sync: Hell riff, asura polyrhythm, hungry-ghost whispers at full intelligibility-mush, god loops detuned (`decay = 1`). Mara's daughters are the god-realm loops made seductive: bowl plucks plus a sweet gyaling line.
2. **Weapons become flowers.** The tradition says Mara's missiles turned into flowers. Every weapon impact during the final sequence plays a **soft bowl or bell pluck** in the god-realm pitch set instead of an impact sound. This is cheap to implement: swap the impact sound family at runtime.
3. **The earth-touching gesture** (*bhūmisparśa*). Cut everything (same immediate-cut machinery as Hell). A two-second silence. Then a deep earth roar (sub swell, 30 to 50 Hz, no transient), then **one dungchen pair** (harmonics 1 → 2), then a single drilbu strike decaying into true silence for at least 10 s before credits. The structure deliberately repeats the Hell discovery: stillness ends the noise.

---

## 4. Music state machine

### 4.1 Architecture (Godot 4.3+)

**Buses:**

```
Master
 ├─ Music        (−24 LUFS bed target; compressor off; limiter on Master only)
 │   ├─ Stems_A  (riff/drums/bass or realm stems)
 │   └─ Stingers (duck Music −6 dB via sidechain-style compressor)
 ├─ Ambience     (realm beds, landmark loops)
 ├─ Positional   (3D: whispers, landmark sources, enemies)
 ├─ SFX
 └─ UI
```

Give each bus its own slider in the options menu (accessibility).

**Stems.** Use `AudioStreamSynchronized` (Godot 4.3+) to play a realm's stems sample-locked, and set each stem's volume per state.

**Transitions.** `AudioStreamInteractive` (Godot 4.3+) provides clips and a transition table:

- *immediate*, *next beat* or *next bar*, *end of clip*;
- per-transition fade times;
- optional filler clips.

Build the state machine on it, or on a small GDScript controller that writes stem volumes.

**Generative layers.** God-realm loops are separate `AudioStreamPlayer`s scheduled by a script, not stems.

**Procedural sound in engine.** `AudioStreamGenerator` with a `_process` push loop works for small real-time voices: bat clicks, the chant voice, whispers. Pre-render anything heavy (cymbals, riffs) offline with the Python tools into OGG.

**The 100 ms cut budget.**

| Part of the budget | Typical value |
|---|---|
| Gameplay detection latency (decide "still and facing") | One physics tick, 16 ms |
| Godot mix buffer latency (`audio/driver/output_latency`, default about 15 ms; platform dependent) | 15 to 40 ms |
| Fade | 20 to 30 ms (raised cosine) |
| **Total** | **About 50 to 85 ms**: inside budget |

Implementation notes:

- **Do not** use a beat-quantised transition for the cut.
- Set the stem bus volumes directly, or use an immediate transition with the fade time set to 0.02 to 0.03 s.
- Pre-warm the reveal clips so they are already loaded and playing silently in a synchronized stream.
- Test on the slowest target (web export has higher latency, often 50 ms or more).

### 4.2 States per realm

**Common states:**

- **Silence**: realm start before first input.
- **Explore**, with an intensity of 0, 1 or 2.
- **Threat**: an enemy is aware of the player.
- **Reveal**: discovery or insight; ritual timbres.
- **Bardo**: death or transition.

Stingers overlay on any state.

| Realm | States and stems | Key transitions |
|---|---|---|
| Hell | Explore0: fire bed only · Explore1: riff (muted chugs only) + bass · Threat: full riff + drums · **Reveal**: silence + drilbu + chant drone · AfterReveal: fire bed + chant drone; the riff never fully returns, at most muted chugs at −12 dB | Explore ↔ Threat: next bar. **Threat/Explore → Reveal: immediate, ≤ 100 ms, the first time the player holds still (speed < 0.1 m/s for ≥ 0.4 s) facing a demon (within 15°)**. Reveal → AfterReveal: after 8 to 12 s, crossfade 3 s |
| Hungry ghosts | Explore: hunger drone + positional whispers · Threat: whispers converge, voiced pitch appears · Reveal (offering made): tingsha + whispers stop in that room, a water-bowl tone | Offering → Reveal: immediate. Whisper density follows a "craving" parameter |
| Animals | Per body: bat (echo world + cave bed), dog (bright bed), moth (flutter + light hum) · Threat: predator drone + nga heartbeat at 90 to 120 BPM · Reveal: nga slows to 50 BPM, then a single bell | Heartbeat tempo is continuous (not stepped) from a fear parameter |
| Asuras | Explore: drums at 2 layers · Battle: full polyrhythm + dungchen stabs · Reveal (refusing to fight): one drum group stops, so the polyrhythm collapses to a single steady pulse, then to silence | Next-bar transitions, except Reveal, which waits for the end of the bar so the collapse is heard |
| Gods | Bliss: 6 to 10 loops · Decay 0 → 1: layers drop, detune and filter · Reveal: one plain rubbed bowl in the decayed silence | Decay is continuous, driven by merit |
| Humans | Mundane beds (street, kitchen, phone) · Distraction: phone, TV and voices louder · Practice: beds duck −10 dB, the radio chant becomes clear | Practice is entered by the same stillness mechanic as the Hell cut, which rhymes the two |
| Bardo | Chord bed · Pull-toward-realm (chord tone emphasised) · Resolve | 4 to 8 s morphs; no immediate transitions (accessibility) |
| Finale | Assault (all stems) · Earth-touch (immediate cut) · Witness (sub roar, dungchen, drilbu) · Silence | Earth-touch: immediate |

### 4.3 Stingers (≤ 3 s; duck music −6 dB, release 1.5 s)

| Stinger | Recipe |
|---|---|
| **Rebirth** | Heartbeat pair (nga at 55 Hz, lub-dub 120 ms apart), then the dungchen overblow from h1 to h2 (a 0.8 s swell to the octave), then a struck bowl in the new realm's home pitch. The bardo chord resolves into it |
| **Ledger entry written** | Brush or quill stroke (band-passed noise 2 to 6 kHz, 150 ms, amplitude-modulated by a random 30 to 60 Hz "scratch"), then a single tingsha. **Merit**: tingsha pair a just major third apart (5:4, the 5th-harmonic interval). **Demerit**: the pair a tritone apart (45:32) and slightly detuned. Keep it at −12 dB so it informs without nagging |
| **Gate opening** | Conch call (1.5 s, rising scoop), then a *decelerating* rolmo roll (gaps × 1.25) as the gate swings, then the low hum of the boss |
| **Death** | Immediate cut of all stems over 200 ms (not 25 ms: gentler for repeated deaths), then 1 s of silence, then the bardo chord fading in over 3 s |
| **Landmark discovered** | The room's unique loop (below) fades in over 2 s from silence. No extra stinger; the loop is the cue |

### 4.4 Landmark loops (one unique loop per room)

Make each loop 20 to 60 s with seamless loop points: render 2× length and crossfade the tail into the head over 2 s. Each room's loop uses a different *mechanism* so that rooms stay distinguishable even with the visuals off:

| Mechanism | Example room | Recipe |
|---|---|---|
| Drip | Cave or ice hell | 2.13 drip through a cave IR, intervals 0.7 to 3 s, 2 or 3 drip sources with different pitches |
| Wind | Mountain or charnel ground | 2.13 wind with a whistle resonance, gusts every 8 to 20 s |
| Hum | Human realm kitchen or office | Mains hum and compressor cycle |
| Drone | Shrine or bardo gate | Dungchen pair or chant voice at −20 dB, with slow formant drift |
| Bowl | God realm pavilion | Rubbed bowl, slow beating |
| Fire | Hot hell | Roar and crackles |
| Pulse | Asura armoury | A distant nga every 4 s |
| Water | Hungry-ghost well | A pouring stream that never fills: a falling-pitch bowl resonance whose cycle resets |

---

## 5. Safety and accessibility

- **Loudness targets.**
  - Sony's ASWG-R001 recommends about **−24 LUFS (±2) integrated** for console and PC game mixes and −18 LUFS for portable or mobile; true peak at or below −1 dBTP. EBU R128 (−23 LUFS) is the broadcast cousin.
  - Author each stem so that the *sum* of stems in the loudest state lands at −24 LUFS. Typical stems are −28 to −30 LUFS each, stingers about −22 LUFS short-term, and UI about −26.
  - Measure in the builder with `pyloudnorm` (BS.1770 K-weighting). The POC only prints peak, RMS and crest factor.
- **Peaks.** Render all assets peak-normalised to −1 dBFS or lower. The POC renders at −1.0 dBFS with 0 clipped samples. Leave headroom for OGG encoding, which can overshoot by 0.5 to 1 dB.
- **No harsh transients in the bardo.** Attacks of at least 300 ms. Crest factor under 12 dB for the bed (the POC bowl is 16.7 dB and the rolmo 19.7 dB, so neither belongs in the bardo). No content above 8 kHz louder than −30 dB re the bed. No thunder cracks.
- **Low frequencies.** High-pass everything at 25 to 30 Hz. Sub content (30 to 60 Hz) is felt more than heard on headphones; limit sustained sub to −18 dB below the bed and never pulse it at 0.5 to 2 Hz for long periods (nausea reports).
- **High frequencies.** Offer a "bat click pitch" slider (2 to 9 kHz) and a "reduce high-frequency sounds" option, which applies a −6 dB shelf above 6 kHz on SFX. People with hyperacusis or tinnitus find sustained tones above 6 kHz unpleasant. The kettle whistle and tingsha are also candidates.
- **Jump-scares.** The Hell cut is a *drop* in level, which is safe. Avoid sudden level *increases* of more than 15 dB. Offer a "reduce sudden loud sounds" option that runs a look-ahead limiter on the SFX bus.
- **Visual twin for every cue** (Game Accessibility Guidelines: "provide visual means of communicating all important sound cues"):

| Cue | Visual twin (fitting the living-thangka style) |
|---|---|
| Riff cut (Hell reveal) | The flame borders of the thangka freeze and lose saturation; the demon's painted outline softens; a caption reads "[the music stops]" |
| Drilbu, chant drone | A thin gold line or halo traces around the frame edge as the bell decays |
| Hungry-ghost whisper | Ink-bleed mouths open in the wall murals at the source position; a directional caption reads "[whispering, left]" |
| Bat echo | The echo paints a white linework outline of the surface it hit, fading with distance and delay. This *is* the bat's vision |
| Ledger entry | The ledger glyph writes itself in a corner, gold for merit and smoky for demerit |
| Gate opening | Rolmo-rhythm pulses ripple along the gate's painted border |
| Phone buzz | A small vibrating glyph at the phone's screen position |
| Bardo pull | The colour of the dominant chord tone's realm-light grows at the frame edge |
| Landmark loop | A one-time caption naming the sound ("[dripping, echoing]") on discovery |

- Provide **subtitles for non-speech sounds** (captions with direction arrows), a **mono** downmix, and separate volume sliders for music, ambience, positional, SFX and UI.

---

## 6. Cultural and liturgical sensitivity

| Sound | Why it is sensitive | Respectful alternative |
|---|---|---|
| **Kangling** (thighbone trumpet) | Made from human bone. Specific to **chöd**, a lineage practice that requires transmission. It summons spirits in order to *feed* them with compassion, which is the opposite of a horror "demon horn" | A generic synthetic horn (the 2.9 recipe pitched down, no bone imagery). If chöd is referenced at all, show its *compassionate* meaning and consult an advisor |
| **Chöd damaru** (large) | The same practice context | The small damaru in non-chöd contexts, or the nga |
| **Real mantra syllables** (Om mani padme hum, deity mantras) | Sacred speech. Mantras in a gore or "boss music" context, or sung by a monster, are widely felt as disrespectful | **Vowels only** in synthesised chant (the POC chants /o/→/a/, no text). If a mantra must appear, keep it in a reverent context (practice, the human realm) and have it checked |
| **Specific liturgical melodies** (e.g. Mahakala or Yamantaka pujas transcribed from yang-yig) | Some are restricted (tantric) liturgy, and reproducing them note for note as game music strips them of context | Evoke with *timbre and structure* (low drone, accelerating rolls, horn pairs) and original melodies |
| **Sampling recordings of monks** | Copyright (most Gyuto recordings are commercial), consent, and context | Synthesise (this document), or commission with consent and credit |
| **Wrathful deities as "demons"** | Wrathful protectors (dharmapalas) are enlightened, not evil. The Wheel's hell beings and Yama's minions are a different category | Keep wrathful-deity *music* (rolmo, dungchen) for protectors and moments of insight, and the metal riff for the player's own aggression. The design already does this |
| **Singing bowl** | Not traditional (1.9), and marketed with invented history | Use freely as a sound; never caption it as ancient Tibetan ritual |
| **Drilbu and dorje** | Ritual implements with precise symbolism (wisdom and method) | Fine for moments of insight, which honours that symbolism. Do not use it for comic or trivial UI clicks |

General guidance: credit Tibetan sources; consult a Tibetan cultural advisor or a practitioner (e.g. via a Tibetan cultural institute or a Buddhist studies department) on the finale, the bardo and any text; avoid exoticising ("mystic chants") in marketing copy.

---

## 7. Proof of concept: `audio_poc/`

```
audio_poc/
  synth.py          numpy + wave only. `python3 synth.py [names…]`
  spectrograms.py   numpy + matplotlib (optional). Renders *_spectrogram.png, prints peaks
  out/*.wav         44.1 kHz mono 16-bit, all ≤ 6 s
  out/*_spectrogram.png
```

Results of the last run (`python3 synth.py`):

| File | Length | Peak | RMS | Crest | Clipped | What to listen for / verified |
|---|---|---|---|---|---|---|
| bowl.wav | 5.50 s | −1.00 dBFS | −17.7 dBFS | 16.7 dB | 0 | 220 Hz bowl; modes at 2.85/5.37/8.53/11.8×; ~2.6 Hz beating visible in envelope |
| dungchen.wav | 5.60 s | −1.00 | −12.4 | 11.4 | 0 | B♭1 pair beating; overblow to B♭2 at 3.0 s; brightens with swell |
| chant.wav | 5.80 s | −1.00 | −14.5 | 13.5 | 0 | 63 Hz × 3 voices; h5 = 0 dB, h10 = −3 dB; F2 glides to h12 at 3 s |
| rolmo.wav | 5.80 s | −1.00 | −20.7 | 19.7 | 0 | Crash, then accelerando roll (gaps 0.42 → 0.03 s, ×0.8) |
| bat_click.wav | 1.60 s | −1.00 | −29.2 | 28.2 | 0 | 3 clicks (9 → 3.5 kHz in 4 ms) with echoes at 29/52 ms |
| hell_riff.wav | 5.16 s | −1.00 | −14.7 | 13.7 | 0 | 2 bars at 168 BPM, low B; 25 ms cut at 2.86 s; drilbu ring at −18 dB |

Notes for the builder:

- **Extending.** Add `render_x(rng)` and register it in `RENDERS`. Every renderer is seeded, so outputs are reproducible.
- **Speed.** The renderers are all additive or FFT-domain. `karplus_strong` is vectorised per period; a full run takes about 7 s.
- **`fft_filter` is circular** (zero-phase). Pad one-shots before filtering if a tail could wrap around. For long ambience loops it conveniently makes seamless loops.
- **Next steps:**
  - a biquad/IIR module for real-time-equivalent filters;
  - `pyloudnorm` for LUFS;
  - an OGG export (Godot imports WAV and OGG Vorbis);
  - a loop-point crossfader;
  - waveguide versions of the dungchen and gyaling.

---

## 8. Annotated bibliography

### Tibetan music: ethnomusicology

- **Ellingson, Ter.** *The Mandala of Sound: Concepts and Sound Structures in Tibetan Ritual Music.* PhD dissertation, University of Wisconsin–Madison, 1979. The foundational English study of instruments, notation, chant categories and ritual structure. Profile: <https://music.washington.edu/people/ter-ellingson>
- **Ellingson, Ter.** "The Mathematics of Tibetan Rol Mo." *Ethnomusicology* 23(2): 225–243, 1979. Cymbal stroke patterns as numerical and symbolic structures. Read it before designing any cymbal pattern.
- **Ellingson, Ter.** "Musical Flight in Tibet." *Asian Music* 5(2), 1974; and "Don rta dbyangs gsum: Tibetan chant and melodic categories." *Asian Music* 10(2), 1979. Citations from memory; verify.
- **Helffer, Mireille.** *Mchod-rol: les instruments de la musique tibétaine.* Paris: CNRS Éditions / Éditions de la Maison des sciences de l'homme, 1994. The organological reference: construction, names, playing techniques. Her field recordings (Nyingma ritual at Shechen; Darjeeling instrument demonstrations, including "2 trompes et cymbales") are in the CREM-CNRS archive: <https://archives.crem-cnrs.fr/archives/items/CNRSMH_I_1987_015_016_02/>, <https://archives.crem-cnrs.fr/archives/items/CNRSMH_I_1987_015_016_03/>
- **Kaufmann, Walter.** *Tibetan Buddhist Chant: Musical Notations and Interpretations of a Song Book by the Bkah Brgyud Pa and Sa Skya Pa Sects.* Indiana University Press, 1975. Open access: <https://publish.iupress.indiana.edu/read/tibetan-buddhist-chant/section/9c65a469-e01a-4ff8-9ae6-967cab691518>. Yang-yig transcribed into staff notation.
- **Crossley-Holland, Peter.** "The State of Research in Tibetan Folk Music." *Ethnomusicology* 14(1), 1970; and *Tibetan* volumes of the UNESCO/Bärenreiter-Musicaphon anthology (1960s field recordings of ritual music). An early Western survey with recordings; details from memory, verify.
- **Vandor, Ivan.** *La musique du bouddhisme tibétain.* Paris: Buchet/Chastel, 1976. Overview with notation examples.
- **Aro Encyclopaedia**, "Inner & Outer Dimensions of Sound": <https://aroencyclopaedia.org/shared/text/d/dimension_sound_ar_02_eng.php>. A practitioner's description of yang-yig, the rolmo's leading role and its "feathering" techniques.
- **Mandala (UVA) Tibetan music notation sources**: <https://sources.mandala.library.virginia.edu/node/123134>. The dGe-lugs rTsa-brgyud-ma notation study.

### Overtone chant: acoustics

- **Smith, H., Stevens, K. N., Tomlinson, R. S.** "On an unusual mode of chanting by certain Tibetan lamas." *JASA* 41(5): 1262–1264, 1967. The MIT analysis of Huston Smith's recording. Also Smith & Stevens, "Unique vocal abilities of certain Tibetan lamas," *American Anthropologist* 69, 1967.
- **Milstein, C. & Shipp, T.** (ASA 128th meeting, 1994), abstract 5aSP6: <https://auditory.org/asamtgs/asa94aus/5aSP/5aSP6.html>. Five monks; formants locked to h5 and h9 (low) and h2 and h4 (high).
- **Cosi, P. & Tisato, G.** "On the magic of overtone singing." In *Voce, canto e parlato* (Studi in onore di Franco Ferrero), 2003: <https://www3.pd.istc.cnr.it/piero/Papers/PieroCosi/cp-MF2002-02.pdf>. Spectrograms of many styles. Fig. 14 (Gyuto, f0 = 56 Hz, h5 and h10, a 2.2 kHz resonance) is the key figure. Read it yourself.
- **ANU Reporter**, "The harmonic sounds of the Gyuto monks" (Kim Cunio): <https://reporter.anu.edu.au/all-stories/the-harmonic-sounds-of-the-gyuto-monks>
- **Peterson, G. E. & Barney, H. L.** "Control methods used in a study of the vowels." *JASA* 24: 175–184, 1952. The vowel formant table.

### Instruments: physics, museums

- **Terwagne, D. & Bush, J. W. M.** "Tibetan singing bowls." *Nonlinearity* 24 (2011) R51; arXiv:1106.6348 <https://arxiv.org/abs/1106.6348>. Mode frequencies, scaling, splitting, lock-in. Table 1 and figs. 3 and 4 are the source of our bowl numbers.
- **Inácio, O., Henrique, L., Antunes, J.** "The dynamics of Tibetan singing bowls." *Acta Acustica united with Acustica* 92: 637–653, 2006. Modal identification and physical modelling of strike and rub.
- **Grinnell College musical instrument collection**, dung-chen (B♭1, B♭2, F3): <https://omeka-s.grinnell.edu/s/MusicalInstruments/item/3438>
- **Metropolitan Museum**, dung-chen (two or three notes, expressive means): <https://www.metmuseum.org/art/collection/search/505033>
- **Asian Art Museum**, long horn (pairs at slightly different pitches): <https://asianart.emuseum.com/objects/11312/long-horn>
- **Wikipedia**: Tibetan horn <https://en.wikipedia.org/wiki/Tibetan_horn>, Gyaling <https://en.wikipedia.org/wiki/Gyaling>, Kangling <https://en.wikipedia.org/wiki/Kangling>, Rolmo <https://en.wikipedia.org/wiki/Rolmo>, Standing bell <https://en.wikipedia.org/wiki/Standing_bell> (on singing bowls).
- **Geidai Koizumi collection**, rgya-gling (always in pairs): <https://www.geidai.ac.jp/labs/koizumi/gcat0/english/html-text/598.html>
- **Smithsonian (National Museum of Asian Art)**, thighbone trumpet from a chöd set: <https://asia.si.edu/explore-art-culture/collections/search/edanmdm:fsg_S2015.28.12.1/>
- **Savage Minds**, "Tripping on good vibrations: cultural commodification and Tibetan singing bowls" (2015): <https://www.savageminds.org/2015/10/31/tripping-on-good-vibrations-cultural-commodification-and-tibetan-singing-bowls/>
- **Tricycle**, "Tibetan singing bowls": <https://tricycle.org/article/tibetan-singing-bowls/>
- **Fletcher, N. & Rossing, T.** *The Physics of Musical Instruments*, 2nd ed., Springer 1998. Membranes, cymbals, bells, brass.

### Synthesis and game audio

- **Farnell, Andy.** *Designing Sound.* MIT Press, 2010. Procedural recipes for fire, wind, water, engines, footsteps. The best single book for this project.
- **Cook, Perry.** *Real Sound Synthesis for Interactive Applications.* A K Peters, 2002. Modal synthesis, brass and reed waveguides, PhISEM shakers (useful for damaru pellets).
- **Smith, Julius O.** *Physical Audio Signal Processing* (online, CCRMA): <https://ccrma.stanford.edu/~jos/pasp/>. Karplus-Strong, waveguides, reed and brass models.
- **Karplus, K. & Strong, A.** "Digital synthesis of plucked-string and drum timbres." *Computer Music Journal* 7(2), 1983; **Jaffe, D. & Smith, J. O.** "Extensions of the Karplus-Strong plucked-string algorithm," *CMJ* 7(2), 1983.
- **Plomp, R. & Levelt, W.** "Tonal consonance and critical bandwidth." *JASA* 38: 548–560, 1965. The roughness curve behind the bardo chord.
- **Jones, G. & Holderied, M. W.** "Bat echolocation calls: adaptation and convergent evolution." *Proc. R. Soc. B* 274: 905–912, 2007.
- **Godot docs**: AudioStreamInteractive, AudioStreamSynchronized, AudioStreamGenerator, AudioStreamPlayer3D (Godot 4.3+): <https://docs.godotengine.org/en/stable/classes/class_audiostreaminteractive.html>
- **Sony ASWG-R001** loudness recommendation (−24 LUFS console, −18 LUFS portable); **EBU R128**: <https://tech.ebu.ch/publications/r128>
- **Game Accessibility Guidelines** (visual means for important sound cues): <https://gameaccessibilityguidelines.com/>

---

## 9. Listening list

Listen for the elements noted. Use these for reference only; do not sample them.

| Recording | Listen for |
|---|---|
| Huston Smith (rec. 1967), *Music of Tibet: The Tantric Rituals* (Anthology Record AST-4005, 1970; later reissues). <https://en.wikipedia.org/wiki/Music_of_Tibet_(album)> | The recording analysed at MIT: Gyuto low chant, h5 and h10 |
| Gyuto Monks, *Freedom Chants from the Roof of the World* (Rykodisc, 1989) | Clean, well-recorded low chant with ensemble interludes |
| Gyuto Monks Tantric Choir, *Tibetan Tantric Choir* (Windham Hill, 1987) | Long chant drones; overtone melody as vowels change |
| David Lewiston (rec.), *Tibetan Buddhism: Tantras of Gyütö* (Nonesuch Explorer, 1970s; Mahakala and Sangwa Düpa volumes) | Full ritual: conch openings, dungchen pairs, accelerating rolmo and nga rolls, gyaling ornaments |
| CREM-CNRS archive, Helffer collections (online, free streaming): e.g. "2 trompes et cymbales (style gsar-ma)" and "(style ancien rnying-ma)" | Dungchen pairs and cymbal patterns in two lineages; the beating of the paired horns |
| Grinnell scientific film on the dung-chen (linked from the Grinnell item) | Horn notes and the overblowing |
| Brian Eno, *Ambient 1: Music for Airports* (1978) | Incommensurate loop lengths: the god-realm technique |
| Bobby Prince, *DOOM* (1993); Mick Gordon, *DOOM* (2016) | Genre reference for the Hell riff; 2016's drop-tuned chug and its use of silence |

---

## 10. CC0 reference recordings and impulse responses

These are for reference by ear and for convolution only; nothing has been downloaded. I fetched each Freesound page and confirmed it shows the **CC0 1.0** licence as of 2026-11-29. Recheck before use.

| Use | Freesound item | Licence |
|---|---|---|
| Bowl reference | "Tibetan bowl_right hit.wav" by dersinnsspace: <https://freesound.org/s/417116/> | CC0 |
| Bowl reference | "TIBETAN BOWL - 2" by SamuelGremaud: <https://freesound.org/s/518704/> | CC0 |
| Rubbed bowl | "Singing Bowl singing" by steffcaffrey: <https://freesound.org/s/449950/> | CC0 |
| **Drilbu / bell check** | "Small Tibetan Bell.wav" by Noted451: <https://freesound.org/s/530435/> | CC0 |
| Chant texture (not Tibetan-specific; check content) | "Temple chanting interior" by 3bagbrew: <https://freesound.org/s/345028/> | CC0 |
| Chant drone | "Chanting Drone Bells1.wav" by Jim-Bretherick: <https://freesound.org/s/677547/> | CC0 |
| Conch | "Conch.wav" by RoofDog: <https://freesound.org/s/78974/> | CC0 |
| Horn (generic) | "HORN.WAV" by KevAppleton: <https://freesound.org/s/319421/> | CC0 |
| Monk music (check content) | "monk music 01" by rucisko: <https://freesound.org/s/462735/> | CC0 |
| Cave drip | "Water Dripping in Cave.wav" by Sclolex: <https://freesound.org/s/177958/> | CC0 |
| Wind | "Howling Wind.aif" by AbolGuga: <https://freesound.org/s/620539/> | CC0 |
| Fire | "Fire crackling in fireplace" by Davor: <https://freesound.org/s/382616/> | CC0 |
| Kitchen | "Apartment kitchen ambience" by AlexLane: <https://freesound.org/s/459843/>; "Kitchen Ambience At Night" by Joao_Janz: <https://freesound.org/s/473718/> | CC0 |
| Street | "City streets from far away.wav" by BonnyOrbit: <https://freesound.org/s/645851/> | CC0 |
| Phone buzz | "phone vibrate sound field recording" by Garuda1982: <https://freesound.org/s/464877/> | CC0 |
| Bat (real calls, batbox) | "Bat echolocation call captured with a batbox" by Sacha.Julien: <https://freesound.org/s/724581/>; "Bat calls, Meysset Cave, Batbox": <https://freesound.org/s/725450/> | CC0 |
| Moth | "Flying moth 2.wav" by nahmandub: <https://freesound.org/s/131340/> | CC0 |
| **IR: cave** | "IR_ST_Cave_02.wav" by Tim_Verberne: <https://freesound.org/s/537631/>; "Artificial Cave Impulse Response" by Fission9 (synthetic): <https://freesound.org/s/455295/> | CC0 |
| **IR: church / temple hall** | "IR_Church_Small_5m_Stereo.wav" by Nox_Sound: <https://freesound.org/s/585739/>; "IR_ST_Church_03.wav" by Tim_Verberne: <https://freesound.org/s/537633/> | CC0 |

**Not CC0** (checked; do not treat these as CC0):

- everythingsounds "Cave Drips" (CC BY 4.0)
- iainmccurdy "Dripping in Cavern" (CC BY 4.0)
- heyim89yearsold "Singing Bowl" (CC BY 3.0)
- the_very_Real_Horst "Zymbel" (CC BY-NC 4.0)

**Further impulse responses.** The OpenAIR library (University of York, <https://www.openair.hosted.york.ac.uk/>) hosts many measured spaces, mostly **CC BY**. For example, York Minster is CC BY 4.0. These are excellent for the dungchen and conch "temple courtyard" sound, but they need attribution.
