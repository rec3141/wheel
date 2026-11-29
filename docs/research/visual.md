# Wheel: visual research brief ("thangka mandala world")

Audience: the procedural asset builder (Python/PIL, Godot shaders). It targets 64×64 wall/floor tiles, 32–64 px billboard sprites and per-realm restricted palettes.

Reference images are in `docs/research/media/visual/` (24 public-domain files; see `LICENSES.md`). Observations marked **[seen: file]** come from looking at those images directly. Claims taken from texts or catalogues are cited. Where the two disagree, this brief says so.

Shorthand used below:
- **W45161** = `wellcome_V0017709_yama_wheel_of_life_thangka.jpg` (plus `…V0017711_yama_head_detail.jpg`, the same painting)
- **WGouache** = `wellcome_V0017705_yama_wheel_gouache.jpg`
- **Waddell** = `wellcome_V0018310_waddell_wheel_ink_drawing.jpg`
- **WMandala** = `wellcome_V0018270_mandala_watercolour.jpg`

---

## 0. The five things that matter most

1. **Outlines are indigo or lac-red, never black.** Tibetan painters outline in indigo or brownish-red lac. Outlining in black "is considered cheap and hasty"; black is used for hair ([JAIC 1986](https://cool.culturalheritage.org/jaic/articles/jaic25-02-005.html)). At 32 px, a 1-px `#1b2a4a` (indigo) outline on cool areas and `#5a1e1a` (lac) on warm and skin areas reads as thangka immediately. A black outline reads as generic pixel art.
2. **Flat mineral fields, gold last, and a few saturated hues.** The look comes from azurite blue, malachite green, cinnabar/vermilion red, minium orange, orpiment yellow, chalk white and gold, laid flat. Shading is a single soft dark band at the edges. In the paintings there are no cast shadows and no light source.
3. **Every realm has a fixed colour code from the tradition.** Each realm has a sage (muni) of a given colour, and in the Bardo Thödol each realm has a "dull light". These colours give each level its accent, and the bardo inverts them (see §3.4). Note that **the dazzling light is the right path and the soft, comfortable light is the trap.** Design the bardo's "warm light" as the lure.
4. **The wheel is a map.** Gods are at the top, asuras upper-right, humans upper-left, animals lower-left, pretas lower-right and hells at the bottom, with the hub of three poisons in the centre. The mandala is a palace grid with four T-gates. Both translate directly to tile maps (§5).
5. **Don't make enlightened figures into enemies.** That includes the six Buddhas, wrathful protectors such as Mahakala, and the Yama who holds the wheel (§7). Shootable "demons" should be karmic projections: hell wardens, Mara's army, the realms' own torments. The finale should borrow the canonical image of Mara's weapons turning to flowers.

---

## 1. The bhavacakra: structure and iconography

### 1.1 Canonical arrangement (as painted in Tibet)

From outside in:

| Element | Canonical form | What I saw |
|---|---|---|
| **Holder** | A wrathful figure, usually named Yama (Lord of Death; some texts say Mara or "impermanence"). He bites the top of the wheel with his fangs, grips the rim with clawed hands, and his clawed feet show at the bottom. He wears a crown of five skulls, has three eyes and flame hair, and wears a tiger skin. | **W45161**: red body, three eyes, five-skull crown, orange flame hair, fangs biting the rim, clawed fingers and toes, white snake bracelets and anklets, striped tiger tail hanging below the wheel. He stands on two prostrate naked human figures in the bottom corners. **WGouache**: dark brown body, two eyes, curly orange hair with a jewelled tiara and *no skulls*, white fangs, gold armlets, tiger-skin loincloth, squatting with soles showing. **Waddell**: line drawing of a lion-like face with fangs and huge claws, and big bare feet at the bottom. |
| **Rim: 12 nidānas** (dependent origination), read **clockwise from the top** | 1 blind person with a stick (ignorance); 2 potter (formations); 3 monkey (consciousness); 4 two men in a boat (name and form); 5 house with six windows (six senses); 6 embracing couple (contact); 7 arrow in the eye (feeling); 8 drinker served drink (craving); 9 person picking fruit (grasping); 10 pregnant woman or couple (becoming); 11 woman giving birth (birth); 12 corpse carried to the charnel ground (old age and death). Source: [Wikipedia: Bhavacakra](https://en.wikipedia.org/wiki/Bhavacakra) | **WGouache**: a cream band split into 12 cells. I could pick out the old figure with a stick at the top, the potter with wheel and pots at top right, the boat at right, the embracing couple at lower right, and the mother and child at left. **Waddell**: 12 cells drawn as plain panels with single figures (fruit tree, pots, couple, birth). **W45161**: a narrow band between the realms ring and the gold rim, with small vignettes (porters, a couple, houses), not clearly boxed. |
| **Six realms** (six wedge segments) | Top: **gods**. Upper right: **asuras**. Upper left: **humans**. Lower left: **animals**. Lower right: **pretas** (hungry ghosts). Bottom: **hells**. The upper three are the "higher" realms. | **W45161** and **WGouache** both follow exactly this order. **Waddell differs** (§1.2). |
| **Second ring: light/dark** | Half light, with clothed people rising (virtue). Half dark, with naked people being dragged down (non-virtue). | **W45161** only: cream left half with clothed figures rising, and dark blue right half with naked bodies tumbling. **WGouache** has a plain pale grey ring with no figures. **Waddell** has no ring at all; the hub sits directly inside the realms. So this ring is common but not universal. |
| **Hub: three poisons** | Pig (ignorance, delusion), rooster (desire, attachment), snake (hatred, aversion). They are usually circling and biting each other's tails, and often the snake and bird come out of the pig's mouth. | **W45161**: black pig, golden rooster (almost phoenix-like) and a pale scaly snake, on an olive ground. The Wellcome caption says "snake chasing a pig chasing a rooster chasing the snake", which fits. **WGouache**: *not* a symmetrical chase. A huge dark-brown boar fills the top half, with a small red-brown rooster and a teal snake below it on a deep blue ground. **Waddell**: the pig on top, with the bird and snake curling from below toward its mouth and tail. |
| **Outside the wheel, upper corners** | The **Buddha standing and pointing** to the **moon** (or to the Dharma wheel or a pure land) as the way out. Often an inscription. | **Waddell**: upper right, a standing Buddha in a flame-edged mandorla points to a small disc (the moon) next to Yama's head. Upper left is a **four-armed Avalokiteśvara** on a lotus, not a Buddha. **W45161**: no moon and no pointing Buddha. The upper corners are only a blue sky band with cream cloud scrolls. **WGouache**: flat ultramarine sky, with nothing in the corners. So the moon and pointing Buddha are optional in practice. |

### 1.2 Regional and period variants

- **Five-realm wheels.** Older Indian and Tibetan wheels have five segments, with gods and asuras merged. The six-segment form became standard in Tibet ([Wikipedia](https://en.wikipedia.org/wiki/Bhavacakra); Teiser 2006 traces the textual history from the Vinaya instructions for painting the wheel at monastery gates).
- **Lower realms mirrored.** **Waddell** (a Tashi Lhunpo artist copying the Samye wheel before 1895) puts **pretas lower left and animals lower right**, the reverse of W45161 and WGouache. Hell is still at the bottom. Its hell wedge is also split, with hot hells on the left half (flames, a sword-leaf tree, sawing) and cold hells on the right (jagged ice mountains). Both orders are traditional, so pick one and keep it.
- **A Buddha in every realm.** This is mostly a feature of six-segment Nyingma-influenced wheels, borrowed from the *Guhyagarbha Tantra* six sages. Some wheels show none, or only two or three ([HAR set 6930](https://www.himalayanart.org/search/set.cfm?setID=6930)). W45161 and WGouache both show them; WGouache puts each one in its own small temple. Waddell shows standing Buddhas in mandorlas.
- **Bhutanese dzong murals** (Paro, Punakha, Trongsa) are wall-sized wheels on monastery porches, painted on the outside wall by the entrance as the Vinaya prescribes. This is a good model for an in-game "wheel" wall at a level entrance. They are link-only; see the bibliography.
- **Mongolian and Chinese** wheels use the same scheme with Chinese architecture (curved roofs, tiled courts). Even the Tibetan examples here use Chinese pagoda roofs for god and human palaces (W45161, WGouache).
- **Colour of Yama varies** (red in W45161, brown in WGouache, dark blue in many Gelug wheels), and so does the hub background.

### 1.3 The six sages (munis), one per realm

Colours from HAR, where some colours vary by tradition ([HAR set 6930](https://www.himalayanart.org/search/set.cfm?setID=6930)). Implements from Bardo-deity iconography as summarised in popular sources ([enlightenmentthangka.com](https://enlightenmentthangka.com/blogs/thangka/the-buddhas-of-the-six-realms)). Checked against **WGouache**.

| Realm | Sage | Body colour (text) | Implement (text) | Seen in WGouache |
|---|---|---|---|---|
| Gods | Indra / Śakra (Indraśakra) | white | lute (vīṇā) | white, in an orange robe, playing a lute in a tiered pagoda. Matches. |
| Asuras | Vemacitra | **green** (HAR says blue) | sword, armour | **dark blue-green, in armour**, in a palace by the battle. The colour is between the two sources. |
| Humans | Śākyamuni | yellow/gold | alms bowl and staff | yellow, orange robe. Matches. |
| Animals | Sthirasiṃha (Dhruvasiṃha) | blue | book (dharma text) | **blue Buddha holding a book**, temple on the shore. Matches. |
| Pretas | Jvālamukha | red | vessel of food/nectar (a "rice pot") | red Buddha holding a bowl; a treasure vase sits at the shrine base. Matches. |
| Hells | Dharmarāja | blue (HAR); "smoke-coloured" in Bardo descriptions; brown or light blue elsewhere | fire and water, or a conch (varies) | **dark-skinned (black-brown) Buddha** in an orange robe holding a small vessel, below wrathful Yama Dharmarāja. **Waddell**: a black-faced standing Buddha in the hell wedge. |

Use these as the **"messenger" figure per realm** (§6). Never use them as enemies.

---

## 2. Realm-by-realm visual language

Motifs are listed in order of how well they read at low resolution.

### 2.1 Hells (naraka): 160×90, ordered dither
- **Yama Dharmarāja's court** [seen: WGouache bottom; Waddell]. A wrathful, buffalo-headed or dark-blue judge sits enthroned in a **flame aureole** at the centre of a **walled iron enclosure** (WGouache shows a hexagonal or square walled court with a blue-grey floor). He holds a **mirror of karma**, and a scribe tallies white and black pebbles on a scale (Waddell shows a hanging balance). The dead are led in naked.
- **Wardens**: animal-headed henchmen (ox, bird and tiger heads; green, orange and yellow bodies in WGouache) who saw, chop and drag the naked dead. These are the safe "demon" enemy class (see §7).
- **Hot hells** [seen: WGouache lower-left of the hell wedge; Waddell left]: ground of red and black flame tongues, iron cauldrons, burning iron houses, a **forest of sword-leaf trees** (Waddell's vertical blade tree), bodies stretched out and sawn along chalk lines. In **W45161** the hell is painted on an **ochre-yellow ground** with red flame clusters and a triangular pit. This shows hell need not be all black and red.
- **Cold hells** [seen: WGouache right; Waddell right]: **blue-grey and white ice mountains** with jagged triangular peaks, and naked figures trapped to the neck in ice, blistered. This is a strong secondary biome inside the hell level.
- **Pixel motifs**: flame-scroll wall (3-tone tongues curling one way), iron-plate wall with rivets, cauldron sprite, sword-leaf tree pillar, ice-peak wall (white tops, blue-grey flanks, indigo outlines), chalk-line floor grid.

### 2.2 Hungry ghosts (preta)
- **Body**: pale bone-white or grey-ochre skin, **swollen belly, needle-thin neck, pinhole mouth**, stick limbs, wild hair. **Flames come from the mouth** when they try to eat [seen: WGouache lower-right; Waddell, where small flames trail from the mouths and arrows and spears pierce some bodies].
- **Land**: **dark brown barren rock** with crevices, a dead tree, a dry riverbed or a water source guarded by a figure [seen: WGouache's brown cliff band with a meditating figure in a cave].
- **Offerings** [seen: Waddell]: Jvālamukha stands beside a **flaming jewel or vase on a stand** and a **bowl of food**. This is the iconographic hook for a "feeding" mechanic.
- **Pixel motifs**: cracked brown rock tile, dead branch, a pale ghost sprite whose silhouette is mostly belly (it reads at 24 px), a small 2-px flame at the mouth, empty bowls.

### 2.3 Animals
- **Two zones**: **sea** (deep azurite and lapis waves drawn as white comb lines, with fish, makara, nāgas or mermaids and a **green dragon**) and **land** (tigers, lion, elephant, pig, deer, horses, goats), with animals preying on one another [seen: WGouache lower-left; Waddell lower-right with a stylised wave block].
- Sthirasiṃha's temple stands on the shore.
- **Pixel motifs**: wave-comb tile (lapis field, white crescent crests in rows), shore tile, tall grass, beast silhouettes. The bat and dog vision modes can recolour these tiles (§3.5).

### 2.4 Asuras
- **The wish-fulfilling tree (kalpavṛkṣa)** [seen: WGouache, W45161]. Its **roots are in the asura realm and its fruit ripens in the god realm**, so the asuras make war for it. WGouache: a **yellow-gold trunk** with a round **dark-green canopy dotted with orange fruit**, on the divider between the gods and asuras. W45161: a large dark-green tree with red and purple fruit, crossing the spoke.
- **The war** [seen: WGouache upper-right; Waddell]: the gods attack from above on **white elephants** and in chariots, with volleys of arrows. The asuras are armoured (blue-iron lamellar armour, helmets) and carry spears, bows and shields, and they lose. Waddell shows massed cavalry and wounded figures.
- **Pixel motifs**: lamellar-armour wall pattern (rows of small rectangles), banners and victory standards (dhvaja), tree-trunk pillar, arrow-rain particles, fortress gate.

### 2.5 Gods (devas)
- **Palaces on Mount Meru** [seen: W45161 top; WGouache top]: stacked pagoda roofs (gold or yellow tiles, red pillars, white walls), **lapis-blue tiled courtyards** (a blue grid with white grout, WGouache), stepped terraces, **white elephant (Airāvata)**, lotus pools with swimming figures, dancing goddesses, and flying deities with fluttering scarves [seen: WGouache top-left sky].
- **Decline-of-the-god motif** (textual): a god nearing death sees his garlands wither and his body begin to smell, and his companions abandon him. This fits the "melting" feedback-buffer render, with the palace decaying.
- **Pure-land analogue** [seen: `met_72419_amitabha_sukhavati.jpg`]: a dark teal sky, a **jewel tree hung with pink and white flowers and pendant streamers**, a square walled lotus pond with gates, and crowds of seated figures.
- **Pixel motifs**: lapis tile floor, gold roof-tile ceiling, red pillar plus white wall, jewel-tree pillar, pink cloud scroll.

### 2.6 Humans
- **Life cycle** [seen: WGouache upper-left; W45161; Waddell]: birth and nursing, ploughing with yoked oxen or dzo, riders on horseback, trade, a **monk teaching**, a **funeral procession with a parasol** and a **cremation pyre**, illness, and old age. Settlements are **whitewashed flat-roof Tibetan houses** with dark window frames, beside temples with gilt finials and stupas.
- **Pixel motifs**: whitewash wall with a trapezoid black window frame and a red lintel band, a red-ochre (kemar) monastery parapet band, prayer flags in five colours, stupa sprite, fields in strips.

### 2.7 Outside the wheel: bardo and finale
- **Bardo**: there is no wheel here. Depictions of the 42 peaceful and 58 wrathful deities are mandala-like assemblies in rainbow-banded halos (link-only; see HAR). For the game, use a void, coloured lights and rainbow bands (§3.4).
- **Bodhi tree and Mara's army** [seen: `wellcome_V0046085_buddha_resisting_mara_lithograph.jpg`, which is Sri Lankan, not Tibetan; use it for the army's roster, not the style]:
  - the Buddha seated on a lotus under a large **pipal (bodhi) tree with heart-shaped leaves**;
  - Mara's army of **animal-headed warriors** (leopard, boar, lion and elephant heads) and blue-, green- and white-skinned demons with **fangs and goggle eyes**, swinging clubs, swords, bows, axes, discs and tridents;
  - **their weapons dropped and broken on the ground** in front of the Buddha;
  - devas watching from the clouds.
- In the Tibetan telling, the Buddha **touches the earth** (bhūmisparśa mudrā) and the earth goddess witnesses. Arrows turn into flowers.

---

## 3. Colour practice

### 3.1 Pigments and their roles

Pigment identities are from technical studies ([JAIC 1986](https://cool.culturalheritage.org/jaic/articles/jaic25-02-005.html); [Heritage 2022](https://mdpi.com/2571-9408/5/4/148); [Heritage Science 2014](https://link.springer.com/article/10.1186/s40494-014-0021-2)) and Jackson & Jackson.

| Pigment | Tibetan (approx.) | Gives | Use in paintings | Proposed hex (fresh / aged) |
|---|---|---|---|---|
| Azurite | mthing | deep blue; ground finer for light blue | skies, blue deities, water. Laid down first (sky first) | `#24519a` / `#2c546f` |
| Lapis lazuli (ultramarine) | mu men | intense violet-blue | rare and costly. Mostly manuscripts and fine work (Met 838013 is listed as lapis) | `#0e1f7a` (WGouache sky measured `#011578`) |
| Malachite | spang ma | green; ground finer for pale green | hills, foliage, haloes | `#3c8a5c` / `#1f6b49` (WMandala) |
| Cinnabar / vermilion | mtshal | scarlet red | robes, borders, flames | `#cf3a2c`, `#a7261e` (W45161 measured) |
| Minium (red lead) | li khri | orange | flames, robes, borders | `#e2682b` (WGouache border measured `#e2681b`) |
| Orpiment | ba bla | lemon-gold yellow (toxic arsenic sulphide) | yellow deities, highlights | `#e8b23a` |
| Gold (shell gold, burnished with a stone) | gser | metallic | **laid last**: flat gold, then fine gold lines (*ser ri*) on brocade, flowers, leaves and rocks | `#c8962e` base, `#f2d27a` highlight |
| Indigo | rams | blue-black dye | **outlining** and shading of blue and green areas. Mixed with orpiment it makes a green (Nepal) | `#1b2a4a` |
| Lac | rgya skyegs | brownish crimson dye | **outlining** and shading of reds and skin | `#5a1e1a` / `#8a2f28` |
| Chalk / kaolin white | ka rag | white | grounds, white deities, cloud bodies | `#f3ebdc` |
| Carbon black | snag tsha | black | **hair and eyes only** | `#14121a` |
| Ochres, earths | — | browns, tans | earth, skin, preta land | `#a8714a`, `#6b4630` |

**Order of application** ([JAIC](https://cool.culturalheritage.org/jaic/articles/jaic25-02-005.html)): sky, then background, then foreground, then figures. The figure colours go dark blue → light blue → green → light green → light orange → pink → deep orange → red → yellow → skin → white → flat gold. Then outlining (*ri mo*), then shading (*dang*, wet-blend or **dry stippling**), then fine gold lines, then burnishing.

**Dry shading is stippling.** Tone is built up by the spacing of strokes or dots, which is effectively ordered dithering. The Hell profile's Bayer dither is historically apt.

### 3.2 The five Buddha families

Directions follow the standard Vairocana-centred scheme. Some tantras swap the centre and east (for example, Akshobhya at the centre is blue and Vairocana in the east is white).

| Family | Buddha | Colour | Direction | Element | Poison → wisdom | Tsakali [seen] |
|---|---|---|---|---|---|---|
| Buddha | Vairocana | white | centre | space | ignorance → dharmadhātu | white body on red ground; rainbow arch |
| Vajra | Akṣobhya | blue | east | water | anger → mirror-like | deep blue body (`met_54678`) |
| Ratna | Ratnasambhava | yellow | south | earth | pride → equality | yellow body (`met_61707`) |
| Padma | Amitābha | red | west | fire | desire → discriminating | red body (`met_61708`) |
| Karma | Amoghasiddhi | green | north | air | jealousy → all-accomplishing | green body (`met_61709`) |

**Rainbow nimbus** [seen: all five tsakali, and `met_838013`]: an arch of concentric bands in roughly red → orange → yellow → green → blue (inner to outer varies), each band about the same width, behind the figure. All five tsakali have **brick-red grounds, dark blue-black upper corners and a lotus or lion throne**. At 32 px this is 5 bands of 1–2 px each and reads very well.

### 3.3 Mandala gate and quadrant colours
- **Textbook scheme**: the east is painted at the **bottom**, and the quadrants follow the family colours (east white or blue, south yellow, west red, north green, centre blue or white).
- **WMandala, as I saw it**: centre deep lapis disc; 8-petal lotus with yellow at the top, red at the right, green at the bottom and white at the left; palace quadrants in the same arrangement (top yellow, right red, bottom green, left white). That is the textbook clockwise order white → yellow → red → green, but **rotated so white (east) is on the left**, not the bottom. So conventions vary in practice.
- **Jñānaḍākinī (`met_37802`)**: red, orange, white-pink and blue-grey quadrants. It is a Sakya painting with its own scheme.
- **Rule for the builder**: keep the clockwise sequence (white → yellow → red → green) and choose the orientation per level.

### 3.4 Bardo lights (Bardo Thödol, peaceful days)

Per the Karma Lingpa text in the Fremantle/Trungpa and Dorje translations, as tabulated by the [Tibetan Buddhist Encyclopedia](https://tibetanbuddhistencyclopedia.com/en/index.php?title=The_Bardo_of_Dharmata). **Translations differ on some dull-light colours** (noted after the table).

| Day | Buddha (body colour) | Dazzling wisdom light (the way out) | Dull "comfortable" light (the trap) → realm |
|---|---|---|---|
| 1 | Vairocana (white; some editions blue) | **blue**, dharmadhātu wisdom, "so piercing the eyes cannot bear it" | dull **white** → gods |
| 2 | Vajrasattva-Akṣobhya (blue) | **white**, mirror-like wisdom | dull **smoky / grey** → hells |
| 3 | Ratnasambhava (yellow) | **yellow**, wisdom of equality | dull **bluish** → humans |
| 4 | Amitābha (red) | **red**, discriminating wisdom | dull **yellow** → pretas |
| 5 | Amoghasiddhi (green) | **green**, all-accomplishing wisdom | dull **red** → asuras |
| 6 | all five families together | the five lights at once, as **rainbow bands** | the six dull lights together. The animals' light is **green** (named only in the day-6 list) |

Variants:
- Evans-Wentz (1927) gives the asuras' dull light as green.
- One Trungpa-edition note has the pretas' light as red rather than yellow.
- Pick one edition and cite it in-game. The table above is the commonest modern reading.

Design consequences:
- **The liberating light should feel hostile**: over-bright, saturated, hard-edged, painful (bloom, clipping, shaking).
- **The trap light should feel cosy**: low saturation, warm or soft, pleasant.
- If the game has a "white light" and a "warm light", note that dull *white* is the god-realm trap on day 1. So a soft white glow can also be a lure. The **hard blue or white glare** is the true path.
- Palette entries: wisdom lights `#1f4dff`, `#f8f8ff`, `#ffd23a`, `#ff2a1a`, `#18e070`. Dull lights:

| Realm | Dull light |
|---|---|
| god | `#d8d6cc` |
| hell | `#6e6a66` |
| human | `#7d8fb0` |
| animal | `#7c9a76` |
| preta | `#c9b56a` |
| asura | `#b06a5e` |

### 3.5 Palettes (hex)

Swatches: `media/visual/_palette_swatches.png`.

**Master thangka palette (32).** "Fresh pigment" reconstructions; the measured aged values are in §3.6.

| # | Name | Hex | # | Name | Hex |
|---|---|---|---|---|---|
| 0 | ink_black (hair/eyes) | `#14121a` | 16 | orpiment | `#e8b23a` |
| 1 | indigo_ink (cool outline) | `#1b2a4a` | 17 | yellow_pale / flame core | `#faeab8` |
| 2 | lac_ink (warm outline) | `#5a1e1a` | 18 | gold | `#c8962e` |
| 3 | lac_red | `#8a2f28` | 19 | gold_hi | `#f2d27a` |
| 4 | lapis_deep | `#0e1f7a` | 20 | ochre_gold_shadow | `#8a6420` |
| 5 | azurite | `#24519a` | 21 | lotus_pink | `#e8a4a0` |
| 6 | azurite_light | `#5b86b8` | 22 | skin_light | `#d9b48a` |
| 7 | sky_pale | `#a9c3d8` | 23 | skin_brown | `#a8714a` |
| 8 | malachite_deep | `#1f5a3c` | 24 | umber | `#6b4630` |
| 9 | malachite | `#3c8a5c` | 25 | earth_dark | `#3a2a20` |
| 10 | malachite_light | `#7fbf8a` | 26 | chalk_white | `#f3ebdc` |
| 11 | teal_shadow | `#2b4a4c` | 27 | ivory_aged | `#cfc3ae` |
| 12 | cinnabar_deep | `#a7261e` | 28 | smoke | `#8c8a86` |
| 13 | vermilion | `#cf3a2c` | 29 | smoke_dark | `#4a4744` |
| 14 | minium_orange | `#e2682b` | 30 | celadon (cloud shade) | `#b9d6c8` |
| 15 | orange_light | `#f0a25a` | 31 | brocade_maroon | `#2a1416` |

**Per-realm sub-palettes.** Each lists the sage colour and the ground colour as the tradition paints them (from my observation of WGouache and W45161).

| Realm | Palette (dark → light where sensible) | Sage colour | Ground / dominant field |
|---|---|---|---|
| **Hell** (15) | `#0c0a0e #2a1416 #5a1e1a #a7261e #cf3a2c #e2682b #e8b23a #faeab8 #4a4744 #8c8a86 #1b2a4a #395064 #5d76a3 #a9c3d8 #f3ebdc` | smoke/black-brown Dharmarāja; Yama dark blue `#1b2a4a` in a red/orange flame aureole | Hot hells: black-red flame ground (WGouache) or **ochre-yellow** (W45161). Cold hells: blue-grey `#5d76a3` to white. Iron courts: blue-grey `#395064` |
| **Preta** (13) | `#1a1512 #3a2a20 #543a26 #835739 #ce9e6d #e9d3a6 #f3ebdf #c9bfb0 #29535f #a7261e #e2682b #e8b23a #d8c27a` | red Jvālamukha `#a7261e` | dark brown barren rock `#543a26`/`#835739`, parched ochre `#ce9e6d`, pale ghost bodies `#f3ebdf`, teal shadows `#29535f` (measured) |
| **Animal** (14) | `#10202e #1d3745 #255073 #456e90 #6991b3 #f3ebdc #1f5a3c #3c8a5c #7fbf8a #6d583b #ae7b55 #debd7e #24519a #7aa86a` | blue Sthirasiṃha `#24519a` | lapis and azurite sea with white wave combs; malachite and ochre land |
| **Asura** (14) | `#121a19 #192523 #214a5e #4f839a #493627 #734a34 #b25b38 #a7261e #d9a92e #f2d27a #1f5a3c #3c8a5c #e2682b #dedad0` | green Vemacitra `#3c8a5c` in iron-blue armour `#214a5e` | dark teal and umber battlefield (measured `#192523`, `#493627`), gold tree trunk `#d9a92e`, orange fruit |
| **God** (14) | `#f8f4ea #f3ebdc #faeab8 #f2d27a #c8962e #1f3f9a #3a64c0 #8fb0e0 #cf3a2c #e8a4a0 #3c8a5c #7fbf8a #b9d6c8 #d8d2c8` | white Indra `#f8f4ea` | lapis-tiled courts `#1f3f9a`/`#3a64c0` with white grout, gold roofs, vermilion pillars, pink clouds |
| **Human** (16) | `#14121a #24519a #a9c3d8 #f3ebdc #cfc3ae #3c8a5c #7fbf8a #1f5a3c #8a2f28 #5a1e1a #e8b23a #c8962e #a8714a #d9b48a #6b4630 #b8c8e8` | yellow Śākyamuni `#e8b23a` | green hills, whitewash `#f3ebdc`, maroon robes and kemar parapets `#8a2f28`, azurite sky |
| **Bardo** (14) | `#05060c #0b0f22 #1b2a4a` (void) + wisdom `#1f4dff #f8f8ff #ffd23a #ff2a1a #18e070` + dull `#d8d6cc #6e6a66 #7d8fb0 #7c9a76 #c9b56a #b06a5e` | the five families (§3.2) | black-indigo void |

**Dog view (blue-yellow dichromacy)**: collapse the red/green axis. Map reds, oranges and greens to a yellow-olive ramp (`#3a3420 #7a6c3a #c8b45a #efe2a0`) and keep the blue ramp (`#14204a #3a5aa0 #8fa8e0`).

**Bat echolocation view**: take the Hell indigo/lac outline colours as edge lines on `#05060c`, with outlines drawn in `#8fb0e0` or `#f3ebdc`. Thangka line drawings (the Waddell sketch) are the natural reference: monochrome line art on a field.

### 3.6 Palettes extracted from the public-domain paintings

k-means in RGB on downsampled crops, ordered by pixel share. "Sat" runs keep only pixels with saturation > 0.30 plus near-blacks and near-whites. These are **aged, varnished, photographed** colours, darker and browner than fresh pigment. Use them as "antique" variants or to check the reconstructions. Script: k-means++ with 25 iterations on a ≤220 px thumbnail.

- **WGouache, gods (top wedge), sat**: `#efe7dd #1a302f #805234 #523b25 #93714d #d25e3d #426778 #b88d6b #c69a34 #d8b583`
- **WGouache, asuras (upper right), sat**: `#192523 #493627 #214a5e #734a34 #b25b38 #b7855a #f6efe4 #4f839a #dedad0 #e1bf7f`
- **WGouache, humans (upper left), sat**: `#5b4334 #252520 #dec188 #a3553b #f8f4e9 #224d50 #dfddd3 #a18e61 #cd895d #617966`
- **WGouache, animals (lower left), sat**: `#6d583b #ae7b55 #342b21 #e0ded4 #f7f3e8 #255073 #1d3745 #456e90 #debd7e #6991b3`
- **WGouache, pretas (lower right), sat**: `#202523 #29535f #835739 #543a26 #c05930 #928169 #ce9e6d #f3ebdf #e6a72f #e3d8cb`
- **WGouache, hell (bottom), sat**: `#211e1c #503224 #7f4330 #c1543a #e9e1da #91694d #c28560 #284764 #5d76a3 #d8b287`
- **WGouache, hub**: `#1d1b16 #4a3324 #79523d #234442 #e0ded9 #be7958 #2e5a7d #638aa6`
- **WGouache, Yama arm, sky and border**: `#011578 #011e8c #523b2a #e2681b #edd39c #714a31 #372517 #9f6741`
- **W45161, whole wheel, sat**: `#c1995b #a08c58 #ddb263 #826b41 #c2ac74 #af713c #e7c889 #c98f3e #4f5b30 #9e502a #a7261e #783b23 #cb3931 #6a884a`. Golden-ochre overall, with red spokes.
- **W45161, Yama's head**: `#9a5224 #7c391c #cdab72 #695c38 #b36d32 #c9934c #9a7d55 #9e2b20 #4d381e #e8c690`
- **W45161, silk brocade mount**: `#fad57c #fbe38b #f5c46c #e6ad5b #e2343c #c79451 #c0212b #e87855`. Gold and red silk; use it for HUD frames.
- **WMandala, sat**: `#e5ddd0 #1f6b49 #111922 #b93f2d #bd8662 #38855c #092b71 #c96641 #d3a681 #e9be51 #8c5945 #46608e #71a273 #4e3c34`
- **Jñānaḍākinī mandala (Met 37802), sat**: `#a25141 #8f6f57 #795e4c #995d53 #b45c43 #a86b4f #a23f34 #982f2e #a77762 #8c5248 #bb7650 #61453e #85423b #bb9077`. Red-dominant Sakya.
- **Blue-green landscape thangka (Met 37827), sat**: `#af734f #bd855b #a58465 #906d50 #cd814e #947b5d #b49071 #caa767 #da9669 #73694d #c89e81 #587a8b #445d6d #dcdaca`. The greens read greyed in the photo; the eye sees them as malachite.
- **Tsakali (5 cards, Met 54678/61706–09), typical**: `#a54835 #353534 #3f4c4c #804239 #daae4d #be8b46 #5c6b6e`. Brick-red ground with dark corners.
- **Prajñāpāramitā leaf (Met 838013; medium given as lapis, cinnabar, indigo, orpiment, gold), sat**: `#d46c59 #bb5e4f #918853 #e2af74 #9c4e45 #2a6e97 #764640 #416682 #eaa351 #4f7e99`
- **Mahākāla (Met 37808), sat**: `#a86345 #a1503d #8b5948 #a17c61 #8d6e55 #ba784b #294059 #a98332 #6d5241 #bd966e #3e5a6c #947435`
- **Mara's Battle lithograph (Sri Lanka), sat**: `#53321b #2c2d18 #4c5125 #7c451d #101211 #0e384c #67443a #977121 #706140 #8b504e #9d6c61 #ba9123`

---

## 4. Drawing conventions that survive low resolution

| Convention | What it looks like [seen] | 64×64 tile | 32 px sprite |
|---|---|---|---|
| **Indigo / lac outline** | all paintings; never black | yes: 1 px on motif edges | **essential**: 1 px, coloured by the area it bounds |
| **Flat colour fields + edge shading** | the tsakali; WMandala quadrants | yes: one fill plus a 2–4 px darker band on the inner edge (or Bayer dither for Hell) | yes: 1 px darker rim on the shadow side |
| **Gold line work** (*ser ri*) | gold scrolls on WMandala's green court; gold on Mahākāla's flames, jewellery and brocade | yes: 1 px gold scroll pattern over a flat field reads as "brocade" | sparingly: 1–2 gold pixels for crown, earrings and hems |
| **Cloud scrolls** (Chinese *ruyi* clouds) | W45161's top band of cream curls on blue; 37827's white clouds with blue scalloped undersides; pink clouds | **yes**: a strong sky or ceiling tile. Lobed white shapes with a 1-px blue or pink lower contour | as a 16–24 px platform cloud under flying figures |
| **Flame aureole** (prabhāmaṇḍala) | Mahākāla: orange and red tongues that curl outward, each with a darker core line and gold edge; Yama Dharmarāja in WGouache | flame-scroll wall for Hell and the asura forge | **yes**: a ring of 6–10 hooked tongues in 3 tones (`#a7261e`, `#e2682b`, `#e8b23a`) behind wrathful sprites; can animate by cycling the palette |
| **Halo + mandorla** (peaceful figures) | 37827: green head halo, dark blue body nimbus with gold rays, orange rim | — | yes: circle behind the head plus an oval behind the body, 2–3 flat colours |
| **Rainbow light** | tsakali arches; leaf 838013 | rainbow-band arch for gateways | yes: 4–5 concentric 1 px bands |
| **Lotus throne** | 37827: a single row of blue petals with pink tips; Mahākāla: red, blue and green petals | as a floor-edge frieze | **yes**: 3–5 scalloped petals, 6–8 px tall, under any sacred figure (never under enemies) |
| **Brocade borders** | Wellcome thangka mounts: wide maroon outer, gold silk band, red silk inner band; Met Mahākāla: navy outer, yellow, then orange-red | **yes**: the frame for wall panels, doors and the HUD. Repeat an 8×8 motif (roundel, cloud or flower) in a lighter tone of the band colour | — |
| **Blue-green mountains** (Chinese *qinglü*) | 37827: rounded malachite hills with darker tops and lighter bases, outlined; rocky outcrops in blue and green steps; waterfall | **yes**: horizon skybox strip and rock walls (Human and Animal realms) | — |
| **Stepped multicolour gate bands** | WMandala gates: horizontal stacked stripes in red, yellow, green, blue and white over a black arch with hanging gold garlands | **yes**: perfect 64×64 door tile | — |
| **Iconometric grid** (*thig tshad*) | figures are measured in face-lengths on a grid. Peaceful Buddhas are about 10 face-lengths (125 "finger" units, *sor*). Wrathful protectors are about 8. Squat wrathful forms such as Mahākāla are about 6 (Jackson & Jackson; check the edition) | — | at 32–48 px: **peaceful = slim, head ≈ 1/6–1/8 of seated height**; **wrathful = squat, head ≈ 1/4–1/5, wide stance**. This single proportion switch separates the classes |

**Sky and ground composition**: the paintings use a high horizon and stack everything vertically, with no perspective. For the FPS, use flat-colour skies (WGouache's ultramarine top half over a cream ground is a ready-made sky/floor split) and keep ceilings patterned rather than shaded.

---

## 5. Mandala geometry for level design

**Plan.** Seen in WMandala and Jñānaḍākinī; standard per Brauen and Leidy & Thurman. From outside in:

1. **Ring of fire**. In both mandalas this is a band of **multicoloured** scroll-flames (red, orange, green, blue and pink patches), not plain red. It represents the five wisdoms and burns away ignorance.
2. **Vajra fence**. A dark ring with gold vajras at intervals (WMandala: a thin black band with gold vajras).
3. **Eight charnel grounds**. Only in wrathful mandalas. Jñānaḍākinī has a dark navy ring full of tiny stupas, corpses, trees, beasts and yogis. WMandala has none.
4. **Lotus-petal ring**. Pink, blue and green petals in a row (WMandala).
5. **Palace courtyard**. WMandala has a green ground with gold scrollwork. Jñānaḍākinī has a dark ground with gold ritual objects, and **makara (sea-monster) heads** at the gate corners spouting scroll tails.
6. **Square palace**. It has walls in **five coloured stripes**, a jewelled net (garland band), and **four T-shaped gates**, one per side. Each gate has a stepped multi-band roof, with a **Dharma wheel flanked by two deer** above it (WMandala).
7. **Four coloured quadrants**. The triangles inside the walls take the direction colours (§3.3).
8. **Central lotus** (8 petals in the direction colours) and the **central deity disc**.

**East is the entrance.** The practitioner enters from the east. In paintings east is usually at the bottom, but WMandala rotates it.

**Grid translations**

- **A landmark room as a mandala.** Use a 15×15 or 21×21 tile square with a cross-shaped plan (the T-gates are 3-tile corridors with stepped jambs). The central 3×3 is the shrine. The four quadrants are floored in their direction colours, and the walls carry the five-stripe band. Circling it in the corridor clockwise (with the shrine on your right) is the correct circumambulation direction, so make the intended flow clockwise.
- **A whole level as a mandala.** Make concentric rings of zones:
  - fire ring = outer hazard loop (lava or flame floor);
  - vajra ring = a solid wall with 4 openings;
  - charnel ring = 8 pocket arenas (a natural place for fights);
  - lotus ring = a transition;
  - palace = the core.
  - The player enters by the east gate.
- **The wheel as a hub map.** The wheel's segments give a radial level-select or hub. The centre is the three-poisons room, six wedge corridors lead to the realms, the rim corridor has 12 nidāna alcoves, Yama's mouth is the top gate, and the pointing Buddha and moon sit outside the top-right corner as the exit.
- **Hell as a fortress.** Yama's court is an iron-walled square (WGouache) with flaming gates. It is a mini-mandala inverted: dark iron instead of five colours.

---

## 6. Per-asset suggestions

**Walls, floors, ceilings (64×64)**

| Realm | Walls | Floor | Ceiling / sky |
|---|---|---|---|
| Hell | iron plates with rivets and flame tongues licking up from the bottom 16 px; sword-leaf tree pillar; ice-peak wall (cold hell); skull-garland frieze (Yama's court only) | chalk-line grid on iron (bodies are cut along lines); ember dither | black-red smoke with flame scrolls; cold hell is grey-blue sky |
| Preta | cracked dark brown rock with crevices; dead roots | parched ochre cracks; dry riverbed pebbles | dusty ochre-grey haze |
| Animal | blue-green stepped rocks (*qinglü*); jungle leaves | wave-comb water (animated); grass tufts | malachite canopy / azurite sky with cloud scrolls |
| Asura | lamellar armour pattern; palisade; banner wall; gold tree-trunk pillar | trampled earth with arrow debris | dark teal sky with arrow-rain particles |
| God | white wall with red pillars and a gold roof-tile frieze; brocade wall panels; jewel-tree pillar; lotus-petal dado | **lapis tiles with white grout and gold dots at the corners** | gold roof coffers; pink and white cloud scrolls on a pale lapis sky |
| Human | whitewash with a trapezoid black window frame and red lintel; a kemar (red-ochre) parapet band; prayer-flag strings | stone flags; field strips | azurite sky with white clouds; blue-green mountains on the horizon |
| Bardo | none, or rainbow-band arches standing in void | dark mirror (reflects lights) | void with the dazzling and dull lights as billboards |
| Finale | bodhi tree trunk; Mahābodhi-style stepped stone with niches | earth (the earth goddess witnesses) | heart-leaf canopy with gold veins |

**Sprites (32–64 px)**
- **Demon (hell warden)**: animal-headed (ox, tiger, bird) or a squat fanged figure in green, orange or blue, with tiger-skin skirt and goggle eyes. Carries a saw, club or noose. 1-px lac outline. **No flame aureole**: that marks enlightened wrathful deities, not wardens. Squat 6-face proportion.
- **Hungry ghost**: pale belly-dominant silhouette with needle neck and a 2-px mouth flame, on spindly legs. Best as a pitiable non-hostile figure that wants food (see §7).
- **Lure figure**: a beautiful deva or devī in god-realm colours (white skin, gold and pink scarves fluttering in loops). Optionally it glows with the *dull* light colour of its realm (§3.4), which turns the bardo rule into a visual tell.
- **Messenger**: the realm's sage (§1.3) in its body colour, in a peaceful halo and mandorla on a lotus, slim 10-face proportion, with its implement. Never killable and never in the line of fire. Alternatively, use Avalokiteśvara as the Waddell drawing does (four-armed, white).
- **Asura soldier**: iron-blue lamellar armour, helmet, spear or bow and shield, dark green or blue skin, angry brows. Waddell has massed cavalry, so a horse variant is possible. Vaiśravaṇa (`met_854908`) and the guardian kings (`wellcome_V0018263`) are references for armour.
- **God**: a tall slim figure in white, gold and pink with fluttering scarves, crown and jewellery. Flying versions ride small cloud platforms.
- **Renunciant**: a monk or nun in maroon robe and saffron upper cloth (`#8a2f28`, `#e8b23a`), with shaven head, alms bowl, staff and mālā (prayer beads).
- **Mara's army**: hybrid animal-headed warriors (boar, leopard, lion, elephant), blue-, green- and white-skinned fanged demons, and Mara's daughters (seductresses) as a lure variant. On defeat, **weapons fall and become flowers** (lotus petals or blossom particles) instead of gibs.
- **White light (bardo)**: a hard-edged disc with a rainbow-band corona, maximum brightness, slightly painful (strobe, bloom, screen shake).
- **Warm light**: a soft round glow in the dull colour (e.g. `#c9b56a` preta-yellow or `#b06a5e` asura-red), slow pulse, gentle and inviting.
- **HUD face** (Doom-style status face): a protective-mask approach.
  - **Option A**: the player's own face, a plain human with a halo outline that darkens as karma worsens.
  - **Option B**: a small **Yama mask** in the HUD frame (W45161's red, three-eyed face with skull crown is iconic at 24×24), reacting with eye shifts. Keep it a *frame* (Yama holds the world), not "you are Yama".
  - Frame the HUD in brocade (gold and red silk palette from W45161's mount).

---

## 7. Sensitivity: respectful and accurate

- **Never enemies**:
  - Buddhas (the six munis, five families, Śākyamuni);
  - bodhisattvas (Avalokiteśvara, Mañjuśrī, Tārā);
  - **wrathful enlightened protectors** (Mahākāla, Palden Lhamo, Yamāntaka, Vajrabhairava). They look demonic but are *enlightened* defenders; shooting them is like shooting angels.
  - **Yama holding the wheel** symbolises impermanence/death. In this game he works best as the *world frame* (the HUD, the level boundary, the level-select hub), not as a boss to kill.
  - Yama Dharmarāja as judge in the hell court should be an encounter, not a target.
- **Fair targets**:
  - **Hell wardens** (the texts often describe them as projections of the dead person's own karma, not real beings, which makes "fighting your own karma" lore-consistent);
  - **Mara's army** (the canonical antagonists of the enlightenment story);
  - asura soldiers in the war of the asura realm (the player *is* in that realm's logic);
  - abstract manifestations of the three poisons (pig, rooster, snake as symbolic bosses: fine as symbols, but don't make them gore).
- **Hungry ghosts** are objects of compassion. Feeding them (water and torma offerings) is a real Tibetan practice. Shooting them works against the game's own theme; consider a "feed" verb instead, or have them flee.
- **Finale**: in the source story the Buddha defeats Mara by **touching the earth**, not by violence. The arrows and weapons turn to flowers. A strong finale might have the player stop shooting, sit and endure, with the attacks turning to petals.
- **Placement and feet**:
  - Sacred images (Buddhas, sacred letters, mantras, scripture) should never be placed on **floor tiles**, doormats, bullet decals or anything walked on or shot through.
  - Keep them **high** on walls, in niches, on altars.
  - Don't place them below the player's feet or in "toilet/gore" contexts.
  - Don't point feet at them (avoid sprites of characters with soles toward a Buddha).
  - Don't use Tibetan script decoratively unless it is a real, correct phrase. Never invent fake script. Never put mantras on floors or weapons.
- **Depicting the Buddha** is normal in Tibetan art (unlike aniconic traditions), but there are conventions:
  - follow the proportion grid (no caricature);
  - always give a halo and seat (lotus or throne);
  - never cut off heads at frame edges;
  - never damage or bloody the image;
  - never place him as decoration on targets.
- **Avoid trampled Hindu deities.** Several protector images (e.g. `met_37808` Mahākāla) trample an elephant-headed figure (Vinayaka/Gaṇeśa). Don't reproduce this. Ganesha is worshipped today.
- **Brocade swastikas** (*yungdrung*, seen on the W45161 mount) are auspicious in Tibetan use but will be misread by many players. Use roundels, double-dorje or endless-knot motifs instead.
- **Clockwise**: circumambulation and prayer-wheel turning are clockwise (Bon is counter-clockwise). If the game has prayer wheels or stupas, spin them clockwise.
- **Don't flatten the tradition into "exotic hell art".** Hell scenes are a teaching on karma, and the same paintings show the way out (the pointing Buddha, the moon). Keep a visible exit or teacher in every realm. That is also the iconographic logic of the six munis.

---

## 8. Annotated bibliography

**Museum collections and image sources**
- Wellcome Collection, Tibetan paintings (many PDM). The wheels of life used here: [prukyx7k](https://wellcomecollection.org/works/prukyx7k), [yan4zkwn](https://wellcomecollection.org/works/yan4zkwn) and [jzbgkq4r](https://wellcomecollection.org/works/jzbgkq4r) (the Waddell drawing). The best free source of full wheels.
- The Met Open Access. The [tsakali set](https://www.metmuseum.org/art/collection/search/61706), [Mandala of Jnanadakini](https://www.metmuseum.org/art/collection/search/37802), [Mahakala](https://www.metmuseum.org/art/collection/search/37808), [Cosmological Mandala with Mount Meru](https://www.metmuseum.org/art/collection/search/39738) and [Sukhavati](https://www.metmuseum.org/art/collection/search/72419). The Met holds no bhavacakra with an image in its open-access set.
- Rubin Museum, [Wheel of Life C2006.66.131](https://rubinmuseum.org/collection/c2006-66-131/), and [A Visual Explanation of Buddhist Cosmology](https://rubinmuseum.org/projecthimalayanart/?p=170). Link only (not open-licensed).
- Himalayan Art Resources: [Wheel of Life item 86935](https://www.himalayanart.org/items/86935), [Six Sages set 6930](https://www.himalayanart.org/search/set.cfm?setID=6930), plus related sets [6911](https://www.himalayanart.org/search/set.cfm?setID=6911) and [6915](https://www.himalayanart.org/search/set.cfm?setID=6915). The largest iconographic database. Link only.
- Wikimedia Commons, [Category:Bhavacakra](https://commons.wikimedia.org/wiki/Category:Bhavacakra) (52 files, including Bhutanese dzong murals at Paro, Punakha and Trongsa). The Commons API was rate-limiting this session, so per-file licences were not verified; **link only**.
- Other wheels (link only): [Philadelphia Museum of Art 58639](https://philamuseum.org/collection/object/58639), [Freer/Sackler S2020.5.18](https://asia.si.edu/explore-art-culture/collections/search/edanmdm:fsg_S2020.5.18) (check Smithsonian Open Access CC0 status before use), [BAMPFA](https://bampfa.org/node/209885), [V&A O73022](https://api.vam.ac.uk/v2/object/O73022).

**Scholarship**
- David P. Jackson and Janice A. Jackson, *Tibetan Thangka Painting: Methods and Materials* (Serindia, 1984; rev. 1988/2006). The standard source on the iconometric grid, pigments, shading and gold. Use it to check the face-length proportions in §4.
- Stephen F. Teiser, *Reinventing the Wheel: Paintings of Rebirth in Medieval Buddhist Temples* (University of Washington Press, 2006). The history of the wheel from the Vinaya instructions through Ajantā, Dunhuang and Dazu to Tibet; the source for variant structures (five and six realms).
- Robert Beer, *The Encyclopedia of Tibetan Symbols and Motifs* (Shambhala/Serindia, 1999), and *The Handbook of Tibetan Buddhist Symbols* (2003). Line drawings of clouds, flames, lotuses, rocks, water, ornaments, weapons and mandala parts. **The single most useful book for the pixel artist.**
- L. Austine Waddell, *The Buddhism of Tibet, or Lamaism* (1895), p. 108. Reproduces and explains the Wellcome Waddell wheel. Public domain and on archive.org.
- Francesca Fremantle and Chögyam Trungpa, *The Tibetan Book of the Dead* (Shambhala, 1975). Gyurme Dorje (trans.), Graham Coleman and Thupten Jinpa (eds.), *The Tibetan Book of the Dead: First Complete Translation* (Penguin, 2005). W.Y. Evans-Wentz (ed.), 1927. The colour assignments of the bardo lights differ between them (§3.4).
- Martin Brauen, *The Mandala: Sacred Circle in Tibetan Buddhism* (1997), and Denise Patry Leidy and Robert Thurman, *Mandala: The Architecture of Enlightenment* (1997). Mandala palace plans and rings.
- "Notes on the Technique of Tibetan Thangkas", *JAIC* 25(2), 1986, pp. 97–103, [online](https://cool.culturalheritage.org/jaic/articles/jaic25-02-005.html). Order of application, indigo and lac outlines, no black outlines, dry and wet shading, gold.
- Pigment analyses: *Heritage* 5(4), 2022, [MDPI](https://mdpi.com/2571-9408/5/4/148) (18th-century thangka: cinnabar/vermilion, minium, iron oxide, malachite, azurite, indigo, Indian lac); *Heritage Science* 2014, [doi:10.1186/s40494-014-0021-2](https://link.springer.com/article/10.1186/s40494-014-0021-2).
- Tibetan Buddhist Encyclopedia, [The Bardo of Dharmata](https://tibetanbuddhistencyclopedia.com/en/index.php?title=The_Bardo_of_Dharmata). A day-by-day table of the lights.
- [Wikipedia: Bhavacakra](https://en.wikipedia.org/wiki/Bhavacakra). Nidāna symbols and structure overview (secondary, but accurate on the basics).

---

## 9. Machine-readable palettes

```json
{
 "master": {"ink_black":"#14121a","indigo_ink":"#1b2a4a","lac_ink":"#5a1e1a","lac_red":"#8a2f28","lapis_deep":"#0e1f7a","azurite":"#24519a","azurite_light":"#5b86b8","sky_pale":"#a9c3d8","malachite_deep":"#1f5a3c","malachite":"#3c8a5c","malachite_light":"#7fbf8a","teal_shadow":"#2b4a4c","cinnabar_deep":"#a7261e","vermilion":"#cf3a2c","minium_orange":"#e2682b","orange_light":"#f0a25a","orpiment":"#e8b23a","yellow_pale":"#faeab8","gold":"#c8962e","gold_hi":"#f2d27a","ochre_gold_shadow":"#8a6420","lotus_pink":"#e8a4a0","skin_light":"#d9b48a","skin_brown":"#a8714a","umber":"#6b4630","earth_dark":"#3a2a20","chalk_white":"#f3ebdc","ivory_aged":"#cfc3ae","smoke":"#8c8a86","smoke_dark":"#4a4744","celadon":"#b9d6c8","brocade_maroon":"#2a1416"},
 "hell":   ["#0c0a0e","#2a1416","#5a1e1a","#a7261e","#cf3a2c","#e2682b","#e8b23a","#faeab8","#4a4744","#8c8a86","#1b2a4a","#395064","#5d76a3","#a9c3d8","#f3ebdc"],
 "preta":  ["#1a1512","#3a2a20","#543a26","#835739","#ce9e6d","#e9d3a6","#f3ebdf","#c9bfb0","#29535f","#a7261e","#e2682b","#e8b23a","#d8c27a"],
 "animal": ["#10202e","#1d3745","#255073","#456e90","#6991b3","#f3ebdc","#1f5a3c","#3c8a5c","#7fbf8a","#6d583b","#ae7b55","#debd7e","#24519a","#7aa86a"],
 "asura":  ["#121a19","#192523","#214a5e","#4f839a","#493627","#734a34","#b25b38","#a7261e","#d9a92e","#f2d27a","#1f5a3c","#3c8a5c","#e2682b","#dedad0"],
 "god":    ["#f8f4ea","#f3ebdc","#faeab8","#f2d27a","#c8962e","#1f3f9a","#3a64c0","#8fb0e0","#cf3a2c","#e8a4a0","#3c8a5c","#7fbf8a","#b9d6c8","#d8d2c8"],
 "human":  ["#14121a","#24519a","#a9c3d8","#f3ebdc","#cfc3ae","#3c8a5c","#7fbf8a","#1f5a3c","#8a2f28","#5a1e1a","#e8b23a","#c8962e","#a8714a","#d9b48a","#6b4630","#b8c8e8"],
 "bardo":  {"void":["#05060c","#0b0f22","#1b2a4a"],
            "wisdom":{"blue_vairocana":"#1f4dff","white_akshobhya":"#f8f8ff","yellow_ratnasambhava":"#ffd23a","red_amitabha":"#ff2a1a","green_amoghasiddhi":"#18e070"},
            "dull":{"god":"#d8d6cc","hell":"#6e6a66","human":"#7d8fb0","animal":"#7c9a76","preta":"#c9b56a","asura":"#b06a5e"}},
 "sage_colours": {"god":"#f8f4ea","asura":"#3c8a5c","human":"#e8b23a","animal":"#24519a","preta":"#a7261e","hell":"#4a4744"},
 "dog_view": ["#14204a","#3a5aa0","#8fa8e0","#3a3420","#7a6c3a","#c8b45a","#efe2a0"]
}
```
