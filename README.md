# MightyOmegaCombatVisualizer

A macro for AutoHotkey v1.1. It reads the screen and sends key presses; 
**It is not a cheat that is injected in game's memory;**

Made by Durochka.

**[Download the latest version](../../releases/latest)**

## Contents

- [Install](#install)
- [Keys and main features](#keys-and-main-features)
- [Quickswap back to your style](#quickswap-back-to-your-style)
- [What you see in game](#what-you-see-in-game)
- [Colours and themes](#colours-and-themes)
- [Discord alerts](#discord-alerts)
- [Everything else](#everything-else)
- [If something does not work](#if-something-does-not-work)

## Install

1. Install [AutoHotkey **v1.1**](https://www.autohotkey.com) (not v2).
2. Unzip the whole folder. Do not run it from inside the zip.
3. Double-click `MightyOmegaCombatVisualizer.ahk`. Keep the `files` folder next to it.
4. The settings open every time you start it. Later, press **F6** in game or use the tray icon.
5. Open **Screen check** with the game visible behind it. HP, stamina, hunger and skill slots should all be found.

> Press **F7** to pause before you type in chat or enter numbers in a shop. Everything saves by itself.

## Keys and main features

| Key | What it does |
| --- | --- |
| Left click (hold) | Hold M1: clicks again and again at the interval you set |
| W (hold) | Auto run: does the double tap for you |
| Q (hold) | Hold Q: repeats Q |
| Mouse 5 | Fast left clicks |
| F6 / F7 | Settings / pause |

In **Features** each one can be switched off or set to **Toggle** (press once for on, again for off). To switch Hold M1 on and off while you play, set a key for it in **Features** under **On / off keys**. Change any key in **Keys**: click it, then press the new key. Esc clears it.

## Quickswap back to your style

![The Skills page](images/skills.png)

1. In **Skills**, set **Your style is on key** to the slot of your fighting style.
2. Switch on **Back to your style**. After a skill you go back by yourself. **Auto use** also clicks the skill for you.
3. **Never go back after these** is the whitelist. Click the numbers of the skills that should stay in your hand.
4. Under **Quickswap keys** you can set a key that goes to your style right now, and one that switches quickswap on and off.

If a skill gets cancelled, raise **Back to the style after the click**.

## What you see in game

Everything on screen is off at first. Switch on the parts you want in **On screen**.

![Sample of the display](images/display.png)

- **Counters at shift lock:** FM1 and FM2 cooldowns next to the crosshair. If they do not show, open **On screen**, click **Edit** next to them and switch off **Shift lock only**.
- **Next to you:** HP, stamina and hunger as upright bars. They are hidden when you are full; you can change that with **Hide if full**.
- FM1 shows two times, for example `3.2 / 11.2`: ready in 3.2 s if you hit, in 11.2 s if you missed.

To move things, click **Move with the mouse**, drag them, then click **Done moving**.

## Colours and themes

![The Colours page](images/colours.png)

Open **Colours** and click a scheme to recolour the menu. Click a single colour to change only that part. **Colours in game** changes the bars, counters and text over the game.

### Make your own theme

![A custom theme](images/custom.png)

1. Pick a scheme and change colours, fonts and pictures as you like.
2. Click **Save as my own theme**. Click its name to rename it.
3. After more changes, click **Save** next to it. **Undo** goes back to the last saved version.

### Use your own picture

![The picture settings](images/pictures.png)

- **Background of the menu:** click **Choose** and pick a PNG, JPG, BMP or GIF. 780 x 620 pixels fits exactly.
- **Frame:** a PNG with a border and an empty middle, for example 280 x 60 pixels. Set **Corner size** to the size of one corner.
- **Pictures over the game:** up to 6, on the **Pictures** page.

## Discord alerts

1. In Discord: channel settings, Integrations, Webhooks, New Webhook, Copy URL.
2. In **While away** click **Paste link**, then **Send a test**.
3. Switch on **Macro guard** and choose what to be told about.

**Anti-AFK** on the same page clicks in the game every 10 minutes. The game must not be minimized.

> Alerts include a picture of the whole game window, with chat. Keep the webhook link private, and do not share `files\mo_macro.ini`: the link is in it.

## Everything else

- **Macros:** build steps by hand or record them in game (F6 stops).
- **Rules:** walk or press a key when HP or stamina is low.
- **Warnings:** hunger and sweat signs, also can be given with sound.
- **Profiles:** several complete sets of settings.

## If something does not work

- **No bars or cooldowns:** use **Screen check**. Nothing may cover the bars at the top left or the hotbar.
- **Keys do nothing:** press F7. If Roblox runs as administrator, start the macro as administrator too.
- **Start over:** close the macro and rename `files\mo_macro.ini`. This resets the Main settings, including the webhook.
