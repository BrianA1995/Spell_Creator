# Rules

We build on this file as we go.

## How we work
1. One step at a time. Build only what was asked for, then stop and check in.
2. The game itself lives in `game/` (Godot). All art and sound come from pixel-yak through `export.bat`.
3. When an example is given, match it. Don't reinterpret it.

## Art
1. No AI-generated art. Everything is made through pixel-yak or in code.
2. High quality pixel art at 128×128. The two heroes are the style to match.
3. The arena is seen from straight above: hero, enemies, spells and walls. Only the menus and the character screen show the full character from the front.

## The game
- Mostly a test for the spell creator.
- A menu with character customization: male and female, hair, armor, weapons.
- The setting is an arena where different enemies come to fight you.
- No preset characters. Hair, headgear, chest, legs, boots, hands and weapon are each equipped on their own.
- Every character and item has its own animations. Characters have a dodge roll.
- Weapons include a bow, a crossbow and fist weapons.
- Playable with keyboard and mouse or with a controller. Every control can be changed in Settings.

## Crests and class stones
1. A character has 3 crests: two are chosen, the third is made by combining those two.
2. Each crest holds 3 class stones. Crest + stone = one skill, so the same crest gives different skills with different stones.
3. The combined crest also gives one ultimate: 9 skills + 1 ultimate = 10 abilities.
4. Everything is generated. Adding one crest creates its skills, its combinations with every other crest, their ultimates, and all the art and animations.
5. Adding a crest never changes the crests and skills that already exist.
6. Crests: Fire, Water, Storm, Shadow, Light. Stones: Barbarian, Ranger, Mage, Guardian, Rogue, Companion.
7. To add a crest: add one block at the end of `pixel-yak/games/spell-arena/game/crests/crests.js`, then double-click `export.bat` in `pixel-yak/games/spell-arena`.
8. Every skill is unique in design, animation and effect. No recolors, no repeats.
9. Skills come in four kinds, each with its own icon frame: active (square), aura (round), passive (diamond), ultimate (gold).
10. An aura affects the area around the character and is hardly visible. A passive has an icon but no animation.
11. In each crest, three class stones give an active skill, one gives an aura and one gives a passive. (Claude's choice, change it in `game/crests/kinds.js`.)

## Companions
1. The Companion stone awakens a companion in any crest. It takes one of that crest's three places.
2. A companion is a creature that is always beside the hero. It attacks by itself and nothing can hit it.
3. Each companion has 3 attacks of its own. They are generated with the crest, and no two are alike.
4. Companions have their own screen: shape, colour, what it wears, its three attacks, who it goes for and how it flies.

## Skill groups
The highest level: every skill and spell lands in exactly one group, by its main job.
1. Offensive: its main job is damage.
2. Defensive: prevents or absorbs damage.
3. Support: makes you or your companions stronger (healing, mana, buffs).
4. Control: limits enemies (stun, slow, root, pull, silence).
5. Utility: useful outside direct fighting power (teleport, movement, extra inventory, loot).
6. Companion: a creature that stays with you and fights on its own.

Affliction, terrain, summon and transformation are not groups. They are effects or ways to deliver a spell in any group.

## Skill stats (locked)
Every skill and spell is described with these 33 stats. A skill only uses the ones that fit it.
- **Type:** 1. passive or active · 2. one shot or channel · 3. single target or area damage · 4. instant or continuous effect · 5. damage type
- **Power:** 6. damage · 7. healing · 8. shield amount · 9. critical chance · 10. critical damage · 11. armor penetration
- **Reach:** 12. distance (range) · 13. area size · 14. number of targets · 15. number of projectiles · 16. projectile speed · 17. pierce · 18. bounces
- **Time:** 19. cooldown · 20. cast time · 21. duration · 22. tick rate · 23. number of hits · 24. charges
- **Cost:** 25. mana cost · 26. health cost · 27. stamina cost
- **Effect:** 28. effect chance · 29. effect strength · 30. effect duration · 31. max stacks · 32. knockback or pull · 33. life steal

## The spell creator
1. Its lists are the text files in `spell-creator/`, one option per line. They are meant to be added to and changed at any time.
2. No spell may feel like a copy or a plain mix of earlier ones, even after 10,000 spells.
3. Open `spell-creator/creator.tscn` and press F6. Skills are saved for the game with the Save button (see "Spells in the game").
4. One crest and one stone make one skill. A combination that was discovered stays the same; two crests always form the same third, in either order.
5. Every new skill is compared with all known ones, and balanced to its points in `power-budget.txt`, before it is saved in `spell-creator/library.json`.
6. Each skill saves look settings for the artwork. The art generator reads them; the spell algorithm never depends on the artwork.
7. The class stone decides how a skill is used: which deliveries, triggers and twists it may have, how far it reaches and what it costs. The crest decides what it is made of: damage type, extra effects, look and names. A Barbarian never makes a ranged skill. Each class is one line in `stones.txt`.
8. Every crest is one simple word: an element, a creature, an object, a feeling or an idea (Fire, Cat, Courage, Wander). The third crest is also one simple word, a new idea the two add up to and never a mix of their names (Blood + Shadow = Doom). They are in `formed-crests.txt`; several pairs may lead to the same one.
9. A new line may be just a name, but a new delivery is only used by the classes it is added to in `stones.txt`. A brand-new kind of rule also has to be taught in `maker.gd`; the screen says which ones are not.
10. Some skills strengthen your weapon, some conjure one (`weapons.txt`, and each class has its own), and some are passives you never see: those only have an icon.

11. Every list has 100 options. `kind X` in a line makes it a sort of X: it takes over everything the line does not say itself, and every class that may use X may use it too.
12. The first thing decided is the KIND of skill: Special attack (with your own weapon), Weapon enchantment, Conjuration, Spell, Movement, Summon, Familiar, Form, Passive or Aura. Each class leans to certain kinds (`kinds` in `stones.txt`), and kinds the build already has come up less.
13. A build is 9 skills. At most ONE of them is an aura; about two are passives. Every class can get an aura. Only about one in nine is a plain Spell; the rest are weapon skills, enchantments, conjured weapons, summons, pets, movement and forms.
14. Skills must differ in what they DO, not only in how they look. Each way and each twist is a small program of steps in `behaviours.txt` (fly, hop, swing, orbit, bite, follow …). A new way needs a line there. No circles that only shoot out and grow.
15. Pets, summoned beasts and beast forms follow the crest: a Dragon crest gives a drake or a lizard. `suits` in `creatures.txt` says which.
    - A pet (Familiar) is not cast. It is always at your side, walks with you, attacks enemies near you by itself and comes back (`companion.gd`).
    - A summon is called, stands on the field and fights for 6 to 10 seconds.
    - A weapon enchantment is seen on the weapon in your hand for as long as it lasts. A conjured weapon always looks like the weapon in its name.
16. Every option on the screen has a helper that shows when the mouse rests on it. The texts are in `help.txt`; a new option needs a line there.

## The art generator
1. No AI. It joins, bends, colours and moves the PNG parts in `spell-creator/art/`: bodies, weapons, motifs (what a crest stands for), bits (loose pieces) and surfaces (textures).
2. It is not tied to any picture: add, replace or delete a PNG and it works with what is there. Grey pictures, bright = hot, pointing right; 128 x 128 is best. `tags.txt` says what a picture is about, `palettes.txt` holds the colours, `layouts.txt` how each delivery is staged.
3. Every spell is compared with all the others by how it looks, and drawn again if it is too close.
4. The recipe of each spell is kept in `art.json`, apart from the spell itself. Drawing it again never changes the skill.
5. A spell is made of light: thin bright lines, white-hot cores, a glow around them and loose sparks, not big flat shapes. Nothing just pops in or out: it gathers, flashes, spreads and dies away, and leaves threads of light that drift apart (`matter.gd`, `show.gd`, `fx/`). `elements.txt` says what each damage type is made of (flames, bolts, crystals, smoke, vines and so on). How it gathers and flashes differs from spell to spell too.
6. The ideas in rule 5 were learned from pixelfx (github.com/patch-gg/pixelfx, MIT licence). None of its code or designs are used.

## The part maker
1. No AI. `forge.gd` draws new runes, crystals and weapons from drawing rules and dice, without reading any picture. The same number and options always give the same part.
2. The Art tuning tab has all the options and sliders. They come from one list in `style.gd`. Ready-made styles are in `art/art-styles.txt`.
3. A spell can get a part made only for it. `art/made-parts.txt` says which shapes can, and how look words change them (Ancient adds cracks). Shapes, tools and creatures are drawn from the plans in `art/drawn-shapes.txt`; a new plan is one line.
4. Parts you keep are saved as PNGs in `art/bodies` or `art/weapons`, with their words in `art/made-tags.txt`.
5. The Spells sliders change every spell at once. The shape sliders only change new spells and ones you redraw.
6. Runes must never look like hate symbols. The rules that prevent it are at the top of the rune part in `forge.gd`, and the art check looks for them.

## The animation algorithm
1. The order is: spell algorithm (`maker.gd`) → art algorithm (`artist.gd`, `forge.gd`) → animation algorithm (`animator.gd`). Each only reads what the one before it made.
2. An animation is put together from pieces in lists: 100 moves in `art-motions.txt` and the lists in `animation/`. A new piece is one line.
3. It treats drawn parts and ready-made pictures the same way. Your own PNGs and animation sheets come in on the page My art.
4. Of every new spell several versions are drawn and a judge keeps the best one. It only measures light, shape, movement and edges; there is no AI in it. The slider Quality sets how many.

## Skills in the game
1. Save puts a skill in `spells/<name>/`: small pictures (the thing, the crest sign, a loose bit, the ground, a hit, ribbons, and a weapon or creature if it has one), `icon.png` and `spell.json` with its text, stats, plain numbers and steps.
2. `spell-creator/spell_player.gd` plays it: `cast(parent, folder, world, aim)`; `world` holds the hero, the enemies and the edges of the arena. It moves the hero, hits, pushes, holds and drains enemies, and makes the twists happen. The top of the file says which methods a hero and an enemy may have.
3. The arena in the creator (`arena.gd`) uses the same player with the game's hero, weapons and enemies, so what you see there is what the game does.
4. The main game does not use created skills yet.
