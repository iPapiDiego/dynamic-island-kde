/*
    SPDX-FileCopyrightText: 2026 iPapiDiego

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Menú Isla draws its own opening and closing, and KWin's fades would run on top of them. This effect
// animates nothing: it claims the menu's popup as it appears and closes, which makes KWin's own effects
// (fadingpopups) leave it alone. Loaded by the menu (menu/effects/), found by the popup's title.
"use strict";

function claim(window, role) {
    if (window.caption === "menuisla-popup")
        effect.grab(window, role, true);
}

effects.windowAdded.connect(window => claim(window, Effect.WindowAddedGrabRole));
effects.windowClosed.connect(window => claim(window, Effect.WindowClosedGrabRole));
