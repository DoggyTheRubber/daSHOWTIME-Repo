import Type;
import Reflect;
import lime.graphics.Image;
import openfl.utils.Assets;
import funkin.backend.utils.WindowUtils;

// ---- Custom window title / icon (replaces modpack.ini for this) ----
/* var WINDOW_ICON:String = "urIcon"; // images/<name>.png
var __iconApplied:Bool = false;

function postStateSwitch() {
	// Title: re-applied on every state switch in case the engine rewrites it
	try { WindowUtils.winTitle = WINDOW_TITLE; } // field name unverified for 1.0.1
	catch (e:Dynamic) { FlxG.stage.application.window.title = WINDOW_TITLE; }

	// Icon: only needs to be set once per session
	if (__iconApplied) return;
	var path = Paths.image(WINDOW_ICON);
	if (Assets.exists(path)) {
		FlxG.stage.application.window.setIcon(Image.fromBytes(Assets.getBytes(path)));
		__iconApplied = true;
	} else
		trace("Custom window icon not found: " + path);
}
*/

static var redirectStates:Map<FlxState, String> = [
    // disabled for now - this was redirecting MainMenuState to a
    // custom/newMainmenu ModState that isn't rendering anything, causing an
    // instant black screen at boot. Re-enable once that script is verified
    // working; unrelated to the F5/modchart editor fixes below.
];

function preStateSwitch()
{
    for (redirectState in redirectStates.keys())
        if (Std.isOfType(FlxG.game._requestedState, redirectState))
            FlxG.game._requestedState = new ModState(redirectStates[redirectState]);
}

// Root cause of BUG 1: Codename Engine's default F5 handling (documented at
// https://codename-engine.com/wiki/modding/scripting/global-scripts) is:
//
//     function update(elapsed:Float)
//         if (FlxG.keys.justPressed.F5) FlxG.resetState();
//
// Flixel's FlxG.resetState() reconstructs the current state via
// Type.createInstance(Type.getClass(FlxG.state), []) - i.e. it calls the
// state's constructor with NO arguments, then switches to that fresh
// instance. That's fine for states that take everything they need through
// their constructor. But states built with Codename's "scriptName" pattern
// (EditorTreeMenu, UIState, etc.) are constructed with an EMPTY constructor
// and then configured afterward via state.scriptName = "SomeScript" - a
// property assignment that Type.createInstance's blind reconstruction has
// no way to know about or preserve.
//
// - Modchart Editor's song list / difficulty select are EditorTreeMenu
//   instances configured via .scriptName = "ModchartEditorSelection" after
//   construction (see EditorPicker.hx / ModchartEditorSelection.hx). A
//   scriptName-less EditorTreeMenu falls back to menu-like behavior, which
//   is why F5 there kicks you back to the Main Menu instead of reloading.
// - The actual editor preview is a UIState configured via
//   .scriptName = "ModchartEditor" the same way. A scriptName-less UIState
//   has no script driving it, so nothing gets built - hence the black
//   screen with SFX still working (the state itself loads fine, it just
//   never runs ModchartEditor.hx to create anything).
//
// The fix: before resetting, check whether the current state exposes a
// scriptName; if so, manually recreate the state and copy scriptName over
// before switching. Every other state (anything not using this pattern)
// falls through to the exact same FlxG.resetState() Codename normally uses,
// so default F5 behavior everywhere else is completely unchanged. This also
// restores the base engine's default F5-reload behavior in general, since
// this mod's own global.hx (which fully replaces the base one) didn't
// previously define an update() function for it at all.
function update(elapsed:Float) {
	if (FlxG.keys.justPressed.F5) {
		var curState = FlxG.state;
		var scriptName:String = null;
		try {
			scriptName = Reflect.getProperty(curState, "scriptName");
		} catch (e:Dynamic) {
			scriptName = null;
		}
		if (scriptName != null) {
			var freshState = Type.createInstance(Type.getClass(curState), []);
			Reflect.setProperty(freshState, "scriptName", scriptName);
			FlxG.switchState(freshState);
		} else {
			FlxG.resetState();
		}
	}
}