#!/usr/bin/env python3
"""Alpha 43: pointer-safe touch controls and adaptive Minecraft performance profiles."""
from pathlib import Path
import re

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
JAVA = MODULE / "src/main/java/com/movtery/zalithlauncher"
NET = MODULE / "src/main/java/net/kdt/pojavlaunch"
RES = MODULE / "src/main/res"


def read(path: Path) -> str:
    if not path.is_file():
        raise FileNotFoundError(path)
    return path.read_text(encoding="utf-8")


def write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def once(text: str, old: str, new: str, label: str) -> str:
    if new in text:
        return text
    count = text.count(old)
    if count != 1:
        raise SystemExit(f"{label}: expected exactly one anchor, found {count}")
    return text.replace(old, new, 1)


def replace_block(text: str, start: str, end: str, replacement: str, label: str) -> str:
    a = text.find(start)
    b = text.find(end, a + len(start)) if a >= 0 else -1
    if a < 0 or b < 0:
        if replacement.strip() in text:
            return text
        raise SystemExit(f"{label}: block markers not found")
    return text[:a] + replacement + text[b:]


def add_strings(path: Path, entries: dict[str, str]) -> None:
    text = read(path)
    for name, value in entries.items():
        pattern = rf'<string\s+name="{re.escape(name)}"[^>]*>[\s\S]*?</string>'
        if re.search(pattern, text):
            continue
        closing = text.rfind("</resources>")
        if closing < 0:
            raise SystemExit(f"Missing resources closing tag: {path}")
        value = value.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
        text = text[:closing] + f'    <string name="{name}">{value}</string>\n' + text[closing:]
    write(path, text)


def patch_touch_controls() -> None:
    control_button = NET / "customcontrols/buttons/ControlButton.java"
    source = read(control_button)
    source = once(
        source,
        "import android.util.TypedValue;\n",
        "import android.util.TypedValue;\nimport android.util.SparseBooleanArray;\n",
        "ControlButton SparseBooleanArray import"
    )
    source = once(
        source,
        "    protected boolean mIsPointerOutOfBounds = false;\n",
        "    private final SparseBooleanArray mActivePointers = new SparseBooleanArray();\n"
        "    private final SparseBooleanArray mOutOfBoundsPointers = new SparseBooleanArray();\n"
        "    private final SparseBooleanArray mSwipePointers = new SparseBooleanArray();\n"
        "    private boolean mInputPressed = false;\n",
        "per-pointer button state"
    )
    touch_start = '    @SuppressLint("ClickableViewAccessibility")\n    @Override\n    public boolean onTouchEvent(MotionEvent event) {'
    touch_end = "    @SuppressWarnings(\"BooleanMethodIsAlwaysInverted\")"
    touch_replacement = '''    private boolean hasActiveInsidePointer() {
        for (int i = 0; i < mActivePointers.size(); i++) {
            int pointerId = mActivePointers.keyAt(i);
            if (mActivePointers.valueAt(i) && !mOutOfBoundsPointers.get(pointerId, false)) return true;
        }
        return false;
    }

    private void refreshPressedState() {
        if (mProperties.isToggle) return;
        boolean pressed = hasActiveInsidePointer() || mSwipePointers.size() > 0;
        if (pressed != mInputPressed) {
            mInputPressed = pressed;
            sendKeyPresses(pressed);
        }
    }

    /** Called by ControlLayout when a finger slides onto or away from this button. */
    public void setSwipePointer(int pointerId, boolean pressed) {
        if (mProperties.isToggle) return;
        if (pressed) mSwipePointers.put(pointerId, true);
        else mSwipePointers.delete(pointerId);
        refreshPressedState();
    }

    /** Release every pointer before a layout is hidden, reloaded or detached. */
    public void cancelActivePointers() {
        ControlLayout layout = getControlLayoutParent();
        for (int i = 0; i < mActivePointers.size(); i++) {
            layout.releaseSwipePointer(mActivePointers.keyAt(i));
        }
        layout.releaseSwipeTargetsFor(this);
        mActivePointers.clear();
        mOutOfBoundsPointers.clear();
        mSwipePointers.clear();
        if (mProperties.isToggle && mIsToggled) {
            mIsToggled = false;
            invalidate();
            sendKeyPresses(false);
        }
        if (mInputPressed) {
            mInputPressed = false;
            sendKeyPresses(false);
        }
    }

    @SuppressLint("ClickableViewAccessibility")
    @Override
    public boolean onTouchEvent(MotionEvent event) {
        final int action = event.getActionMasked();
        switch (action) {
            case MotionEvent.ACTION_DOWN:
            case MotionEvent.ACTION_POINTER_DOWN: {
                int index = event.getActionIndex();
                int pointerId = event.getPointerId(index);
                mActivePointers.put(pointerId, true);
                mOutOfBoundsPointers.delete(pointerId);
                refreshPressedState();
                break;
            }

            case MotionEvent.ACTION_MOVE: {
                if (getProperties().passThruEnabled && CallbackBridge.isGrabbing()) {
                    View gameSurface = getControlLayoutParent().getGameSurface();
                    if (gameSurface != null) gameSurface.dispatchTouchEvent(event);
                }

                for (int i = 0; i < event.getPointerCount(); i++) {
                    int pointerId = event.getPointerId(i);
                    if (!mActivePointers.get(pointerId, false)) continue;

                    float x = event.getX(i);
                    float y = event.getY(i);
                    boolean outside = getProperties().isSwipeable &&
                            (x < 0f || x > getWidth() || y < 0f || y > getHeight());
                    boolean wasOutside = mOutOfBoundsPointers.get(pointerId, false);
                    if (outside != wasOutside) {
                        if (outside) mOutOfBoundsPointers.put(pointerId, true);
                        else mOutOfBoundsPointers.delete(pointerId);
                    }
                    if (getProperties().isSwipeable) {
                        // Re-check the target on every frame so a finger can glide
                        // across several controls without leaving the source button.
                        getControlLayoutParent().onTouch(this, event, i);
                    }
                }
                refreshPressedState();
                break;
            }

            case MotionEvent.ACTION_UP:
            case MotionEvent.ACTION_POINTER_UP: {
                int index = event.getActionIndex();
                int pointerId = event.getPointerId(index);
                boolean wasActive = mActivePointers.get(pointerId, false);

                if (getProperties().passThruEnabled) {
                    View gameSurface = getControlLayoutParent().getGameSurface();
                    if (gameSurface != null) gameSurface.dispatchTouchEvent(event);
                }

                if (wasActive) {
                    getControlLayoutParent().releaseSwipePointer(pointerId);
                    boolean toggleOnRelease = getProperties().isToggle &&
                            !mOutOfBoundsPointers.get(pointerId, false);
                    mActivePointers.delete(pointerId);
                    mOutOfBoundsPointers.delete(pointerId);

                    if (getProperties().isToggle) {
                        if (mActivePointers.size() == 0 && toggleOnRelease) triggerToggle();
                    } else {
                        refreshPressedState();
                    }
                }
                break;
            }

            case MotionEvent.ACTION_CANCEL:
                cancelActivePointers();
                break;

            default:
                return false;
        }

        return super.onTouchEvent(event);
    }

'''
    source = replace_block(source, touch_start, touch_end, touch_replacement, "ControlButton touch handler")
    write(control_button, source)

    control_layout = NET / "customcontrols/ControlLayout.java"
    source = read(control_layout)
    source = once(
        source,
        "import android.util.AttributeSet;\n",
        "import android.util.AttributeSet;\nimport android.util.SparseArray;\n",
        "ControlLayout SparseArray import"
    )
    source = once(
        source,
        "    public ControlLayout(Context ctx) {\n\t\tsuper(ctx);\n\t}\n\n\tpublic ControlLayout(Context ctx, AttributeSet attrs) {\n\t\tsuper(ctx, attrs);\n\t}",
        "    public ControlLayout(Context ctx) {\n\t\tsuper(ctx);\n\t\tsetMotionEventSplittingEnabled(true);\n\t}\n\n\tpublic ControlLayout(Context ctx, AttributeSet attrs) {\n\t\tsuper(ctx, attrs);\n\t\tsetMotionEventSplittingEnabled(true);\n\t}",
        "enable independent touch streams"
    )
    source = once(
        source,
        "\t\tmapTable.clear();",
        "\t\tmSwipeTargets.clear();",
        "clear pointer-specific swipe targets on layout reload"
    )
    source = once(
        source,
        "\t\tSystem.gc();\n\t\tmSwipeTargets.clear();",
        "\t\tmSwipeTargets.clear();",
        "remove forced GC during layout reload"
    )
    source = once(
        source,
        "final HashMap<View, ControlInterface> mapTable = new HashMap<>();",
        "private final SparseArray<ControlInterface> mSwipeTargets = new SparseArray<>();",
        "pointer-specific swipe target map"
    )
    swipe_start = "\t//While this is called onTouch, this should only be called from a ControlButton."
    swipe_end = '\t@SuppressLint("ClickableViewAccessibility")\n\t@Override\n\tpublic boolean onTouchEvent(MotionEvent event) {'
    swipe_replacement = '''    /**
     * Route a moving finger to a swipeable control. Coordinates are translated
     * from the source button's local space without mutating the shared MotionEvent.
     */
    public void onTouch(View source, MotionEvent event, int pointerIndex) {
        if (pointerIndex < 0 || pointerIndex >= event.getPointerCount()) return;

        int pointerId = event.getPointerId(pointerIndex);
        float x = source.getX() + event.getX(pointerIndex);
        float y = source.getY() + event.getY(pointerIndex);

        ControlInterface lastTarget = mSwipeTargets.get(pointerId);
        boolean insideSource = x >= source.getX() && x <= source.getX() + source.getWidth()
                && y >= source.getY() && y <= source.getY() + source.getHeight();
        if (insideSource) {
            if (lastTarget != null) releaseSwipePointer(pointerId);
            return;
        }

        if (lastTarget != null) {
            View targetView = lastTarget.getControlView();
            boolean stillInside = x >= targetView.getX() &&
                    x <= targetView.getX() + targetView.getWidth() &&
                    y >= targetView.getY() &&
                    y <= targetView.getY() + targetView.getHeight();
            if (stillInside) return;

            if (lastTarget instanceof ControlButton) {
                ((ControlButton) lastTarget).setSwipePointer(pointerId, false);
            } else {
                lastTarget.sendKeyPresses(false);
            }
            mSwipeTargets.remove(pointerId);
        }

        for (ControlInterface button : getButtonChildren()) {
            View targetView = button.getControlView();
            if (targetView == source || !button.getProperties().isSwipeable) continue;

            if (x >= targetView.getX() &&
                    x <= targetView.getX() + targetView.getWidth() &&
                    y >= targetView.getY() &&
                    y <= targetView.getY() + targetView.getHeight()) {
                if (button instanceof ControlButton) {
                    ((ControlButton) button).setSwipePointer(pointerId, true);
                } else {
                    button.sendKeyPresses(true);
                }
                mSwipeTargets.put(pointerId, button);
                return;
            }
        }
    }

    /** Release a swipe target belonging to exactly one finger. */
    public void releaseSwipePointer(int pointerId) {
        ControlInterface target = mSwipeTargets.get(pointerId);
        if (target instanceof ControlButton) {
            ((ControlButton) target).setSwipePointer(pointerId, false);
        } else if (target != null) {
            target.sendKeyPresses(false);
        }
        mSwipeTargets.remove(pointerId);
    }

    /** Remove every incoming swipe reference before a control is hidden or detached. */
    public void releaseSwipeTargetsFor(ControlInterface control) {
        for (int i = mSwipeTargets.size() - 1; i >= 0; i--) {
            int pointerId = mSwipeTargets.keyAt(i);
            if (mSwipeTargets.valueAt(i) != control) continue;

            mSwipeTargets.removeAt(i);
            if (control instanceof ControlButton) {
                ((ControlButton) control).setSwipePointer(pointerId, false);
            } else {
                control.sendKeyPresses(false);
            }
        }
    }

'''
    source = replace_block(source, swipe_start, swipe_end, swipe_replacement, "ControlLayout swipe router")
    # Release active keys before controls are removed or hidden.
    source = once(
        source,
        "\tprivate void removeAllButtons() {\n\t\tfor(ControlInterface button : getButtonChildren()){\n\t\t\tremoveView(button.getControlView());",
        "\tprivate void removeAllButtons() {\n\t\tfor(ControlInterface button : getButtonChildren()){\n\t\t\tif (button instanceof ControlButton) ((ControlButton) button).cancelActivePointers();\n\t\t\tremoveView(button.getControlView());",
        "release controls when reloading layouts"
    )
    source = once(
        source,
        "\t\tmControlVisible = isVisible;\n\t\tfor(ControlInterface button : getButtonChildren()){",
        "\t\tmControlVisible = isVisible;\n\t\tif (!isVisible) {\n\t\t\tfor (ControlInterface button : getButtonChildren()) {\n\t\t\t\tif (button instanceof ControlButton) ((ControlButton) button).cancelActivePointers();\n\t\t\t}\n\t\t}\n\t\tfor(ControlInterface button : getButtonChildren()){",
        "release held controls when hiding layout"
    )
    source = once(
        source,
        "\t\tSystem.gc();\n\t\t//i wanna be sure that all the removed Views will be removed after a reload\n\t\t//because if frames will slowly go down after many control changes it will be warm and bad",
        "\t\t// Let the Android runtime collect removed controls naturally; forced GC causes UI pauses.",
        "remove forced GC after button removals"
    )
    write(control_layout, source)

    # A drawer should switch once when the complete press ends, not once per lifted finger.
    drawer = NET / "customcontrols/buttons/ControlDrawer.java"
    source = read(drawer)
    source = once(
        source,
        "                case MotionEvent.ACTION_UP: // 1\n                case MotionEvent.ACTION_POINTER_UP: // 6\n                    switchButtonVisibility();",
        "                case MotionEvent.ACTION_UP: // switch only after the final pointer is released\n                    switchButtonVisibility();",
        "prevent drawer toggling on every pointer-up event"
    )
    write(drawer, source)

    sub_button = NET / "customcontrols/buttons/ControlSubButton.java"
    source = read(sub_button)
    source = once(
        source,
        "        parentDrawer.drawerData.buttonProperties.remove(getProperties());\n        parentDrawer.drawerData.buttonProperties.remove(getProperties());",
        "        parentDrawer.drawerData.buttonProperties.remove(getProperties());",
        "remove duplicate subbutton deletion"
    )
    write(sub_button, source)

    # Preserve the selected physical finger when the pointer count changes.
    tracker = NET / "customcontrols/mouse/PointerTracker.java"
    source = read(tracker)
    start = "    public int trackEvent(MotionEvent motionEvent) {"
    end = "    public float[] getMotionVector() {"
    tracker_replacement = '''    public int trackEvent(MotionEvent motionEvent) {
        final int action = motionEvent.getActionMasked();

        if (action == MotionEvent.ACTION_POINTER_UP &&
                motionEvent.getPointerId(motionEvent.getActionIndex()) == mTrackedPointerId) {
            int liftedIndex = motionEvent.getActionIndex();
            int replacementIndex = liftedIndex == 0 ? 1 : 0;
            if (replacementIndex < motionEvent.getPointerCount()) {
                mTrackedPointerId = motionEvent.getPointerId(replacementIndex);
                mPointerCount = motionEvent.getPointerCount() - 1;
                mLastX = motionEvent.getX(replacementIndex);
                mLastY = motionEvent.getY(replacementIndex);
                mMotionVector[0] = 0f;
                mMotionVector[1] = 0f;
                mColdStart = false;
                return replacementIndex;
            }
        }

        int trackedPointerIndex = motionEvent.findPointerIndex(mTrackedPointerId);
        if (trackedPointerIndex == -1 || mColdStart) {
            startTracking(motionEvent);
            mMotionVector[0] = 0f;
            mMotionVector[1] = 0f;
            return 0;
        }

        float trackedX = motionEvent.getX(trackedPointerIndex);
        float trackedY = motionEvent.getY(trackedPointerIndex);

        // Pointer-down/up changes the count, not the identity of the finger
        // being tracked. Keep that identity instead of jumping to pointer 0.
        mPointerCount = motionEvent.getPointerCount();
        if (action == MotionEvent.ACTION_POINTER_DOWN || action == MotionEvent.ACTION_POINTER_UP) {
            mLastX = trackedX;
            mLastY = trackedY;
            mMotionVector[0] = 0f;
            mMotionVector[1] = 0f;
            return trackedPointerIndex;
        }

        mMotionVector[0] = trackedX - mLastX;
        mMotionVector[1] = trackedY - mLastY;
        mLastX = trackedX;
        mLastY = trackedY;
        return trackedPointerIndex;
    }

'''
    source = replace_block(source, start, end, tracker_replacement, "PointerTracker pointer identity")
    write(tracker, source)

    ingame = NET / "customcontrols/mouse/InGameEventProcessor.java"
    source = read(ingame)
    source = once(
        source,
        "            case MotionEvent.ACTION_MOVE:\n                mTracker.trackEvent(motionEvent);",
        "            case MotionEvent.ACTION_POINTER_DOWN:\n            case MotionEvent.ACTION_POINTER_UP:\n                mTracker.trackEvent(motionEvent);\n                break;\n            case MotionEvent.ACTION_MOVE:\n                mTracker.trackEvent(motionEvent);",
        "keep cursor tracking stable during multi-touch transitions"
    )
    write(ingame, source)


def add_performance_settings() -> None:
    all_settings = JAVA / "setting/AllSettings.kt"
    source = read(all_settings)
    source = once(
        source,
        '        val appLanguage = StringSettingUnit("moonAppLanguage", "ru")',
        '        val appLanguage = StringSettingUnit("moonAppLanguage", "ru")\n\n'
        '        @JvmStatic\n'
        '        val moonPerformanceProfile = StringSettingUnit("moonPerformanceProfile", "balanced")',
        "persistent Moon performance profile"
    )
    write(all_settings, source)

    settings_fragment = JAVA / "ui/fragment/SettingsFragment.kt"
    source = read(settings_fragment)
    source = once(
        source,
        "import com.movtery.zalithlauncher.ui.fragment.settings.MoonThemeSettingsFragment\n",
        "import com.movtery.zalithlauncher.ui.fragment.settings.MoonThemeSettingsFragment\n"
        "import com.movtery.zalithlauncher.ui.fragment.settings.MoonPerformanceSettingsFragment\n",
        "performance settings fragment import"
    )
    source = once(source, "override fun getItemCount(): Int = 7", "override fun getItemCount(): Int = 8", "eight settings tabs")
    source = once(
        source,
        "                6 -> MoonThemeSettingsFragment(fragment)\n"
        "                else -> VideoSettingsFragment()",
        "                6 -> MoonThemeSettingsFragment(fragment)\n"
        "                7 -> MoonPerformanceSettingsFragment()\n"
        "                else -> VideoSettingsFragment()",
        "connect Moon Performance settings page"
    )
    write(settings_fragment, source)

    category = JAVA / "ui/fragment/settings/SettingCategory.kt"
    source = read(category)
    source = once(
        source,
        "VIDEO, CONTROL, GAME, LAUNCHER, EXPERIMENTAL, MOBILEGLUES, THEME",
        "VIDEO, CONTROL, GAME, LAUNCHER, EXPERIMENTAL, MOBILEGLUES, THEME, PERFORMANCE",
        "performance category enum"
    )
    write(category, source)

    tab_layout = RES / "layout/fragment_settings.xml"
    source = read(tab_layout)
    performance_tab = '''            <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:padding="@dimen/_8sdp">
                <ImageView
                    android:id="@+id/moon_performance_image"
                    android:layout_width="@dimen/_28sdp"
                    android:layout_height="@dimen/_28sdp"
                    android:layout_centerVertical="true"
                    android:layout_marginStart="@dimen/_6sdp"
                    android:background="@android:color/transparent"
                    android:contentDescription="@string/moon_settings_tab_performance"
                    android:scaleType="fitCenter"
                    app:srcCompat="@drawable/ic_moon_performance" />
                <TextView
                    android:layout_width="0dp"
                    android:layout_height="wrap_content"
                    android:layout_alignParentEnd="true"
                    android:layout_centerVertical="true"
                    android:layout_marginStart="@dimen/_8sdp"
                    android:layout_toEndOf="@+id/moon_performance_image"
                    android:text="@string/moon_settings_tab_performance"
                    android:textColor="@color/black_or_white" />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

        </com.angcyo.tablayout.DslTabLayout>'''
    source = once(source, "        </com.angcyo.tablayout.DslTabLayout>", performance_tab, "add Moon Performance navigation tab")
    write(tab_layout, source)

    write(RES / "drawable/ic_moon_performance.xml", '''<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp" android:height="24dp"
    android:viewportWidth="24" android:viewportHeight="24">
    <path android:fillColor="#FFB9A7FF"
        android:pathData="M3,3h2v18H3zM7,13h2v8H7zM11,8h2v13h-2zM15,4h2v17h-2zM19,10h2v11h-2z"/>
    <path android:fillColor="#FF8CCBFF"
        android:pathData="M4,2a1,1 0,1 0,0 2a1,1 0,0 0,0 -2M8,10a1,1 0,1 0,0 2a1,1 0,0 0,0 -2M12,5a1,1 0,1 0,0 2a1,1 0,0 0,0 -2M16,1a1,1 0,1 0,0 2a1,1 0,0 0,0 -2M20,7a1,1 0,1 0,0 2a1,1 0,0 0,0 -2"/>
</vector>
''')

    write(RES / "layout/settings_fragment_performance.xml", '''<?xml version="1.0" encoding="utf-8"?>
<ScrollView xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:fillViewport="true"
    android:clipToPadding="false">
    <LinearLayout
        android:id="@+id/moon_performance_container"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:orientation="vertical"
        android:padding="@dimen/_12sdp" />
</ScrollView>
''')

    performance_fragment = r'''package com.movtery.zalithlauncher.ui.fragment.settings

import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.view.Gravity
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import com.movtery.anim.AnimPlayer
import com.movtery.anim.animations.Animations
import com.movtery.zalithlauncher.R
import com.movtery.zalithlauncher.databinding.SettingsFragmentPerformanceBinding
import com.movtery.zalithlauncher.feature.customprofilepath.ProfilePathHome
import com.movtery.zalithlauncher.feature.version.VersionsManager
import com.movtery.zalithlauncher.setting.AllSettings
import java.io.File
import net.kdt.pojavlaunch.Tools
import net.kdt.pojavlaunch.prefs.LauncherPreferences

class MoonPerformanceSettingsFragment :
    AbstractSettingsFragment(R.layout.settings_fragment_performance, SettingCategory.PERFORMANCE) {

    private lateinit var binding: SettingsFragmentPerformanceBinding

    private data class Profile(
        val id: String,
        val title: String,
        val description: String,
        val renderDistance: Int,
        val simulationDistance: Int,
        val maxFps: Int,
        val particles: Int,
        val resolution: Int
    )

    private val profiles = listOf(
        Profile("fps", "Максимум FPS", "Минимум тяжёлых эффектов и меньшее разрешение для слабых устройств.", 5, 4, 120, 2, 70),
        Profile("balanced", "Баланс", "Плавная игра без чрезмерной нагрузки на процессор и видеоядро.", 8, 5, 60, 1, 85),
        Profile("quality", "Качество", "Более высокая дальность прорисовки и чёткая картинка.", 12, 8, 90, 0, 100)
    )

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        binding = SettingsFragmentPerformanceBinding.inflate(inflater, container, false)
        return binding.root
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        val root = binding.moonPerformanceContainer
        root.removeAllViews()

        addText(root, getString(R.string.moon_performance_title), 22f, Color.WHITE, true, 0, 4)
        addText(root, getString(R.string.moon_performance_description), 13f, 0xFFBDB6D2.toInt(), false, 0, 14)

        val deviceRam = Tools.getTotalDeviceMemory(requireContext())
        val autoProfile = when {
            deviceRam < 3072 -> profiles[0]
            deviceRam < 6144 -> profiles[1]
            else -> profiles[2]
        }
        addCard(root, getString(R.string.moon_performance_recommended),
            getString(R.string.moon_performance_recommended_desc, deviceRam / 1024)) {
            applyProfile(autoProfile)
        }

        profiles.forEach { profile ->
            addCard(root, profile.title, profile.description) { applyProfile(profile) }
        }

        addCard(root, getString(R.string.moon_performance_restore),
            getString(R.string.moon_performance_restore_desc)) {
            restoreOriginalSettings()
        }

        addText(
            root,
            getString(R.string.moon_performance_footer),
            11f,
            0xFF9D96B3.toInt(),
            false,
            8,
            8
        )
    }

    private fun applyProfile(profile: Profile) {
        captureOriginalSettings()

        AllSettings.moonPerformanceProfile.put(profile.id).save()
        AllSettings.resolutionRatio.put(profile.resolution).save()
        AllSettings.sustainedPerformance.put(true).save()
        AllSettings.forceVsync.put(false).save()
        AllSettings.vsyncInZink.put(false).save()
        AllSettings.gameMenuShowFPS.put(true).save()
        AllSettings.gameMenuShowMemory.put(true).save()

        val recommendedRam = LauncherPreferences.findBestRAMAllocation(requireContext())
        AllSettings.ramAllocation.value.put(recommendedRam).save()

        val updated = updateInstalledGameOptions(profile)
        Toast.makeText(
            requireContext(),
            getString(R.string.moon_performance_applied, updated, profile.resolution, recommendedRam),
            Toast.LENGTH_LONG
        ).show()
    }

    private fun captureOriginalSettings() {
        val prefs = settingsPrefs()
        if (prefs.getBoolean("original_saved", false)) return
        prefs.edit()
            .putInt("resolution", AllSettings.resolutionRatio.getValue())
            .putBoolean("sustained", AllSettings.sustainedPerformance.getValue())
            .putBoolean("force_vsync", AllSettings.forceVsync.getValue())
            .putBoolean("zink_vsync", AllSettings.vsyncInZink.getValue())
            .putBoolean("show_fps", AllSettings.gameMenuShowFPS.getValue())
            .putBoolean("show_memory", AllSettings.gameMenuShowMemory.getValue())
            .putInt("ram", AllSettings.ramAllocation.value.getValue())
            .putBoolean("original_saved", true)
            .apply()
    }

    private fun restoreOriginalSettings() {
        val prefs = settingsPrefs()
        if (!prefs.getBoolean("original_saved", false)) {
            Toast.makeText(requireContext(), R.string.moon_performance_no_backup, Toast.LENGTH_SHORT).show()
            return
        }

        AllSettings.resolutionRatio.put(prefs.getInt("resolution", 100)).save()
        AllSettings.sustainedPerformance.put(prefs.getBoolean("sustained", false)).save()
        AllSettings.forceVsync.put(prefs.getBoolean("force_vsync", false)).save()
        AllSettings.vsyncInZink.put(prefs.getBoolean("zink_vsync", false)).save()
        AllSettings.gameMenuShowFPS.put(prefs.getBoolean("show_fps", false)).save()
        AllSettings.gameMenuShowMemory.put(prefs.getBoolean("show_memory", false)).save()
        AllSettings.ramAllocation.value.put(prefs.getInt("ram", AllSettings.ramAllocation.value.getValue())).save()
        AllSettings.moonPerformanceProfile.put("custom").save()

        val restored = restoreInstalledGameOptions()
        prefs.edit().clear().apply()
        Toast.makeText(requireContext(), getString(R.string.moon_performance_restored, restored), Toast.LENGTH_LONG).show()
    }

    private fun gameDirectories(): List<File> {
        val directories = VersionsManager.getVersions().map { it.getGameDir() } +
                File(ProfilePathHome.getGameHome())
        return directories
            .filter { it.exists() && it.isDirectory }
            .distinctBy { it.absolutePath }
    }

    /**
     * Edit only common, portable options and keep a one-time backup beside each options.txt.
     * Unknown settings and version-specific values are preserved.
     */
    private fun updateInstalledGameOptions(profile: Profile): Int {
        var updated = 0
        val changes = linkedMapOf(
            "renderDistance" to profile.renderDistance.toString(),
            "simulationDistance" to profile.simulationDistance.toString(),
            "maxFps" to profile.maxFps.toString(),
            "particles" to profile.particles.toString(),
            "entityShadows" to if (profile.id == "quality") "true" else "false"
        )

        gameDirectories().forEach { directory ->
            val optionsFile = File(directory, "options.txt")
            if (!optionsFile.isFile) return@forEach

            val backup = File(directory, "options.txt.moon-backup")
            if (!backup.exists()) {
                val backupCreated = runCatching {
                    optionsFile.copyTo(backup, overwrite = false)
                    backup.isFile
                }.getOrDefault(false)
                if (!backupCreated) return@forEach
            }

            val values = linkedMapOf<String, String>()
            runCatching {
                optionsFile.readLines().forEach { line ->
                    val separator = line.indexOf(':')
                    if (separator > 0) values[line.substring(0, separator)] = line.substring(separator + 1)
                }
                changes.forEach { (key, value) -> values[key] = value }
                optionsFile.writeText(values.entries.joinToString("\n") { it.key + ":" + it.value })
                updated++
            }
        }
        return updated
    }

    private fun restoreInstalledGameOptions(): Int {
        var restored = 0
        gameDirectories().forEach { directory ->
            val backup = File(directory, "options.txt.moon-backup")
            if (!backup.isFile) return@forEach
            val optionsFile = File(directory, "options.txt")
            runCatching {
                backup.copyTo(optionsFile, overwrite = true)
                backup.delete()
                restored++
            }
        }
        return restored
    }

    private fun settingsPrefs() =
        requireContext().getSharedPreferences("moon_performance_backup", Context.MODE_PRIVATE)

    private fun addCard(parent: LinearLayout, title: String, description: String, action: () -> Unit) {
        val card = LinearLayout(requireContext()).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(14), dp(12), dp(14), dp(12))
            background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(0xF0262142.toInt(), 0xF016182F.toInt())
            ).apply {
                cornerRadius = dp(16).toFloat()
                setStroke(dp(1), 0x886E5BA8.toInt())
            }
            isClickable = true
            isFocusable = true
            setOnClickListener { action() }
        }
        card.addView(TextView(requireContext()).apply {
            text = title
            textSize = 15f
            setTextColor(Color.WHITE)
            setTypeface(typeface, Typeface.BOLD)
        })
        card.addView(TextView(requireContext()).apply {
            text = description
            textSize = 12f
            setTextColor(0xFFBDB6D2.toInt())
            setPadding(0, dp(4), 0, dp(8))
        })
        val button = Button(requireContext()).apply {
            text = getString(R.string.moon_performance_apply)
            isAllCaps = false
            setOnClickListener { action() }
        }
        card.addView(button, LinearLayout.LayoutParams(-2, -2).apply { gravity = Gravity.END })
        parent.addView(card, LinearLayout.LayoutParams(-1, -2).apply {
            bottomMargin = dp(10)
        })
    }

    private fun addText(parent: LinearLayout, value: String, size: Float, color: Int, bold: Boolean, top: Int, bottom: Int) {
        parent.addView(TextView(requireContext()).apply {
            text = value
            textSize = size
            setTextColor(color)
            if (bold) setTypeface(typeface, Typeface.BOLD)
            setPadding(dp(4), dp(top), dp(4), dp(bottom))
        })
    }

    private fun dp(value: Int): Int =
        (value * resources.displayMetrics.density + 0.5f).toInt()

    override fun slideIn(animPlayer: AnimPlayer) {
        animPlayer.apply(AnimPlayer.Entry(binding.root, Animations.BounceInDown))
    }
}
'''
    write(JAVA / "ui/fragment/settings/MoonPerformanceSettingsFragment.kt", performance_fragment)

    en = {
        "moon_settings_tab_performance": "Moon Performance",
        "moon_performance_title": "Minecraft performance",
        "moon_performance_description": "Choose a profile to balance FPS, image quality, heat and memory usage.",
        "moon_performance_recommended": "Auto tune for this device",
        "moon_performance_recommended_desc": "Selects a profile using the device's available physical memory (%1$d GB).",
        "moon_performance_apply": "Apply profile",
        "moon_performance_restore": "Restore previous settings",
        "moon_performance_restore_desc": "Restore launcher settings and options.txt files from the backups created before the first profile was applied.",
        "moon_performance_footer": "Profiles adjust render scale, sustained-performance mode, recommended RAM, FPS overlay and common Minecraft options. Original options.txt files are backed up once. Renderer and Java arguments are not changed.",
        "moon_performance_applied": "Profile applied. Updated options.txt in %1$d game folders. Render scale: %2$d%%. Recommended RAM: %3$d MB.",
        "moon_performance_no_backup": "There are no saved settings to restore.",
        "moon_performance_restored": "Launcher settings restored. Restored options.txt in %1$d game folders."
    }
    ru = {
        "moon_settings_tab_performance": "Оптимизация",
        "moon_performance_title": "Производительность Minecraft",
        "moon_performance_description": "Выбери профиль для баланса FPS, качества изображения, нагрева и расхода памяти.",
        "moon_performance_recommended": "Автонастройка устройства",
        "moon_performance_recommended_desc": "Подбирает профиль по объёму физической памяти устройства (%1$d ГБ).",
        "moon_performance_apply": "Применить профиль",
        "moon_performance_restore": "Вернуть прежние настройки",
        "moon_performance_restore_desc": "Восстанавливает настройки лаунчера и файлы options.txt из резервных копий, созданных перед первым применением профиля.",
        "moon_performance_footer": "Профили меняют масштаб рендеринга, режим устойчивой производительности, рекомендуемый объём ОЗУ, оверлей FPS и общие параметры Minecraft. Исходные options.txt сохраняются в резервную копию. Рендерер и аргументы Java не меняются.",
        "moon_performance_applied": "Профиль применён. Обновлено папок Minecraft: %1$d. Масштаб рендеринга: %2$d%%. Рекомендуемая ОЗУ: %3$d МБ.",
        "moon_performance_no_backup": "Нет сохранённых настроек для восстановления.",
        "moon_performance_restored": "Настройки лаунчера восстановлены. Восстановлено папок Minecraft: %1$d."
    }
    add_strings(RES / "values/strings.xml", en)
    add_strings(RES / "values-ru/strings.xml", ru)

    checks = [
        (NET / "customcontrols/buttons/ControlButton.java", "mActivePointers"),
        (NET / "customcontrols/buttons/ControlButton.java", "setSwipePointer"),
        (NET / "customcontrols/ControlLayout.java", "mSwipeTargets"),
        (NET / "customcontrols/mouse/PointerTracker.java", "ACTION_POINTER_UP"),
        (JAVA / "ui/fragment/SettingsFragment.kt", "MoonPerformanceSettingsFragment()"),
        (JAVA / "ui/fragment/settings/MoonPerformanceSettingsFragment.kt", "updateInstalledGameOptions"),
        (RES / "layout/settings_fragment_performance.xml", "moon_performance_container"),
        (RES / "values-ru/strings.xml", "Производительность Minecraft"),
    ]
    for path, marker in checks:
        if marker not in read(path):
            raise SystemExit(f"Alpha 43 verification failed: {path} lacks {marker!r}")

    print("Alpha 43: control buttons track independent pointer IDs and release input safely.")
    print("Alpha 43: swipe targets are routed per finger without mutating MotionEvent coordinates.")
    print("Alpha 43: pointer identity remains stable when fingers are added or lifted.")
    print("Alpha 43: adaptive Minecraft profiles preserve backups of original options.txt files.")
    print("Alpha 43: eight settings tabs include Moon Performance.")


def main() -> None:
    patch_touch_controls()
    add_performance_settings()


if __name__ == "__main__":
    main()
