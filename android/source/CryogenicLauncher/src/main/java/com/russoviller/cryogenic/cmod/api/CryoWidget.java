package com.russoviller.cryogenic.cmod.api;

import android.view.View;

/**
 * API 3: a floating widget that the user turns on/off in the game, in the CryoMods panel of the
 * Cryo-Mode menu (button next to the "CRYOGENIC" logo). Register it with
 * {@link CryoGameApi#addWidget}. The launcher creates the window, remembers if it was on and where
 * it was, and calls {@link #createView} every time the widget is shown.
 *
 * <p>Examples: a YouTube or Spotify player (use {@link CryoGameApi#createWebView}), a notes
 * pad, a chat, a timer, a map, a calculator... anything made of Android Views.</p>
 */
public interface CryoWidget {

    /** Creates the content of the widget. Main thread. */
    View createView(CryoGameWindow window);

    /** The widget was turned off or the game is closing: stop players, timers... Main thread. */
    default void onHidden(CryoGameWindow window) {
    }
}
