# Wheel: the god realm art bible ("a thangka made real")

Audience: the technical artist and the programmers building rung 6 (Gods) on the Forward+ tier
(`docs/FIDELITY.md`). This brief turns texts and paintings into **buildable primitives**, a
lighting rig, three hero vistas and a list of what to avoid.

It does not repeat `visual.md` (bhavacakra iconography, pigments, palettes for the grid tiers) or
`literature.md` (the god-realm doctrine, the five signs per Itivuttaka 83 and Patrul, the
Itivuttaka "humanity is felicity" exit). Read those first; this brief builds on them.

Reference images are in `docs/research/media/heaven/` (24 files, CC0 or PDM; see `LICENSES.md`).
Tags used below:
- **[seen: file]**: I looked at the image myself, usually at a crop.
- **[read: source, page]**: quoted from a public-domain scan I read for this brief.
- **[read, in copyright]**: read, quoted briefly for reference only, not for in-game text.
- **[remembered]**: from memory of a source I did not open this session; verify before relying on it.

---

## 0. The ten things that matter most

1. **Heaven's materials follow a written grammar, and it is procedural.** The Larger
   Sukhāvatīvyūha gives a tree as seven parts (root, trunk, branch, twig, leaf, flower, fruit)
   over seven gems, with the gem *rotated by one* per part and per tree [read, SBE 49 pp. 34–35].
   The Mahāsudassana Sutta pairs palms the same way: gold trunk with silver leaves, silver trunk
   with gold leaves [read, SBE 11 p. 250]. The Vaijayanta palace pairs gold staffs with jewel
   banners and jewel staffs with gold banners [read, Burlingame 1921 vol. 1 pp. 319–320].
   `material = GEMS[(part + tree_index) % 7]` is in the source. Build it literally (§3, P1).
2. **There is no sun.** Sukhāvatī has "no mention ... of fire, sun, moon, planets ... or of
   blinding darkness ... even of day and night" [read, SBE 49 p. 43]. Thangkas have no cast
   shadows and no light direction. So the god realm gets **no shadow-casting key light**. Light
   comes from the things themselves: lotuses, jewels, bodies, the ground (§4).
3. **Gods cast no shadow, don't sweat, don't blink, and don't touch the ground.** The classic
   Indian list: the gods appear "unmoistened with perspiration, with winkless eyes, and unfading
   garlands, unstained with dust, and staying without touching the ground", while the human
   "stood revealed by his shadow" [read, Ganguli, *Vana Parva* LVII, p. 171]. Every one of these
   is a render flag, and the **decay is the flags switching back** (§7).
4. **The flower carpet runs on a clock, and the clock can fail.** Winds bring a carpet of
   flowers "seven fathoms deep" that sinks four inches under the foot and springs back. When the
   forenoon is over the flowers "vanish without leaving anything behind", and fresh ones fall, six
   times a day and night [read, SBE 49 pp. 42–43]. A renewing carpet that stops renewing (and
   starts to wilt) is the merit clock made visible.
5. **The painters drew jewel trees as living trees hung with jewellery, not as crystal
   sculptures.** In the Tibetan Sukhāvatī the tree is green with pink-white peony blossom. The
   jewels are *hangings*: festoons, pendant tiered lanterns, streamers and loops of pearls
   [seen: met_72419 detail]. In the Taima mandalas the trees are cones of stacked red-and-green
   tufts [seen: met_39669 detail]. The texts say "made of gold, beryl, crystal". Build to the
   texts' materials and the paintings' silhouettes (§2.2).
6. **Water is gold.** In both Taima mandalas the lotus lake is painted in the same gold as the
   ground and told apart only by ripple lines and lotus pads [seen: met_45594 detail, met_39669].
   The text gives "golden sand" and water of the seven jewels [read, SBE 49 pp. 94, 174]. So the
   pond is *transparent liquid over glowing gold*, lit from below, not a blue mirror.
7. **Architecture floats on stalks of cloud.** Taima pavilions stand on pairs of S-curved,
   striped cloud stems rising from the ground [seen: met_45594, met_39669 details]. The Gōshō
   mandara's palace sits on a gold shelf that ends in a soft island edge over a dark void
   [seen: met_45201 detail]. These are the two buildable floating-palace forms (P10, P11).
8. **Instruments play themselves in the air.** "Musical instruments that are hung up in the open
   sky ... emit musical sounds without being struck" [read, SBE 49 p. 175]. The paintings show
   lutes, drums and mouth organs flying alone, tied with red ribbons [seen: met_45594 detail,
   met_45201 detail]. These are free spatialised audio emitters with a visual twin.
9. **The dance is a fractal on an elephant.** Airāvata (Eravana) makes thirty-three heads (the
   translation says "water-pots"). Each has seven tusks, each tusk seven lotus tanks, each tank
   seven lotus plants, each plant seven flowers, each flower seven leaves, "and on each leaf
   danced seven celestial nymphs ... dancing-assemblies poised on elephants' tusks" [read,
   Burlingame 1921 vol. 1 p. 320]. That is a 7-ary tree for a GPU-instanced stage. It is the
   hero of the dance vista (§4.4 Vista B).
10. **Heaven's own sound says "impermanent".** The rivers' sound is "as if it always said,
    Non-eternal, peaceful, unreal" [read, SBE 49 p. 38]. The lapis-ground instruments sound
    "suffering, non-existence, impermanence, non-self" [read, SBE 49 p. 171]. The realm warns
    the player from the start; the gods just don't listen. Use it (§7).

---

## 1. What the texts say heaven looks like

### 1.1 A necessary distinction: pure land vs. god realm

The richest descriptions (Sukhāvatī) are of a **Buddha-field**. In the tradition that is *outside*
the six realms: "in that world there are neither hells, nor the brute creation, nor the realm of
departed spirits, nor bodies of Asuras" [read, SBE 49 p. 33]. The game's god realm is *inside*
the wheel: pleasure, pride, distraction, then the fall. The borrowing is still sound, for three
reasons:
- The texts use one jewel vocabulary for both. Sakka's Palace of Victory is "composed of the seven
  precious stones" with seven-gem banners and bells [read, Burlingame vol. 1 pp. 319–320].
  Sukhāvatī's beings enjoy "dress, ornaments, gardens, palaces ... exactly like the
  Paranirmitavaśavartin gods" [read, SBE 49 p. 40].
- The Larger Sukhāvatīvyūha itself ranks Śakra's heaven below that splendour (§20, p. 42).
- Painters reuse the same forms (palaces, jewel trees, lotus pools) in the deva segment of the
  wheel [seen: wellcome V0017705 and V0017709 details].

**Rule:** take the *materials, forms and light* of the pure-land texts. Leave out their *centre*:
no Amitābha, no teaching assembly, no rebirth-in-a-lotus-as-liberation. The god realm's centre
is Indra's palace and the dance, and its theme is the clock running down (§7).

### 1.2 Sukhāvatī (Larger and Smaller Sukhāvatīvyūha, tr. F. Max Müller, SBE 49 part II, 1894)

Read from the archive.org scan `buddhistmahy02cowe` (public domain). Page numbers are SBE 49
part II.

**Jewel trees, the material grammar** (§16, pp. 33–35):
> "There are gem trees there of golden-colour, and made of gold ... of silver-colour, and made of
> silver ... beryl ... crystal ... coral ... red pearls ... diamonds." ... "Of the trees made of
> gold, the flowers, leaves, small branches, branches, trunks, and roots are made of gold, and the
> fruits are made of silver. Of trees made of silver ... the fruits are made of beryl." ... "Of
> some trees, O Ananda, the roots are made of gold, the trunks of silver, the branches of beryl,
> the small branches of crystal, the leaves of coral, the flowers of red pearls, and the fruits of
> diamonds."

This continues through all seven cyclic shifts, then a tree made of all seven gems in every part.
- **Sound:** "when those (trees) are moved by the wind, a sweet and delightful sound proceeds from
  them, never tiring" (p. 35).
- **Rows and nets:** the land is surrounded by "rows of palm-trees made of the seven gems, and
  entirely surrounded with golden nets, and wholly covered with lotus flowers, made of all kinds of
  gems" (p. 36).

**Lotuses of light and scale** (§16, p. 36):
> "There are lotus flowers there, half a yojana in circumference ... some, as much as ten yojanas
> in circumference. And from each gem-lotus there proceed thirty-six hundred thousand kotis of rays
> of light."

(A yojana is roughly 10–15 km. Scale here is deliberately unmeasurable.)

**No mountains, level as a palm** (§17, p. 36): "there are no black mountains anywhere ... nor
anywhere Sumerus ... that Buddha country is level on every side, lovely, like the palm of the
hand." (This *differs* from the god realm, which is on Meru. See 1.3.)

**Rivers** (§18, pp. 37–39):
- **Size:** "rivers up to twenty, thirty, forty, fifty yojanas in breadth, and up to twelve yojanas
  in depth".
- **Sound:** "carrying bunches of flowers adorned with various gems, resounding with sweet voices"
  ... "the sound ... as if it always said, 'Non-eternal, peaceful, unreal.'"
- **Water that obeys:** "the water rises to the ankle only after they have stepped into the
  rivers, if they wish it to be so; or ... to their knees, to their hips, to their sides, and to
  their ears ... if they wish the water to be cold, it is cold; if ... hot, it is hot."
- **Fords:** "free from mud, and covered with gold dust".
- **Wished-for sound:** "whatever sound a man wishes to hear, exactly that delightful sound he
  hears", and a sound you do not wish "does not come within their ear-shot".

**Things appear when desired** (§19, pp. 40–42):
- **Ornaments:** "gold nets, pearl nets, jewel nets, nets of bells made of gold and jewels ...
  fastened to ornament-trees".
- **Palaces:** "if they desire a palace ... with hundred thousand gates made with different
  jewels, covered with different heavenly flowers ... then exactly such a palace appears before
  them."
- **Food:** "beings do not take food ... but whatever food they desire, such food they perceive,
  as if it were taken."

**The flower carpet on a cycle** (§21, pp. 42–43):
> "when the time of forenoon has come, the winds ... shake ... the gem trees ... so that many
> hundred beautiful flowers ... fall down on the great earth, which is all full of jewels ...
> seven fathoms deep ... If one puts one's foot on them, they sink down four inches; if one raises
> one's foot, they rise again four inches. When the time of the forenoon has gone again, those
> flowers vanish without leaving anything behind ... and scatter down fresh flowers as before. And
> as it is in the forenoon, so it is at noon, at twilight, in the first, middle, and last watch of
> the night."

**No sun** (§22, p. 43): "no mention is ever made of the names of fire, sun, moon, planets,
Nakshatras (constellations), and stars, or of blinding darkness. There is no mention even of day
and night."

**Rains from clouds** (§23, pp. 43–44): "clouds full of heavenly perfumed water pour down heavenly
flowers of all colours; heavenly seven jewels, heavenly sandal-wood-powder, and heavenly
umbrellas, flags, and banners ... heavenly musical instruments are played, and heavenly Apsarases
dance."

**The great tree** (§32, pp. 49–50):
- **Size and season:** "ten hundred yojanas in height ... always in leaf, always in flower, always
  in fruit, of different colours, of many hundred thousand colours".
- **Hangings:** "hung with golden strings, adorned with hundreds of gold chains, jewel-garlands
  ... strings of red pearls and blue pearls ... covered with nets of bells, nets of all kinds of
  jewels, nets of pearls, and nets of gold".
- **Sound:** the sound of the tree "when it is moved by the wind, reaches immeasurable worlds".

**The Smaller Sukhāvatīvyūha** (pp. 91–98):
- **Layout:** "adorned with seven terraces, with seven rows of palm-trees, and with strings of
  bells" (Müller argues the word means nets or rows of bells), "enclosed on every side ...
  brilliant with the four gems" (pp. 91–92).
- **Lotus lakes** (pp. 93–94): "adorned with the seven gems ... full of water which possesses the
  eight good qualities ... strewn with golden sand ... on the four sides four stairs, beautiful
  and brilliant with the four gems."
- **Lotus colour is light colour:** "blue, blue-coloured, of blue splendour, blue to behold;
  yellow ... red ... white ... and in circumference as large as the wheel of a chariot" (p. 94).
  Note *splendour*: each lotus **radiates its own colour**.
- **The eight qualities of water**, per Müller's note (p. 93, after Beal): "limpidity and purity,
  refreshing coolness, sweetness, softness, fertilising qualities, calmness, power of preventing
  famine, productiveness."
- **Earth, music and flowers:** "the earth is lovely and of golden colour ... a flower-rain of
  heavenly Mandarava blossoms pours down three times every day, and three times every night"
  (p. 95).
- **Birds:** "swans, curlews and peacocks ... three times every night, and three times every day
  ... perform a concert, each uttering his own note" (pp. 95–96). The text insists these are not
  animals: "made on purpose by the Tathagata" (p. 97).
- **Bells and palms in the wind:** "when those rows of palm-trees and strings of bells ... are
  moved by the wind, a sweet and enrapturing sound proceeds from them" (p. 97).
- **The seven gems** (Müller's note, p. 92, after Burnouf): gold, silver, *vaiḍūrya* ("lapis
  lazuli", but Müller argues for **beryl / cat's-eye**), crystal, red pearls, diamond, coral.
  He adds that *vaiḍūrya* "if placed on green cloth, looks green, if placed on red cloth, red" (p. 93).
  That is a gem that takes the colour of what is behind it: a refraction material by definition.

### 1.3 The Amitāyurdhyāna Sūtra (tr. J. Takakusu, same volume, pp. 159–201)

This is the meditation text the **Taima mandala** paints (§2.1). It is a step-by-step
*visualisation recipe*, close to a level-build order.

- **First meditation: the setting sun** "when it is about to set and looks like a suspended drum"
  (p. 170).
- **The lapis ground** (p. 170):
  > "Thou wilt see the ground consisting of lapis lazuli, transparent and shining both within and
  > without. Beneath this ground of lapis lazuli there will be seen a golden banner with the seven
  > jewels ... supporting the ground ... every jewel has a thousand rays, and every ray has
  > eighty-four thousand colours which, when reflected in the ground of lapis lazuli, look like a
  > thousand millions of suns."
- **Gold cords and a tower of rays** (p. 171):
  > "Over the surface of that ground of lapis lazuli there are stretched golden ropes intertwined
  > crosswise; divisions are made by means of (strings of) seven jewels ... Lodged high up in the
  > open sky these rays form a tower of rays, whose storeys and galleries are ten millions in
  > number."

  Its instruments sound "suffering, non-existence, impermanence, and non-self".
- **Jewel trees** (pp. 172–173):
  - **Rays from colours:** "seven rows of trees ... from the colour of lapis lazuli there issues a
    golden ray; from the colour of crystal, a saffron ray; from the colour of agate, a diamond
    ray; from the colour of diamond, a ray of blue pearls."
  - **Nets with palaces:** "each tree is covered by seven sets of nets, and between one set and
    another there are five hundred millions of palaces built of excellent flowers."
  - **Even canopy:** "Rows of these jewel-trees touch one another; the leaves of the trees also
    join one another ... every leaf has a thousand colours and a hundred different pictures on it
    ... flowers [with] the colour of Jambunada gold and an appearance of fire-wheels in motion,
    turning between the leaves."
- **Water** (p. 174):
  > "the water in every lake consists of seven jewels which are soft and yielding ... its channel
  > is built of gold, the bed of which consists of the sand of variegated diamonds ... The water of
  > jewels flows amidst the flowers and rises and falls by the stalks (of the lotus)."

  Golden rays from the wish-jewel "transform ... into birds possessing the colours of a hundred
  jewels".
- **Self-playing instruments** (p. 175): "jewelled storeys and galleries ... innumerable Devas ...
  playing heavenly music. There are some musical instruments that are hung up in the open sky,
  like the jewelled banners of heaven; they emit musical sounds without being struck."
- **The flower throne** (pp. 176–177): each lotus leaf "has eighty-four thousand veins ... each
  vein possesses eighty-four thousand rays"; pearls "shoot out a thousand rays like bright
  canopies". The light "changes and is transformed ... now it becomes a diamond tower, now a pearl
  net, again clouds of mixed flowers". Then the instruction an artist can use: "Leaf, jewel, ray,
  tower, and banner should be clear and distinct, just as one sees the image of one's own face in
  a mirror."

### 1.4 Indra's heaven (Trāyastriṃśa, "the Thirty-three") on Meru

**Burlingame, *Buddhist Legends* vol. 1 (HOS 28, 1921), "How Magha became Sakka", pp. 319–321**
[read; public domain]. This is the most concrete Indra's-heaven text I found in a public-domain
translation:
- **The city:** "The distance from the eastern gate to the western gate was ten thousand leagues
  ... provided with a thousand gates and ... adorned with gardens and pools, and in the midst
  thereof ... a palace called the Palace of Victory [Vejayanta]. Its height was seven hundred
  leagues, and it was decked with banners three hundred leagues long."
- **Banner pairing:** "On staffs of gold were banners of jewels, and on staffs of jewels were
  banners of gold; on staffs of coral were banners of pearls, and on staffs of pearls were banners
  of coral."
- **The coral tree and the stone throne:** "there arose the Coral-tree [Pāricchattaka], a hundred
  leagues in circumference ... at the foot of the Coral-tree the Yellowstone throne, of a reddish
  yellow color like that of the jasmine flower ... When Sakka sits down on this throne, half its
  mass sinks into the ground; when he rises, it is all above ground."
- **Airāvata:** "There are no animals in the World of the Gods; so when he went into the garden to
  play, he would quit his form as a god and become the elephant Eravana, a hundred and fifty
  leagues in size." For Sakka "a water-pot called Beautiful" (Sudassana) with a jewel canopy,
  "and from the lower edge of each banner depended a row of tinkling bells, which, when they were
  shaken by the gentle wind, gave forth sweet music." Then the seven-fold fractal of tusks, tanks,
  lotuses, flowers, leaves and dancers quoted in §0.9.
  - *Translation note:* "water-pot" renders Pali *kumbha*, which also means the frontal dome of an
    elephant's head. In other retellings these are Airāvata's **thirty-three heads**
    [remembered]. Build heads.
- **Three named places:**
  - **Sudhammā**, "Moot-hall of the gods, nine hundred leagues in extent, than which exists no
    other place more charming", where "on the eighth day of the month, is preached the Law";
  - **Nandā**, "a lotus-tank called Joy, five hundred leagues in extent";
  - **Cittalatā**, "Thoughtful's Creeper-grove, five hundred leagues in extent. **Thither they
    conduct the gods whose prognostics have appeared, and walk rejoicing.**" This is the garden
    where dying gods are led to distract them. It is a ready-made location for the edge of the
    level (§4.4 Vista C).
- **Merit makes mansions, instantly** (Burlingame vol. 3, HOS 30, pp. 92–93, "Nandiya attains
  heavenly glory"): as the water of donation fell into the Buddha's hand, "there arose in the
  World of the Thirty-three a celestial mansion extending twelve leagues in all directions, a
  hundred leagues high, made of the seven kinds of jewels, and filled with celestial nymphs." The
  mansion waits for its owner, who is still alive on earth. The nymphs say that dying into heaven
  "is like breaking a vessel of clay and taking a vessel of gold."
- **A heavenly time scale:** in the synopsis of vol. 1 (p. 77) the Buddha shows Nanda "five
  hundred pink-footed celestial nymphs" in the Thirty-three. (The famous "dove-footed" phrasing is
  another translation.)

**Abhidharmakośa III (Vasubandhu; La Vallée Poussin 1923–31, English Pruden 1988–90)**
[remembered; the archive.org OCR of Pruden vol. 2 was unreadable, so verify]:
- Meru's summit is a square of 80,000 yojanas. The city **Sudarśana** sits in its middle, 2,500
  yojanas a side, with golden walls.
- Its ground is of gold and "soft to the touch like cotton, sinking under the foot and rising
  again" (the same behaviour as Sukhāvatī's flower carpet).
- **Vaijayanta** stands at the centre. Four parks lie outside the city: Caitraratha, Pāruṣyaka,
  Miśraka, Nandana.
- The **Pārijāta** tree is north-east; its scent travels a hundred yojanas with the wind (fewer
  against it). The **Sudharmā** hall is south-west.
- Gods are born "apparitionally", as if waking on the lap of a god, the size of a child of five
  to ten years. Their bodies grow taller in the higher heavens.
- The Kośa also lists **five lesser signs** of approaching death, before the five great ones
  [remembered]:
  1. the sound of clothes and ornaments becomes unpleasant;
  2. the body's own light dims;
  3. bath-water clings to the skin in drops;
  4. the restless mind sticks on one object;
  5. the unblinking eyes begin to blink.

  These are excellent tells (§7).

**The Mahāsudassana Sutta (tr. Rhys Davids, SBE 11, 1881)** [read]. The city of a righteous
king, described in exactly the heavenly vocabulary:
- **Seven ramparts and four gates:** "Seven Ramparts ... one rampart was of gold, and one of
  silver, and one of beryl, and one of crystal, and one of agate, and one of coral, and one of all
  kinds of gems" (p. 249). Four gates of four gems, each with seven pillars (p. 250).
- **Inverse-pair palms:** "the Golden Palms had trunks of gold, and leaves and fruits of silver.
  And the Silver Palms had trunks of silver, and leaves and fruits of gold" (p. 250).
- **The palms' sound:** "when those rows of palm trees ... were shaken by the wind, there arose a
  sound sweet, and pleasant, and charming, and intoxicating" (p. 251).
- **Ponds and stairs:** lotus-ponds "faced with tiles of four kinds", with four flights of steps
  of four gems, "the flight of golden steps had balustrades of gold, with the cross bars and the
  figure head of silver" (p. 262).
- **The ending:** the Buddha closes it with "See, Ananda, how all these things are now past, are
  ended, have vanished away. Thus impermanent ... are component things" (p. 288). Whole jewel
  cities exist in these texts to be **lost**.

### 1.5 Flying mansions (Vimānavatthu)

Kennedy & Gehman (tr.), *Minor Anthologies of the Pali Canon IV: Stories of the Mansions*, PTS
1942 [read, in copyright; brief quotations for reference only].
- **Every mansion is a deed.** The commentary to the first "Chair Mansion" (pp. 2–3) says that
  because a chair was given with a golden cloth, "the mansion was golden, demonstrating the
  similarity between an act and its consequence; because the chair was given with a powerful
  impulse of joy, the mansion was very swift; because the gift was given with a free will ... the
  mansion could move at will ... because of ... joyful faith, the mansion was splendid and bright."
  It is a "golden palanquin a yojana in extent, one that travelled swiftly through the sky, made
  with a pinnacled roof", ridden to the Nandana grove on festival days.
- **The refrain:** "Why are you thus a blaze of brightness, / Your beauty shining forth on every
  side?" The god's body *is* light.
- **A mansion described** (pp. 112–113): "Gold-net-bedraped with tinkling bell-net fitted, /
  Eight-cornered well-wrought pillars all of beryl ... Bright spot and fair: there is no dust
  stirred up." And: "the four stairways to four quarters leading ... shine like the sun." Another
  (p. 122): "The lotuses afloat up in the air ... The hundred beryl pillars up on high. / And of
  rock-crystal lengthy plinths."

### 1.6 Bodies of the gods

- **Nala and Damayantī** (Mahābhārata, *Vana Parva* LVII; tr. K. M. Ganguli, vol. 2 p. 171 of the
  Roy edition) [read, public domain]. Four gods have taken Nala's form; Damayantī tells them
  apart:
  > "she beheld the celestials unmoistened with perspiration, with winkless eyes, and unfading
  > garlands, unstained with dust, and staying without touching the ground. And Naishadha stood
  > revealed by his shadow, his fading garlands, himself stained with dust and sweat, resting on
  > the ground with winking eyes."

  This is a Hindu epic, not a Buddhist text, but the marks of a deva body are pan-Indian.
  They line up one for one with the Buddhist five signs, which are these marks failing.
- **Itivuttaka 83 / Patrul** (see `literature.md` §1.5): garlands wither, clothes soil, sweat
  comes, the body's colour and radiance fade, the seat becomes uncomfortable, companions keep
  away and throw flowers from afar.
- **Food is perceived, not eaten** (SBE 49 p. 40). Gods have no excretion [remembered, Kośa].
- **Nectar and the asura tree.** In the paintings the wish-fulfilling tree has its **roots in the
  asura realm and its fruit in the god realm**. The asuras war for its fruit
  [seen: wellcome_V0017705 detail; see `visual.md` §2.4–2.5].

### 1.7 Tuṣita [remembered]

- Tuṣita is the fourth heaven of the desire realm, where a future Buddha waits. Śākyamuni
  descended from it as a white elephant into his mother's dream (Lalitavistara; Nidānakathā).
- Maitreya presides there now, in an "inner court".
- The Chinese *Sutra on Maitreya's Ascent to Tuṣita* describes palaces made from the jewels of
  the devas' crowns. Each jewel becomes lotuses, each lotus jewel trees, each leaf more jewels:
  the same recursive scaling as Airāvata's tusks.
- I did not find a public-domain translation this session. For this game, **don't build Tuṣita**.
  It is the Bodhisattva's heaven, and putting the player in it as a pleasure garden would misread
  it. Use Trāyastriṃśa.

### 1.8 Indra's net [remembered, secondary]

The image comes from Chinese Huayan (Avataṃsaka) commentary (Dushun, Fazang). Over Indra's palace
hangs a net with a jewel at every knot, each jewel reflecting all the others and their
reflections without end (see F. H. Cook, *Hua-yen Buddhism: The Jewel Net of Indra*, 1977, in
copyright). It is East Asian Mahāyāna philosophy, not a Tibetan description of the deva realm. It
is still a fair primitive for *Indra's* sky, as long as nobody calls it Tibetan.

### 1.9 What to build, distilled from the texts

| Property | Text says | Build implication |
|---|---|---|
| Light | no sun, moon, day, night; every lotus and jewel radiates | sourceless lighting; emissive everything; no cast shadows |
| Ground | lapis, transparent "within and without", gold cords crosswise, golden banner beneath | glass-like floor showing a structure below; gold grid inlay |
| Softness | ground and flower carpet sink four inches under the foot and spring back | footfall deformation (vertex shader), no hard echoes |
| Water | gold sand, seven-jewel water, rises to the height you wish, temperature you wish | transparent gold-lit water; level reacts to the player |
| Sound | trees, bells, rivers, birds all sound; instruments play without players; you hear what you wish | ambient made of objects; wind drives music; "impermanent" hidden in it |
| Scale | lotuses ten yojanas across, palace 700 leagues | scale ambiguity: near details at human size, far forms enormous, no horizon cues |
| Plenty | things appear when wished: palaces, ornaments, food | world rebuilds itself around attention (melt mechanic) |
| Time | flowers renew six times a day and night | a cycle you can see; its failure is decay |
| Bodies | no sweat, shadow, dust, blinking; garlands fresh; feet off the ground | render flags that switch back in decay |
| Edges | creeper-grove for the dying; mansions wait for the living | the level's edge is where decay is visible |

---

## 2. How painters showed it (seen)

All 24 images were opened. Observations below are from looking at them, cropped where noted.

### 2.1 The Taima mandala (Japan): the master layout

Files: `met_39669` (14th c.), `cma_155642` (early 1300s), `met_45594` (1750), plus details.
The three are the same composition, which shows how fixed the layout is.
- **Strict bilateral symmetry about a vertical axis.** Registers from top to bottom [seen]:
  1. sky band with flying deities, flowers and self-playing instruments;
  2. palace complex in tiers;
  3. central pavilion on cloud stems;
  4. the main triad on lotus thrones on a raised platform;
  5. the jewel-tree pair;
  6. the lotus lake with platforms and boats;
  7. a front terrace with the **dance stage**.

  Side columns hold narrative vignettes; a bottom row holds nine panels. The frame is a set of
  *registers around a centre*, which reads as a map. That is level design (§4).
- **Sky in hard bands, not a gradient.** `met_45594` keeps its colour: a **lapis-blue band** at
  the top, a **pale white band** below it, then the **gold** of the ground [seen: detail]. The
  14th-c. scrolls are darkened to brown-black at the top [seen]. That is likely aged pigment
  (darkened silver or azurite) rather than intent, so don't copy the murk; copy the banding.
- **Pavilions on cloud stems.** Hexagonal towers with gold finials stand on platforms that rise on
  pairs of **S-curved stalks**. The stalks are striped in blue and red like cloud tails, with
  ruyi-scroll curls at their tops. Some platforms carry whole terraces with people walking
  [seen: met_45594 detail, met_39669 crop]. That is a fantastical structure, drawn plainly.
- **Gold water.** The lake is the same gold as the ground [seen: met_45594 detail]. Water is
  marked only by thin wave lines and floating lotus pads (dark green ovals). Lotuses are blue,
  pink and white, many with a small seated figure inside (the newly born). There are
  dragon-headed boats carrying canopies.
- **Dance stage.** In the foreground pond sits a square stage with a red carpet, red rails and
  stairs. Small white figures dance on it while seated musicians (lute, mouth organ) play beside
  it [seen: met_45594 detail]. This is the visual source for the dance vista.
- **Jewel trees are cones.** Two trees flank the central platform. Each is a steep cone of
  stacked tufts in alternating red and green, like a jewelled pagoda, with no visible trunk
  [seen: met_39669 detail]. They don't look like trees; they look like **heaps of jewels in tree
  form**.
- **Arched bridges** with gold balustrades connect platforms over the water [seen].
- **Ground grid.** In `met_45594` the courts around the throne are paved in **blue-grey tiles
  ruled with white lines**, a checkerboard in parallel projection [seen]. That matches "lapis
  ground ruled with golden ropes" closely.
- **Projection.** Not linear perspective: an oblique, roughly parallel projection, with the
  palace rising up the picture plane. Distance is shown by *height in the frame*, not by size.

### 2.2 Sukhāvatī, Central Tibet, ca. 1700 (`met_72419` + two details)

- **Composition.** A very large tree fills the upper half. Amitābha sits below it on a lotus
  throne, frontal. Thousands of small figures in **diagonal ranks** recede left and right.
  Mid-picture is a **walled rectangular lotus pond with gates**. The bottom third is a green
  landscape of hills and small temples, with narrative scenes [seen].
- **The tree is alive and hung with jewels** [seen: detail]:
  - green foliage and large **pink-white peony-like blossoms**;
  - willow-like drooping fronds at the edges;
  - a red-and-gold **parasol canopy** directly over the deity;
  - hanging everywhere: **festoons of jewels in scalloped loops**, **pendant tiered lanterns or
    banners** (stacked parasols and drums with red tassels, like small pagodas hanging from
    strings), **pearl strings crossed in X-loops**, and long fluttering silk streamers.

  The texts' "nets of bells, nets of pearls, gold chains" become the *hang* of the tree, not its
  substance. Small animals (a white feline, a spotted deer) sit in the branches.
- **Sky.** Deep **teal-green / blue-grey**, almost night [seen]. It is crowded with **cloud-borne
  assemblies**: flat cloud islands, each carrying a seated group, drifting like rafts.
- **Halo.** Concentric **rainbow rings**: an outer white band, then pink, red, green and white,
  around a dark blue-green aura disc with fine gold rays [seen]. This is *flat banding*, not a
  glow.
- **Pond** [seen: detail]: a rectangular court seen from above at an oblique angle. Its wall is
  an orange-red balustrade with blue-white meander panels. **Red gatehouses with gold roofs**
  stand on each side. The water is pale grey-blue with white lotuses and with beings sitting on
  open lotuses. Rectangular platforms rise from the water. A stair with blue and white treads
  leads down from the front gate.
- **No cast shadows anywhere.** Modelling is a soft darkening at the edges of each shape only.
  (This confirms `visual.md` §0.)

### 2.3 Raigō, the welcoming descent (Japan): bodies of light, clouds, flower rain

Files: `met_44602` (1668) + detail, `cma_676387` (mid-1300s), `met_40448` (China 13th c.),
`met_45201` Gōshō mandara (ca. 1300) + detail, `cma_133012` White Path.

- **Bodies of gold.** In `cma_676387` every figure is painted in gold over a near-black ground.
  The bodies don't look *lit*; they look *made of* light. A huge disc of hair-fine radiating gold
  lines stands behind the central figure. The musician-bodhisattvas carry a drum, lute, cymbals,
  a censer and a mouth organ [seen]. Reference for P16 (bodies of light).
- **Halos come in three painted types:**
  - **a flat disc**, dark with a gold rim (`met_44602`, `met_40448`; old ones darkened, maybe
    aged silver);
  - **a burst of discrete gold spokes** (`met_45201`, `cma_133012`);
  - **concentric rainbow bands** (Tibetan `met_72419`, embroidered `cma_119786`).

  None is a soft bloom glow. (Building note: render halos as *geometry with banding*, then add a
  little bloom; don't let bloom do the work.)
- **Clouds** [seen: met_44602 detail]: each figure stands on its own small cloud. Cloud heads are
  clusters of **round scalloped lobes**, white, each lobe shaded grey on its *own* lower inner
  edge (internal gradation, no cast shadow). Long **tails** stream behind and above: smooth
  S-ribbons with parallel stripes, often longer than the cloud. The tails show the direction of
  travel.
- **Flower rain** [seen: met_44602 detail]: in the gold sky above the host float **single white
  lotus flowers and loose petals**, sparse and at different angles. Tiny standing Buddha figures
  hang in a diagonal row like distant stars.
- **Self-playing instruments** [seen: met_45201 detail]: a drum and a mouth organ trailing
  streamers fly through the dark sky with nobody holding them.
- **The palace on a gold island** [seen: met_45201 detail]: a two-storey palace of **malachite
  green, azurite blue and vermilion**, with blue-and-white checkered plinths. It sits on a
  **flat gold shelf** that ends in a soft rounded edge, fringed with lotus, hanging in a dark
  void. The void itself is filled with rows of tiny faded gold figures, so the dark is
  *populated*.
- **Vertical journey.** The Gōshō mandara and the White Path are **tall scrolls**: paradise at
  the top, earth at the bottom, a diagonal or vertical route between. In the White Path a red
  river of fire and a dark river of water flank a thin white path up to gold figures on a
  palace terrace [seen: cma_133012]. This is the composition for the descent vista (§4.4 C).

### 2.4 The deva realm in the Tibetan wheel (`wellcome_V0017705_detail`, `..._V0017709_detail`)

- **The god realm is palaces climbing a mountain.** In the gouache, a three-tier palace (yellow
  roofs, white walls, red frames) sits on a **dark green cone dotted with coloured jewel-flowers**.
  The mountain itself is drawn like a jewel tree [seen]. In front: a **courtyard paved with blue
  scalloped tiles**, a pool with gods bathing, and a white figure playing a lute in a halo
  (the muni of the realm).
- **The wish tree.** A yellow trunk with orange fruit grows up the border between gods and asuras
  [seen: V0017705]. Its roots are on the asura side.
- In the distemper thangka, palaces step up **snow-white Meru** under pink clouds. A white
  elephant (Airāvata) stands by the gate, and a blue river runs down the middle [seen:
  V0017709 detail].
- **Flying gods** with long scarves drift above the palace [seen: V0017705].

### 2.5 Celestial architecture and figures

- `met_692123` Hevajra mandala: a mandala palace drawn in plan, with four **T-shaped gates**.
  The elevations are folded out flat, with stacked torana arches and makara heads at the gate
  corners. The walls are concentric coloured bands, inside a ring of lotus petals and a ring of
  flames [seen]. Use it only for **plan geometry** (§4.1). Its deity is tantric and must not
  appear (§7).
- `met_61506` Tang stele, 758: jewel trees form an **arcade**. Their trunks are columns and
  their branches a beam, with hanging festoons and flame-shaped jewel finials over a triad
  [seen]. That is a jewel tree *as* architecture.
- `cma_137126` gold lacquer box cover: paradise architecture in **gold on gold**. Floors are a
  diamond lattice; galleries are drawn in raking parallel projection [seen].
- `met_60778` Tang flying apsara tile: the body flies horizontally, legs dissolving into long
  scarves, among spiral cloud curls and flame-like streamers [seen].
- `met_38238` Nagarjunakonda drum panel: the Buddha's descent from the Thirty-three on a central
  ladder, with rosettes (flowers) strewn about [seen].
- `cma_119786` Tibetan embroidery: registers in a grid around a larger centre panel, with
  concentric rainbow halo bands, **scalloped cloud banks in parallel layers**, and a sun and moon
  in the top corners [seen].
- `met_76764` Korean underdrawing: the halo is drawn as **concentric wavy bands**, and figures
  are stacked in a pyramid on packed clouds [seen]. It shows the construction lines painters
  used.

### 2.6 Where texts, captions and paintings disagree

| Topic | Texts | Paintings (seen) | Use |
|---|---|---|---|
| Jewel trees | made *of* gold, beryl, crystal, coral, part by part | living trees with jewel *hangings* (Tibet); cones of red/green tufts (Japan) | gem materials on painting silhouettes; hangings are essential |
| Ground | level "like the palm of the hand", no mountains (Sukhāvatī) | Tibetan Sukhāvatī has green hills; deva realm is on Meru | gods: terraces on a mountain over a cloud sea; garden floor dead level |
| Water | seven-jewel water, gold sand, eight qualities | gold (Japan) or pale grey-blue (Tibet) | clear water over glowing gold; never a blue mirror |
| Sky | no sun, no day or night | hard bands (lapis / white / gold); older scrolls dark (aged) | banded sky dome, no sun disc; pick lapis + gold, not murk |
| Light | rays from every jewel and lotus, "a thousand million suns" | halos as flat discs, spokes or rainbow rings; no light direction | emissive shapes + ray geometry; bloom only as a finish |
| Gods | no shadow, no sweat, no dust | no cast shadows on anything | shadows only as decay (§7) |
| Lapis | *vaiḍūrya* may be beryl or cat's eye, not lapis (Müller pp. 92–93) | blue grids (Taima), blue tiles (gouache) | lapis blue for the ground (it reads); beryl green-gold for gems |
| Meaning | Sukhāvatī is not a god realm | paintings of both use the same vocabulary | borrow form, not centre (§1.1) |

The Met catalogue entry for `met_72419` names it "Amitabha, the Buddha of the Western Pure Land
(Sukhavati)". I found nothing in the captions that contradicts what is visible. The main caption
risk is the **darkening of old scrolls**: secondary sources often describe the "deep, mysterious
night skies" of early Taima mandalas. Compared with the 1750 copy, most of that darkness is
probably age.

### 2.7 Colour targets for the god realm (from the images, then lifted for HDR)

Sampled with a median-cut palette on the detail crops, then corrected for photographed age (old
pigments read darker). These are **albedo / emission targets** that sit alongside
`visual.md` §3.5:

| Role | Hex (sampled, aged) | Target (render) | Note |
|---|---|---|---|
| Lapis sky band, ground tiles | `#284454` | albedo `#1f4e9a`, emissive tint `#2a5bd0` | azurite/lapis; hard band at top of sky |
| Pale band (horizon) | `#c9b58f` | `#f3ead6` | the white band of Taima skies |
| Gold ground / water bed | `#bb8e5d`, `#d2ad76` | metal albedo `#ffc766`, roughness 0.25 | gold leaf, slightly rough, never chrome |
| Malachite roofs, foliage | `#435d4e` | `#2f8f5b` | mineral green, flat |
| Vermilion pillars, rails | `#98523e` | `#d8432b` | cinnabar |
| Sukhāvatī night-teal sky | `#454743` | `#16343a` → `#1d4a4f` | only for dusk/decay variant |
| Cloud white | (paper) | `#fbf7ef` lobes, `#b8c4d6` inner shade | never grey cast shadow |
| Peony blossom | (pink-white) | `#f6d3d8` / `#fff4f0` | tree blossom, emissive edge |

---

## 3. The design primitives (34)

Format per primitive: **Source** (texts / paintings), **Mood**, **Technique** (Godot 4.3
Forward+), **Difficulty** (1 = a day, 5 = weeks of R&D), **Perf** (budget at 1440p on a mid
desktop GPU, e.g. RTX 3060 class, high preset).

General Godot 4.3 notes that apply throughout:
- **SDFGI** takes light from *static* geometry, emissive surfaces included. Emissive static meshes
  therefore light the world for free, which is the core of sourceless light. Dynamic objects
  receive SDFGI but do not contribute to it.
- **Volumetric fog** is froxel-based. `FogVolume` nodes take a `FogMaterial` or a custom
  `shader_type fog;` shader that can write density, albedo and **emission**. Every light has
  `volumetric_fog_energy`. Fog is coarse at distance; `volumetric_fog_length` bounds it.
- **SSR** does not see transparent objects and fails at screen edges. Large reflective floors
  need `ReflectionProbe`s, or a mirrored-camera `SubViewport` for one hero plane.
- **Screen texture refraction** (`hint_screen_texture`) only sees opaque geometry; transparent
  gems will not see each other.
- **Godot 4.3 added the Compositor** (`CompositorEffect`, RenderingDevice compute) for custom
  full-screen passes. Use it for the melt, ray bursts and the colour grade.
- **Tonemappers in 4.3:** Linear, Reinhard, Filmic, ACES. (AgX arrives in 4.4.) Use Filmic or
  ACES with a 3D LUT (`adjustment_color_correction`).
- **Instancing:** `MultiMeshInstance3D` + `visibility_range` (HLOD) for rows of trees, petals and
  dancers.

### Ground, water, flora

**P1. The seven-gem tree grammar (jewel trees in rows of seven)**
- Source: SBE 49 pp. 33–35 (part-by-part gem rotation), p. 172 (seven rows, nets, rays from
  colours); Mahāsudassana inverse pairs; trees "touch one another" with an even canopy. Paintings:
  Tibetan living tree with hangings; Taima cones of red/green tufts.
- Mood: abundance with order; wealth that is also arithmetic.
- Technique: a procedural tree from a space-colonisation or L-system skeleton (`build/gem_tree.gd`,
  baked offline to meshes). Then:
  - **Material slots per part:** root, trunk, branch, twig, leaf, flower, fruit, assigned by
    `GEMS[(part + row_index) % 7]`, with GEMS = gold, silver, beryl, crystal, coral, red pearl,
    diamond. The eighth tree type has "all seven in every part" (vertex-colour mix).
  - **Silhouette from the paintings:** a dense, rounded, slightly conical crown, with **leaves as
    instanced faceted gem cards** (not alpha cards; low-poly cut-gem shapes, 6–12 tris).
  - **Hangings are mandatory:** festoon curves between branch tips (catenary splines extruded as
    bead chains), pendant tiered lanterns, crossed pearl strings.
  - Rows of seven per side, crowns overlapping so canopies touch.
  - Wind: a vertex shader sway on twigs + spring bones on hangings; bell audio per tree.
- Difficulty: 4 (grammar 2; gem look and hangings 4).
- Perf: aim ≤150k tris per hero tree, impostor (octahedral) beyond 80 m; leaves via MultiMesh.
  Rows of 7 × 4 trees ≈ 4M tris, which is fine with HLOD.

**P2. Gem material (beryl, crystal, diamond, coral, red pearl)**
- Source: seven gems; *vaiḍūrya* "looks green on green cloth, red on red" (SBE 49 p. 93); rays of
  colour from each gem.
- Mood: something too clear and too bright to be real.
- Technique: two tiers.
  - **(a) Mass gem** (leaves, fruit, banners): an *opaque* shader with:
    - fresnel and a strong specular;
    - **interior mapping** (a parallax cubemap of a faceted interior sampled by the refracted view
      vector), so a gem looks deep without transparency;
    - per-channel IOR offsets on the interior lookup for **dispersion fringes**;
    - a high-frequency facet normal map for sparkle that feeds bloom;
    - emission on facets at grazing angles.

    It is cheap, works with SDFGI, SSR and depth of field, and has no sorting problems.
  - **(b) Hero gem** (a jewel in your hand, the throne finial): transparent, screen-texture
    refraction sampled 3× with R/G/B offsets (dispersion), plus a reflection probe.
- Difficulty: 3 (a), 3 (b).
- Perf: (a) about the cost of standard PBR. (b) Keep under ~10 on screen. Screen-texture copies
  are shared, but overdraw adds up.

**P3. The lapis ground ruled with gold cords**
- Source: "ground consisting of lapis lazuli, transparent and shining both within and without.
  Beneath ... a golden banner with the seven jewels ... supporting the ground ... golden ropes
  intertwined crosswise" (SBE 49 pp. 170–171). Taima blue-grey grid with white lines; gouache blue
  scalloped tiles.
- Mood: walking on deep night sky that holds you up.
- Technique: a tiled floor shader with:
  - lapis albedo with gold pyrite flecks (sparkle);
  - **parallax interior** showing a second, deeper layer (the golden "banner" lattice and seven-
    jewel struts *below* the surface; a separate mesh 2–6 m down, seen through a semi-transparent
    top);
  - **gold cord inlay** as raised metal geometry along a 2–4 m grid, with knots of jewels at the
    crossings;
  - a clear-coat layer for reflection (SSR + one ReflectionProbe per court).

  The "thousand million suns" reflections come from emissive lotuses and jewels mirrored in it.
- Difficulty: 3.
- Perf: the floor is the most visible surface. Keep the parallax to one layer plus the real
  lattice mesh below.

**P4. Soft ground that yields and springs back**
- Source: the flower carpet sinks four inches and rises (SBE 49 p. 43); the Kośa ground is soft
  like cotton and rises under the foot [remembered].
- Mood: the world accommodates you; there is no resistance.
- Technique: a world-space "pressure" render target (top-down, around the player, R16F). The
  player and NPC feet stamp a soft gaussian; it decays over ~0.6 s. The ground and flower carpet
  vertex shaders sample it to sink 10 cm and spring back with a slight overshoot. Footstep audio
  is a soft muffled thump, never stone.
- Difficulty: 2. Perf: negligible (one 256² target).

**P5. Lotus pond of light (gold-bed water)**
- Source: lakes of seven-jewel water, golden sand, diamond-sand beds, four stairs of four gems,
  lotuses "of blue splendour" (SBE 49 pp. 93–94, 174). Taima gold water [seen]. Tibetan walled
  pond with gates [seen].
- Mood: you can see all the way down, and the bottom is shining.
- Technique:
  - A shallow transparent water shader (refraction via screen texture, low absorption) over an
    **emissive gold-sand bed**: gold metal with a noise sparkle, emission 0.6–1.5, which also
    lights the water volume.
  - **Caustics** projected as a decal / light cookie animated upward onto everything above the
    water: the water lights the world above it.
  - A thin `FogVolume` box just above the surface with low density and a faint gold emission:
    light rising from the water.
  - Surface ripples via normal maps only. The waves are painted thin lines, so use a stylised
    wave-line normal (sine bands) rather than an ocean FFT.
  - Four gem stairs on the four sides (P26).
- Difficulty: 3. Perf: water is one plane; the fog box stays small.

**P6. Lotuses that emit their own colour**
- Source: "blue ... of blue splendour ... red ... white" (SBE 49 p. 94); rays from each lotus
  (p. 36); 84,000 veins with 84,000 rays (p. 176).
- Mood: every flower is a lamp.
- Technique:
  - Procedural lotus mesh (petal rings, 8/16/24 petals) with a vein normal map.
  - **Emissive petals graded from base to tip**, plus a subsurface-like transmission term.
  - Static lotuses feed SDFGI, so they colour the world around them.
  - Hero lotuses get a **ray fan**: 32–64 hair-thin additive cones (one mesh, a shader that
    flickers per ray). Distant lotuses use a billboard star.
  - Colour sets: blue `#5b8cff`, yellow `#ffd25a`, red `#ff5a4a`, white `#fff6ea`.
- Difficulty: 2. Perf: ray fans only within 30 m.

**P7. Water that obeys (rises to the height you wish)**
- Source: water rises to ankle, knee, hip, ears as wished; hot or cold as wished (SBE 49 p. 38).
- Mood: wish-fulfilment that is a little uncanny.
- Technique: the pond surface height near the player lerps to a target. In the game the target
  can follow **stance** (Hold = rises; Absent = sinks). The surface is a local displacement
  bump around the player (radius 3 m) with a meniscus ring. A hot/cold tint shift is a nice
  touch.
- Difficulty: 2. Perf: negligible.

**P8. Rivers that speak** (and the hidden word "impermanent")
- Source: rivers' sound "as if it always said, Non-eternal, peaceful, unreal"; you hear the word
  you want, and not what you don't (SBE 49 pp. 38–39).
- Mood: beauty with a warning inside it, ignored.
- Technique (art + audio): a ribbon river of gold-bed water (P5 material on a spline). Audio:
  layered water with a formant-filtered voice-like texture, intelligible only when the player
  holds still (a mix rule; coordinate with `audio.md`). Visual twin: a faint word glints on the
  water surface (`Bus.emit(&"cue", ...)`).
- Difficulty: 2.

**P9. The great wish-fulfilling tree (Pārijāta / coral tree / kalpavṛkṣa)**
- Source: the Coral-tree, a hundred leagues round, with the stone throne at its foot (Burlingame
  p. 320); the Bodhi-tree "always in leaf, always in flower, always in fruit", hung with nets of
  bells and pearls (SBE 49 pp. 49–50); the painted wish tree with roots in the asura realm
  [seen].
- Mood: the centre of desire; it gives everything, and its roots are in war.
- Technique: one hero tree (P1 grammar, but red **coral** in trunk and branches and pink-white
  peony blossoms per `met_72419`) with heavy hangings. Its **roots go down through the cloud sea**
  and out of sight; a faint red war-light flickers far below (the asura realm) in the decay
  states. Scent is visualised as drifting pollen particles that travel *with* the wind direction
  only (the Kośa's scent detail [remembered]).
- Difficulty: 4. Perf: a single hero, so it can be expensive (~400k tris, LOD).

### Architecture and space

**P10. Pavilions on cloud stems**
- Source: Taima mandalas [seen: met_45594 detail, met_39669 detail]. Texts: "towers of rays",
  palaces between nets in trees (SBE 49 pp. 171–172).
- Mood: architecture that does not need ground.
- Technique: hexagonal or octagonal pavilions (grammar P12) on platforms carried by **paired
  S-curved stems**:
  - a spline-extruded mesh, 1–3 m thick at the base, tapering;
  - **banded** blue / red / white stripes along the length;
  - ending in ruyi-scroll curls under the platform;
  - stems gently breathing (a small vertex sway). Bases dissolve into a `FogVolume` wisp.
- Difficulty: 2. Perf: cheap meshes.

**P11. Palace on a gold island over the void (and the cloud sea)**
- Source: the Gōshō mandara palace on a gold shelf with a soft edge [seen]; palaces stepping up
  Meru above pink clouds [seen: V0017709]; Vimānavatthu mansions in the sky.
- Mood: the whole world is a raft; there is no below.
- Technique:
  - The terrain is a set of flat **gold-and-lapis islands** with rounded, slightly overhanging
    edges.
  - The edge transitions into **cloud lobes** (P19) and lotus fringes.
  - Below, a **cloud sea** (P18) stretches to a banded horizon.
  - The islands are the grid blueprint's walkable cells. Off-grid edges are visual only.
- Difficulty: 3.

**P12. Palace grammar (Vaijayanta, galleries, gates)**
- Source: Vaijayanta "seven hundred leagues", seven gems, banners on staffs (Burlingame
  pp. 319–320); "hundred thousand gates" (SBE 49 p. 41); Taima galleries in tiers with green
  roofs and red posts [seen]; the Tibetan wheel's stacked pagoda roofs with gold tiles [seen,
  `visual.md` §2.5]; the Vimānavatthu's "eight-cornered pillars all of beryl ... gold-net-
  bedraped with tinkling bell-net".
- Mood: order without end; a building you can never see all of.
- Technique: a shape grammar (CGA-style split rules) in `build/architecture.gd`:
  - **Rules:** plinth → colonnade → bracket set → roof tier, repeated, with **galleries wrapping
    courts** and stairs on axis.
  - **Materials:** malachite-green glazed roof tiles, vermilion columns, white plaster, gold
    brackets, lapis plinths with checker borders (`met_45201`).
  - **The staff/banner pairing rule:** banner material = staff material shifted by one.
  - **Bell nets** hang from eaves (instanced bells + bell audio).
  - Generated at three scales: near (human), mid (10×), far (100×, silhouette only). Scale
    ambiguity is the point (P31).
- Difficulty: 4. Perf: instancing per module; far tiers as impostors.

**P13. Courts in registers (mandala plan)**
- Source: the Taima register layout; the mandala palace plan with T-gates (`met_692123`);
  Sudarśana city, square with four parks [remembered Kośa].
- Mood: you are inside a diagram; every path is an axis.
- Technique: the level's grid blueprint is laid out as **concentric square courts with four
  axial gates**. The palace is at the north (top) of the axis and the pond in front; the dance
  terrace is the forecourt. See §4.1 for the layout.
- Difficulty: 1 (layout); the rest falls to other primitives.

**P14. Jewel nets with bells (and Indra's net overhead)**
- Source: "entirely surrounded with golden nets" (SBE 49 p. 36); nets of bells, pearls and gold
  (p. 50); "each tree is covered by seven sets of nets" (p. 172); Indra's net (§1.8).
- Mood: everything is connected; every point shows every other.
- Technique:
  - **(a) Physical nets:** catenary meshes of gold wire between trees and eaves, with a gem at
    each knot (MultiMesh). Bells at the lower edge move with wind.
  - **(b) Indra's net in the sky:** don't use N reflection probes. Draw a sky-filling lattice of
    jewel spheres with a shader that **ray-traces an infinite sphere lattice analytically**
    (domain repetition, 2–3 bounces, tinting each bounce). Every jewel then really reflects all
    the others, recursively, at constant cost.
  - Render it as one large inverted sphere or a sky-shader layer above the palace, faded toward
    the horizon bands. Each bounce samples the sky bands too, so the net carries heaven's colours.
- Difficulty: (a) 2; (b) 4 (well-known shader technique, needs tuning for beauty and aliasing).
- Perf: (b) is a full-screen-ish raymarch over part of the sky. Use the sky shader's
  `AT_HALF_RES_PASS` / `AT_QUARTER_RES_PASS` or a quarter-res Compositor pass. About 1 ms.

**P15. Stairs of four gems**
- Source: four stairs on the four sides of each lake, of gold, silver, beryl, crystal (SBE 49
  p. 94); Mahāsudassana balustrades with cross bars of the paired metal (SBE 11 p. 262);
  Vimānavatthu stairways that "shine like the sun".
- Mood: arrival; ceremony.
- Technique: modular stairs with the inverse-pair rule (gold steps with silver cross bars and
  figure heads, etc.). Treads are emissive at the nosing edge (a hairline of light, a painterly
  outline in 3D).
- Difficulty: 1.

### Light, sky, clouds

**P16. Bodies of light (devas)**
- Source: no sweat, no blinking, no dust, no shadow, feet off the ground (Ganguli p. 171); "a
  blaze of brightness" (Vimānavatthu); gold bodies on black [seen: cma_676387]; kirikane
  cut-gold robe patterns [seen: met_44602].
- Mood: beings who are lamps; beauty with no weight.
- Technique:
  - Skin uses a **self-lit material**: emissive base at ~30–50% of albedo, a soft fresnel rim,
    and subsurface. They are *unaffected by scene darkness* (they bring their own light).
  - `cast_shadow = OFF`.
  - Root hovers 2–4 cm above the ground with no contact shadow or AO.
  - Eyelid blink disabled.
  - Robes: silk cloth sim, or baked flutter loops, with gold line patterns as a thin emissive
    mask (kirikane).
  - Scarves are long ribbon meshes that keep moving in the absence of wind.
  - The decay states switch these flags back one by one (§7).
- Difficulty: 3 (look); characters come via AI-3D or scans plus a custom shader.
- Perf: ordinary characters; no shadow cost.

**P17. Halos: disc, spokes, rainbow rings**
- Source: §2.3 halo types [seen].
- Mood: holiness as a *shape*, not a smear.
- Technique: camera-facing (or body-fixed) **geometry** with a shader that draws:
  - (a) a flat disc with a gold rim and a faint inner gradient;
  - (b) 200–600 hair-fine radial spokes (analytic in the shader, anti-aliased, slowly rotating
    flicker);
  - (c) concentric bands in the rainbow order of `met_72419` (white, pink, red, green, white
    over a dark blue-green aura).

  Light bloom adds ~10%. Halos go only on beings who should have them (§7).
- Difficulty: 1. Perf: trivial.

**P18. The cloud sea (volumetric, below the islands)**
- Source: palaces above pink clouds [seen: V0017709]; clouds that rain flowers (SBE 49 p. 43);
  the void below the Gōshō palace [seen].
- Mood: depth without danger; softness to the horizon.
- Technique:
  - **Far:** a raymarched cloud *slab* in the **sky shader** (the camera is always above it, and
    nothing sits inside it at distance), with Perlin-Worley density and a Nubis/HZD-style
    lighting model. Instead of a sun, it is **lit from within** (emission rising with depth,
    gold-pink at the core) and from the sky bands above. Render it in the quarter-res sky pass.
  - **Near:** `FogVolume` boxes with a custom fog shader (3D noise density, slow advection) where
    islands meet clouds, so geometry can stand *in* cloud.
- Difficulty: 4 (lighting the clouds beautifully without a sun is the hard part).
- Perf: ~1.5 ms at quarter-res on high; low preset swaps to a pre-baked cloud cubemap.

**P19. Thangka cloud lobes and comet tails (stylised hard clouds)**
- Source: scalloped lobes with internal shading, striped ribbon tails [seen: met_44602 detail];
  scalloped banks in parallel layers [seen: cma_119786]; spiral curls [seen: met_60778].
- Mood: the painting, made solid.
- Technique: **SDF metaball lobes** (5–30 spheres per cloud, generated from a 2D "ruyi" outline
  extruded and puffed) rendered as an opaque or dithered-alpha shell.
  - The shader gives each lobe its *own* gradient: white top, a pale blue-grey band at the inner
    lower edge, with a thin pink or gold rim.
  - Tails are spline ribbons with 3–5 parallel stripes, tapering, animating along their length.
  - These clouds carry figures and pavilions. Small ones drift as rafts with seated groups (the
    Tibetan cloud islands).
  - Mix: hard lobes near, volumetric (P18) far. The hybrid *is* the "thangka made real" look.
- Difficulty: 3. Perf: cheap meshes; avoid real alpha.

**P20. Banded sky (no sun)**
- Source: Taima bands lapis / white / gold [seen: met_45594]; no sun or moon (SBE 49 p. 43).
- Mood: the sky as a painted ground, not weather.
- Technique: a custom sky shader with **three horizontal bands** (deep lapis zenith, a narrow
  luminous white band, gold toward the horizon). The edges are slightly soft but distinct. There
  is **no sun disc** and no time of day.
  - Add faint drifting flower silhouettes and tiny distant figures (the transformation-Buddha
    rows of the paintings are *not* for this realm; use distant flying devas instead).
  - The sky feeds ambient light and reflections. Its radiance is the main fill light.
  - Decay variant: bands drift toward the Sukhāvatī night-teal, then toward dull grey.
- Difficulty: 1.

**P21. Rays from everything (towers of rays, ray bursts)**
- Source: "a thousand rays ... a tower of rays whose storeys and galleries are ten millions"
  (SBE 49 p. 171); rays from each lotus; spoked halos [seen].
- Mood: the air itself is structured by light.
- Technique: three layers.
  - (1) Ray-fan meshes on lotuses and jewels (P6).
  - (2) **A tower of rays:** a vertical stack of thin additive light-planes arranged as storeys
    (a "building" made only of light) above the central pond. Shader-only geometry.
  - (3) A **radial light-shaft post pass** (GPU Gems 3 ch. 13 style) in the Compositor, centred
    on bright emitters on screen, at low strength.

  Avoid generic god-rays from a sun; there is no sun.
- Difficulty: 2.

**P22. Sourceless volumetric glow**
- Source: light without source; air "fragrant" and perfumed; clouds of perfume.
- Mood: luminous, breathable air.
- Technique: global volumetric fog at low density, **albedo warm white**, with a small
  `volumetric_fog_emission` (gold-white) so the air itself glows. Local `FogVolume`s with
  coloured emission around the pond and the tree. Height falloff so the cloud sea reads thicker
  below. Lights have high `volumetric_fog_energy` but cast no shadows (no shadowed shafts, which
  would imply a source).
- Difficulty: 2. Perf: volumetric fog at medium froxel size ~1 ms.

### Living phenomena

**P23. Rain of flowers (the mandārava rain) and the renewing carpet**
- Source: mandārava rain three times a day and night (SBE 49 p. 95); the carpet "seven fathoms
  deep" that vanishes and renews six times (pp. 42–43); "rain of jewels, sandal powder,
  umbrellas, flags" (p. 43); sparse falling lotuses and petals [seen: met_44602 detail].
- Mood: generosity from nowhere; time, as a soft clock.
- Technique:
  - `GPUParticles3D` with mesh particles (5-petal and lotus meshes, coral-red / white / gold),
    tumbling. Spawned high in the volumetric air, drifting with the wind field.
  - **On the ground**, a **flower carpet** layer: a MultiMesh of flowers whose density follows a
    world "carpet" render target. It accumulates during a cycle; at the end of the cycle the
    flowers **vanish** (dissolve to light motes), and a new wave falls.
  - A **merit-clock tie**: as merit falls, the vanishing fails, so flowers stay, brown and wilt.
    The carpet becomes the first visible sign of decay.
  - Also the brief's "rain that never touches ground": in the air near the player, petals stop
    10–20 cm above surfaces and hover (a `GPUParticlesCollisionHeightField3D` + process-shader
    rule: on collision, freeze and slowly fade).
- Difficulty: 3. Perf: ≤30k particles high, 8k low; carpet via MultiMesh LOD.

**P24. Self-playing instruments in the air**
- Source: "instruments ... hung up in the open sky ... emit musical sounds without being struck"
  (SBE 49 p. 175); drums and lutes flying alone with ribbons [seen: met_45594, met_45201
  details].
- Mood: music without labour; slightly eerie.
- Technique: instrument meshes (lute, drum, mouth organ, flute, bell, conch) drifting on slow
  Lissajous paths, each with streaming red ribbons (a ribbon trail). Each is a spatial audio
  emitter carrying one stem of the god-realm music (`audio.md`). Visual twin: a faint halo pulse
  on each note.
- Difficulty: 2. Perf: trivial.

**P25. Birds that sing the dharma (kalaviṅka, swans, peacocks)**
- Source: swans, curlews and peacocks in concert six times a day; "made on purpose by the
  Tathagata", not animals (SBE 49 pp. 95–97); birds born from golden rays (p. 174).
- Mood: song as architecture; nothing living suffers here.
- Technique: birds with **gem-feather** materials (P2(a) on the feather cards; peacock eyes as
  emissive) that form out of a ray of light (a particle burst into a mesh) and dissolve back.
  Flocks via a boids GPU particle shader. The concert happens on the same cycle as the flower
  rain.
- Sensitivity: the texts say the birds proclaim dharma terms. **Don't render text or mantras on
  them**; let the song be musical (§7).
- Difficulty: 3.

**P26. Garlands that never fade (and the one that does)**
- Source: unfading garlands (Ganguli p. 171); the first sign of decay is the garland withering
  (Itivuttaka 83); the game's garland salient (`data/realms/gods.json`).
- Mood: freshness as identity; its loss is the loss of self.
- Technique: garland mesh (strung flowers, P6 petals). The shader has a `wilt` parameter
  0 → 1 that drives:
  - emission off;
  - hue toward brown;
  - petal curl (vertex);
  - droop (spring rest length);
  - a few petals detaching as particles.

  It is driven by the merit clock. The one garland in the dance is the hero salient.
- Difficulty: 2.

**P27. Mansions that rise from merit (vimāna) and fly**
- Source: Nandiya's mansion arises the moment the gift water falls (Burlingame vol. 3 p. 92);
  palanquin mansions fly at will to Nandana; each property mirrors a deed (Vimānavatthu pp. 2–3);
  palaces appear when desired (SBE 49 p. 41).
- Mood: the economy of heaven: everything here was *paid for*.
- Technique: mansion grammar (P12, small scale) with a **"condense" effect**: a mansion forms
  out of a column of light (vertex dissolve from top down + particles) when the player performs a
  generous act elsewhere (if the design ties a karma event to it), or as ambient spectacle. Flying
  palanquin mansions cross the sky on spline paths.
  - Decay counterpart: mansions with no owner, and the player's own mansion *unforming*.
- Difficulty: 3.

**P28. Airāvata, the elephant of thirty-three heads (the dance stage)**
- Source: Burlingame vol. 1 p. 320 (heads, tusks, tanks, lotuses, flowers, leaves, dancers, all
  in sevens); the white elephant at the palace gate [seen: V0017709].
- Mood: the most impossible thing in the realm; joy as recursion.
- Technique:
  - A vast white elephant form (sculpted / AI-3D base, then a custom shader of white marble-pearl
    with an inner glow) standing *in* the cloud sea far off, or partly dissolving into cloud.
  - **The fractal is instanced:** each tusk carries a lotus tank (a pond disc with P5 material);
    each tank 7 lotus plants (P6); each flower 7 petals; on each petal 7 dancers.
  - Only the **nearest tusk** is real geometry with animated dancers. Deeper levels are GPU
    instances with baked animation textures (vertex animation textures); the far heads are
    impostors.
  - Dancers are tiny gold figures (P16) at 7^n density, reading as glittering motion at distance.
- Difficulty: 5 (scale, readability, animation instancing).
- Perf: VAT-instanced dancers, 50k at distance as points or impostors.

**P29. The dance (devas and apsaras)**
- Source: "heavenly Apsarases dance" (SBE 49 p. 44); the Taima dance stage [seen]; the
  musician-bodhisattvas' instruments [seen]; flying apsaras with dissolving legs [seen:
  met_60778]; the game design: dancers and the garland salient inside the dance.
- Mood: endless pleasure; magnetic, and the trap (absorption).
- Technique:
  - A circular or square stage over gold water (P5) with a red carpet, rails and stairs, as in
    `met_45594`.
  - 7 to 49 dancers in nested rings, motion-captured or AI-animated loops with **ribbon scarves**
    (cloth or trail meshes).
  - Some dancers lift off and fly in horizontal poses like the Tang apsara, legs dissolving into
    scarf streams.
  - Music from P24.
  - The melt mechanic warps exactly this scene when the player is still.
- Difficulty: 4 (animation quality is the risk).

**P30. Sudhammā hall and the yellowstone throne (sinking seat)**
- Source: the Moot-hall where dharma is preached on the eighth day; the throne sinks half into the
  ground under Sakka and rises when he stands (Burlingame p. 320).
- Mood: soft power; even stone defers.
- Technique: a throne mesh of reddish-yellow translucent stone (jasmine colour, subsurface) whose
  height animates with occupancy (reuse P4's pressure field). A good small "impossible" detail
  near the palace. **Don't put a Buddha or a preacher in the hall**; it stands empty or with
  Sakka's attendants (§7).
- Difficulty: 1.

### Scale, time and decay

**P31. Scale ambiguity (yojana-scale forms)**
- Source: lotuses ten yojanas across, a tree a thousand yojanas tall, a palace seven hundred
  leagues (SBE 49 p. 36, 49; Burlingame p. 319).
- Mood: awe without fear; you cannot measure anything.
- Technique: repeat the *same* module (lotus, palace tier, tree) at 1×, 10× and 100× scale
  with identical detail density: a self-similar LOD where far giants get detail maps rescaled to
  look near. No atmospheric haze ramp tells distance (the fog is luminous, not grey). Parallel
  ranks of figures diminish in size *and* lift in the frame, as in the paintings. The camera FOV
  stays modest (60–70°) so giants don't distort.
- Difficulty: 3 (art direction, not code).

**P32. The creeper-grove of the dying (Cittalatā)**
- Source: "Thither they conduct the gods whose prognostics have appeared, and walk rejoicing"
  (Burlingame p. 321); companions keep their distance and throw flowers from afar (Patrul,
  `literature.md` §1.5).
- Mood: the first room in heaven that is sad, dressed up as a park.
- Technique: a grove at the level's edge. Hanging vines of gem-flowers (P1 materials on creeper
  splines) are *slightly* off: fewer rays, flowers already curling. Gods walk here in pairs, one
  dimmer than the other. This is where the descent point is (§4.4 C).
- Difficulty: 2.

**P33. The five signs as render states (decay ladder)**
- Source: Itivuttaka 83 / Patrul major signs; Kośa minor signs [remembered]; Nala's marks
  reversed.
- Mood: dread arriving through beauty.
- Technique: a single `decay` scalar (0–1, from the merit clock) drives a list of switches. See
  §7.2 for the full table. In short: garland wilt, flower carpet stops renewing, the player's own
  **shadow appears**, emissive dims, blink starts, ornaments' sounds turn harsh, water beads
  stay on skin, the cloud sea darkens, distant gods turn away.
- Difficulty: 2 (orchestration of existing primitives).

**P34. The wish-tree war-light (asura glow below)**
- Source: the wish tree's roots in the asura realm; asuras fall to the foot of Meru when cast out
  (Burlingame p. 319).
- Mood: the cost of paradise is happening just below.
- Technique: deep under the cloud sea, a faint flicker of red-orange (a shadowless light inside
  the cloud slab, modulated by a noise "battle" pattern). Barely visible at decay 0; stronger as
  decay rises. Audio: distant drums under the music.
- Difficulty: 1.

### Ranking

The ten that carry the most weight: **P3 lapis ground, P5 lotus pond of light, P1 seven-gem
trees, P16 bodies of light, P23 flower rain and renewing carpet, P19 + P18 thangka clouds over a
volumetric cloud sea, P10 pavilions on cloud stems, P20 banded sunless sky, P14 Indra's net,
P28 Airāvata's dancing tusks.** P33 (decay states) is not optional; it is how the others pay off.

---

## 4. Composition and light

### 4.1 From thangka composition to level layout

| Thangka principle (seen / `visual.md`) | Level / camera translation |
|---|---|
| Bilateral symmetry about a vertical axis (all Taima, `met_72419`) | the garden is laid out on a **north–south axis**: pond, stairs, dance terrace and palace all centred; the player enters on the axis facing the palace |
| Central figure biggest and highest | the palace and the great tree are the only things that break the skyline; everything else is horizontal |
| Registers stacked (sky / palace / court / pond / forecourt) | **terraces stepping up** toward the palace, each a register; elevation change replaces "higher in the frame" |
| Side columns of vignettes | **side galleries** along the east and west courts with small scenes (bathing, mansions, a muni with a lute) seen through colonnades |
| Ranks of figures in diagonals | devas in **ordered ranks** on terraces, receding; crowds as patterns, never milling |
| Parallel projection; distance = height in frame | long lenses for vistas (FOV 45–55 for scripted views); a high eye-line on terraces so the far palace sits *above* the near court |
| No cast shadows, no light direction | no shadow-casting key; GI and emission only (§4.2) |
| Flat mineral colour with gold | saturated albedos, gold metal everywhere, restrained roughness variation |
| Halos and rays as shapes | geometric halos and ray meshes, not bloom (P17, P21) |

**Garden layout (grid blueprint, north up):**

```
                 N   (sky bands; Indra's net overhead)
        ~~~~~~~~ cloud sea ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
                   [ VAIJAYANTA PALACE on cloud stems ]
                        |  stair of four gems  |
        [gallery]  [ upper terrace: Sudhamma hall, yellowstone throne ]  [gallery]
           T  T  T  T  T  T  T   (row of 7 gem trees)   T  T  T  T  T  T  T
        [gallery]  [  DANCE TERRACE  (stage over gold water)  ]  [gallery]
           T  T  T  T  T  T  T                          T  T  T  T  T  T  T
                 [   LOTUS POND OF LIGHT, 4 gem stairs   ]
           (Parijata wish tree NE)          (instruments drift in the air)
        [ W court: bathing pool ]   * ARRIVAL LOTUS *   [ E court: mansions ]
                         gold-cord lapis forecourt
        ~~~ island edge ~~~  CREEPER-GROVE (SW/S edge) ~~~ DESCENT STAIR ~~~
        ~~~~~~~~ cloud sea, Airavata far to the east ~~~~~~~~~~~~~~~~
```

The current gods chunk is one room ("garden" slot). The register logic still applies inside one
room: entry on the axis, pond, dance, palace backdrop, grove and descent at the edge.

### 4.2 The lighting rig: light without a single source

1. **No `DirectionalLight3D` casting shadows.** If a directional light is used at all, it is a
   weak, shadowless, *top-down* fill (energy ≤0.2) to keep PBR speculars alive.
2. **The sky shader is the main light.** Banded radiance, lapis above and gold below the eye
   line, gives a cool-top, warm-bottom fill. That is the reverse of earth: on earth the sun is
   warm from above and the ground cool. Here **the ground is the warm light** (gold), which reads
   as "not earth" at once.
3. **Emissive geometry plus SDFGI does the local lighting.** The gold sand, lotuses, gem
   facets, the lapis gold cords and the bodies of the gods are all static or near-static
   emitters. SDFGI settings: 4 cascades, occlusion on, `bounce_feedback` 0.5–0.7, energy
   1.2–1.5. Moving dancers receive GI and carry their own emission.
4. **Shadowless omni lights** for hero emitters (each tree's fruit cluster, the dance stage) with
   `shadow_enabled = false` and high `volumetric_fog_energy`. This is cheap in Forward+
   (clustered); budget ~64 visible.
5. **SSAO / SSIL off or very low.** Contact darkening reads as weight and shadow. Keep SSIL
   low; SDFGI handles bounce.
6. **Reflections:** SSR on (roughness cutoff ~0.4) for the lapis floor and water. One
   `ReflectionProbe` per court (box projection) catches what SSR misses.

### 4.3 Post

- **Tonemap:** Filmic (or ACES), exposure locked (no auto exposure: there's no day and no dark).
  White point high so gold and emission keep colour instead of clipping to white.
- **Glow:** multi-level, threshold just above albedo white, HDR scale moderate. Glow *finishes*
  halos, gems and rays; it must not wash the scene. Glow blend "additive" at low intensity or
  "softlight".
- **Colour grade:** a 3D LUT pushing toward the mineral palette (§2.7): saturate blue, green and
  vermilion; keep gold warm; lift shadows toward lapis instead of black (no black in the realm
  except the outline colour).
- **DOF:** a little far blur on vistas (CameraAttributesPractical) so giant forms feel far and
  painterly; never near blur.
- **Optional "thangka line" pass** (Compositor): a depth and normal edge detect drawing **indigo
  or lac-red** contours (`visual.md` §0.1) at 5–15% opacity on mid/far silhouettes only. Test it
  in hero shots. If it reads as "toon", cut it; the painterly feel should come from colour and
  composition first.
- **The melt** (existing post): runs on top. Compatible with all of the above.

### 4.4 Three hero vistas

**Vista A: Arrival ("waking on the lotus")**

The Vimānavatthu's gods wake as if from sleep and ask "what deed brought me here?" The player
spawns **seated in an opening lotus** at the near end of the pond, eye height 1.2 m, facing north
on the axis.

```
  sky:      [ deep lapis band ...... Indra's net glittering faintly ....... ]
            [ white luminous band ]   flying palanquin-mansion crossing  ->
  far:      gold band  .  VAIJAYANTA on paired cloud stems, tiers of green roofs
                       .  (100x scale, soft DOF)  cloud-sea glow underneath
  mid:      T T T T T T T  rows of 7 gem trees, canopies touching, festoons swaying
            T T T T T T T  ------------------------------------------------
            instruments drifting, mandarava petals falling slow and sparse
  near:     gold-lit pond: lotuses of blue / yellow / red / white splendour,
            ray fans; four gem stairs; water at your waist lowering as you rise
  you:      petals of your own lotus opening around the frame edges (first 4 s)
```

Beats:
1. Black-gold fade-in as your lotus petals open (frames the shot like a halo).
2. Water drops to ankle height as you stand (P7).
3. The first flower rain begins (cycle 1 of P23).
4. A bell-net sounds when the wind passes.

Camera rule: on the axis, palace centred, symmetric framing. The only asymmetric element is the
Pārijāta tree to the NE, so the eye travels.

**Vista B: The dance ("assemblies poised on elephants' tusks")**

From the dance terrace's east rail, looking across the stage toward the east cloud sea.

```
  sky:     lapis -> white -> gold bands; self-playing drum and lute with red ribbons
  far:     AIRAVATA rising white out of the cloud sea, heads in ranks like domes,
           tusks fanning; on each tusk a lotus tank; on each lotus, glints of
           dancers (instanced 7^n) - reads as a glittering coral reef of motion
  mid:     flying apsaras crossing horizontally, legs streaming into scarves
  near:    square stage on gold water, red carpet, vermilion rails;
           ring of 7 dancers inside ring of 21; musicians seated at the corners;
           THE GARLAND on one dancer (the salient), its petals the brightest thing
           in the frame - and, as merit falls, the only thing dimming
```

Camera rule: the stage is centred, with Airāvata exactly behind it on the same axis (*stacked
registers*: near dance, far dance). The melt starts *here* when the player is still, smearing
the dancers into gold ribbons. That is the realm's trap made beautiful.

**Vista C: The descent ("the stair with a shadow")**

At the SW edge, through the creeper-grove of the dying, the island ends. A **plain stair**
descends into the cloud sea. It is the *only unadorned object in the realm*: grey-white stone,
no gems, no emission. It is lit by the realm's **only directional light, warm, from below and
ahead**, so it casts the realm's only **hard shadow**.

```
  above:   creeper-grove arch: gem-vines slightly curled, two gods walking, one dim
  edge:    the gold island ends in soft cloud lobes; petals stop at the edge
  centre:  a narrow plain stair (cf. the White Path; the Sankassa ladder) going down
           and away, steps casting crisp shadows toward you
  below:   the cloud sea parts in a slot; far down, small warm earthly light:
           a hint of ochre ground, a white house, an ordinary dusk - the rung-5 look
  sound:   the heavenly music thins to one bell; wind becomes ordinary wind
```

Camera rule: vertical composition. The player looks *down* for the first time, and the frame
reads top-to-bottom like the Gōshō mandara and the White Path. "Humanity is considered an
attainment of felicity on the part of the gods" (Itivuttaka 83). The doorway to it is the first
thing in heaven that is *real*.

---

## 5. The ladder: Humans (rung 5) vs. Gods (rung 6)

Both rungs are free 3D with PBR. The god realm must still feel like a *step up* in rendering, not
just a change of décor. Rule: **Humans get the 2020 toolkit used plainly. Gods get 2026 features
used for the impossible.** Hold the expensive tricks back from Humans so they read as new in
heaven.

| Axis | Humans (rung 5, "ordinary modern beauty") | Gods (rung 6) |
|---|---|---|
| Key light | one real sun, time of day, warm key / cool shadow | no sun; sky and emission; warm *ground*, cool sky |
| Shadows | real cascaded shadows, contact shadows, AO | none; only as decay, and at the descent stair |
| GI | baked LightmapGI or SDFGI, plain | SDFGI driven by emissive geometry |
| Volumetrics | none or light haze | luminous fog, FogVolumes, cloud sea, ray towers |
| Materials | scanned real materials (Poly Haven / ambientCG): whitewash, wood, wool, ochre, dust, wear | impossible materials: gem trees, lapis with depth, gold water, light bodies |
| Transparency | windows and water, plain | refraction, dispersion, interior-mapped gems |
| Particles | dust motes, smoke from hearths | flower rain, renewing carpet, birds made of light |
| Reflection | SSR on wet stone, plain | SSR + probes on lapis; Indra's net |
| Scale | human, legible, roofs and fields | ambiguous; yojana-scale repeats |
| Composition | asymmetric, naturalistic, the path wanders | symmetric, axial, registers |
| Palette | earth: whitewash, kemar red-ochre, barley green, sky blue, grey | mineral: lapis, malachite, cinnabar, gold, pearl white |
| Imperfection | yes: dirt, sweat, weather, wear (the "human" beauty) | none; imperfection = decay |
| Camera | slight handheld bob, natural FOV 75 | slower glide (movement speed 0.8), steadier, longer lenses in vistas |
| Post | photographic: mild DOF, subtle grain, filmic, no glow | painterly: glow on halos, LUT to mineral palette, optional line pass |
| Sound | diegetic: wind, animals, voices, footsteps on earth | objects make music: trees, bells, water, instruments |

Two further rules keep the step up striking:
- **Humans should be lovely**: a golden-hour valley, barley, whitewashed houses, prayer flags in
  real wind. The beauty is *of the world*. Gods' beauty is *of the impossible*.
- **The descent stair (Vista C) previews rung 5.** The only shadow in heaven is a human shadow.
  The first frame of rung 5 should match the light glimpsed at the bottom of the stair, so the
  two rungs answer each other.

---

## 6. Technique references (links only)

Legend: **[opened]** = I fetched the URL this session and saw the right title or content;
**[remembered]** = cited from memory, URL not verified (or the site refused automated access).

Volumetric clouds and atmosphere
- Schneider & Vos, "The Real-time Volumetric Cloudscapes of Horizon Zero Dawn" (SIGGRAPH 2015
  Advances): https://www.guerrilla-games.com/read/the-real-time-volumetric-cloudscapes-of-horizon-zero-dawn [opened]
- Schneider, "Nubis: Authoring Real-Time Volumetric Cloudscapes with the Decima Engine"
  (SIGGRAPH 2017): https://www.guerrilla-games.com/read/nubis-authoring-real-time-volumetric-cloudscapes-with-the-decima-engine [opened]
- Advances in Real-Time Rendering course archive (Nubis³ 2022/2023 talks):
  https://advances.realtimerendering.com/ [remembered; site refused the automated request]
- Hillaire, "A Scalable and Production Ready Sky and Atmosphere Rendering Technique" (EGSR 2020):
  https://sebh.github.io/publications/egsr2020.pdf [opened]
- Wronski, "Volumetric Fog: Unified compute shader based solution to atmospheric scattering"
  (SIGGRAPH 2014), listed at https://bartwronski.com/publications/ [opened]
- Mitchell, "Volumetric Light Scattering as a Post-Process" (GPU Gems 3, ch. 13):
  https://developer.nvidia.com/gpugems/gpugems3/part-ii-light-and-shadows/chapter-13-volumetric-light-scattering-post-process [opened]
- Quílez, fBM and noise articles: https://iquilezles.org/articles/fbm/ [opened]

Godot 4.3 specifics
- Volumetric fog and FogVolumes: https://docs.godotengine.org/en/4.3/tutorials/3d/volumetric_fog.html [opened]
- SDFGI: https://docs.godotengine.org/en/4.3/tutorials/3d/global_illumination/using_sdfgi.html [opened]
- Reflection probes: https://docs.godotengine.org/en/4.3/tutorials/3d/global_illumination/reflection_probes.html [opened]
- Particles (GPUParticles3D, collision, attractors, trails): https://docs.godotengine.org/en/4.3/tutorials/3d/particles/index.html [opened]
- Advanced post-processing: https://docs.godotengine.org/en/4.3/tutorials/shaders/advanced_postprocessing.html [opened]
- Compositor / CompositorEffect (new in 4.3): https://docs.godotengine.org/en/4.3/tutorials/rendering/compositor.html [remembered]

Gems, refraction, dispersion
- Sousa, "Generic Refraction Simulation" (GPU Gems 2, ch. 19):
  https://developer.nvidia.com/gpugems/gpugems2/part-ii-shading-lighting-and-shadows/chapter-19-generic-refraction-simulation [opened]
- Guy & Soler, "Graphical Gems: Gemstone rendering" (SIGGRAPH 2004):
  https://maverick.inria.fr/Publications/2004/GS04/ [remembered; host timed out]
- Wyman, "An Approximate Image-Space Approach for Interactive Refraction" (SIGGRAPH 2005)
  [remembered]
- McGuire & Bavoil, "Weighted Blended Order-Independent Transparency" (JCGT 2013):
  https://jcgt.org/published/0002/02/09/ [remembered; the page resolved but its content is
  script-generated, so the title was not confirmed]
- Interior mapping: van Dongen, "Interior Mapping" (CGI 2008) [remembered]

Stylised-PBR hybrids and painterly real-time
- Motomura, "GuiltyGearXrd's Art Style: The X Factor Between 2D and 3D" (GDC 2015):
  https://www.gdcvault.com/play/1022031/ [opened]
- Edwards, "Sand Rendering in Journey" (GDC 2013): https://www.gdcvault.com/play/1017742/Sand-Rendering-in [opened]
- "Blowing from the West: Simulating Wind in Ghost of Tsushima" (GDC 2022):
  https://www.gdcvault.com/play/1027124/ [opened]
- Kyprianidis et al., "Image and Video Abstraction by Anisotropic Kuwahara Filtering" (2009):
  https://kyprianidis.com/p/pg2009/ [opened]
- Quílez, distance functions (for the SDF cloud lobes and the Indra lattice):
  https://iquilezles.org/articles/distfunctions/ [opened]
- Okami / Ōkami sumi-e rendering and Genshin Impact "stylized PBR" talks [remembered; no
  verified links]

Procedural architecture and plants
- Müller, Wonka, Haegler, Ulmer, Van Gool, "Procedural Modeling of Buildings" (SIGGRAPH 2006, CGA
  shape): https://dl.acm.org/doi/10.1145/1179352.1141931 [remembered; ACM refused the automated
  request]
- Wonka et al., "Instant Architecture" (SIGGRAPH 2003) [remembered]
- Runions, Lane, Prusinkiewicz, "Modeling Trees with a Space Colonization Algorithm" (2007):
  http://algorithmicbotany.org/papers/colonization.egwnp2007.html [opened]
- Prusinkiewicz & Lindenmayer, *The Algorithmic Beauty of Plants*:
  http://algorithmicbotany.org/papers/abop/abop.pdf [opened]
- Aliaga et al., inverse procedural modeling paper (EG 2012), PDF:
  https://www.cs.purdue.edu/cgvlab/papers/aliaga/eg2012.pdf [opened as PDF; exact title not
  read]

CC0 asset libraries (for the pipeline milestone)
- Poly Haven licence (CC0): https://polyhaven.com/license [opened]
- ambientCG licence (CC0): https://docs.ambientcg.com/license/ [opened]

---

## 7. Sensitivity and transience

### 7.1 What to avoid

- **No Buddha as a resident of the god realm.** Sukhāvatī's Amitābha belongs to a pure land, not
  to a heaven of the wheel. Don't put Amitābha, Śākyamuni or Maitreya enthroned in the garden as
  set dressing; it would turn liberation into a pleasure resort.
  - The one traditional exception is **the muni of the god realm**: in the wheel a white Buddha
    with a lute appears among the gods [seen: V0017705 detail; `visual.md` §1.3]. If he is used,
    he is a *teacher figure at the edge*, never a prop, with halo, seat and full respect
    (`visual.md` §7).
  - Same for the Buddha descending from the Thirty-three: don't stage it.
- **No mantras, seed syllables or dharma terms as decoration.** The texts have birds and water
  *sounding* dharma words. Render that as music and wordless tone, or as a translated English
  word in the cue text ("impermanent"). Never as Tibetan or Sanskrit script on objects, floors,
  bells, particles or UI flourishes (`visual.md` §7; `literature.md` §7).
- **No sacred figures as props or targets.**
  - Bodhisattvas, Tārās and dharma protectors don't appear as dancers or apsaras.
  - Apsaras and devas are worldly beings, so fine as dancers.
  - Don't reuse the raigō bodhisattva iconography (crowns, attributes, specific mudrās) for
    dancers; design deva costume from court dress, scarves and jewellery instead.
  - **No tantric yidams** (Hevajra and similar) in the heavens, even as statues. The Hevajra
    image is here for its gate plan only.
- **Feet and floors:** no lotus thrones, halos or mandala centres in floor patterns walked over.
  The lapis floor's gold grid and jewel knots are fine; a mandala of deities inlaid in the floor
  is not.
- **Swastikas:** the Sukhāvatī text lists the svastika among the tree's emblems (SBE 49 p. 50).
  Don't use it; use the endless knot, the nandyāvarta-like interlace without hooks, or the moon
  (`visual.md` §7).
- **Don't flatten Indra into a villain or a joke.** In Buddhist texts Śakra is a devoted lay
  follower and a protector of the dharma. The trap of heaven is structural (merit runs out), not a
  wicked king.
- **Clockwise:** any circling procession (dancers, mansions) goes clockwise seen from above.

### 7.2 The heavens must feel transient from the first frame

Beauty first, dread second; the signs are always there for those who look. Map the decay to the
primitives:

| Decay | Sign (source) | What changes |
|---|---|---|
| 0.0 | — | everything renews; the river's word "impermanent" is already in the water sound, unnoticed |
| 0.1 | ornaments sound harsh (Kośa minor 1) [remembered] | bell nets and jewellery audio detune; one bell cracks |
| 0.2 | body's light dims (Kośa minor 2; Patrul) | player's hands and nearby gods lose emission 20%; halo spokes thin |
| 0.3 | flowers stop vanishing (from SBE 49 p. 43, inverted) | the carpet stays and browns; P23 vanish fails |
| 0.4 | **garland withers** (Itivuttaka 83) | the salient garland wilts (P26); dancers glance at it |
| 0.5 | water clings to the skin (Kośa minor 3) | after wading, droplets bead and stay on hands (screen-space droplets) |
| 0.55 | eyes blink (Kośa minor 5; Nala reversed) | a slow dark blink every few seconds (screen fade); NPC gods blink |
| 0.6 | **the player's shadow appears** (Nala reversed) | the player's capsule starts casting a faint shadow from a weak top light; footsteps touch ground (no hover) |
| 0.7 | garments soil, sweat (Itivuttaka 83) | dust motes, a sheen on skin; the clean air gains drifting particles |
| 0.8 | companions keep away, throw flowers from afar (Patrul) | dancers' rings widen away from the player; petals thrown in arcs from a distance |
| 0.9 | no joy in the seat or the nectar (Itivuttaka 83) | sky bands slide toward night-teal and grey; cloud sea goes dull; the asura war-light below brightens (P34) |
| 1.0 | the fall | white, black, white, red (`gods.json` `fall_colors`) |

Throughout, the **descent stair** stays open and lit (Itivuttaka 83: the gods bid the dying god
"Go hence, sir, unto felicity"). Choosing it early is the realm's wisdom.

---

## 8. Bibliography (read for this brief)

Primary, public domain (scans on archive.org):
- F. Max Müller (tr.), *The Larger Sukhāvatīvyūha*, *The Smaller Sukhāvatīvyūha*; J. Takakusu
  (tr.), *The Amitāyur-dhyāna-sūtra*. In *Buddhist Mahāyāna Texts*, SBE 49 part II, Oxford 1894.
  archive.org `buddhistmahy02cowe`. Pages cited above are SBE pages.
- T. W. Rhys Davids (tr.), *Buddhist Suttas* (incl. the Mahā-Sudassana Sutta), SBE 11, 1881.
  archive.org `buddhistsuttas00daviuoft`.
- E. W. Burlingame (tr.), *Buddhist Legends* (Dhammapada commentary), Harvard Oriental Series
  28–30, 1921. Vol. 1: "How Magha became Sakka" pp. 315–322. Vol. 3: "Nandiya attains heavenly
  glory" pp. 92–94. archive.org `buddhistlegends01burluoft`, `buddhistlegends03burluoft`.
- K. M. Ganguli (tr.), *The Mahabharata*, Vana Parva section LVII (Nala and Damayantī), vol. 2
  of the P. C. Roy edition, Calcutta 1884–96, p. 171. archive.org `mahabharataofkri02royp`.

Read, in copyright (quoted briefly for reference):
- J. Kennedy & H. S. Gehman (tr.), *Minor Anthologies of the Pali Canon IV: Vimāna Vatthu;
  Peta Vatthu*, PTS 1942. archive.org `in.ernet.dli.2015.282259`.

Remembered (verify before quoting):
- Vasubandhu, *Abhidharmakośabhāṣya* III, tr. L. de La Vallée Poussin (1923–31) / L. Pruden
  (1988–90): Meru, Sudarśana, Vaijayanta, the four parks, Pārijāta, Sudharmā; the five lesser
  signs.
- Patrul Rinpoche, *Words of My Perfect Teacher* (Padmakara tr., 1994): gods' suffering
  (summarised in `literature.md` §1.5).
- F. H. Cook, *Hua-yen Buddhism: The Jewel Net of Indra* (1977).

Images: `media/heaven/LICENSES.md`.
