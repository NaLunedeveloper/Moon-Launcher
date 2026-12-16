package com.russoviller.cryowidgets;

import android.text.Editable;
import android.text.TextWatcher;
import android.view.Gravity;
import android.view.View;
import android.webkit.WebView;
import android.widget.EditText;
import android.widget.LinearLayout;

import com.russoviller.cryogenic.cmod.api.CryoGameApi;
import com.russoviller.cryogenic.cmod.api.CryoGameMod;
import com.russoviller.cryogenic.cmod.api.CryoGameWindow;
import com.russoviller.cryogenic.cmod.api.CryoModUi;
import com.russoviller.cryogenic.cmod.api.CryoWidget;
import com.russoviller.cryogenic.cmod.api.CryoWindowOptions;

/**
 * API 3 showcase (in-game side only):
 *  - "YouTube" widget: a floating WebView player.
 *  - "Notes" widget: a text pad saved in the mod preferences.
 *  - "Quick commands" menu entry: opens a window with buttons that send chat commands.
 * The user turns the widgets on/off in the game: Cryo-Mode menu > CryoMods (button next to the logo).
 */
public final class WidgetsGameMod implements CryoGameMod {

    @Override
    public void onGameStart(final CryoGameApi api) {
        // 1) YouTube player widget
        api.addWidget("youtube", "YouTube", null,
                new CryoWindowOptions("youtube").title("YouTube").size(360, 230).opacity(0.97f),
                new CryoWidget() {
                    private WebView web;

                    @Override
                    public View createView(CryoGameWindow window) {
                        web = api.createWebView("https://m.youtube.com");
                        return web;
                    }

                    @Override
                    public void onHidden(CryoGameWindow window) {
                        // stops the video when the widget is turned off
                        if (web != null) {
                            web.destroy();
                            web = null;
                        }
                    }
                });

        // 2) Notes widget (text saved while typing)
        api.addWidget("notes", "Notes", null,
                new CryoWindowOptions("notes").title("Notes").size(240, 180),
                new CryoWidget() {
                    @Override
                    public View createView(CryoGameWindow window) {
                        EditText text = new EditText(api.getActivity());
                        text.setGravity(Gravity.TOP | Gravity.START);
                        text.setTextColor(api.getUi().getTextColor());
                        text.setHintTextColor(api.getUi().getSecondaryTextColor());
                        text.setHint("Coordinates, ideas, recipes...");
                        text.setBackground(null);
                        text.setText(api.getPreferences().getString("notes", ""));
                        text.addTextChangedListener(new TextWatcher() {
                            @Override public void beforeTextChanged(CharSequence s, int a, int b, int c) { }
                            @Override public void onTextChanged(CharSequence s, int a, int b, int c) { }
                            @Override public void afterTextChanged(Editable s) {
                                api.getPreferences().putString("notes", s.toString());
                            }
                        });
                        return text;
                    }
                });

        // 3) Menu entry that opens a floating window
        api.addMenuItem("commands", "Quick commands", null, new Runnable() {
            @Override
            public void run() {
                CryoModUi ui = api.getUi();
                LinearLayout col = ui.column();
                col.addView(ui.button("Day", new View.OnClickListener() {
                    @Override public void onClick(View v) { send(api, "/time set day"); }
                }));
                col.addView(ui.button("Clear weather", new View.OnClickListener() {
                    @Override public void onClick(View v) { send(api, "/weather clear"); }
                }));
                col.addView(ui.secondaryButton("Creative", new View.OnClickListener() {
                    @Override public void onClick(View v) { send(api, "/gamemode creative"); }
                }));
                api.openWindow(new CryoWindowOptions("commands").title("Quick commands").size(220, 230), ui.scroll(col));
            }
        });
    }

    private static void send(CryoGameApi api, String command) {
        if (!api.sendChatMessage(command)) api.toast("Close the menu/inventory first");
    }

    @Override
    public void onGameExit(int exitCode) {
    }
}
