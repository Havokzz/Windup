# Windup: Cast Bar & Swing Timer

[![Discord: get help](https://img.shields.io/badge/DISCORD-GET%20HELP-add8e6?style=for-the-badge&logo=discord&logoColor=5865F2&labelColor=555555)](https://discord.gg/ZNZ2u7gmnF)

Windup puts your cast bar and your swing timer in one small block, so the two things you time your attacks around are in the same place. Health and resource bars and combo points can sit on top of it. The whole block moves as one piece.

It is built for WoW Forever and works for every class.

![Windup in a fight: a swing, a full cast, then the next swing](https://raw.githubusercontent.com/Havokzz/Windup/main/media/screenshots/windup-demo.gif)


## Setting it up

Windup works as soon as it is installed. The bars start unlocked in the middle of the screen: drag them where you want them, then click Lock.

- Left-click the minimap button, or type `/windup`, to open the options.
- Right-click the minimap button to lock or unlock the bars.
- Width, bar heights, text and visibility are all adjustable.

## What it shows

**Cast bar**
- Spell icon, spell name and cast time, as "1.2 / 2.0" or as time left.
- Channelled spells show the spell's name, not just "Channeling".
- Crafting shows the icon of the item you are making.
- A band at the end of the bar marks the spell queue window: once the bar reaches it, your next spell can be queued. It is subtle by default, and you can pick a brighter colour or turn it off.
- Can replace the game's own player cast bar.

![A cast in progress with the mana bar above and the swing timer below](https://raw.githubusercontent.com/Havokzz/Windup/main/media/screenshots/01-cast-and-swing.png)


**Swing timer**
- A thin bar attached to the cast bar that fills up to your next auto attack. It sits above the cast bar, directly under the resource bar, or below the cast bar if you prefer.
- One bar covers melee, wands, bows and guns, and changes colour to tell you which: green for melee, blue for ranged.
- Dual wielding adds a second bar in orange for the off-hand, on its own timer. It appears by itself the first time your off-hand weapon swings.
- Turns red when your target is out of reach, including a target that is too close for a bow or gun.
- Changes colour while Heroic Strike, Cleave, Maul or Raptor Strike is queued for your next swing.
- Show it always, only in combat, or only while you are swinging.

![The green melee swing bar under a rage bar](https://raw.githubusercontent.com/Havokzz/Windup/main/media/screenshots/02-melee-swing.png)

![The blue ranged swing bar on a hunter](https://raw.githubusercontent.com/Havokzz/Windup/main/media/screenshots/03-ranged-swing.png)

![The swing bar turned red with the target out of reach](https://raw.githubusercontent.com/Havokzz/Windup/main/media/screenshots/04-out-of-range.png)


**Resource bar**
- Mana, rage or energy on top of the block. It can be turned off.
- While you cast, the part of the bar the spell will use up is lightened, so you can see its cost before it lands.
- Optional text: current amount, maximum and percentage.

**Health bar**
- Your own health above the resource bar. It can be turned off.
- Incoming heals show as a fainter stretch past the end of your health.
- Shields show as stripes after your health. A shield bigger than the health you're missing is drawn over your health at its full size.
- Pick its colour: four greens including the game's own, red or your class colour.
- Optional text: current and maximum health, and a percentage.

**Combo points**
- A row of pips on top for rogues and cat-form druids. The last point is red, so a full set stands out.

![A rogue with four combo points, energy, and main-hand and off-hand swing bars](https://raw.githubusercontent.com/Havokzz/Windup/main/media/screenshots/05-rogue-dual-wield.png)


**Skins**
- Pick a look for the bars under Appearance in the options: Classic, Flat, Class colour, EllesmereUI style or DaylightUI style.
- The EllesmereUI and DaylightUI skins match those UI packs, and use their fonts if you have them installed.
- Pick a font too: Expressway (when Details, Plater or another addon provides it), Barlow, or the game's own.

![The DaylightUI skin: gradient fills, a framed cast bar and a slanted end](https://raw.githubusercontent.com/Havokzz/Windup/main/media/screenshots/11-skin-daylightui.png)

![The EllesmereUI skin: flat gold bars and clean text](https://raw.githubusercontent.com/Havokzz/Windup/main/media/screenshots/12-skin-ellesmereui.png)


## Who it is for

- **Hunters:** time shots around auto shot, and see the moment a mob gets inside your minimum range.
- **Warriors, rogues, paladins and shamans:** time abilities around your swings, with main hand and off-hand tracked separately.
- **Casters:** a clean cast bar, plus a wand timer when you are out of mana.

![A channelled spell showing its name](https://raw.githubusercontent.com/Havokzz/Windup/main/media/screenshots/07-mage-channel.png)

![The blue swing bar while wanding](https://raw.githubusercontent.com/Havokzz/Windup/main/media/screenshots/08-mage-wand.png)


## Options

![The options: profile, position, size and cast bar](https://raw.githubusercontent.com/Havokzz/Windup/main/media/screenshots/09-options-1.png)

![The options: swing timer, resource bar and combo points](https://raw.githubusercontent.com/Havokzz/Windup/main/media/screenshots/10-options-2.png)


## Profiles

All your characters share one Default profile, so you set Windup up once. If one character needs something different, give it its own profile from the options. You can also switch a character to a profile made on another character.

## Commands

- `/windup` opens the options
- `/windup unlock` shows the bars so they can be dragged
- `/windup lock` locks them in place
- `/windup reset` puts the current profile back to the defaults

## Good to know

- No libraries and no other addons needed.
- Works with the game's own swing timer option turned off.
- Built for WoW Forever (interface 16001).
- In English and Simplified Chinese (简体中文): it follows your game language, or pick one in the options.

Found a bug or have an idea? Ask in the [Discord](https://discord.gg/ZNZ2u7gmnF) or leave a comment, and I will take a look.
