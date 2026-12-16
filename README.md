# AutoMount

A small World of Warcraft addon that summons your mount after every node gather. Note it will summon everywhere a loot window is closed, turn it off when not actively gathering.

It mounts in two situations:

- **After looting** – as soon as the loot window closes, your mount is summoned. On by default.
- **After standing still** – once you have stood still for a set number of seconds, your mount is summoned. Off by default; the delay defaults to 3 seconds.

## When it won't mount

AutoMount only summons a mount when it makes sense to. It does nothing while you are:

- in combat
- already mounted, dead, in a vehicle or on a flight path
- indoors, swimming or falling
- stealthed
- casting or channelling a spell
- eating or drinking

For the idle mount, the countdown restarts whenever you move, mount or dismount, so dismounting on purpose won't put you straight back on your mount. If mounting is blocked when the timer runs out (for example you're indoors or mid-cast), it keeps checking every half second until it can, as long as you stay put. Idle checks are switched off entirely during combat.

The mount used is the first one in your mount list.

## Commands

| Command | What it does |
| --- | --- |
| `/ath` | Toggle mounting after looting |
| `/ath on` / `/ath off` | Turn mounting after looting on or off |
| `/ath idle` | Toggle mounting after standing still |
| `/ath idle on` / `/ath idle off` | Turn mounting after standing still on or off |
| `/ath idle <seconds>` | Set the idle delay, from 0 (instant) to 30 seconds, to one decimal place |
| `/ath status` | Show the current settings |
| `/ath help` | List the commands |

Settings are saved per account and kept between sessions.

## Installation

Put the `AutoMount` folder (containing `AutoMount.toc` and `AutoMount.lua`) in `World of Warcraft\_<version>_\Interface\AddOns\`, then restart the game or `/reload`.
