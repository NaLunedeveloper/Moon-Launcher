#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
RES="$MODULE/src/main/res"
ACTIVITY_LAYOUT="$RES/layout/activity_launcher.xml"
LAUNCHER_JAVA="$MODULE/src/main/java/net/kdt/pojavlaunch/LauncherActivity.java"
HOME_CONTROLLER="$MODULE/src/main/java/com/movtery/zalithlauncher/ui/view/MoonHomeUiController.kt"
PROPERTIES="$MODULE/gradle.properties"

for file in "$ACTIVITY_LAYOUT" "$LAUNCHER_JAVA" "$HOME_CONTROLLER" "$PROPERTIES"; do
  test -s "$file" || { echo "Required Alpha 24 source is missing: $file" >&2; exit 1; }
done

mkdir -p "$RES/drawable"
cat > "$RES/drawable/moon_console_alpha24.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path
        android:fillColor="#00000000"
        android:strokeColor="#FFFFFFFF"
        android:strokeWidth="1.65"
        android:strokeLineCap="round"
        android:strokeLineJoin="round"
        android:pathData="M4.2,4.7 H19.8 C20.7,4.7 21.3,5.3 21.3,6.2 V17.8 C21.3,18.7 20.7,19.3 19.8,19.3 H4.2 C3.3,19.3 2.7,18.7 2.7,17.8 V6.2 C2.7,5.3 3.3,4.7 4.2,4.7 Z M6.5,9 L9.2,11.4 L6.5,13.8 M11.4,14 H16.8" />
    <path
        android:fillColor="#C5B2FF"
        android:pathData="M17.9,2.1 C16.2,3.8 16.3,6.1 18.1,7.2 C19.1,7.8 20.2,7.7 21.1,7.2 C20.5,9 18.8,10.1 17,9.7 C14.8,9.2 13.9,6.7 15,4.7 C15.6,3.5 16.7,2.5 17.9,2.1 Z" />
    <path
        android:fillColor="#C5B2FF"
        android:pathData="M12.1,2.2 L12.6,3.4 L13.8,3.9 L12.6,4.4 L12.1,5.6 L11.6,4.4 L10.4,3.9 L11.6,3.4 Z" />
</vector>
EOF

cat > "$RES/drawable/moon_role_badge_alpha24.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <corners android:radius="12dp" />
    <gradient android:angle="0" android:startColor="#8B65F2" android:endColor="#4568D9" />
    <stroke android:width="1dp" android:color="#BFAFFF" />
</shape>
EOF

python3 - "$ACTIVITY_LAYOUT" "$LAUNCHER_JAVA" "$HOME_CONTROLLER" "$PROPERTIES" "$RES/values/strings.xml" "$RES/values-en/strings.xml" <<'PY'
from pathlib import Path
import re
import sys

layout_path, java_path, controller_path, properties_path, ru_path, en_path = map(Path, sys.argv[1:7])
layout = layout_path.read_text(encoding="utf-8")
java = java_path.read_text(encoding="utf-8")
properties = properties_path.read_text(encoding="utf-8")
controller_path.parent.mkdir(parents=True, exist_ok=True)

def replace_once(source: str, old: str, new: str, label: str) -> str:
    count = source.count(old)
    if count == 0:
        if new in source:
            return source
        raise SystemExit(f"Could not locate {label}.")
    if count != 1:
        raise SystemExit(f"Expected one {label}; found {count}.")
    return source.replace(old, new, 1)

def find_tag(source: str, view_id: str) -> tuple[int, int, str]:
    pattern = re.compile(
        r'<[A-Za-z0-9_:.]+\b(?=[^>]*\bandroid:id="@\+id/' +
        re.escape(view_id) + r'")[^>]*>',
        re.DOTALL
    )
    matches = list(pattern.finditer(source))
    if len(matches) != 1:
        raise SystemExit(f"Expected exactly one {view_id} view; found {len(matches)}.")
    match = matches[0]
    return match.start(), match.end(), match.group(0)

def change_attr(tag: str, prefix: str, name: str, value: str, label: str) -> str:
    pattern = re.compile(r'\s+' + re.escape(prefix) + ':' + re.escape(name) + r'="[^"]*"')
    updated, count = pattern.subn('\n            ' + prefix + ':' + name + '="' + value + '"', tag, count=1)
    if count != 1:
        raise SystemExit(f"Could not safely update {label}.")
    return updated

# ---------------------------------------------------------------------------
# 1) Insert a real server-authorized Console shortcut beside the Website button.
# The Console opens the existing PAGE_ADMIN flow, which re-checks permissions
# against Moon Account before rendering the admin panel or terminal.
# ---------------------------------------------------------------------------
if 'android:id="@+id/moon_console_button"' not in layout:
    site_start, _, site_tag = find_tag(layout, "moon_website_button")
    if 'android:id="@+id/setting_button"' not in layout:
        raise SystemExit("The launcher settings control is missing.")
    group_start, group_end, group_tag = find_tag(layout, "moon_top_catalog_group")
    end_constraint = re.compile(r'app:layout_constraintEnd_to(?:StartOf|EndOf)="[^"]*"')
    if end_constraint.search(group_tag):
        new_group_tag, count = end_constraint.subn(
            'app:layout_constraintEnd_toStartOf="@id/moon_console_button"',
            group_tag,
            count=1
        )
        if count != 1:
            raise SystemExit("Could not move Moon Catalog toolbar group before Console.")
    else:
        raise SystemExit("The Moon catalog toolbar group has no horizontal end constraint.")

    console_button = '''        <LinearLayout
            android:id="@+id/moon_console_button"
            android:layout_width="wrap_content"
            android:layout_height="@dimen/_40sdp"
            android:layout_marginEnd="@dimen/_7sdp"
            android:background="@drawable/moon_top_catalog_button"
            android:clickable="true"
            android:contentDescription="@string/moon_admin_console"
            android:focusable="true"
            android:gravity="center"
            android:minWidth="@dimen/_42sdp"
            android:orientation="horizontal"
            android:paddingHorizontal="@dimen/_10sdp"
            android:visibility="gone"
            app:layout_constraintEnd_toStartOf="@id/moon_website_button"
            app:layout_constraintTop_toTopOf="parent"
            app:layout_constraintBottom_toBottomOf="parent">

            <ImageView
                android:id="@+id/moon_console_icon"
                android:layout_width="@dimen/_18sdp"
                android:layout_height="@dimen/_18sdp"
                android:contentDescription="@null"
                android:scaleType="fitCenter"
                android:src="@drawable/moon_console_alpha24" />

            <TextView
                android:id="@+id/moon_console_label"
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:layout_marginStart="@dimen/_6sdp"
                android:singleLine="true"
                android:text="@string/moon_admin_console_short"
                android:textColor="#F1EAFF"
                android:textSize="@dimen/_9ssp"
                android:textStyle="bold" />
        </LinearLayout>

'''
    layout = layout[:group_start] + new_group_tag + layout[group_end:]
    # Re-find the Website element after updating the earlier toolbar group.
    site_start, _, _ = find_tag(layout, "moon_website_button")
    layout = layout[:site_start] + console_button + layout[site_start:]

# Add an owner/official check immediately beside the active profile name.
if 'android:id="@+id/moon_profile_verified_badge"' not in layout:
    name_pattern = re.compile(
        r'<TextView\b(?=[^>]*\bandroid:id="@\+id/moon_profile_name")[^>]*/>',
        re.DOTALL
    )
    matches = list(name_pattern.finditer(layout))
    if len(matches) != 1:
        raise SystemExit(f"Expected exactly one moon_profile_name view; found {len(matches)}.")
    name_tag = matches[0].group(0)
    identity_row = '''<LinearLayout
                    android:id="@+id/moon_profile_identity_row"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:gravity="center_vertical"
                    android:orientation="horizontal">
''' + name_tag + '''
                    <TextView
                        android:id="@+id/moon_profile_verified_badge"
                        android:layout_width="wrap_content"
                        android:layout_height="wrap_content"
                        android:layout_marginStart="@dimen/_5sdp"
                        android:background="@drawable/moon_role_badge_alpha24"
                        android:clickable="true"
                        android:contentDescription="@string/moon_verified_role"
                        android:focusable="true"
                        android:gravity="center"
                        android:minWidth="@dimen/_17sdp"
                        android:paddingHorizontal="@dimen/_4sdp"
                        android:paddingVertical="@dimen/_1sdp"
                        android:text="✓"
                        android:textColor="#FFFFFF"
                        android:textSize="@dimen/_8ssp"
                        android:textStyle="bold"
                        android:visibility="gone" />
                </LinearLayout>'''
    layout = layout[:matches[0].start()] + identity_row + layout[matches[0].end():]

# Strings are added only when missing, so repeated CI application remains safe.
def add_string(path: Path, name: str, value: str) -> None:
    if path.exists():
        content = path.read_text(encoding="utf-8")
    else:
        path.parent.mkdir(parents=True, exist_ok=True)
        content = '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n</resources>\n'
    if re.search(rf'<string\s+name="{re.escape(name)}">', content):
        return
    escaped = (value.replace("&", "&amp;").replace("<", "&lt;")
                   .replace(">", "&gt;").replace("'", "\\'"))
    if "</resources>" not in content:
        raise SystemExit(f"Missing resources closing tag in {path}")
    content = content.replace("</resources>", f'    <string name="{name}">{escaped}</string>\n</resources>')
    path.write_text(content, encoding="utf-8")

add_string(ru_path, "moon_admin_console", "Защищённая консоль Moon")
add_string(ru_path, "moon_admin_console_short", "КОНСОЛЬ")
add_string(ru_path, "moon_verified_role", "Подтверждённая роль Moon Account")
add_string(en_path, "moon_admin_console", "Protected Moon Admin Console")
add_string(en_path, "moon_admin_console_short", "CONSOLE")
add_string(en_path, "moon_verified_role", "Verified Moon Account role")

# ---------------------------------------------------------------------------
# 2) Launcher listeners and role rendering.
# A checkmark is shown only when /api/auth/me returns an official Moon Account
# role for the same selected Moon game profile. No nickname-only owner shortcut.
# ---------------------------------------------------------------------------
if "MoonAccountActivity.PAGE_ADMIN" not in java:
    listener = '''        binding.moonConsoleButton.setOnClickListener(v -> {
            android.content.Intent adminIntent = new android.content.Intent(
                    this, com.movtery.zalithlauncher.ui.activity.MoonAccountActivity.class);
            adminIntent.putExtra(
                    com.movtery.zalithlauncher.ui.activity.MoonAccountActivity.EXTRA_PAGE,
                    com.movtery.zalithlauncher.ui.activity.MoonAccountActivity.PAGE_ADMIN);
            startActivity(adminIntent);
        });
'''
    setup_anchor = "    private void setupMoonNavigation() {\n"
    if java.count(setup_anchor) != 1:
        raise SystemExit("Cannot find setupMoonNavigation() for Console action.")
    java = java.replace(setup_anchor, setup_anchor + listener, 1)

# Keep the Console label/icon compact on narrow phones, like Website and Catalog.
if "private void updateMoonConsoleButton()" not in java:
    method = '''    private void updateMoonConsoleButton() {
        if (binding == null) return;
        boolean compact = getResources().getConfiguration().screenWidthDp < 760;
        binding.moonConsoleLabel.setVisibility(compact
                ? android.view.View.GONE : android.view.View.VISIBLE);
        int compactWidth = (int) (42 * getResources().getDisplayMetrics().density + 0.5f);
        android.view.ViewGroup.LayoutParams params = binding.moonConsoleButton.getLayoutParams();
        if (params != null) {
            params.width = compact
                    ? compactWidth : android.view.ViewGroup.LayoutParams.WRAP_CONTENT;
            binding.moonConsoleButton.setLayoutParams(params);
        }
    }

'''
    marker = "    private void processViews() {"
    if java.count(marker) != 1:
        raise SystemExit("Cannot find LauncherActivity method insertion point.")
    java = java.replace(marker, method + marker, 1)

# The existing responsive toolbar updater is called from setup and onResume.
# Add the Console sizing call at the end of that updater.
if "private void updateMoonTopCatalogButtons()" not in java:
    raise SystemExit("The existing responsive top toolbar updater is missing.")
if "updateMoonConsoleButton();" not in java:
    method_start = java.index("    private void updateMoonTopCatalogButtons() {")
    method_open = java.index("{", method_start)
    depth = 0
    method_end = -1
    for i in range(method_open, len(java)):
        if java[i] == "{":
            depth += 1
        elif java[i] == "}":
            depth -= 1
            if depth == 0:
                method_end = i
                break
    if method_end < 0:
        raise SystemExit("Cannot parse updateMoonTopCatalogButtons() body.")
    java = java[:method_end] + "        updateMoonConsoleButton();\n    " + java[method_end:]

# Replace the simple game-only profile renderer with a server-backed role refresh.
old_method = '''    private void updateMoonProfile() {
        if (binding == null) return;
        MinecraftAccount account = AccountsManager.INSTANCE.getCurrentAccount();
        if (account == null) {
            binding.moonProfileName.setText("Moon Account");
            binding.moonProfileProvider.setText("Выбери игровой аккаунт");
        } else {
            binding.moonProfileName.setText(account.username == null ? "Minecraft" : account.username);
            binding.moonProfileProvider.setText(AccountUtils.Companion.getAccountTypeName(this, account));
        }
    }
'''
new_method = '''    private long moonProfileRequestId = 0L;

    private void updateMoonProfile() {
        if (binding == null) return;
        MinecraftAccount account = AccountsManager.INSTANCE.getCurrentAccount();
        final String selectedName;
        final String provider;
        if (account == null) {
            selectedName = "";
            provider = "Выбери игровой аккаунт";
            binding.moonProfileName.setText("Moon Account");
        } else {
            selectedName = account.username == null ? "Minecraft" : account.username;
            provider = AccountUtils.Companion.getAccountTypeName(this, account);
            binding.moonProfileName.setText(selectedName);
        }
        binding.moonProfileProvider.setText(provider);
        binding.moonProfileVerifiedBadge.setVisibility(android.view.View.GONE);
        binding.moonConsoleButton.setVisibility(android.view.View.GONE);

        String savedMoonToken = com.movtery.zalithlauncher.account.MoonAccountSession.INSTANCE.token(this);
        if (savedMoonToken == null || savedMoonToken.isEmpty()) {
            return;
        }

        final long requestId = ++moonProfileRequestId;
        com.movtery.zalithlauncher.account.MoonAccountSession.INSTANCE.fetchProfile(this, user -> {
            if (binding == null || isFinishing() || isDestroyed() || requestId != moonProfileRequestId) {
                return kotlin.Unit.INSTANCE;
            }
            if (user == null) {
                binding.moonProfileVerifiedBadge.setVisibility(android.view.View.GONE);
                binding.moonConsoleButton.setVisibility(android.view.View.GONE);
                return kotlin.Unit.INSTANCE;
            }

            org.json.JSONObject permissions = user.optJSONObject("permissions");
            boolean canOpenConsole = permissions != null &&
                    permissions.optBoolean("admin_console", false);
            binding.moonConsoleButton.setVisibility(canOpenConsole
                    ? android.view.View.VISIBLE : android.view.View.GONE);
            updateMoonConsoleButton();

            String moonUsername = user.optString("username", "");
            String role = user.optString("role", "user").toLowerCase(java.util.Locale.ROOT);
            boolean selectedMoonAccount = account != null &&
                    moonUsername.equalsIgnoreCase(selectedName) &&
                    provider.toLowerCase(java.util.Locale.ROOT).contains("moon");
            boolean official = selectedMoonAccount &&
                    user.optBoolean("verification_badge", false) &&
                    !"user".equals(role);

            if (!official) {
                binding.moonProfileVerifiedBadge.setVisibility(android.view.View.GONE);
                binding.moonProfileProvider.setText(provider);
                return kotlin.Unit.INSTANCE;
            }

            String badgeLabel = user.optString("role_badge_label", role.toUpperCase(java.util.Locale.ROOT));
            String roleLabel = user.optString("role_label", badgeLabel);
            String roleDescription = user.optString("role_description", "Официальная роль Moon Account.");
            binding.moonProfileProvider.setText(provider + " · " + badgeLabel);
            binding.moonProfileVerifiedBadge.setVisibility(android.view.View.VISIBLE);
            binding.moonProfileVerifiedBadge.setOnClickListener(v ->
                    new androidx.appcompat.app.AlertDialog.Builder(this)
                            .setTitle("Официальный статус Moon")
                            .setMessage(role.toUpperCase(java.util.Locale.ROOT) + " — " + roleLabel +
                                    "\\n\\n" + roleDescription)
                            .setPositiveButton("Понятно", null)
                            .show());
            return kotlin.Unit.INSTANCE;
        });
    }
'''
if old_method in java:
    java = java.replace(old_method, new_method, 1)
elif "private long moonProfileRequestId" not in java:
    raise SystemExit("Could not locate the existing updateMoonProfile() implementation.")

# ---------------------------------------------------------------------------
# 3) Make the home character/stats/banner stack automatically on portrait phones
# and portrait tablets, while retaining the two-column landscape composition.
# The baseline ConstraintSet is cached so rotation back to landscape restores
# the exact original constraints rather than accumulating layout mutations.
# ---------------------------------------------------------------------------
controller = '''package com.movtery.zalithlauncher.ui.view

import android.content.Context
import android.content.res.Configuration
import android.view.View
import androidx.constraintlayout.widget.ConstraintLayout
import androidx.constraintlayout.widget.ConstraintSet
import com.movtery.zalithlauncher.R
import java.util.WeakHashMap

object MoonHomeUiController {
    private val baselineLayouts = WeakHashMap<ConstraintLayout, ConstraintSet>()

    @JvmStatic
    fun refresh(root: View) {
        val prefs = root.context.getSharedPreferences(
            "moon_home_ui", Context.MODE_PRIVATE
        )
        val player = root.findViewById<View>(R.id.moon_player_panel) ?: return
        val stats = root.findViewById<View>(R.id.moon_play_stats) ?: return
        val brand = root.findViewById<View>(R.id.moon_home_brand) ?: return
        val dock = root.findViewById<View>(R.id.moon_play_dock) ?: return
        val parent = player.parent as? ConstraintLayout ?: return

        player.visibility = if (prefs.getBoolean("show_player", true)) View.VISIBLE else View.GONE
        stats.visibility = if (prefs.getBoolean("show_stats", true)) View.VISIBLE else View.GONE

        val baseline = synchronized(baselineLayouts) {
            baselineLayouts[parent] ?: ConstraintSet().also {
                it.clone(parent)
                baselineLayouts[parent] = it
            }
        }
        val config = root.resources.configuration
        val stackPortrait = config.orientation == Configuration.ORIENTATION_PORTRAIT ||
            config.screenWidthDp < 640

        val constraints = ConstraintSet().apply { clone(baseline) }
        if (stackPortrait) {
            val density = root.resources.displayMetrics.density
            fun dp(value: Int): Int = (value * density + 0.5f).toInt()
            val availableHeight = config.screenHeightDp
            val playerHeight = when {
                availableHeight < 650 -> dp(168)
                availableHeight < 760 -> dp(188)
                else -> dp(205)
            }

            constraints.clear(R.id.moon_player_panel)
            constraints.constrainWidth(R.id.moon_player_panel, 0)
            constraints.constrainHeight(R.id.moon_player_panel, playerHeight)
            constraints.connect(
                R.id.moon_player_panel, ConstraintSet.START,
                ConstraintSet.PARENT_ID, ConstraintSet.START, dp(8)
            )
            constraints.connect(
                R.id.moon_player_panel, ConstraintSet.END,
                ConstraintSet.PARENT_ID, ConstraintSet.END, dp(8)
            )
            constraints.connect(
                R.id.moon_player_panel, ConstraintSet.TOP,
                ConstraintSet.PARENT_ID, ConstraintSet.TOP, dp(7)
            )
            constraints.connect(
                R.id.moon_player_panel, ConstraintSet.BOTTOM,
                R.id.moon_play_stats, ConstraintSet.TOP, dp(6)
            )

            constraints.clear(R.id.moon_play_stats)
            constraints.constrainWidth(R.id.moon_play_stats, 0)
            constraints.constrainHeight(R.id.moon_play_stats, ConstraintSet.WRAP_CONTENT)
            constraints.connect(
                R.id.moon_play_stats, ConstraintSet.START,
                ConstraintSet.PARENT_ID, ConstraintSet.START, dp(8)
            )
            constraints.connect(
                R.id.moon_play_stats, ConstraintSet.END,
                ConstraintSet.PARENT_ID, ConstraintSet.END, dp(8)
            )
            constraints.connect(
                R.id.moon_play_stats, ConstraintSet.TOP,
                R.id.moon_player_panel, ConstraintSet.BOTTOM, dp(6)
            )
            constraints.connect(
                R.id.moon_play_stats, ConstraintSet.BOTTOM,
                R.id.moon_home_brand, ConstraintSet.TOP, dp(7)
            )
            constraints.setVerticalBias(R.id.moon_play_stats, 0f)

            constraints.clear(R.id.moon_home_brand)
            constraints.constrainWidth(R.id.moon_home_brand, 0)
            constraints.constrainHeight(R.id.moon_home_brand, 0)
            constraints.connect(
                R.id.moon_home_brand, ConstraintSet.START,
                ConstraintSet.PARENT_ID, ConstraintSet.START, dp(8)
            )
            constraints.connect(
                R.id.moon_home_brand, ConstraintSet.END,
                ConstraintSet.PARENT_ID, ConstraintSet.END, dp(8)
            )
            constraints.connect(
                R.id.moon_home_brand, ConstraintSet.TOP,
                R.id.moon_play_stats, ConstraintSet.BOTTOM, dp(7)
            )
            constraints.connect(
                R.id.moon_home_brand, ConstraintSet.BOTTOM,
                R.id.moon_play_dock, ConstraintSet.TOP, dp(7)
            )
            constraints.setVerticalBias(R.id.moon_home_brand, 0f)
        }

        constraints.applyTo(parent)
        parent.requestLayout()
    }
}
'''
controller_path.write_text(controller, encoding="utf-8")

# Update the responsive home helper from the existing launcher setup/resume flow.
if "updateMoonConsoleButton();" not in java:
    raise SystemExit("Console responsive sizing method was not wired.")
if "MoonAccountActivity.PAGE_ADMIN" not in java:
    raise SystemExit("Console action was not wired.")
if "moonProfileRequestId" not in java:
    raise SystemExit("Server role refresh sequence was not written.")

# Version 0.6.3 / build 1075.
def set_property(source: str, key: str, value: str) -> str:
    pattern = re.compile(rf"(?m)^{re.escape(key)}=.*$")
    updated, count = pattern.subn(f"{key}={value}", source)
    if count != 1:
        raise SystemExit(f"Expected exactly one {key}; found {count}.")
    return updated

properties = set_property(properties, "launcher_version_code", "1075")
properties = set_property(properties, "launcher_version_name", "0.6.3")

layout_path.write_text(layout, encoding="utf-8")
java_path.write_text(java, encoding="utf-8")
properties_path.write_text(properties, encoding="utf-8")
print("Alpha 24: server-authorized Console shortcut beside Website.")
print("Alpha 24: Moon Account verified check with role details; no nickname-only OWNER trust.")
print("Alpha 24: home player/stats/banner stack on portrait phones and tablets, restore two-column landscape.")
print("Version set to Moon Launcher 0.6.3 (build 1075).")
PY

test -s "$RES/drawable/moon_console_alpha24.xml"
test -s "$RES/drawable/moon_role_badge_alpha24.xml"
grep -q 'moon_console_button' "$ACTIVITY_LAYOUT"
grep -q 'moon_profile_verified_badge' "$ACTIVITY_LAYOUT"
grep -q 'MoonAccountActivity.PAGE_ADMIN' "$LAUNCHER_JAVA"
grep -q 'verification_badge' "$LAUNCHER_JAVA"
grep -q 'ConstraintSet' "$HOME_CONTROLLER"
grep -Fxq 'launcher_version_code=1075' "$PROPERTIES"
grep -Fxq 'launcher_version_name=0.6.3' "$PROPERTIES"
echo "Moon Launcher Alpha 24 owner badge, console shortcut and adaptive home verified."
