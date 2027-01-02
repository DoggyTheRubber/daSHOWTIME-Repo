import funkin.editors.charter.Charter;
import funkin.editors.ui.UIWarningSubstate;
import funkin.editors.ui.UISliceSprite;
import funkin.game.HudCamera;
import funkin.backend.system.Flags;
import funkin.backend.utils.TranslationUtil;
import funkin.game.HealthIcon;
import flixel.ui.FlxBar;
import flixel.ui.FlxBar.FlxBarFillDirection;
import funkin.backend.FunkinText;
import flixel.text.FlxTextFormat;
import flixel.math.FlxMath;
import flixel.util.FlxAxes;
import funkin.menus.FreeplayState;
import funkin.editors.ui.UIText;
import funkin.editors.ui.UITextBox;
import funkin.editors.ui.UINumericStepper;
import funkin.editors.ui.UIDropDown;
import funkin.editors.ui.UIButton;
import funkin.editors.ui.UICheckbox;
import funkin.editors.ui.UIFileExplorer;
import funkin.editors.ui.UIWindow;
import funkin.editors.ui.UISprite;
import funkin.editors.ui.UISlider;
import funkin.editors.ui.UIUtil;
import funkin.editors.ui.UIState;
import funkin.editors.ui.UIContextMenu;
import haxe.io.Path;
import funkin.editors.ui.UITopMenu;
import funkin.editors.ui.UISubstateWindow;
import funkin.backend.utils.SortedArrayUtil;
import flixel.input.keyboard.FlxKey;
import funkin.backend.utils.ShaderResizeFix;
import flixel.addons.display.FlxBackdrop;
import funkin.editors.charter.CharterQuantButton;
import openfl.ui.MouseCursor;
import flixel.group.FlxGroup;
import flixel.group.FlxSpriteGroup;
import haxe.xml.Printer;
import funkin.game.FunkinSprite;
import funkin.game.Stage;
import funkin.game.Character;
import funkin.game.SplashHandler;
import funkin.backend.MusicBeatGroup;
import funkin.editors.EditorTreeMenu;
import Xml;
import ModchartEventObjects;
import UIScrollBarHorizontal;
import funkin.backend.utils.DiscordUtil;
import haxe.Timer;
import flixel.FlxObject;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;
public static var CURRENT_EVENT = null;
public static var EVENT_EDIT_EVENT_SCRIPT = null;
public static var EVENT_EDIT_CALLBACK:Void->Void = null;
public static var EVENT_EDIT_CANCEL_CALLBACK:Void->Void = null;
public static var EVENT_DELETE_CALLBACK:Void->Void = null;
public static var ITEM_EDIT_LOADED_SCRIPTS = ["" => null];
public static var ITEM_EDIT_SAVE_CALLBACK:Void->Void = null;
public static var ITEM_EDIT_SAVED_INIT_EVENTS = null;
public static var CURRENT_XML:Xml;
public static var BPM_EXPORT_SOURCE_BPM:Float = 0;
public static var BPM_EXPORT_CALLBACK = null;
var dragStartPos = null;
var isDragging = false;
var isDraggingStage:Bool = false;
// Shift+drag-to-move state: lets you drag an event's arrow left/right along the
// timeline without needing to select it first (Ctrl still toggles selection,
// plain click still opens the edit window, box-select drag is untouched)
var isDraggingEventStep:Bool = false;
var dragEventEntries:Array<Dynamic> = [];
var dragEventStartStep:Float = 0;
var dragEventGrabRow:Int = 0;
var dragPending:Dynamic = null;
var dragSuppressClick:Bool = false;
var DRAG_START_DISTANCE:Float = 6;
var stagePanLastMouse:FlxPoint = null;
var editorCamZoom:Float = 1;
inline static var EDITOR_CAM_ZOOM_MIN:Float = 0.25;
inline static var EDITOR_CAM_ZOOM_MAX:Float = 3;
function destroy() {
	DiscordUtil.changePresence("In Menus", "Browsing Editors", "a_logo");
	CURRENT_EVENT = null;
	EVENT_EDIT_EVENT_SCRIPT = null;
	EVENT_EDIT_CALLBACK = null;
	EVENT_EDIT_CANCEL_CALLBACK = null;
	EVENT_DELETE_CALLBACK = null;
	ITEM_EDIT_SAVE_CALLBACK = null;
	ITEM_EDIT_SAVED_INIT_EVENTS = null;
	ITEM_EDIT_LOADED_SCRIPTS = null;
	BPM_EXPORT_CALLBACK = null;
	CURRENT_XML = null;
}
public var eventScripts = ["" => null];
public var itemScripts = ["" => null];
public function callItemScriptFromItem(item, func, args) {
	var script = itemScripts.get(item.type);
	if (script != null) {
		script.call(func, args);
	}
}
public function callEventScriptFromItem(item, func, args) {
	var script = eventScripts.get(callItemScriptFromItem(item, "getEventNameFromItem", [item]));
	if (script != null) {
		script.call(func, args);
	}
}
public function callEventScriptFromEvent(e, func, args) {
	var script = eventScripts.get(e.type);
	if (script != null) {
		script.call(func, args);
	}
}
public var timelineItems = [];
public var timelineIndexMap = ["" => -1];
public function createTimelineItem(name, type, object) {
	if (timelineIndexMap.exists(name)) {
		trace("duplicate timeline item?");
	}
	var timelineItem = {
		name: name,
		type: type,
		defaultValue: 0,
		currentValue: 0,
		lastValue: Math.NEGATIVE_INFINITY,
		property: "",
		object: object
	}
	timelineItems.push(timelineItem);
	timelineList.push(name);
	timelineIndexMap.set(name, timelineItems.length-1);
	return timelineItem;
}
var eventRenderer = null;
var rendererSupportsRows:Bool = true;
var ghostEventRenderer = null; // draws dimmed, non-interactive markers for repeat-preview clones
var eventIndexList = [0];
var events = [];
public var timelineList = [];
public var timelineUIList = [];
public var timelineGroups = [];
var GROUP_ARROW_COLLAPSED = "v";
var GROUP_ARROW_EXPANDED = "^";
var groupExpanded = ["" => false];
var rowEntries = [];
var rowOfItem = [];
var rowIndented = [];
var groupHeaderUI = [];
var itemGroupKey = [];
var headerTargetRows = ["" => 0];
var rowTargetItem = [];
var rowPosItem = [];
var rowAlphaItem = [];
var ghostRowAlphaItem = [];
var rowAnimating = false;
var allGroupKeys = [];
var headerEmitted = ["" => true];
var timelineSearch = "";
var timelineSearchBox = null;
function itemMatchesSearch(i) {
	return timelineSearch == "" || timelineItems[i].name.toLowerCase().indexOf(timelineSearch) > -1;
}
public var timelineUIBG = new MusicBeatGroup();
public var timelineUINameText = new MusicBeatGroup();
public var timelineUIValueText = new MusicBeatGroup();
var conductorSprY:Float = 0.0;
var vocals:FlxSound;
var strumVocals:Array<FlxSound> = []; // split vocals, one per strumline with a vocalsSuffix
var songPosInfo:UIText;
public var camGame:FlxCamera;
public var camHUD:HudCamera;
public var camOther:FlxCamera;
var camEditor:FlxCamera;
var camEditorTop:FlxCamera;
var camTimelineList:FlxCamera;
var camTimelineValueList:FlxCamera;
var camTimeline:FlxCamera;
var scrollBar:UIScrollBarHorizontal;
var timelineWindow:UIWindow;
var beatSeparator:FlxBackdrop;
var sectionSeparator:FlxBackdrop;
var hoverBox:FlxSprite;
var rowHover:FlxSprite;
var playhead:FlxSprite;
var playheadGlow:FlxSprite;
var stepSeparator:FlxBackdrop;
var stage:Stage;
var defaultCamZoom:Float = 1;
var stagePreviewMode = false;
var xml:Xml;
var hasUnsavedChanges:Bool = false;
var undoStack = [];
var redoStack = [];
var ROW_SIZE_X = 20.0;
var ROW_SIZE_Y = 20.0;
var targetRowSizeX = 20.0;
var targetRowSizeY = 20.0;
function updateSize() {
	hoverBox.setGraphicSize(ROW_SIZE_Y,ROW_SIZE_Y);
	hoverBox.updateHitbox();
	applyRowLayout();
}
function getGroupKey(name:String) {
	var dot = name.indexOf(".");
	return dot > 0 ? name.substr(0, dot) : null;
}
function buildRowLayout() {
	var members = ["" => []];
	for (i => item in timelineItems) {
		var key = getGroupKey(item.name);
		if (key == null) continue;
		if (!members.exists(key)) members.set(key, []);
		members.get(key).push(i);
	}
	rowEntries = [];
	rowOfItem = [for (i in 0...timelineItems.length) -1];
	rowIndented = [for (i in 0...timelineItems.length) false];
	itemGroupKey = [for (i in 0...timelineItems.length) null];
	var headerRows = ["" => 0];
	var emitted = ["" => true];
	var seen = ["" => true];
	allGroupKeys = [];
	for (i => item in timelineItems) {
		var key = getGroupKey(item.name);
		var list = key == null ? null : members.get(key);
		if (list == null || list.length < 2) {
			if (itemMatchesSearch(i)) {
				rowOfItem[i] = rowEntries.length;
				rowEntries.push({group: null, item: i});
			}
		} else if (!seen.exists(key)) {
			seen.set(key, true);
			allGroupKeys.push(key);
			var anyMatch = false;
			for (j in list) {
				itemGroupKey[j] = key;
				if (itemMatchesSearch(j)) anyMatch = true;
			}
			if (!anyMatch) continue;
			emitted.set(key, true);
			headerRows.set(key, rowEntries.length);
			rowEntries.push({group: key, item: -1});
			var open = timelineSearch != "" || (groupExpanded.exists(key) && groupExpanded.get(key));
			if (open) {
				for (j in list) {
					if (!itemMatchesSearch(j)) continue;
					rowOfItem[j] = rowEntries.length;
					rowIndented[j] = true;
					rowEntries.push({group: null, item: j});
				}
			}
		}
	}
	for (key in allGroupKeys) {
		if (!headerRows.exists(key)) headerRows.set(key, rowEntries.length);
	}
	headerEmitted = emitted;
	headerTargetRows = headerRows;
	rowTargetItem = [for (i in 0...timelineItems.length) rowOfItem[i] >= 0 ? rowOfItem[i] : (itemGroupKey[i] != null ? headerRows.get(itemGroupKey[i]) : rowEntries.length)];
}
function applyRowLayout() {
	for (i => ui in timelineUIList) {
		var row = rowOfItem[i];
		if (row != null && row >= 0) {
			ui.nameText.x = rowIndented[i] ? 26 : 10;
			ui.nameText.color = rowIndented[i] ? 0xFFC8C8C8 : 0xFFFFFFFF;
			ui.bg.color = row % 2 == 1 ? 0xFF2A2A2A : 0xFF4A4A4A;
		}
	}
	for (h in groupHeaderUI) {
		h.target = headerTargetRows.get(h.key);
		h.shown = headerEmitted.exists(h.key);
		var expanded = groupExpanded.exists(h.key) && groupExpanded.get(h.key);
		h.nameText.text = (expanded ? GROUP_ARROW_EXPANDED : GROUP_ARROW_COLLAPSED) + " " + h.key;
		h.bg.color = h.target % 2 == 1 ? 0xFF2A2A2A : 0xFF4A4A4A;
	}
}
function snapRowPositions() {
	rowPosItem = [for (i in 0...timelineItems.length) rowTargetItem[i] * 1.0];
	rowAlphaItem = [for (i in 0...timelineItems.length) rowOfItem[i] >= 0 ? 1.0 : 0.0];
	ghostRowAlphaItem = [for (i in 0...timelineItems.length) rowOfItem[i] >= 0 ? 0.35 : 0.0];
	for (h in groupHeaderUI) h.pos = h.target * 1.0;
	renderRows();
}
function renderRows() {
	var headerPos = ["" => 0.0];
	for (h in groupHeaderUI) {
		headerPos.set(h.key, h.pos);
		var y = ROW_SIZE_Y * h.pos;
		h.bg.visible = h.shown;
		h.nameText.visible = h.shown;
		h.valueText.visible = h.shown;
		h.bg.y = y;
		h.nameText.y = y;
		h.valueText.y = y;
	}
	for (i => ui in timelineUIList) {
		var key = itemGroupKey[i];
		var alpha = 1.0;
		if (key != null) alpha = Math.min(1.0, Math.abs(rowPosItem[i] - headerPos.get(key)));
		else if (rowOfItem[i] < 0) alpha = 0.0;
		rowAlphaItem[i] = alpha;
		ghostRowAlphaItem[i] = alpha * 0.35;
		var shown = alpha > 0.001;
		ui.bg.visible = shown;
		ui.nameText.visible = shown;
		ui.valueText.visible = shown;
		if (shown) {
			var y = ROW_SIZE_Y * rowPosItem[i];
			ui.bg.y = y;
			ui.nameText.y = y;
			ui.valueText.y = y;
			ui.bg.alpha = alpha;
			ui.nameText.alpha = alpha;
			ui.valueText.alpha = alpha;
		}
	}
}
function updateRowAnimation() {
	if (!rowAnimating) return;
	var settled = true;
	for (h in groupHeaderUI) {
		if (h.pos != h.target) {
			h.pos = CoolUtil.fpsLerp(h.pos, h.target, 0.25);
			if (Math.abs(h.pos - h.target) < 0.01) h.pos = h.target * 1.0;
			else settled = false;
		}
	}
	for (i in 0...timelineItems.length) {
		var target = rowTargetItem[i];
		if (rowPosItem[i] != target) {
			var cur = CoolUtil.fpsLerp(rowPosItem[i], target, 0.25);
			if (Math.abs(cur - target) < 0.01) cur = target * 1.0;
			else settled = false;
			rowPosItem[i] = cur;
		}
	}
	renderRows();
	if (settled) rowAnimating = false;
}
function updateTimelineSearch() {
	if (timelineSearchBox == null) return;
	var text = timelineSearchBox.label.text.toLowerCase();
	if (text == timelineSearch) return;
	timelineSearch = text;
	buildRowLayout();
	applyRowLayout();
	snapRowPositions();
	rowAnimating = false;
	_timelineScrollY = 0;
}
function toggleGroup(key) {
	var expanded = groupExpanded.exists(key) && groupExpanded.get(key);
	groupExpanded.set(key, !expanded);
	buildRowLayout();
	applyRowLayout();
	rowAnimating = true;
	_timelineScrollY = FlxMath.bound(_timelineScrollY, 0, Math.max(0, 30 + (ROW_SIZE_Y*rowEntries.length) - timelineHeight));
}
function eventRowY(e) {
	var row = rowOfItem[e.timelineIndex];
	return (row == null || row < 0) ? -10000.0 : row * ROW_SIZE_Y;
}
var topMenu = [];
var topMenuSpr = null;
var selectionBox:UISliceSprite;
var selectedEvents = [];
var clipboard = [];
var hoveredItemIndex:Int = -1;
var snapIndex:Int = 6;
public var quantButtons:Array<CharterQuantButton> = [];
public var quant:Int = 16;
public var quants:Array<Int> = [4, 8, 12, 16, 20, 24, 32, 48, 64, 192]; 
public var strumLines = [];
public var downscroll = Options.downscroll;
public var characters = [];
public var charactersByStrumline = [];
public var noteEntriesByLine = [];
public var noteLineStartY = [];
public var noteLineScrollSpeed = [];
var noteLineBaseSpeed = [];
var noteLineOwnSpeed = [];

// HUD preview (mirrors PlayState's HUD setup; no live hit-simulation, just a static
// display so the modchart preview looks like an actual game screen)
public var health:Float = 1;
public var maxHealth:Float = Flags.DEFAULT_MAX_HEALTH;
public var songScore:Int = 0;
public var misses:Int = 0;
public var comboBreaks:Bool = false;
public var accuracy:Float = -1;
public var healthBarBG:FlxSprite;
public var healthBar:FlxBar;
public var iconP1:HealthIcon;
public var iconP2:HealthIcon;
public var iconArray:Array<HealthIcon> = [];
public var scoreTxt:FunkinText;
public var missesTxt:FunkinText;
public var accuracyTxt:FunkinText;
// simulated auto-play HUD reactions: tracks the next unprocessed note index per
// strumline, so health/score move as the playhead crosses notes (purely cosmetic,
// no real input/judgement involved)
public var hudSimIndex:Array<Int> = [];
public var hudSimLastStep:Float = -1;
public var accFormat:FlxTextFormat = new FlxTextFormat(0xFF888888, false, false, 0);
public var noteLineCursor = [];
public var noteLineWindowEnd = [];
public var activeNoteEntries = [];
public var showCharactersToggle = true;
public var showNotesToggle = true;
public var showHudToggle = true;
public var showSplashesToggle = true;
var editorUIControls = [];
public var splashHandlerObj;
public var ownSplashPool = [];
var ownSplashAnimNames = [];
var ownSplashTimers = [];
public var ownSplashPoolLane = [];
public var ownSplashPoolPlayer = [];
public var ownSplashPoolShaderLane = [];
public var ownSplashPoolShaderPlayer = [];
var scrollSpeedValue:Float = 1.0;
// Resizable Editors (same behaviour as the built-in CNE 1.1.0 editors)
var uiWidth:Int = 1280;
var uiHeight:Int = 720;
var timelineHeight:Int = 320;
var fullscreenProgress:Float = 0;

function onResize(e) {
	applyEditorLayout(e.width, e.height);
}

function applyEditorLayout(width:Int, height:Int) {
	if (!UIState.resolutionAware || camTimeline == null || timelineWindow == null) return;
	if ((width < FlxG.initialWidth || height < FlxG.initialHeight) && !Options.bypassEditorsResize) {
		width = FlxG.initialWidth;
		height = FlxG.initialHeight;
	}
	uiWidth = width;
	uiHeight = height;
	// the timeline keeps its 320/720 share of the window
	timelineHeight = Std.int(uiHeight * 320 / 720);

	// preview cameras stay 1280x720 so modcharts look the same as in game
	for (cam in [camGame, camHUD, camOther]) {
		cam.width = 1280;
		cam.height = 720;
	}
	for (cam in [camEditor, camEditorTop]) {
		cam.width = uiWidth;
		cam.height = uiHeight;
	}
	camTimelineList.width = 200;
	camTimelineValueList.width = 50;
	camTimeline.width = uiWidth - 250;
	camTimelineList.height = camTimelineValueList.height = camTimeline.height = timelineHeight + 40;

	timelineWindow.y = uiHeight - timelineHeight;
	timelineWindow.bWidth = uiWidth;
	timelineWindow.bHeight = timelineHeight;
	if (timelineWindow.titleSpr != null)
		timelineWindow.titleSpr.y = timelineWindow.y + ((30 - timelineWindow.titleSpr.height) / 2);

	songPosInfo.x = uiWidth - 30 - 400;

	scrollBar.resize(timelineWindow.y + 5, uiWidth - 270);

	_timelineScrollY = FlxMath.bound(_timelineScrollY, 0, Math.max(0, 30 + (ROW_SIZE_Y*rowEntries.length) - timelineHeight));
	camTimelineValueList.scroll.y = camTimeline.scroll.y = camTimelineList.scroll.y = _timelineScrollY;
	_lastFixedShaderScale = -1;
	updateUI();
}

function createScrollBar() {
	scrollBar = new UIScrollBarHorizontal();
	scrollBar.newnew(250, timelineWindow.y+5, 1000, 0, 10, uiWidth-270, 20);
	scrollBar.cameras = [camEditor];
	scrollBar.onChange = function(v) {
		if (!FlxG.sound.music.playing)
			Conductor.songPosition = Conductor.getTimeForStep(v) + Conductor.songOffset;
	}
}

function postCreate() {
	DiscordUtil.changePresence(
		"In the Modchart Editor",
		PlayState.SONG.meta.name + " (" + PlayState.difficulty + ")",
		"a_logo"
	);
	eventScripts.clear();
	for (path in Paths.getFolderContent('data/scripts/modchartEvents/', true, null)) {
		if (Path.extension(path) == "hx") {
			var file = CoolUtil.getFilename(path);
			eventScripts.set(file, importScript("data/scripts/modchartEvents/" + file + ".hx"));
		}
	}
	itemScripts.clear();
	for (path in Paths.getFolderContent('data/scripts/modchartTimelineItems/', true, null)) {
		if (Path.extension(path) == "hx") {
			var file = CoolUtil.getFilename(path);
			itemScripts.set(file, importScript("data/scripts/modchartTimelineItems/" + file + ".hx"));
		}
	}
	topMenu = [
		{
			label: "File",
			childs: [
				{
					label: "Save",
					keybind: [FlxKey.CONTROL, FlxKey.S],
					onSelect: _save
				},
				{
					label: "Save with Repeat Events",
					onSelect: _save_with_repeats
				},
				{
					label: "Go to Chart Editor",
					onSelect: _goto_charter
				},
				null,
				{
					label: "Exit",
					onSelect: _exit
				}
			]
		},
		{
			label: "Edit",
			childs: [
				{
					label: "Undo",
					keybind: [FlxKey.CONTROL, FlxKey.Z],
					onSelect: _edit_undo
				},
				{
					label: "Redo",
					keybind: [FlxKey.CONTROL, FlxKey.Y],
					onSelect: _edit_redo
				},
				null,
				{
					label: "Copy",
					keybind: [FlxKey.CONTROL, FlxKey.C],
					onSelect: _edit_copy
				},
				{
					label: "Paste",
					keybind: [FlxKey.CONTROL, FlxKey.V],
					onSelect: _edit_paste
				},
				{
					label: "Paste to Hovered Row",
					keybind: [FlxKey.CONTROL, FlxKey.SHIFT, FlxKey.V],
					onSelect: _edit_paste_to_row
				},
				null,
				{
					label: "Cut",
					keybind: [FlxKey.CONTROL, FlxKey.X],
					onSelect: _edit_cut
				},
				{
					label: "Delete",
					keybind: [FlxKey.DELETE],
					onSelect: _edit_delete
				},
				null,
				{
					label: "Shift Selection Left",
					keybind: [FlxKey.SHIFT, FlxKey.LEFT],
					onSelect: _edit_shiftleft
				},
				{
					label: "Shift Selection Right",
					keybind: [FlxKey.SHIFT, FlxKey.RIGHT],
					onSelect: _edit_shiftright
				}
			]
		},
		{
			label: "Modchart",
			childs: [
				{
					label: "Edit Timeline Items",
					onSelect: _modchart_edititems
				}
			]
		},
		{
			label: "View",
			childs: [
				{
					label: "Fullscreen",
					keybind: [FlxKey.F],
					onSelect: _view_fullscreen
				},
				{
					label: "Swap Scroll",
					onSelect: _view_downscroll
				},
				{
					label: "Chart Simulation",
					onSelect: _view_chartsim,
					icon: chartSimOn ? 1 : 0
				},
				null,
				{
					label: "Show Notes",
					onSelect: _view_shownotes,
					icon: showNotesToggle ? 1 : 0
				},
				{
					label: "Show Note Splashes",
					onSelect: _view_shownotesplashes,
					icon: showSplashesToggle ? 1 : 0
				},
				{
					label: "Show Characters",
					onSelect: _view_showcharacters,
					icon: showCharactersToggle ? 1 : 0
				},
				/*{
					label: "Show HUD",
					onSelect: _view_showhud,
					icon: showHudToggle ? 1 : 0
				},
				null,
				*/{
					label: "↑ Scroll Speed",
					onSelect: _view_scrollspeed_raise
				},
				{
					label: "Reset Scroll Speed",
					onSelect: _view_scrollspeed_reset
				},
				{
					label: "↓ Scroll Speed",
					onSelect: _view_scrollspeed_lower
				}
			]
		},
		{
			label: "Song",
			childs: [
				{
					label: "Go back to the start",
					keybind: [FlxKey.HOME],
					onSelect: _song_start
				},
				{
					label: "Go to the end",
					keybind: [FlxKey.END],
					onSelect: _song_end
				},
				null,
				{
					label: "Mute instrumental",
					onSelect: _song_muteinst
				},
				{
					label: "Mute voices",
					onSelect: _song_mutevoices
				}
			]
		},
		{
			label: "Playback",
			childs: [
				{
					label: "Play/Pause",
					keybind: [FlxKey.SPACE],
					onSelect: _playback_play
				},
				null,
				{
					label: "↑ Speed 25%",
					onSelect: _playback_speed_raise
				},
				{
					label: "Reset Speed",
					onSelect: _playback_speed_reset
				},
				{
					label: "↓ Speed 25%",
					onSelect: _playback_speed_lower
				},
				null,
				{
					label: "Go back a section",
					keybind: [FlxKey.J],
					onSelect: _playback_back
				},
				{
					label: "Go forward a section",
					keybind: [FlxKey.L],
					onSelect: _playback_forward
				}
			]
		},
		{
			label: "Snap >",
			childs: [
				{
					label: "wha",
					onSelect: function() {}
				}
			]
		}
	];
	camGame = FlxG.camera;
	camHUD = new HudCamera();
	camHUD.bgColor = 0;
	camHUD.downscroll = downscroll;
	FlxG.cameras.add(camHUD);
	camOther = new FlxCamera();
	camOther.bgColor = 0;
	FlxG.cameras.add(camOther);
	camEditor = new FlxCamera();
	camEditor.bgColor = 0;
	FlxG.cameras.add(camEditor);
	camEditorTop = new FlxCamera();
	camEditorTop.bgColor = 0;
	FlxG.cameras.add(camEditorTop);
	topMenuSpr = new UITopMenu(topMenu);
	topMenuSpr.scrollFactor.set(1,1);
	topMenuSpr.cameras = [camEditorTop];
	add(topMenuSpr);
	quants.reverse();
	for (quant in quants) {
		var button = new CharterQuantButton(0, 0, quant);
		button.cameras = [camEditorTop];
		button.onClick = () -> {setquant(button.quant);};
		quantButtons.push(add(button));
	}
	quants.reverse();
	buildSnapsUI();
	var searchLabel = new UIText(10, 34, 0, "Search");
	searchLabel.cameras = [camEditorTop];
	add(searchLabel);
	timelineSearchBox = new UITextBox(searchLabel.x + searchLabel.width + 8, 30, "", 190, 24);
	timelineSearchBox.cameras = [camEditorTop];
	add(timelineSearchBox);
	camTimelineList = new FlxCamera(0, 720/2, 200, 720/2);
	camTimelineList.bgColor = 0;
	FlxG.cameras.add(camTimelineList);
	camTimelineValueList = new FlxCamera(200, 720/2, 50, 720/2);
	camTimelineValueList.bgColor = 0;
	FlxG.cameras.add(camTimelineValueList);
	camTimeline = new FlxCamera(250, 720/2, 1280-250, 720/2);
	camTimeline.bgColor = 0;
	FlxG.cameras.add(camTimeline);
	if (PlayState.SONG.stage == null) PlayState.SONG.stage = "stage";
	stage = new Stage(PlayState.SONG.stage);
	for (obj in stage.stageSprites) {
		obj.cameras = [camGame];
	}
	if (stage.stageXML != null && stage.stageXML.exists("zoom")) {
		defaultCamZoom = Std.parseFloat(stage.stageXML.get("zoom"));
	}
	editorCamZoom = defaultCamZoom;
	initEditorCamera();
	FlxG.mouse.visible = true;
	createCharacters();
	createStrumlines();

	// HUD preview (mirrors PlayState's HUD setup)
	var hudBoyfriend:Character = null, hudDad:Character = null;
	for (i => strumLine in PlayState.SONG.strumLines) {
		if (strumLine == null) continue;
		var lineChars = charactersByStrumline[i];
		if (lineChars == null || lineChars.length == 0) continue;
		if (strumLine.type == 1 && hudBoyfriend == null) hudBoyfriend = lineChars[0];
		if (strumLine.type == 0 && hudDad == null) hudDad = lineChars[0];
	}

	/*var healthBarGraphicPath = Paths.image('game/voiid/healthBar');
	healthBarBG = new FlxSprite(0, FlxG.height * 0.9).loadGraphic(healthBarGraphicPath);
	healthBarBG.updateHitbox();
	healthBarBG.screenCenter(FlxAxes.X);
	healthBarBG.scrollFactor.set();
	add(healthBarBG);

	// exact voiid-skin geometry (from vcUI.hx onChangeHealthBar, prefix == "voiid/"):
	// fixed offsets/height calibrated to this specific asset's internal "groove",
	// not the generic -8/+4 vanilla formula, and the fill renders BEHIND the
	// border+text graphic rather than on top of it
	healthBar = new FlxBar(healthBarBG.x + 13, healthBarBG.y + 15, FlxBarFillDirection.RIGHT_TO_LEFT, Std.int(healthBarBG.width - 25), 23, null, null, 0, maxHealth);
	healthBar.scrollFactor.set();
	healthBar.updateHitbox();

	if (!downscroll) {
		healthBar.offset.y += 15;
		healthBarBG.offset.y += 15;
	} else {
		healthBar.offset.y -= 18;
		healthBarBG.offset.y -= 18;
		healthBarBG.offset.y -= 15;
	}

	var leftColor:Int = hudDad != null && hudDad.iconColor != null && Options.colorHealthBar ? hudDad.iconColor : 0xFF66FF33;
	var rightColor:Int = hudBoyfriend != null && hudBoyfriend.iconColor != null && Options.colorHealthBar ? hudBoyfriend.iconColor : 0xFFFF0000;
	healthBar.createFilledBar(leftColor, rightColor);
	healthBar.cameras = [camHUD];
	insert(members.indexOf(healthBarBG) - 1, healthBar);

	health = maxHealth / 2;

	iconArray.push(iconP1 = new HealthIcon(hudBoyfriend != null ? hudBoyfriend.getIcon() : Flags.DEFAULT_HEALTH_ICON, true));
	iconArray.push(iconP2 = new HealthIcon(hudDad != null ? hudDad.getIcon() : Flags.DEFAULT_HEALTH_ICON, false));
	for (icon in iconArray) {
		icon.y = healthBar.y - (icon.height / 2);
		add(icon);
	}

	scoreTxt = new FunkinText(healthBarBG.x + 50, healthBarBG.y - 30, Std.int(healthBarBG.width - 100), TranslationUtil.getRaw("game.score").format([songScore]), 16);
	missesTxt = new FunkinText(healthBarBG.x + 50, healthBarBG.y - 30, Std.int(healthBarBG.width - 100), TranslationUtil.getRaw("game.misses").format([misses]), 16);
	accuracyTxt = new FunkinText(healthBarBG.x + 50, healthBarBG.y - 30, Std.int(healthBarBG.width - 100), TranslationUtil.getRaw("game.accuracy").format(["-%", "(N/A)"]), 16);
	accuracyTxt.addFormat(accFormat, 0, 1);

	for (text in [scoreTxt, missesTxt, accuracyTxt]) {
		text.scrollFactor.set();
		add(text);
	}
	scoreTxt.alignment = "right";
	missesTxt.alignment = "center";
	accuracyTxt.alignment = "left";

	for (e in [healthBar, healthBarBG, iconP1, iconP2, scoreTxt, missesTxt, accuracyTxt])
		e.cameras = [camHUD];

	healthBar.update(0);
	resyncHudSimulation();
	updateIconPositions();
	updateRatingStuff();
	*/songPosInfo = new UIText(FlxG.width - 30 - 400, 35, 400, "00:00\nBeat: 0\nStep: 0\nMeasure: 0\nBPM: 0\nTime Signature: 4/4");
	songPosInfo.alignment = "right";
	songPosInfo.cameras = [camEditor];
	songPosInfo.scrollFactor.set(0,0);
	if (!stagePreviewMode) add(songPosInfo);
	timelineWindow = new UIWindow(0,720-320, 1280,320, "Timeline");
	timelineWindow.cameras = [camEditor];
	add(timelineWindow);
	createScrollBar();
	add(scrollBar);
	hoverBox = new FlxSprite(-100,0);
	hoverBox.makeGraphic(1,1);
	hoverBox.setGraphicSize(ROW_SIZE_X,ROW_SIZE_Y);
	hoverBox.updateHitbox();
	hoverBox.cameras = [camTimeline];
	loadSong();
	createNoteStrumlines();
	loadEvents(false);
	buildXMLFromEvents();

	splashHandlerObj = new SplashHandler();
	add(splashHandlerObj);
	loadOwnSplashAssets();

	var valueBG = new FlxSprite(0,0);
	valueBG.makeGraphic(1,1);
	valueBG.setGraphicSize(50,4320);
	valueBG.updateHitbox();
	valueBG.color = 0xff302e32;
	valueBG.cameras = [camTimelineValueList];
	valueBG.scrollFactor.set();
	add(valueBG);
	timelineUIBG.cameras = [camTimeline, camTimelineList, camTimelineValueList];
	timelineUIBG.scrollFactor.set(0, 1);
	add(timelineUIBG);
	rowHover = new FlxSprite(0, 0);
	rowHover.makeGraphic(1,1);
	rowHover.setGraphicSize(7680, ROW_SIZE_Y);
	rowHover.updateHitbox();
	rowHover.alpha = 0.1;
	rowHover.visible = false;
	rowHover.cameras = [camTimeline, camTimelineList, camTimelineValueList];
	rowHover.scrollFactor.set(0, 1);
	add(rowHover);
	timelineUINameText.cameras = [camTimelineList];
	add(timelineUINameText);
	timelineUIValueText.cameras = [camTimelineValueList];
	add(timelineUIValueText);
	createTimelineUI();
	var line = new FlxSprite(200-2,0);
	line.makeGraphic(1,1);
	line.setGraphicSize(2,4320);
	line.updateHitbox();
	line.cameras = [camTimelineList];
	line.scrollFactor.set();
	add(line);
	var line2 = new FlxSprite(50-2,0);
	line2.makeGraphic(1,1);
	line2.setGraphicSize(2,4320);
	line2.updateHitbox();
	line2.cameras = [camTimelineValueList];
	line2.scrollFactor.set();
	add(line2);
	stepSeparator = new FlxBackdrop(null, FlxAxes.X, 0, 0);
	stepSeparator.x = 0;
	sectionSeparator = new FlxBackdrop(null, FlxAxes.X, 0, 0);
	sectionSeparator.x = -2;
	beatSeparator = new FlxBackdrop(null, FlxAxes.X, 0, 0);
	beatSeparator.x = -1;
	for(sep in [sectionSeparator, beatSeparator, stepSeparator]) {
		sep.makeSolid(1, 1, -1);
		sep.alpha = sep == sectionSeparator ? 0.65 : (sep == beatSeparator ? 0.3 : 0.1);
		sep.scrollFactor.set(1, 0);
		sep.scale.set(sep == sectionSeparator ? 4 : (sep == beatSeparator ? 2 : 1), 2160);
		sep.cameras = [camTimeline];
		sep.updateHitbox();
	}
	add(stepSeparator);
	add(beatSeparator);
	add(sectionSeparator);
	add(hoverBox);
	selectionBox = new UISliceSprite(0, 0, 2, 2, 'editors/ui/selection');
	selectionBox.visible = false;
	selectionBox.scrollFactor.set(1, 1);
	selectionBox.incorporeal = true;
	selectionBox.cameras = [camTimeline];
	add(selectionBox);
	eventRenderer = new EventRenderer();
	add(eventRenderer);
	eventRenderer.cameras = [camTimeline];
	ghostEventRenderer = new EventRenderer();
	add(ghostEventRenderer);
	ghostEventRenderer.cameras = [camTimeline];
	try {
		eventRenderer.rowOfItem = [];
		eventRenderer.rowAlpha = [];
		ghostEventRenderer.rowOfItem = [];
		ghostEventRenderer.rowAlpha = [];
	} catch (e:Dynamic) {
		rendererSupportsRows = false;
		trace("[ModchartEditor] Outdated ModchartEventObjects.hx loaded: EventRenderer has no rowOfItem/rowAlpha. Replace every copy of ModchartEventObjects.hx in your mods with the one that ships with this editor.");
	}
	try {
		playheadGlow = new FlxSprite(-3, 0);
		playheadGlow.makeGraphic(1,1);
		playheadGlow.setGraphicSize(8, 4320);
		playheadGlow.updateHitbox();
		playheadGlow.alpha = 0.12;
		playheadGlow.scrollFactor.set(0, 1);
		playheadGlow.cameras = [camTimeline];
		add(playheadGlow);
		playhead = new FlxSprite(-1, 0);
		playhead.makeGraphic(1,1);
		playhead.setGraphicSize(2, 4320);
		playhead.updateHitbox();
		playhead.alpha = 0.9;
		playhead.scrollFactor.set(0, 1);
		playhead.cameras = [camTimeline];
		add(playhead);
	} catch (err:Dynamic) {
		trace("timeline decoration setup failed: " + err);
	}
	if (Options.editorsResizable) {
		UIState.setResolutionAware();
		applyEditorLayout(FlxG.stage.stageWidth, FlxG.stage.stageHeight);
	}
}
function createTimelineUI() {
	timelineUIBG.clear();
	timelineUINameText.clear();
	timelineUIValueText.clear();
	timelineUIList = [];
	groupHeaderUI = [];
	buildRowLayout();
	for (i => name in timelineList) {
		var bg = new FlxSprite(0,(ROW_SIZE_Y*i));
		bg.makeGraphic(1,1);
		bg.setGraphicSize(7680,ROW_SIZE_Y);
		bg.updateHitbox();
		bg.cameras = [camTimeline, camTimelineList, camTimelineValueList];
		bg.scrollFactor.set(0, 1);
		bg.color = i % 2 == 1 ? 0xFF2A2A2A : 0xFF4A4A4A;
		timelineUIBG.add(bg);
		var text = new UIText(10, (ROW_SIZE_Y*i),0, name, 15);
		text.cameras = [camTimelineList];
		timelineUINameText.add(text);
		var valueText = new UIText(10, (ROW_SIZE_Y*i),0, "-", 15);
		valueText.cameras = [camTimelineValueList];
		timelineUIValueText.add(valueText);
		timelineUIList.push({
			bg: bg,
			nameText: text,
			valueText: valueText
		});
	}
	for (groupKey in allGroupKeys) {
		var bg = new FlxSprite(0, 0);
		bg.makeGraphic(1,1);
		bg.setGraphicSize(7680,ROW_SIZE_Y);
		bg.updateHitbox();
		bg.cameras = [camTimeline, camTimelineList, camTimelineValueList];
		bg.scrollFactor.set(0, 1);
		timelineUIBG.add(bg);
		var text = new UIText(10, 0, 0, "", 15);
		text.cameras = [camTimelineList];
		timelineUINameText.add(text);
		var valueText = new UIText(10, 0, 0, "", 15);
		valueText.cameras = [camTimelineValueList];
		timelineUIValueText.add(valueText);
		groupHeaderUI.push({key: groupKey, bg: bg, nameText: text, valueText: valueText, pos: 0.0, target: 0, shown: true});
	}
	applyRowLayout();
	snapRowPositions();
	rowAnimating = false;
	for (grp in timelineGroups) {
		grp.bg = new FlxSprite(0, ROW_SIZE_Y * grp.startIndex);
		grp.bg.makeGraphic(1,1);
		grp.bg.setGraphicSize(7680, ROW_SIZE_Y * (grp.endIndex - grp.startIndex));
		grp.bg.updateHitbox();
		grp.bg.cameras = [camTimeline, camTimelineList, camTimelineValueList];
		grp.bg.scrollFactor.set(0, 1);
		grp.bg.color = grp.color;
		grp.bg.alpha = 0.15;
		timelineUIBG.add(grp.bg);
	}
}
public var multikeyScales:Array<Float> = [];
public var multikeyWidths:Array<Float> = [];
public var multikeyOffsets:Array<Float> = [];
public var multikeyStrumAnims = [];
function loadMultikeyData() {
	if (multikeyScales.length > 0) return;
	var xmlPath = Paths.xml("multikeyData");
	if (!Assets.exists(xmlPath)) {
		trace("multikeyData.xml missing!");
		return;
	}
	var mainXML = Xml.parse(Assets.getText(xmlPath));
	var kc = 0;
	for (keyData in mainXML.elementsNamed("keyData")) {
		for (keyGroup in keyData.elementsNamed("keyGroup")) {
			multikeyScales.push(Std.parseFloat(keyGroup.get("scale")));
			multikeyWidths.push(Std.parseFloat(keyGroup.get("gapWidth")));
			multikeyOffsets.push(Std.parseFloat(keyGroup.get("xOffset")));
			multikeyStrumAnims.push([]);
			for (key in keyGroup.elementsNamed("key")) {
				multikeyStrumAnims[kc].push([
					key.get("strumStatic"),
					key.get("strumConfirm"),
					key.get("strumPress")
				]);
			}
			kc++;
		}
	}
}
function createCharacters() {
	characters = [];
	charactersByStrumline = [];
	for (i => strumLine in PlayState.SONG.strumLines) {
		if (strumLine == null) continue;
		var charPosName:String = strumLine.position == null ? (switch(strumLine.type) {
			case 0: "dad";
			case 1: "boyfriend";
			case 2: "girlfriend";
			default: "dad";
		}) : strumLine.position;
		var lineChars = [];
		if (strumLine.characters != null) {
			for (k => charName in strumLine.characters) {
				var char = new Character(0, 0, charName,
					stage.isCharFlipped(stage.characterPoses[charName] != null ? charName : charPosName, strumLine.type == 1));
				stage.applyCharStuff(char, charPosName, k);
				char.cameras = [camGame];
				add(char);
				characters.push(char);
				lineChars.push(char);
			}
		}
		charactersByStrumline[i] = lineChars;
	}
}
function createStrumlines() {
	loadMultikeyData();
	strumLines = [];
	for (i => strumLine in PlayState.SONG.strumLines) {
		if (strumLine == null) continue;
		var keyCount:Int = 4;
		if (strumLine.keyCount != null)
			keyCount = strumLine.keyCount;
		var kc:Int = keyCount - 1;
		if (kc < 0) kc = 0;
		if (kc >= multikeyScales.length)
			kc = multikeyScales.length - 1;
		var strumScale:Float = strumLine.strumScale == null ? 1 : strumLine.strumScale;
		var noteScale:Float = multikeyScales[kc];
		var spacing:Float = multikeyWidths[kc] * 0.7;
		var xOffset:Float = multikeyOffsets[kc];
		var strOffset:Float = strumLine.strumLinePos == null
			? (strumLine.type == 1 ? 0.75 : 0.25)
			: strumLine.strumLinePos;
		var startingPos:FlxPoint = strumLine.strumPos == null ?
			FlxPoint.get(
				(FlxG.initialWidth * strOffset) - ((Note.swagWidth * strumScale) * 2),
				50
			) :
			FlxPoint.get(
				strumLine.strumPos[0] == 0
					? ((FlxG.initialWidth * strOffset) - ((Note.swagWidth * strumScale) * 2))
					: strumLine.strumPos[0],
				strumLine.strumPos[1]
			);
		strumLines.push([]);
		if (strumLine.visible == false) continue;
		for (dir in 0...keyCount) {
			var babyArrow = new FlxSprite(
				startingPos.x + ((spacing * strumScale) * dir) + xOffset,
				startingPos.y
			);
			babyArrow.frames = Paths.getFrames("game/notes/default");
			babyArrow.antialiasing = true;
			var anims = multikeyStrumAnims[kc][dir];
			babyArrow.animation.addByPrefix("static", anims[0]);
			babyArrow.animation.play("static");
			babyArrow.setGraphicSize(
				Std.int(babyArrow.width * noteScale * strumScale)
			);
			babyArrow.updateHitbox();
			babyArrow.scrollFactor.set();
			babyArrow.cameras = [camHUD];
			babyArrow.ID = dir;
			if (!stagePreviewMode)
				add(babyArrow);
			strumLines[i].push(babyArrow);
		}
	}
}
function applyNoteHudEffect(strumLineType) {
	// player note "hit" -> health/score push towards the player's side
	// opponent note "hit" -> health pushes towards the opponent's side
	if (strumLineType == 1) {
		health = Math.min(maxHealth, health + (maxHealth * 0.023));
		songScore += 350;
	} else if (strumLineType == 0) {
		health = Math.max(0, health - (maxHealth * 0.025));
	}
}
function undoNoteHudEffect(strumLineType) {
	// reverses applyNoteHudEffect, used when scrubbing backward past a note
	if (strumLineType == 1) {
		health = Math.max(0, health - (maxHealth * 0.023));
		songScore -= 350;
	} else if (strumLineType == 0) {
		health = Math.min(maxHealth, health + (maxHealth * 0.025));
	}
}
function resyncHudSimulation() {
	// full recompute from the start of the song, only used for initial setup
	// or if the strumline layout itself changed
	health = maxHealth / 2;
	songScore = 0;
	hudSimIndex = [for (strumLine in PlayState.SONG.strumLines) 0];
	for (i => strumLine in PlayState.SONG.strumLines) {
		if (strumLine == null || strumLine.notes == null) continue;
		var idx = 0;
		while (idx < strumLine.notes.length && Conductor.getStepForTime(strumLine.notes[idx].time) <= curStepFloat) {
			applyNoteHudEffect(strumLine.type);
			idx++;
		}
		hudSimIndex[i] = idx;
	}
	hudSimLastStep = curStepFloat;
}
function updateHudSimulation() {
	if (PlayState.SONG == null || PlayState.SONG.strumLines == null) return;
	if (hudSimIndex.length != PlayState.SONG.strumLines.length) {
		resyncHudSimulation();
		return;
	}
	if (curStepFloat > hudSimLastStep) {
		// walk forward: only processes notes newly crossed since last frame
		for (i => strumLine in PlayState.SONG.strumLines) {
			if (strumLine == null || strumLine.notes == null) continue;
			while (hudSimIndex[i] < strumLine.notes.length && Conductor.getStepForTime(strumLine.notes[hudSimIndex[i]].time) <= curStepFloat) {
				applyNoteHudEffect(strumLine.type);
				hudSimIndex[i]++;
			}
		}
	} else if (curStepFloat < hudSimLastStep) {
		// walk backward: only undoes notes newly un-crossed since last frame,
		// same cost as forward playback rather than a full O(n) rescan
		for (i => strumLine in PlayState.SONG.strumLines) {
			if (strumLine == null || strumLine.notes == null) continue;
			while (hudSimIndex[i] > 0 && Conductor.getStepForTime(strumLine.notes[hudSimIndex[i] - 1].time) > curStepFloat) {
				hudSimIndex[i]--;
				undoNoteHudEffect(strumLine.type);
			}
		}
	}
	hudSimLastStep = curStepFloat;
}
function updateIconPositions() {
	healthBar.value = health;
	var iconOffset = Flags.ICON_OFFSET;
	var healthBarPercent = healthBar.percent;
	var center:Float = healthBar.x + healthBar.width * FlxMath.remapToRange(healthBarPercent, 0, 100, 1, 0);
	iconP1.x = center - iconOffset;
	iconP2.x = center - (iconP2.width - iconOffset);
	iconP1.health = healthBarPercent / 100;
	iconP2.health = 1 - (healthBarPercent / 100);
}
function updateRatingStuff() {
	scoreTxt.text = TranslationUtil.getRaw("game.score").format([songScore]);
	missesTxt.text = (comboBreaks ? TranslationUtil.getRaw("game.comboBreaks") : TranslationUtil.getRaw("game.misses")).format([misses]);
	accFormat.format.color = 0xFF888888;
	accuracyTxt.text = TranslationUtil.getRaw("game.accuracy").format([accuracy < 0 ? "-%" : '${CoolUtil.quantize(accuracy * 100, 100)}%', "[N/A]"]);
}
var noteDirFrames = ["left", "down", "up", "right"];
var noteLineMeta = [];
function createNoteStrumlines() {
	noteEntriesByLine = [];
	noteLineStartY = [];
	noteLineScrollSpeed = [];
	noteLineBaseSpeed = [];
	noteLineOwnSpeed = [];
	noteLineMeta = [];
	activeNoteEntries = [];
	var fallbackScrollSpeed:Float = PlayState.SONG.scrollSpeed == null ? 1 : PlayState.SONG.scrollSpeed;
	for (i => strumLine in PlayState.SONG.strumLines) {
		if (strumLine == null || strumLine.visible == false) {
			noteEntriesByLine.push([]);
			noteLineStartY.push(0);
			noteLineMeta.push(null);
			noteLineScrollSpeed.push(fallbackScrollSpeed);
			noteLineBaseSpeed.push(fallbackScrollSpeed);
			noteLineOwnSpeed.push(false);
			continue;
		}
		var keyCount:Int = strumLine.keyCount == null ? 4 : strumLine.keyCount;
		var kc:Int = keyCount - 1;
		if (kc < 0) kc = 0;
		if (kc >= multikeyScales.length) kc = multikeyScales.length - 1;
		var strumScale:Float = strumLine.strumScale == null ? 1 : strumLine.strumScale;
		var noteScale:Float = multikeyScales[kc];
		var spacing:Float = multikeyWidths[kc] * 0.7;
		var xOffset:Float = multikeyOffsets[kc];
		var strOffset:Float = strumLine.strumLinePos == null
			? (strumLine.type == 1 ? 0.75 : 0.25)
			: strumLine.strumLinePos;
		var startingPos:FlxPoint = strumLine.strumPos == null ?
			FlxPoint.get(
				(FlxG.initialWidth * strOffset) - ((Note.swagWidth * strumScale) * 2),
				50
			) :
			FlxPoint.get(
				strumLine.strumPos[0] == 0
					? ((FlxG.initialWidth * strOffset) - ((Note.swagWidth * strumScale) * 2))
					: strumLine.strumPos[0],
				strumLine.strumPos[1]
			);
		var lineNotes = [];
		if (strumLine.notes != null) for (note in strumLine.notes) {
			var entryTypeId:Int = note.type == null ? 0 : note.type;
			var entryStyle = getNoteStyle(entryTypeId);
			lineNotes.push({
				sprite: null,
				lane: (note.id == null ? 0 : note.id),
				time: (note.time == null ? 0 : note.time),
				sustainLen: (note.sLen == null ? 0 : note.sLen),
				holdBody: null,
				holdEnd: null,
				holdBaseHeight: 0,
				typeId: entryTypeId,
				animSuffix: entryStyle == null ? null : entryStyle.animSuffix
			});
		}
		noteEntriesByLine.push(lineNotes);
		noteLineStartY.push(startingPos.y);
		noteLineMeta.push({
			startX: startingPos.x,
			startY: startingPos.y,
			spacing: spacing,
			xOffset: xOffset,
			strumScale: strumScale,
			noteScale: noteScale,
			player: i
		});
		var songScrollSpeed:Float = PlayState.SONG.scrollSpeed == null ? 1 : PlayState.SONG.scrollSpeed;
		noteLineScrollSpeed.push(strumLine.scrollSpeed == null ? songScrollSpeed : strumLine.scrollSpeed);
		noteLineBaseSpeed.push(strumLine.scrollSpeed == null ? songScrollSpeed : strumLine.scrollSpeed);
		noteLineOwnSpeed.push(strumLine.scrollSpeed != null);
	}
}
var noteStyleCache = ["" => null];
var defaultNoteFrameWidth:Float = 0;
function framesHavePrefix(frames, prefix:String):Bool {
	if (frames == null || prefix == null) return false;
	for (f in frames.frames) {
		if (f != null && f.name != null && StringTools.startsWith(f.name, prefix)) return true;
	}
	return false;
}
function notePrefixFor(frames, kind:String, lane:Int):String {
	var dir = noteDirFrames[lane % 4];
	var color = ["purple", "blue", "green", "red"][lane % 4];
	var cands = switch (kind) {
		case "scroll": [dir + "0", color + "0"];
		case "hold": [dir + " hold0", dir + " hold piece", color + " hold piece", color + " hold0"];
		default: [dir + " hold end", color + " hold end", "pruple end hold", color + " end hold"];
	};
	for (c in cands) {
		if (framesHavePrefix(frames, c)) return c;
	}
	return null;
}
function noteTypeAtlasCandidates(typeName:String):Array<String> {
	var variants = [typeName, typeName.toLowerCase()];
	for (v in variants.copy()) {
		variants.push(StringTools.replace(v, " ", "-"));
		variants.push(StringTools.replace(v, " ", "_"));
	}
	var paths = [];
	for (folder in ["game/notes/", "game/notes/"]) {
		for (v in variants) {
			if (!paths.contains(folder + v)) paths.push(folder + v);
		}
	}
	return paths;
}
function captureNoteTypeScript(typeName:String, typeId:Int) {
	var scriptFile = "data/notes/" + typeName + ".hx";
	if (!Assets.exists(Paths.getPath(scriptFile))) return null;
	var ev = {
		note: {
			splash: "default",
			isSustainNote: false,
			extra: ["" => null],
			strumID: 0,
			noteData: 0,
			strumTime: 0,
			avoid: false,
			mustPress: true,
			animSuffix: null,
			noteType: typeName,
			noteTypeID: typeId
		},
		strumID: 0,
		strumLineID: 0,
		noteType: typeName,
		noteTypeID: typeId,
		mustHit: true,
		noteSprite: null,
		noteScale: Flags.DEFAULT_NOTE_SCALE,
		animSuffix: null,
		cancelled: false
	};
	ev.cancel = function() { ev.cancelled = true; };
	try {
		var script = importScript(scriptFile);
		script.call("onNoteCreation", [ev]);
	} catch (err:Dynamic) {
		trace("[NoteTypes] script for \"" + typeName + "\" could not be fully evaluated: " + err);
	}
	return ev;
}
function buildNoteStyle(typeId:Int) {
	var types = PlayState.SONG.noteTypes;
	var typeName = types == null ? null : types[typeId - 1];
	if (typeName == null) return null;
	var scripted = captureNoteTypeScript(typeName, typeId);
	var atlas = null;
	var scaleRatio = 1.0;
	var animSuffix = null;
	if (scripted != null) {
		if (scripted.noteSprite != null && Assets.exists(Paths.image(scripted.noteSprite))) atlas = scripted.noteSprite;
		if (scripted.noteScale != null && Flags.DEFAULT_NOTE_SCALE > 0) scaleRatio = scripted.noteScale / Flags.DEFAULT_NOTE_SCALE;
		animSuffix = scripted.animSuffix;
	}
	if (atlas == null) {
		for (candidate in noteTypeAtlasCandidates(typeName)) {
			if (Assets.exists(Paths.image(candidate))) {
				atlas = candidate;
				break;
			}
		}
	}
	if (atlas == null) {
		trace("[NoteTypes] \"" + typeName + "\": no sprite found, using base note");
		return null;
	}
	var frames = Paths.getFrames(atlas);
	if (notePrefixFor(frames, "scroll", 0) == null) {
		trace("[NoteTypes] \"" + typeName + "\": atlas " + atlas + " has no recognised note frames, using base note");
		return null;
	}
	trace("[NoteTypes] \"" + typeName + "\" -> " + atlas);
	return {atlas: atlas, frames: frames, scaleRatio: scaleRatio, animSuffix: animSuffix};
}
function getNoteStyle(typeId) {
	if (typeId == null || typeId <= 0) return null;
	var key = Std.string(typeId);
	if (noteStyleCache.exists(key)) return noteStyleCache.get(key);
	var style = buildNoteStyle(typeId);
	noteStyleCache.set(key, style);
	return style;
}
function getDefaultNoteFrameWidth():Float {
	if (defaultNoteFrameWidth > 0) return defaultNoteFrameWidth;
	var ref = new FlxSprite(0, 0);
	ref.frames = Paths.getFrames("game/notes/default");
	ref.frame = ref.frames.getByName(noteDirFrames[0] + "0000");
	defaultNoteFrameWidth = ref.frameWidth;
	ref.destroy();
	return defaultNoteFrameWidth;
}
function makeStyledPart(style, kind:String, lane:Int, scale:Float) {
	var spr = new FlxSprite(0, 0);
	spr.frames = style.frames;
	spr.antialiasing = true;
	var prefix = notePrefixFor(style.frames, kind, lane);
	if (prefix == null) prefix = notePrefixFor(style.frames, kind, 0);
	if (prefix != null) {
		spr.animation.addByPrefix(kind, prefix, 30, true);
		spr.animation.play(kind);
	}
	spr.scale.set(scale, scale);
	spr.updateHitbox();
	spr.scrollFactor.set();
	spr.cameras = [camHUD];
	return spr;
}
function spawnStyledNoteSprites(entry, meta, style) {
	var lane:Int = entry.lane;
	var s:Float = meta.noteScale * meta.strumScale * style.scaleRatio;
	entry.player = meta.player;
	activeNoteEntries.push(entry);
	var noteSpr = makeStyledPart(style, "scroll", lane, s);
	var baseWidth = getDefaultNoteFrameWidth() * meta.noteScale * meta.strumScale;
	noteSpr.x = meta.startX + ((meta.spacing * meta.strumScale) * lane) + meta.xOffset + (baseWidth - noteSpr.width) / 2;
	noteSpr.y = meta.startY;
	if (!stagePreviewMode) add(noteSpr);
	entry.sprite = noteSpr;
	if (entry.sustainLen > 0) {
		var holdBody = makeStyledPart(style, "hold", lane, s);
		entry.holdBaseHeight = holdBody.frameHeight;
		holdBody.scale.y = 1;
		holdBody.scale.x = s;
		holdBody.updateHitbox();
		holdBody.x = noteSpr.x + (noteSpr.width - holdBody.width) / 2;
		if (!stagePreviewMode) add(holdBody);
		entry.holdBody = holdBody;
		var holdEnd = makeStyledPart(style, "end", lane, s);
		holdEnd.flipY = true;
		holdEnd.x = noteSpr.x + (noteSpr.width - holdEnd.width) / 2;
		if (!stagePreviewMode) add(holdEnd);
		entry.holdEnd = holdEnd;
	}
}
function spawnNoteSprites(entry, meta) {
	var style = getNoteStyle(entry.typeId);
	if (style != null) {
		spawnStyledNoteSprites(entry, meta, style);
		return;
	}
	var colorIdx:Int = entry.lane % 4;
	var strumScale:Float = meta.strumScale;
	var noteScale:Float = meta.noteScale;
	entry.player = meta.player;
	activeNoteEntries.push(entry);
	var noteSpr = new FlxSprite(0, 0);
	noteSpr.frames = Paths.getFrames("game/notes/default");
	noteSpr.antialiasing = true;
	noteSpr.frame = noteSpr.frames.getByName(noteDirFrames[colorIdx] + "0000");
	noteSpr.updateHitbox();
	noteSpr.setGraphicSize(Std.int(noteSpr.width * noteScale * strumScale));
	noteSpr.updateHitbox();
	noteSpr.scrollFactor.set();
	noteSpr.cameras = [camHUD];
	noteSpr.x = meta.startX + ((meta.spacing * strumScale) * entry.lane) + meta.xOffset;
	noteSpr.y = meta.startY;
	if (!stagePreviewMode) add(noteSpr);
	entry.sprite = noteSpr;
	if (entry.sustainLen > 0) {
		var holdBody = new FlxSprite(0, 0);
		holdBody.frames = Paths.getFrames("game/notes/default");
		holdBody.antialiasing = true;
		holdBody.frame = holdBody.frames.getByName(noteDirFrames[colorIdx] + " hold0000");
		holdBody.updateHitbox();
		entry.holdBaseHeight = holdBody.frameHeight;
		holdBody.scale.x = noteScale * strumScale;
		holdBody.updateHitbox();
		holdBody.scrollFactor.set();
		holdBody.cameras = [camHUD];
		holdBody.x = noteSpr.x + (noteSpr.width - holdBody.width) / 2;
		if (!stagePreviewMode) add(holdBody);
		entry.holdBody = holdBody;
		var holdEnd = new FlxSprite(0, 0);
		holdEnd.frames = Paths.getFrames("game/notes/default");
		holdEnd.antialiasing = true;
		holdEnd.frame = holdEnd.frames.getByName(noteDirFrames[colorIdx] + " hold end0000");
		holdEnd.flipY = true;
		holdEnd.updateHitbox();
		holdEnd.setGraphicSize(Std.int(holdEnd.width * noteScale * strumScale));
		holdEnd.updateHitbox();
		holdEnd.scrollFactor.set();
		holdEnd.cameras = [camHUD];
		holdEnd.x = noteSpr.x + (noteSpr.width - holdEnd.width) / 2;
		if (!stagePreviewMode) add(holdEnd);
		entry.holdEnd = holdEnd;
	}
}
// Independent, self-managed splash system - the real SplashHandler/
// SplashGroup pooling has a documented, unfixed crash bug in the base
// engine itself (see pregenerateSplashes' own TODO comment), so instead
// of fighting that we load the same XML/assets directly and manage our
// own small pool of plain sprites, same approach as the notes themselves.
function loadOwnSplashAssets() {
	ownSplashPool = [];
	ownSplashAnimNames = [];
	ownSplashTimers = [];

	var xmlPath = Paths.xml('splashes/default');
	var rawXml = Xml.parse(Assets.getText(xmlPath)).firstElement();
	if (!rawXml.exists("sprite")) return;

	var imagePath = rawXml.get("sprite");
	var splashScale = rawXml.exists("scale") ? Std.parseFloat(rawXml.get("scale")) : 1;
	var splashAlpha = rawXml.exists("alpha") ? Std.parseFloat(rawXml.get("alpha")) : 1;
	var splashAA = rawXml.exists("antialiasing") ? rawXml.get("antialiasing") == "true" : true;
	var poolSize = 8;

	for (i in 0...poolSize) {
		var spr = new FunkinSprite(0, 0);
		spr.loadSprite(Paths.image(imagePath));
		spr.scale.x = spr.scale.y = splashScale;
		spr.updateHitbox();
		spr.alpha = splashAlpha;
		spr.antialiasing = splashAA;
		spr.visible = false;
		spr.active = false;
		spr.cameras = [camHUD];
		spr.scrollFactor.set();

		for (strumNode in rawXml.elementsNamed("strum")) {
			var id = Std.parseInt(strumNode.get("id"));
			if (id != null) {
				if (ownSplashAnimNames[id] == null) ownSplashAnimNames[id] = [];
				for (animNode in strumNode.elementsNamed("anim")) {
					if (!animNode.exists("name")) continue;
					var animName = animNode.get("name");
					var animPrefix = animNode.exists("anim") ? animNode.get("anim") : animName;
					var animFps = animNode.exists("fps") ? Std.parseFloat(animNode.get("fps")) : 24;
					spr.animation.addByPrefix(animName, animPrefix, animFps, false);
					if (i == 0) ownSplashAnimNames[id].push(animName);
				}
			}
		}

		for (animNode in rawXml.elementsNamed("anim")) {
			if (!animNode.exists("name")) continue;
			var animName = animNode.get("name");
			var animPrefix = animNode.exists("anim") ? animNode.get("anim") : animName;
			var animFps = animNode.exists("fps") ? Std.parseFloat(animNode.get("fps")) : 24;
			spr.animation.addByPrefix(animName, animPrefix, animFps, false);
			if (i == 0) {
				for (names in ownSplashAnimNames) {
					if (names != null) names.push(animName);
				}
			}
		}

		spr.animation.finishCallback = function(name) {
			spr.visible = false;
			spr.active = false;
		};

		add(spr);
		ownSplashPool.push(spr);
		ownSplashTimers.push(0);
	}
}

function triggerNoteSplash(lane, player) {
	if (!showSplashesToggle) return;
	if (strumLines[player] == null || strumLines[player][lane] == null) return;
	if (ownSplashPool.length <= 0) return;

	var strum = strumLines[player][lane];

	var splash = null;
	var splashIdx = -1;
	for (idx in 0...ownSplashPool.length) {
		if (!ownSplashPool[idx].visible) {
			splash = ownSplashPool[idx];
			splashIdx = idx;
			break;
		}
	}
	if (splash == null) {
		splash = ownSplashPool[0];
		splashIdx = 0;
	}

	ownSplashPoolLane[splashIdx] = lane;
	ownSplashPoolPlayer[splashIdx] = player;

	var animNames = ownSplashAnimNames.length > 0 ? ownSplashAnimNames[lane % ownSplashAnimNames.length] : null;
	if (animNames == null || animNames.length <= 0) return;
	var animName = animNames[Std.random(animNames.length)];

	splash.visible = true;
	splash.active = true;
	splash.animation.play(animName, true);
	splash.setPosition(strum.x + 0.5 * (strum.width - splash.width), strum.y + 0.5 * (strum.height - splash.height));
	var dur = 0.4;
	if (splash.animation.curAnim != null && splash.animation.curAnim.frameRate > 0)
		dur = splash.animation.curAnim.numFrames / splash.animation.curAnim.frameRate;
	ownSplashTimers[splashIdx] = dur;
}

function despawnNoteSprites(entry) {
	activeNoteEntries.remove(entry);
	if (entry.sprite != null) {
		remove(entry.sprite, true);
		entry.sprite.destroy();
		entry.sprite = null;
	}
	if (entry.holdBody != null) {
		remove(entry.holdBody, true);
		entry.holdBody.destroy();
		entry.holdBody = null;
	}
	if (entry.holdEnd != null) {
		remove(entry.holdEnd, true);
		entry.holdEnd.destroy();
		entry.holdEnd = null;
	}
}
var SING_RESET_BACKSTEP_MS = 100;
function resetStaleSingAnimations() {
	for (char in characters) {
		if (char.lastHit - Conductor.songPosition > SING_RESET_BACKSTEP_MS) char.lastHit = Math.NEGATIVE_INFINITY;
	}
}
function updateNotePreviewPositions() {
	if (!showNotesToggle) {
		for (entry in activeNoteEntries.copy()) {
			despawnNoteSprites(entry);
		}
		return;
	}
	for (i in 0...noteEntriesByLine.length) {
		var lineNotes = noteEntriesByLine[i];
		var strumY:Float = noteLineStartY[i];
		var scrollSpeed:Float = noteLineScrollSpeed[i] * scrollSpeedValue;
		var meta = noteLineMeta[i];
		var mult = 0.45 * scrollSpeed;
		if (mult <= 0) mult = 0.45;
		var lookAheadTime = (FlxG.height + 300) / mult;
		var cursor:Int = noteLineCursor[i] == null ? 0 : noteLineCursor[i];
		while (cursor > 0 && (lineNotes[cursor - 1].time + lineNotes[cursor - 1].sustainLen) > Conductor.songPosition) {
			cursor--;
		}
		while (cursor < lineNotes.length && (lineNotes[cursor].time + lineNotes[cursor].sustainLen) <= Conductor.songPosition) {
			var doneEntry = lineNotes[cursor];
			if (!doneEntry.sang) {
				doneEntry.sang = true;
				var chars = charactersByStrumline[i];
				if (chars != null) {
					for (char in chars) {
						char.playSingAnim(doneEntry.lane, singSuffixFor(doneEntry, i));
					}
				}
				triggerNoteSplash(doneEntry.lane, i);
			}
			if (doneEntry.sprite != null) despawnNoteSprites(doneEntry);
			cursor++;
		}
		noteLineCursor[i] = cursor;
		var breakIdx = lineNotes.length;
		for (idx in cursor...lineNotes.length) {
			var entry = lineNotes[idx];
			var endTime = entry.time + entry.sustainLen;
			var isDone = Conductor.songPosition >= endTime;
			var notYetRelevant = (entry.time - Conductor.songPosition) > lookAheadTime;
			var relevant = !isDone && !notYetRelevant;
			if (Conductor.songPosition < entry.time) {
				entry.sang = false;
			} else if (!entry.sang) {
				entry.sang = true;
				var chars = charactersByStrumline[i];
				if (chars != null) {
					for (char in chars) {
						char.playSingAnim(entry.lane, singSuffixFor(entry, i));
					}
				}
				triggerNoteSplash(entry.lane, i);
			}
			if (notYetRelevant) {
				if (entry.sprite != null) despawnNoteSprites(entry);
				breakIdx = idx;
				break;
			}
			if (!relevant) {
				if (entry.sprite != null) despawnNoteSprites(entry);
				continue;
			}
			if (entry.sprite == null) spawnNoteSprites(entry, meta);
			entry.sprite.visible = Conductor.songPosition < entry.time;
			var dist = (Conductor.songPosition - entry.time) * mult;
			var noteScrollY = strumY - dist;
			entry.sprite.y = noteScrollY;
			if (entry.holdBody != null) {
				var tailDist = (Conductor.songPosition - endTime) * mult;
				var tailY = strumY - tailDist;
				var headY = Conductor.songPosition > entry.time ? strumY : noteScrollY;
				var stillVisible = headY != tailY || Conductor.songPosition < endTime;
				entry.holdBody.visible = stillVisible;
				entry.holdEnd.visible = stillVisible;
				var top = Math.min(headY, tailY);
				var holdHeight = Math.abs(tailY - headY);
				entry.holdBody.scale.y = entry.holdBaseHeight > 0 ? (holdHeight / entry.holdBaseHeight) : 0;
				entry.holdBody.updateHitbox();
				entry.holdBody.y = top + entry.sprite.height / 2;
				entry.holdEnd.y = tailY + entry.sprite.height / 2;
				entry.holdEnd.flipY = downscroll;
			}
		}
		var oldWindowEnd = noteLineWindowEnd[i] == null ? breakIdx : noteLineWindowEnd[i];
		var sweepEnd = Std.int(Math.min(oldWindowEnd, lineNotes.length - 1));
		for (cleanupIdx in breakIdx...(sweepEnd + 1)) {
			if (lineNotes[cleanupIdx].sprite != null) despawnNoteSprites(lineNotes[cleanupIdx]);
		}
		noteLineWindowEnd[i] = breakIdx;
	}
}
var chartSimOn:Bool = false;
var simEvents:Array<Dynamic> = [];
var simCursor:Int = 0;
var simLastTime:Float = 0;
var simTarget:Int = 0;
var simFollow:FlxObject = null;
var simBase:FlxPoint = FlxPoint.get();
var simPan:FlxPoint = FlxPoint.get();
var simZoom = {game: 1.0, hud: 1.0};
var simHudApplied:Float = 1.0;
var simImpulses = ["game" => [], "hud" => [], "bop" => []];
var simZoomStart:Float = 1e12;
var simSpeed = {value: 1.0};
var simAltAnim = [];
var simUserZoom:Float = 1.0;
var simTweens = ["" => null];
var simSavedScroll:FlxPoint = null;
var SIM_BACK_TOLERANCE_MS = 30;
var SIM_FORWARD_JUMP_MS = 500;
var SIM_EVENT_NAMES = ["Camera Movement", "Camera Position", "Camera Zoom", "Add Camera Zoom", "Camera Bop", "Scroll Speed Change", "Camera Flash", "Alt Animation Toggle", "Play Animation"];
function buildSimEvents() {
	simEvents = [];
	if (PlayState.SONG == null || PlayState.SONG.events == null) return;
	for (i => e in PlayState.SONG.events) {
		if (e == null || e.params == null || !SIM_EVENT_NAMES.contains(e.name)) continue;
		simEvents.push({time: e.time, name: e.name, params: e.params, idx: i});
	}
	simEvents.sort(function(a, b) {
		if (a.time != b.time) return a.time < b.time ? -1 : 1;
		return a.idx - b.idx;
	});
}
function simCancelTween(name:String) {
	var tween = simTweens.get(name);
	if (tween == null) return;
	simTweens.set(name, null);
	if (tween.onComplete != null) tween.onComplete(tween);
	tween.cancel();
}
function simTargetPos(target:Int):FlxPoint {
	var chars = charactersByStrumline[target];
	if (chars == null) return null;
	var pos = FlxPoint.get();
	var amount = 0;
	for (c in chars) {
		if (c == null) continue;
		var cp = c.getCameraPosition();
		pos.x += cp.x;
		pos.y += cp.y;
		amount++;
	}
	if (amount == 0) {
		pos.put();
		return null;
	}
	pos.x /= amount;
	pos.y /= amount;
	return pos;
}
function simMoveCamera() {
	if (simTarget >= 0) {
		var pos = simTargetPos(simTarget);
		if (pos != null) {
			simBase.set(pos.x, pos.y);
			pos.put();
		}
	}
	simFollow.setPosition(simBase.x + simPan.x, simBase.y + simPan.y);
}
function simStartCameraTween(steps, easeName, easeDir) {
	var oldFollow = camGame.followEnabled;
	camGame.followEnabled = false;
	simTweens.set("cameraMovement", FlxTween.tween(camGame.scroll, {
		x: simFollow.x - camGame.width * 0.5,
		y: simFollow.y - camGame.height * 0.5
	}, (Conductor.stepCrochet / 1000) * (steps == null ? 4 : steps), {
		ease: CoolUtil.flxeaseFromString(easeName, easeDir),
		onComplete: function(_) camGame.followEnabled = oldFollow
	}));
}
function simAddImpulse(kind:String, time:Float, amount) {
	if (amount == null || amount == 0) return;
	simImpulses.get(kind).push({time: time, amount: amount});
}
function simPulseValue(kind:String, lerp:Float, t:Float):Float {
	var list = simImpulses.get(kind);
	var sum = 0.0;
	var i = list.length;
	while (i > 0) {
		i--;
		var imp = list[i];
		var dt = t - Math.max(imp.time, simZoomStart);
		if (dt < 0) dt = 0;
		var factor = Math.pow(1 - lerp, 60 * dt / 1000);
		if (factor < 0.0001) {
			list.splice(i, 1);
			continue;
		}
		sum += imp.amount * factor;
	}
	return sum;
}
function simSetAlt(id, anim:Bool, idle:Bool) {
	if (id == null) return;
	simAltAnim[id] = anim;
	var chars = charactersByStrumline[id];
	if (chars == null) return;
	for (c in chars) {
		if (c != null) c.idleSuffix = idle ? "-alt" : "";
	}
}
function simResetAlt() {
	simAltAnim = [];
	for (c in characters) c.idleSuffix = "";
}
function singSuffixFor(entry, line:Int):String {
	if (entry.animSuffix != null) return entry.animSuffix;
	if (chartSimOn && simAltAnim[line] == true) return "-alt";
	return "";
}
function simExecute(e, instant:Bool) {
	var p = e.params;
	switch (e.name) {
		case "Camera Movement":
			simCancelTween("cameraMovement");
			simTarget = p[0];
			simMoveCamera();
			if (charactersByStrumline[simTarget] != null) {
				if (instant || p[1] == false) camGame.snapToTarget();
				else if (p[3] != null && p[3] != "CLASSIC") simStartCameraTween(p[2], p[3], p[4]);
			}
		case "Camera Position":
			simCancelTween("cameraMovement");
			simTarget = -1;
			var isOffset = p[6] == true;
			simBase.set(isOffset ? simBase.x + p[0] : p[0], isOffset ? simBase.y + p[1] : p[1]);
			simMoveCamera();
			if (instant || p[2] == false) camGame.snapToTarget();
			else if (p[4] != null && p[4] != "CLASSIC") simStartCameraTween(p[3], p[4], p[5]);
		case "Camera Zoom":
			var isHud = p[2] == "camHUD";
			var tweenName = isHud ? "zoomHud" : "zoomGame";
			var tween = simTweens.get(tweenName);
			if (tween != null) tween.cancel();
			simTweens.set(tweenName, null);
			var finalZoom = p[1] * (p[6] == "direct" ? FlxCamera.defaultZoom : stage.defaultZoom);
			if (p[7] == true) finalZoom *= (isHud ? simZoom.hud : simZoom.game);
			if (instant || p[0] == false) {
				simImpulses.set(isHud ? "hud" : "game", []);
				if (isHud) simZoom.hud = finalZoom;
				else simZoom.game = finalZoom;
			} else {
				var props = isHud ? {hud: finalZoom} : {game: finalZoom};
				simTweens.set(tweenName, FlxTween.tween(simZoom, props, (Conductor.stepCrochet / 1000) * p[3], {ease: CoolUtil.flxeaseFromString(p[4], p[5])}));
			}
		case "Add Camera Zoom":
			simAddImpulse(p[1] == "camHUD" ? "hud" : "game", e.time, p[0]);
		case "Camera Bop":
			simAddImpulse("bop", e.time, p[0]);
		case "Camera Flash":
			if (!instant) {
				var flashCam = p[3] == "camHUD" ? camHUD : camGame;
				var flashTime = (Conductor.stepCrochet / 1000) * p[2];
				if (p[0]) flashCam.fade(p[1], flashTime, false, function() { flashCam._fxFadeAlpha = 0; }, true);
				else flashCam.flash(p[1], flashTime, null, true);
			}
		case "Alt Animation Toggle":
			simSetAlt(p[2], p[0] == true, p[1] == true);
		case "Play Animation":
			if (!instant) {
				var animChars = charactersByStrumline[p[0]];
				if (animChars != null) {
					for (c in animChars) {
						if (c != null) c.playAnim(p[1], p[2], p[3] == "NONE" ? null : p[3]);
					}
				}
			}
		case "Scroll Speed Change":
			var speedTween = simTweens.get("scrollSpeed");
			if (speedTween != null) speedTween.cancel();
			simTweens.set("scrollSpeed", null);
			var finalSpeed = p[1];
			if (p[5] == true) finalSpeed *= simSpeed.value;
			if (instant || p[0] == false) simSpeed.value = finalSpeed;
			else simTweens.set("scrollSpeed", FlxTween.tween(simSpeed, {value: finalSpeed}, (Conductor.stepCrochet / 1000) * p[2], {ease: CoolUtil.flxeaseFromString(p[3], p[4])}));
	}
}
function simSeek(t:Float) {
	for (name in ["cameraMovement", "zoomGame", "zoomHud", "scrollSpeed"]) simCancelTween(name);
	simTarget = 0;
	simBase.set(0, 0);
	simZoom.game = defaultCamZoom;
	simZoom.hud = Flags.DEFAULT_HUD_ZOOM;
	for (kind in ["game", "hud", "bop"]) simImpulses.set(kind, []);
	camGame.stopFX();
	camHUD.stopFX();
	simResetAlt();
	simSpeed.value = PlayState.SONG.scrollSpeed == null ? 1 : PlayState.SONG.scrollSpeed;
	simCursor = 0;
	while (simCursor < simEvents.length && simEvents[simCursor].time <= t) {
		simExecute(simEvents[simCursor], true);
		simCursor++;
	}
	camGame.followEnabled = true;
	simMoveCamera();
	camGame.snapToTarget();
	camHUD.zoom = simZoom.hud;
	simHudApplied = simZoom.hud;
	simLastTime = t;
}
function simEnable() {
	if (simFollow == null) simFollow = new FlxObject(0, 0, 2, 2);
	buildSimEvents();
	simZoomStart = 1e12;
	if (PlayState.SONG != null && PlayState.SONG.strumLines != null) {
		for (strumLine in PlayState.SONG.strumLines) {
			if (strumLine == null || strumLine.notes == null) continue;
			for (note in strumLine.notes) {
				if (note != null && note.time != null && note.time < simZoomStart) simZoomStart = note.time;
			}
		}
	}
	simSavedScroll = FlxPoint.get(camGame.scroll.x, camGame.scroll.y);
	simPan.set(0, 0);
	simUserZoom = camGame.zoom / defaultCamZoom;
	camGame.follow(simFollow, null, Flags.DEFAULT_CAMERA_FOLLOW_SPEED);
	simSeek(Conductor.songPosition);
}
function simDisable() {
	for (name in ["cameraMovement", "zoomGame", "zoomHud", "scrollSpeed"]) simCancelTween(name);
	camGame.target = null;
	camGame.followEnabled = true;
	if (simSavedScroll != null) {
		camGame.scroll.set(simSavedScroll.x, simSavedScroll.y);
		simSavedScroll.put();
		simSavedScroll = null;
	}
	camGame.zoom = editorCamZoom;
	camGame.stopFX();
	camHUD.stopFX();
	simResetAlt();
	for (i in 0...noteLineScrollSpeed.length) noteLineScrollSpeed[i] = noteLineBaseSpeed[i];
}
function updateChartSim(elapsed:Float) {
	if (!chartSimOn) return;
	var t = Conductor.songPosition;
	if (t < simLastTime - SIM_BACK_TOLERANCE_MS || t - simLastTime > SIM_FORWARD_JUMP_MS) {
		simSeek(t);
	} else {
		while (simCursor < simEvents.length && simEvents[simCursor].time <= t) {
			simExecute(simEvents[simCursor], false);
			simCursor++;
		}
		if (t > simLastTime) simLastTime = t;
	}
	simMoveCamera();
	var gamePulse = simPulseValue("game", Flags.DEFAULT_CAM_ZOOM_LERP, t);
	var hudPulse = simPulseValue("hud", Flags.DEFAULT_HUD_ZOOM_LERP, t);
	var bop = (Flags.USE_CAM_ZOOM_MULT && t >= simZoomStart) ? simPulseValue("bop", Flags.DEFAULT_ZOOM_LERP, t) : 0;
	var multBase = t >= simZoomStart ? Flags.DEFAULT_ZOOM : 1;
	var gameMult = bop * Flags.DEFAULT_CAM_ZOOM_MULT + multBase;
	var hudMult = bop * Flags.DEFAULT_HUD_ZOOM_MULT + multBase;
	var hudTotal = (simZoom.hud + hudPulse) * hudMult;
	var hudExternal = CoolUtil.fpsLerp(camHUD.zoom - simHudApplied, 0, 0.05);
	simHudApplied = hudTotal;
	camHUD.zoom = hudTotal + hudExternal;
	simUserZoom = CoolUtil.fpsLerp(simUserZoom, editorCamZoom / defaultCamZoom, 0.15);
	camGame.zoom = (simZoom.game + gamePulse) * simUserZoom * gameMult;
	for (i in 0...noteLineScrollSpeed.length) noteLineScrollSpeed[i] = noteLineOwnSpeed[i] ? noteLineBaseSpeed[i] : simSpeed.value;
}
function _view_chartsim(t) {
	chartSimOn = !chartSimOn;
	t.icon = chartSimOn ? 1 : 0;
	if (chartSimOn) simEnable();
	else simDisable();
}
var ghostPreviewEvents:Array<Dynamic> = [];
var _lastFixedShaderScale:Float = -1;
var _fullscreen = false;
var _timelineScrollY = 0;
var __crochet:Float = 0;
var __firstFrame:Bool = true;
function update(elapsed) {
	resetStaleSingAnimations();
	updateNotePreviewPositions();
	for (i in 0...ownSplashTimers.length) {
		if (ownSplashTimers[i] > 0) {
			ownSplashTimers[i] -= elapsed;
			if (ownSplashTimers[i] <= 0 && ownSplashPool[i] != null) {
				ownSplashPool[i].visible = false;
				ownSplashPool[i].active = false;
			}
		}
	}
	if (healthBar != null && iconP1 != null && iconP2 != null) {
		updateHudSimulation();
		updateIconPositions();
		updateRatingStuff();
	}
	for (e in [healthBar, healthBarBG, iconP1, iconP2, scoreTxt, missesTxt, accuracyTxt])
		if (e != null) e.visible = showHudToggle;
	for (char in characters) char.visible = showCharactersToggle;
	ROW_SIZE_X = CoolUtil.fpsLerp(ROW_SIZE_X, targetRowSizeX, 0.2);
	ROW_SIZE_Y = CoolUtil.fpsLerp(ROW_SIZE_Y, targetRowSizeY, 0.2);
	if (FlxG.sound.music.playing || __firstFrame) {
		conductorSprY = curStepFloat * ROW_SIZE_X;
	} else {
		conductorSprY = CoolUtil.fpsLerp(conductorSprY, curStepFloat * ROW_SIZE_X, __firstFrame ? 1 : 1/3);
	}
	eventRenderer.conductorPos = conductorSprY/ROW_SIZE_X;
	ghostEventRenderer.conductorPos = conductorSprY/ROW_SIZE_X;
	updateUI();
	updateTimelineSearch();
	updateRowAnimation();
	updateInputs();
	__crochet = ((60 / Conductor.bpm) * 1000);
	if (timelineWindow.hovered) {
		if (FlxG.keys.pressed.CONTROL) {
			if (FlxG.mouse.wheel != 0.0) {
				targetRowSizeX += FlxG.mouse.wheel * 2;
				if (targetRowSizeX < 4) targetRowSizeX = 4;
				if (targetRowSizeX > 100) targetRowSizeX = 100;
			}
		} else {
			_timelineScrollY += (FlxG.keys.pressed.SHIFT ? 8.0 : 1.0) * -FlxG.mouse.wheel * ROW_SIZE_Y;
			_timelineScrollY = FlxMath.bound(_timelineScrollY, 0, Math.max(0, 30 + (ROW_SIZE_Y*rowEntries.length) - timelineHeight));
			camTimelineValueList.scroll.y = camTimeline.scroll.y = camTimelineList.scroll.y = CoolUtil.fpsLerp(camTimelineList.scroll.y, _timelineScrollY, 0.15);
		}
	} else if (!timelineWindow.hovered) {
		if (FlxG.keys.pressed.CONTROL && FlxG.mouse.wheel != 0) {
			editorCamZoom += FlxG.mouse.wheel * 0.1 * editorCamZoom;
			editorCamZoom = FlxMath.bound(editorCamZoom, EDITOR_CAM_ZOOM_MIN, EDITOR_CAM_ZOOM_MAX);
		} else if (!FlxG.sound.music.playing) {
			Conductor.songPosition -= (__crochet*0.25 * (FlxG.keys.pressed.SHIFT ? 8.0 : 1.0) * FlxG.mouse.wheel) - Conductor.songOffset;
		}
	}
	if (currentFocus == null && !FlxG.sound.music.playing) {
		var scrubDir = 0;
		if (FlxG.keys.pressed.A) scrubDir -= 1;
		if (FlxG.keys.pressed.D) scrubDir += 1;
		if (scrubDir != 0) {
			var scrubSpeedMult = FlxG.keys.pressed.CONTROL ? 8.0 : (FlxG.keys.pressed.SHIFT ? 4.0 : 1.0);
			Conductor.songPosition += scrubDir * __crochet * scrubSpeedMult * (elapsed * 2);
		}
	}
	var songLength = FlxG.sound.music.length;
	Conductor.songPosition = FlxMath.bound(Conductor.songPosition + Conductor.songOffset, 0, songLength);
	if (Conductor.songPosition >= songLength - Conductor.songOffset) {
		FlxG.sound.music.pause();
		pauseVocals();
	}
	songPosInfo.text = CoolUtil.timeToStr(Conductor.songPosition) + '/' + CoolUtil.timeToStr(songLength)
		+ '\nStep: ' + curStep
		+ '\nBeat: ' + curBeat
		+ '\nMeasure: ' + curMeasure
		+ '\nBPM: ' + Conductor.bpm;
	if (!FlxG.sound.music.playing && !chartSimOn)
		camGame.zoom = CoolUtil.fpsLerp(camGame.zoom, editorCamZoom, 0.15);
	if (!chartSimOn) camHUD.zoom = CoolUtil.fpsLerp(camHUD.zoom, 1, 0.05);
	updateChartSim(elapsed);
	updateEvents();
	eventRenderer.events = events;
	ghostEventRenderer.events = ghostPreviewEvents;
}
function updateUI() {
	camTimeline.scroll.x = conductorSprY;
	sectionSeparator.spacing.x = ((ROW_SIZE_X/4) * Conductor.beatsPerMeasure * Conductor.stepsPerBeat) - 1;
	beatSeparator.spacing.x = ((ROW_SIZE_X/2) * Conductor.stepsPerBeat) - 1;
	stepSeparator.spacing.x = ROW_SIZE_X - 1;
	stepSeparator.visible = ROW_SIZE_X >= 12;
	var lastCamScale = camGame.flashSprite.scaleX;
	var fullTarget = _fullscreen ? 1.0 : 0.0;
	fullscreenProgress = CoolUtil.fpsLerp(fullscreenProgress, fullTarget, 0.15);
	if (Math.abs(fullTarget - fullscreenProgress) < 0.02) fullscreenProgress = fullTarget;
	var windowedScale = Math.max(0.1, Math.min((uiHeight - timelineHeight - 40) / 720, uiWidth / 1280));
	var fullScale = Math.min(uiWidth / 1280, uiHeight / 720);
	var camScale = _fullscreen ? fullScale : windowedScale;
	var newScale = FlxMath.lerp(windowedScale, fullScale, fullscreenProgress);
	camGame.flashSprite.scaleX = camGame.flashSprite.scaleY = camOther.flashSprite.scaleX = camOther.flashSprite.scaleY = camHUD.flashSprite.scaleX = camHUD.flashSprite.scaleY = newScale;
	if (camGame.flashSprite.scaleX != lastCamScale) {
		if (newScale == camScale || _lastFixedShaderScale < 0 || Math.abs(newScale - _lastFixedShaderScale) >= 0.1) {
			_lastFixedShaderScale = newScale;
			ShaderResizeFix.fixSpriteShaderSize(camGame.flashSprite);
			ShaderResizeFix.fixSpriteShaderSize(camHUD.flashSprite);
			ShaderResizeFix.fixSpriteShaderSize(camOther.flashSprite);
		}
	}
	var previewCenterY = FlxMath.lerp(32 + (uiHeight - timelineHeight - 40) * 0.5, uiHeight * 0.5, fullscreenProgress);
	camGame.x = camHUD.x = camOther.x = (uiWidth - 1280) * 0.5;
	camGame.y = camHUD.y = camOther.y = previewCenterY - 360;
	camEditor.scroll.y = CoolUtil.fpsLerp(camEditor.scroll.y, _fullscreen ? -(timelineHeight + 40) : 0, 0.15);
	camEditorTop.scroll.y = CoolUtil.fpsLerp(camEditorTop.scroll.y, _fullscreen ? 100 : 0, 0.15);
	camTimelineValueList.y = camTimelineList.y = camTimeline.y = ((-camEditor.scroll.y) + uiHeight - timelineHeight) + 30;
	scrollBar.size = (uiWidth-250)/ROW_SIZE_X;
	scrollBar.start = Conductor.curStepFloat - (scrollBar.size / 2);
	if (topMenuSpr.members[snapIndex] != null) {
		var snapButton = topMenuSpr.members[snapIndex];
		var lastButtonX = snapButton.x + snapButton.bWidth + 100;
		var buttonI:Int = 0;
		for (button in quantButtons) {
			button.visible = ((button.quant == quant) ||
				(button.quant == quants[FlxMath.wrap(quants.indexOf(quant)-1, 0, quants.length-1)]) ||
				(button.quant == quants[FlxMath.wrap(quants.indexOf(quant)+1, 0, quants.length-1)]));
			button.selectable = button.visible;
			if (!button.visible) continue;
			button.x = lastButtonX -= button.bWidth;
			button.framesOffset = button.quant == quant ? 9 : 0;
			button.alpha = button.quant == quant ? 1 : (button.hovered ? 0.4 : 0);
		}
	}
}
function wantsStagePan():Bool {
	return FlxG.mouse.pressedRight || (FlxG.mouse.pressed && FlxG.keys.pressed.ALT);
}
function stagePanJustStarted():Bool {
	return FlxG.mouse.justPressedRight || (FlxG.mouse.justPressed && FlxG.keys.pressed.ALT);
}
function endStagePan() {
	isDraggingStage = false;
	stagePanLastMouse = null;
}
function initEditorCamera() {
	if (stage == null) return;
	var focusX:Null<Float> = null;
	var focusY:Null<Float> = null;
	if (stage.stageXML != null) {
		if (stage.stageXML.exists("startCamPosX"))
			focusX = Std.parseFloat(stage.stageXML.get("startCamPosX"));
		if (stage.stageXML.exists("startCamPosY"))
			focusY = Std.parseFloat(stage.stageXML.get("startCamPosY"));
	}
	if (focusX == null || focusY == null) {
		var bf = stage.characterPoses.get("boyfriend");
		if (bf != null) {
			if (focusX == null) focusX = bf.x + bf.camxoffset;
			if (focusY == null) focusY = bf.y + bf.camyoffset;
		}
	}
	if (focusX != null && focusY != null)
		camGame.focusOn(FlxPoint.get(focusX, focusY));
	editorCamZoom = defaultCamZoom;
	camGame.zoom = editorCamZoom;
}
function updateInputs() {
	if (currentFocus == null && FlxG.keys.justPressed.Z && FlxG.keys.pressed.CONTROL && FlxG.keys.pressed.SHIFT)
		_edit_redo();
	else if (currentFocus == null && FlxG.keys.justPressed.V && FlxG.keys.pressed.CONTROL && FlxG.keys.pressed.SHIFT)
		_edit_paste_to_row();
	else if (FlxG.keys.justPressed.ANY && currentFocus == null)
		UIUtil.processShortcuts(topMenu);
	eventRenderer.visible = !_fullscreen;
	ghostEventRenderer.visible = !_fullscreen;
	for (control in editorUIControls) control.visible = !_fullscreen;
	if (_fullscreen) return;
	dragSuppressClick = false;
	if (!timelineWindow.hovered && wantsStagePan()) {
		var mouse = FlxG.mouse.getScreenPosition();
		if (!isDraggingStage) {
			isDraggingStage = true;
			if (stagePanLastMouse == null)
				stagePanLastMouse = FlxPoint.get();
			stagePanLastMouse.set(mouse.x, mouse.y);
		}
		else {
			var zoom = camGame.zoom;
			if (zoom <= 0) zoom = 0.001;
			var dx = mouse.x - stagePanLastMouse.x;
			var dy = mouse.y - stagePanLastMouse.y;
			if (chartSimOn) {
				simPan.x -= dx / zoom;
				simPan.y -= dy / zoom;
			} else {
				camGame.scroll.x -= dx / zoom;
				camGame.scroll.y -= dy / zoom;
			}
			stagePanLastMouse.set(mouse.x, mouse.y);
		}
	}
	else {
		isDraggingStage = false;
	}
	scrollBar.active = !isDragging && !isDraggingStage && !isDraggingEventStep;
		var mousePos = FlxG.mouse.getWorldPosition(camTimeline);
		if (FlxG.mouse.justPressed && timelineWindow.hovered && !FlxG.keys.pressed.CONTROL && !isDraggingEventStep) {
			var hitEvent = null;
			for (e in events) {
				var x = e.step * ROW_SIZE_X;
				var y = eventRowY(e);
				if ((mousePos.x >= x) && (mousePos.x < x + 20) && (mousePos.y >= y) && (mousePos.y < y + 20)) {
					hitEvent = e;
					break;
				}
			}
			if (hitEvent != null) dragPending = {event: hitEvent, x: mousePos.x, y: mousePos.y};
		}
		if (dragPending != null) {
			if (!FlxG.mouse.pressed) {
				dragPending = null;
			} else if (Math.abs(mousePos.x - dragPending.x) > DRAG_START_DISTANCE || Math.abs(mousePos.y - dragPending.y) > DRAG_START_DISTANCE) {
				var hitEvent = dragPending.event;
				isDraggingEventStep = true;
				dragEventStartStep = quantStep(dragPending.x / ROW_SIZE_X);
				dragEventGrabRow = Math.floor(dragPending.y / ROW_SIZE_Y);
				dragEventEntries = [for (e in (selectedEvents.contains(hitEvent) ? selectedEvents : [hitEvent])) {event: e, oldStep: e.step, oldIndex: e.timelineIndex, oldRow: rowOfItem[e.timelineIndex], newIndex: e.timelineIndex}];
				dragPending = null;
			}
		}
		if (isDraggingEventStep) {
			if (FlxG.mouse.pressed) {
				var newMouseStep = quantStep(mousePos.x / ROW_SIZE_X);
				var delta = newMouseStep - dragEventStartStep;
				var rowDelta = Math.floor(mousePos.y / ROW_SIZE_Y) - dragEventGrabRow;
				for (entry in dragEventEntries) {
					entry.event.step = Math.max(0, entry.oldStep + delta);
					var targetRow = entry.oldRow == null ? -1 : entry.oldRow + rowDelta;
					var targetEntry = (targetRow >= 0 && targetRow < rowEntries.length) ? rowEntries[targetRow] : null;
					entry.newIndex = (targetEntry != null && targetEntry.item > -1) ? targetEntry.item : entry.oldIndex;
					entry.event.timelineIndex = entry.newIndex;
				}
			} else if (FlxG.mouse.justReleased) {
				finishEventDrag();
			}
		}
		if (FlxG.mouse.justPressed && timelineWindow.hovered && !isDraggingEventStep && dragPending == null) {
			dragStartPos = FlxG.mouse.getWorldPosition(camTimeline);
			isDragging = false;
		} else if (FlxG.mouse.justReleased && !isDraggingEventStep) {
			if (isDragging) {
				resetSelection();
				for (e in events) {
					if (!selectedEvents.contains(e)) {
						var x = e.step * ROW_SIZE_X;
						var y = eventRowY(e);
						if ((selectionBox.x + selectionBox.bWidth > x) && (selectionBox.x < x + 20) && 
							(selectionBox.y + selectionBox.bHeight > y) && (selectionBox.y < y + 20)) {
							selectEvent(e, false);
						}
					}
				}
			}
			dragStartPos = null;
		}
		hoverBox.x = quantStep(mousePos.x / ROW_SIZE_X) * ROW_SIZE_X;
		hoverBox.y = Math.floor(mousePos.y / ROW_SIZE_Y) * ROW_SIZE_Y;
		rowHover.y = hoverBox.y;
		rowHover.visible = timelineWindow.hovered && !isDragging && hoverBox.y >= 0 && hoverBox.y < ROW_SIZE_Y * rowEntries.length;
		if (timelineWindow.hovered) {
			var hoverRow = Math.floor(mousePos.y / ROW_SIZE_Y);
			var hoverEntry = hoverRow >= 0 ? rowEntries[hoverRow] : null;
			if (hoverEntry != null && hoverEntry.item > -1) hoveredItemIndex = hoverEntry.item;
		}
		if (rendererSupportsRows) {
			eventRenderer.rowOfItem = rowPosItem;
			eventRenderer.rowAlpha = rowAlphaItem;
			ghostEventRenderer.rowOfItem = rowPosItem;
			ghostEventRenderer.rowAlpha = ghostRowAlphaItem;
		}
		selectionBox.visible = false;
		if (dragStartPos != null && !isDraggingEventStep) {
			if (FlxG.mouse.pressed && (Math.abs(mousePos.x - dragStartPos.x) > 20 || Math.abs(mousePos.y - dragStartPos.y) > 20)) {
				isDragging = true;
			}
		}
		if (FlxG.mouse.pressed && dragStartPos != null && isDragging && !isDraggingEventStep) {
			selectionBox.visible = true;
			selectionBox.x = Math.min(mousePos.x, dragStartPos.x);
			selectionBox.y = Math.min(mousePos.y, dragStartPos.y);
			selectionBox.bWidth = Std.int(Math.abs(mousePos.x - dragStartPos.x));
			selectionBox.bHeight = Std.int(Math.abs(mousePos.y - dragStartPos.y));
		}
		eventRenderer.sizeX = ROW_SIZE_X;
		eventRenderer.sizeY = ROW_SIZE_Y;
		eventRenderer._timelineScrollY = camTimeline.scroll.y;
		ghostEventRenderer.sizeX = ROW_SIZE_X;
		ghostEventRenderer.sizeY = ROW_SIZE_Y;
		ghostEventRenderer._timelineScrollY = camTimeline.scroll.y;
		var overRowList = mousePos.x - camTimeline.scroll.x < 0;
		if (FlxG.mouse.justReleased && !isDragging && !isDraggingEventStep && !dragSuppressClick && timelineWindow.hovered && overRowList) {
			var listRow = Math.floor(mousePos.y / ROW_SIZE_Y);
			var listEntry = listRow >= 0 ? rowEntries[listRow] : null;
			if (listEntry != null && listEntry.group != null) toggleGroup(listEntry.group);
		} else if (FlxG.mouse.justReleased && !isDragging && !isDraggingEventStep && !dragSuppressClick && timelineWindow.hovered) {
			var clickedEvent = null;
			for(i in eventRenderer.getVisibleStartIndex()...eventRenderer.getVisibleEndIndex()) {
				var e = events[i];
				var x = e.step * ROW_SIZE_X;
				var y = eventRowY(e);
				if ((mousePos.x >= x) && (mousePos.x < x + 20) && (mousePos.y >= y) && (mousePos.y < y + 20)) {
					if (clickedEvent == null) {
						clickedEvent = e;
					}
					break;
				}
			}
			if (FlxG.keys.pressed.CONTROL) {
				if (clickedEvent != null) {
					selectEvent(clickedEvent, false);
				}
			} else {
				if (clickedEvent == null) {
					var step = quantStep((mousePos.x)/ROW_SIZE_X);
					var clickRow = Math.floor(mousePos.y / ROW_SIZE_Y);
					var clickEntry = (clickRow > -1 && clickRow < rowEntries.length) ? rowEntries[clickRow] : null;
					if (clickEntry != null && clickEntry.item > -1) {
						addEvent(step, timelineItems[clickEntry.item]);
					}
				} else {
					editEvent(clickedEvent, false);
				}
			}
		}
		if (FlxG.mouse.justReleased) {
			isDragging = false;
		}
}
function finishEventDrag() {
	var changes = [];
	var replacements = [];
	for (entry in dragEventEntries) {
		var old = entry.event;
		if (entry.newIndex != entry.oldIndex) {
			var destItem = timelineItems[entry.newIndex];
			var ne = callEventScriptFromItem(destItem, "createEventEditor", [destItem.name, old.step, destItem]);
			old.timelineIndex = entry.oldIndex;
			if (ne == null) {
				old.step = entry.oldStep;
				continue;
			}
			for (field in PASTE_ROW_FIELDS) {
				if (Reflect.hasField(ne, field) && Reflect.hasField(old, field)) Reflect.setField(ne, field, Reflect.field(old, field));
			}
			ne.step = old.step;
			ne.repeat = old.repeat == true;
			ne.repeatCount = old.repeatCount == null ? 1 : old.repeatCount;
			ne.repeatBeatGap = old.repeatBeatGap == null ? 1.0 : old.repeatBeatGap;
			replacements.push({oldEvent: old, newEvent: ne, oldStep: entry.oldStep, newStep: ne.step});
		} else if (old.step != entry.oldStep) {
			changes.push({event: old, oldStep: entry.oldStep, newStep: old.step});
		}
	}
	for (r in replacements) {
		var wasSelected = selectedEvents.contains(r.oldEvent);
		selectedEvents.remove(r.oldEvent);
		r.oldEvent.selected = false;
		r.oldEvent.step = r.oldStep;
		events.remove(r.oldEvent);
		SortedArrayUtil.addSorted(events, r.newEvent, function(n){return n.step;});
		if (wasSelected) selectEvent(r.newEvent, false);
	}
	if (replacements.length > 0) {
		pushUndo({type: "moveEvents", changes: changes, replacements: replacements});
		hasUnsavedChanges = true;
	} else if (changes.length > 0) {
		pushUndo({type: "editSteps", changes: changes});
		hasUnsavedChanges = true;
	}
	sortAllEvents();
	refreshEventTimings();
	isDraggingEventStep = false;
	dragEventEntries = [];
	dragSuppressClick = true;
}
function quantStep(step:Float):Float {
	var stepMulti:Float = 1/(quant/16);
	return Math.floor(step/stepMulti) * stepMulti;
}
function quantStepRounded(step:Float, ?roundRatio:Float = 0.5):Float {
	var stepMulti:Float = 1/(quant/16);
	return ratioRound(step/stepMulti, roundRatio) * stepMulti;
}
function addEvent(step, item) {
	updateEvents(step);
	var e = callEventScriptFromItem(item, "createEventEditor", [item.name, step, item]);
	if (e != null) {
		if (e.repeat == null) e.repeat = false;
		if (e.repeatCount == null) e.repeatCount = 1;
		if (e.repeatBeatGap == null) e.repeatBeatGap = 1.0;
		SortedArrayUtil.addSorted(events, e, function(n){return n.step;});
		refreshEventTimings();
		editEvent(e, true);
	}
	resetSelection();
}
var PASTE_ROW_FIELDS = ["startValue", "value", "DI_startValue", "DI_value", "time", "ease"];
var MULTI_EDIT_FIELDS = ["ease", "time"];
var MULTI_EDIT_SAME_ROW_FIELDS = ["startValue", "value", "DI_startValue", "DI_value"];
function editEvent(e, justPlaced:Bool) {
	CURRENT_EVENT = e;
	var oldSnapshot = justPlaced ? null : Reflect.copy(e);
	EVENT_EDIT_EVENT_SCRIPT = eventScripts.get(e.type);
	EVENT_EDIT_CALLBACK = function() {
		var multiEdits = null;
		if (!justPlaced && selectedEvents.length > 1 && selectedEvents.contains(e)) {
			var changedFields = [for (field in MULTI_EDIT_FIELDS) if (Reflect.field(e, field) != Reflect.field(oldSnapshot, field)) field];
			var changedRowFields = [for (field in MULTI_EDIT_SAME_ROW_FIELDS) if (Reflect.field(e, field) != Reflect.field(oldSnapshot, field)) field];
			if (changedFields.length > 0 || changedRowFields.length > 0) {
				multiEdits = [{event: e, oldSnapshot: oldSnapshot, newSnapshot: Reflect.copy(e)}];
				for (other in selectedEvents) {
					if (other == e) continue;
					var before = Reflect.copy(other);
					var touched = false;
					var fieldsForOther = changedFields.copy();
					if (other.type == e.type && other.name == e.name && other.property == e.property) {
						for (field in changedRowFields) fieldsForOther.push(field);
					}
					for (field in fieldsForOther) {
						var currentValue = Reflect.field(other, field);
						if (currentValue != null && currentValue != Reflect.field(e, field)) {
							Reflect.setField(other, field, Reflect.field(e, field));
							touched = true;
						}
					}
					if (touched) multiEdits.push({event: other, oldSnapshot: before, newSnapshot: Reflect.copy(other)});
				}
				if (multiEdits.length == 1) multiEdits = null;
			}
		}
		refreshEventTimings();
		hasUnsavedChanges = true;
		if (justPlaced) {
			pushUndo({type: "create", event: e});
		} else if (multiEdits != null) {
			pushUndo({type: "editMultiple", edits: multiEdits});
		} else {
			pushUndo({type: "edit", event: e, oldSnapshot: oldSnapshot, newSnapshot: Reflect.copy(e)});
		}
	}
	EVENT_EDIT_CANCEL_CALLBACK = function() {
		if (justPlaced) {
			events.remove(e);
			e = null;
		}
		refreshEventTimings();
	}
	EVENT_DELETE_CALLBACK = function() {
		if (selectedEvents.contains(e)) selectedEvents.remove(e);
		events.remove(e);
		pushUndo({type: "delete", event: e});
		e = null;
		refreshEventTimings();
		hasUnsavedChanges = true;
	}
	var win = new UISubstateWindow(true, 'ModchartEventEditSubstate');
	FlxG.sound.music.pause();
	pauseVocals();
	openSubState(win);
}
function loadSong() {
	Conductor.setupSong(PlayState.SONG);
	var meta = PlayState.SONG.meta;
	var instSuffix = meta.instSuffix != null ? meta.instSuffix : "";
	CoolUtil.setMusic(FlxG.sound, FlxG.sound.load(Paths.inst(meta.name, PlayState.difficulty, instSuffix)));

	// main vocals (Voices.ogg), same as the Chart Editor
	vocals = loadVocalTrack(meta.vocalsSuffix);
	if (vocals == null) {
		vocals = new FlxSound();
		vocals.group = FlxG.sound.defaultMusicGroup;
	}
	vocals.muted = meta.needsVoices == false;

	// split vocals (Voices-[name].ogg), set by each strumline's vocalsSuffix
	strumVocals = [];
	for (strumLine in PlayState.SONG.strumLines) {
		if (strumLine == null || strumLine.vocalsSuffix == null || strumLine.vocalsSuffix == "") continue;
		var track = loadVocalTrack(strumLine.vocalsSuffix);
		if (track != null) strumVocals.push(track);
	}
	scrollBar.length = Conductor.getStepForTime(FlxG.sound.music.length);
}
function loadVocalTrack(suffix:String) {
	var path = Paths.voices(PlayState.SONG.meta.name, PlayState.difficulty, suffix != null ? suffix : "");
	if (!Assets.exists(path)) return null;
	var track = FlxG.sound.load(path);
	track.group = FlxG.sound.defaultMusicGroup;
	return track;
}
function getAllVocals() {
	var list = [];
	if (vocals.loaded) list.push(vocals);
	for (track in strumVocals) list.push(track);
	return list;
}
function pauseVocals() {
	for (track in getAllVocals()) track.pause();
}
function loadDefaults() {
	for (name => script in itemScripts) {
		script.call("setupDefaultsEditor", []);
	}
}
function loadEvents(reload) {
	if (!reload) {
		var xmlPath = Paths.getPath("songs/"+PlayState.SONG.meta.name+"/modchart.xml");
		if (Assets.exists(Paths.getPath("songs/"+PlayState.SONG.meta.name+"/modchart-" + PlayState.difficulty + ".xml"))) {
			xmlPath = Paths.getPath("songs/"+PlayState.SONG.meta.name+"/modchart-" + PlayState.difficulty + ".xml");
		}
		if (!Assets.exists(xmlPath)) return;
		xml = Xml.parse(Assets.getText(xmlPath)).firstElement();
		loadDefaults();
	} else {
		timelineGroups = [];
		timelineItems = [];
		timelineList = [];
		timelineIndexMap.clear();
		for (name => script in itemScripts) {
			script.call("reloadItems", []);
		}
		loadDefaults();
	}
	for (list in xml.elementsNamed("Init")) {
		for (name => script in itemScripts) {
			script.call("setupItemsFromXMLEditor", [list]);
		}
	}
	for (item in timelineItems) {
		item.currentValue = item.defaultValue;
	}
	if (!reload) {
		for (list in xml.elementsNamed("Events")) {
			for (event in list.elementsNamed("Event")) {
				var eventType = event.get("type");
				if (eventScripts.exists(eventType)) {
					var e = eventScripts.get(eventType).call("eventFromXMLEditor", [event]);
					e.repeat = event.get("repeat") == "true";
					e.repeatCount = event.get("repeatCount") != null ? Std.parseInt(event.get("repeatCount")) : 1;
					e.repeatBeatGap = event.get("repeatBeatGap") != null ? Std.parseFloat(event.get("repeatBeatGap")) : 1.0;
					var n = callEventScriptFromEvent(e, "getItemName", [e]);
					if (timelineIndexMap.exists(n)) {
						events.push(e);
					} else {
						trace("skipping event for \"" + n + "\"");
					}
				}
			}
		}
	}
	for (name => script in itemScripts) {
		script.call("postXMLLoad", [xml]);
	}
	resetValuesToDefault();
	refreshEventTimings();
	if (reload) {
		createTimelineUI();
	}
}
function resetValuesToDefault() {
	for (item in timelineItems) {
		item.currentValue = item.defaultValue;
	}
}
function refreshEventTimings() {
	clearSettledCache();
	iTimeItemCount = -1;
	buildPreviewEvents();
	eventIndexList = [];
	for (item in timelineItems) {
		item.currentValue = item.defaultValue;
		item.lastValue = Math.NEGATIVE_INFINITY;
		eventIndexList.push(-1);
	}
	lastStep = Math.NEGATIVE_INFINITY;
	for (i in 0...previewEvents.length) {
		var e = previewEvents[i];
		e.lastIndex = -1;
		e.nextIndex = -1;
		var n = e._itemName;
		if (n == null || e._itemNameSrc != e.name || e._itemPropSrc != e.property) {
			n = callEventScriptFromEvent(e, "getItemName", [e]);
			e._itemName = n;
			e._itemNameSrc = e.name;
			e._itemPropSrc = e.property;
		}
		var itemIndex = timelineIndexMap.get(n);
		e.lastValue = timelineItems[itemIndex].currentValue;
		e.arrowFrom = null;
		e.timelineIndex = itemIndex;
		if (e.time != null) e.easeIndex = shaderEaseList.indexOf(e.ease);
		if (e.startValue != null) e.arrowFrom = e.DI_startValue == true ? -e.startValue : e.startValue;
		if (e.selected == null) e.selected = false;
		if (eventIndexList[itemIndex] == -1) {
			eventIndexList[itemIndex] = i;
		} else {
			var lastIndex = eventIndexList[itemIndex];
			previewEvents[lastIndex].nextIndex = i;
			e.lastIndex = lastIndex;
			e.lastValue = previewEvents[lastIndex].value;
			if (previewEvents[lastIndex].DI_value != null && previewEvents[lastIndex].DI_value)
				e.lastValue = -e.lastValue;
			eventIndexList[itemIndex] = i;
		}
	}
	var currentStep = curStepFloat;
	if (!FlxG.sound.music.playing) {
		currentStep = conductorSprY / ROW_SIZE_X;
	}
	for (itemIndex => index in eventIndexList) {
		var i = index;
		if (previewEvents[i] == null) continue;
		if (previewEvents[i].nextIndex != -1) {
			while(true) {
				var nextIndex = previewEvents[i].nextIndex;
				if (currentStep >= previewEvents[nextIndex].step) {
					i = nextIndex;
					if (previewEvents[i].nextIndex == -1) {
						break;
					}
				} else {
					break;
				}
			}
		}
		if (previewEvents[i].lastIndex != -1) {
			while(true) {
				var lastIndex = previewEvents[i].lastIndex;
				if (currentStep < previewEvents[lastIndex].step + (previewEvents[lastIndex].time != null ? previewEvents[lastIndex].time : 0.0)) {
					i = lastIndex;
					if (previewEvents[i].lastIndex == -1) {
						break;
					}
				} else {
					break;
				}
			}
		}
		if (i != index) {
			eventIndexList[itemIndex] = i;
		}
	}
	activeEventItems = [for (itemIndex => index in eventIndexList) if (previewEvents[index] != null) itemIndex];
}
function setShaderValue(obj, property:String, value:Float) {
	if (obj == null || property == null || property == "") return;
	try {
		if (Reflect.hasField(obj, "hset")) {
			Reflect.callMethod(obj, Reflect.field(obj, "hset"), [property, value]);
		} else {
			Reflect.setProperty(obj, property, value);
		}
	} catch(e:Dynamic) {
	}
}
function getShaderFloat(obj, property:String, fallback:Float = 0):Float {
	if (obj == null || property == null || property == "") return fallback;
	try {
		var value = Reflect.getProperty(obj, property);
		if (value == null) value = Reflect.field(obj, property);
		if (value == null) return fallback;
		var parsed = Std.parseFloat(Std.string(value));
		if (Math.isNaN(parsed)) return fallback;
		return parsed;
	} catch(e:Dynamic) {
		return fallback;
	}
}
function isITimeItem(item):Bool {
	if (item == null) return false;
	if (item._isITime != null) return item._isITime;
	var result = false;
	if (item.property == "iTime")
		result = true;
	else if (item.name != null) {
		var parts = Std.string(item.name).split(".");
		if (parts.length > 0 && parts[parts.length - 1] == "iTime")
			result = true;
	}
	item._isITime = result;
	return result;
}
function updateShaderITime() {
	if (iTimeItemCount != timelineItems.length) {
		iTimeItemCount = timelineItems.length;
		iTimeItemIndexes = [for (i => item in timelineItems) if (isITimeItem(item)) i];
	}
	var now = Timer.stamp();
	var refreshText = now - lastITimeTextUpdate >= 0.1;
	if (refreshText) lastITimeTextUpdate = now;
	for (i in iTimeItemIndexes) {
		var item = timelineItems[i];
		if (item == null || item.object == null) continue;
		var value:Float = Conductor.songPosition * 0.001;
		try {
			item.object.hset("iTime", value);
		} catch(e:Dynamic) {
			try {
				Reflect.callMethod(item.object, Reflect.field(item.object, "hset"), ["iTime", value]);
			} catch(e2:Dynamic) {
			}
		}
		item.currentValue = value;
		item.lastValue = value;
		if (refreshText && timelineUIList[i] != null && timelineUIList[i].valueText != null) {
			timelineUIList[i].valueText.text = Std.string(FlxMath.roundDecimal(value, 2));
		}
	}
}
var lastStep = Math.NEGATIVE_INFINITY;
var activeEventItems = [];
var iTimeItemIndexes = [];
var iTimeItemCount = -1;
var lastITimeTextUpdate = 0.0;
var settledEvents = [];
var settledValues = [];
var settledDownscroll = [];
function clearSettledCache() {
	settledEvents = [];
	settledValues = [];
	settledDownscroll = [];
}
var previewEvents:Array<Dynamic> = [];
// Builds a preview-only expansion of `events`: repeat-enabled events get cloned
// `repeatCount` extra times, each shifted forward by repeatBeatGap*stepsPerBeat.
// This is ONLY used for live scrub/preview interpolation (refreshEventTimings/updateEvents)
// so it never touches the authoritative `events` list used for the timeline UI, XML saving,
// selection, dragging, or undo.
var lastRepeatCopies:Array<Dynamic> = [];
function sortCopiesByStep(copies) {
	var buckets = ["" => copies];
	var steps = [];
	for (c in copies) {
		var key = Std.string(c.event.step);
		var list = buckets.get(key);
		if (list == null) {
			list = [];
			buckets.set(key, list);
			steps.push(c.event.step);
		}
		list.push(c);
	}
	try {
		steps.sort(Reflect.compare);
	} catch (err:Dynamic) {
		steps.sort(function(a, b) {
			if (a < b) return -1;
			if (a > b) return 1;
			return 0;
		});
	}
	var ordered = [];
	for (st in steps) {
		for (c in buckets.get(Std.string(st))) ordered.push(c);
	}
	return ordered;
}
function expandRepeatEvents(makeCopy) {
	var copies = [];
	for (i => e in events) {
		if (e.repeat == true) {
			var repeatCount = e.repeatCount != null ? e.repeatCount : 1;
			var repeatBeatGap = e.repeatBeatGap != null ? e.repeatBeatGap : 1.0;
			var stepGap = repeatBeatGap * Conductor.stepsPerBeat;
			for (j in 1...(repeatCount + 1)) {
				var re = makeCopy(e);
				re.step = e.step + (j * stepGap);
				copies.push({event: re, owner: i});
			}
		}
	}
	var expanded = [];
	if (copies.length == 0) {
		lastRepeatCopies = [];
		expanded = events.copy();
	} else {
		copies = sortCopiesByStep(copies);
		lastRepeatCopies = [for (c in copies) c.event];
		var m = 0;
		for (i => e in events) {
			while (m < copies.length && (copies[m].event.step < e.step || (copies[m].event.step == e.step && copies[m].owner < i))) {
				expanded.push(copies[m].event);
				m++;
			}
			expanded.push(e);
		}
		while (m < copies.length) {
			expanded.push(copies[m].event);
			m++;
		}
	}
	var sorted = true;
	for (i in 1...expanded.length) {
		if (expanded[i - 1].step > expanded[i].step) {
			sorted = false;
			break;
		}
	}
	if (!sorted) {
		expanded.sort(function(a, b) {
			if (a.step < b.step) return -1;
			else if (a.step > b.step) return 1;
			else return 0;
		});
	}
	return expanded;
}
function buildPreviewEvents() {
	previewEvents = expandRepeatEvents(function(e) {
		var re = Reflect.copy(e);
		re.isRepeatPreview = true;
		return re;
	});
	ghostPreviewEvents = lastRepeatCopies;
}
function makeBakedCopy(e) {
	var re = eventScripts.get(e.type).call("copyEventEditor", [e]);
	if (re == null) re = Reflect.copy(e);
	return re;
}
function updateEvents(?forceStep:Float = null) {
	var currentStep = curStepFloat;
	if (!FlxG.sound.music.playing) {
		currentStep = conductorSprY / ROW_SIZE_X;
	}
	if (forceStep != null) currentStep = forceStep;
	for (itemIndex in activeEventItems) {
		var index = eventIndexList[itemIndex];
		var i = index;
		if (previewEvents[i] == null) continue;
		if (lastStep != currentStep) {
			if (currentStep > lastStep) {
				if (previewEvents[i].nextIndex != -1) {
					while(true) {
						var nextIndex = previewEvents[i].nextIndex;
						if (currentStep >= previewEvents[nextIndex].step) {
							i = nextIndex;
							if (previewEvents[i].nextIndex == -1) {
								break;
							}
						} else {
							break;
						}
					}
				}
			} else {
				if (previewEvents[i].lastIndex != -1) {
					while(true) {
						var lastIndex = previewEvents[i].lastIndex;
						if (currentStep < previewEvents[lastIndex].step + (previewEvents[lastIndex].time != null ? previewEvents[lastIndex].time : 0.0)) {
							i = lastIndex;
							if (previewEvents[i].lastIndex == -1) {
								break;
							}
						} else {
							break;
						}
					}
				}
			}
		}
		if (i != index) {
			eventIndexList[itemIndex] = i;
		}
		var e = previewEvents[i];
		if (currentStep >= e.step) {
			var item = timelineItems[itemIndex];
			var isSettled = e.time != null && currentStep >= e.step + e.time;
			var alreadySettled = isSettled && settledEvents[itemIndex] == e && settledValues[itemIndex] == item.currentValue && settledDownscroll[itemIndex] == downscroll;
			if (!alreadySettled) {
				callEventScriptFromItem(item, "updateEventEditor", [currentStep, e, item]);
				if (isSettled) {
					settledEvents[itemIndex] = e;
					settledValues[itemIndex] = item.currentValue;
					settledDownscroll[itemIndex] = downscroll;
				} else {
					settledEvents[itemIndex] = null;
				}
			}
		} else {
			timelineItems[itemIndex].currentValue = e.lastValue;
		}
	}
	for (i => item in timelineItems) {
		if (item.currentValue != item.lastValue) {
			item.lastValue = item.currentValue;
			callItemScriptFromItem(item, "updateItem", [item, i]);
		}
	}
	updateShaderITime();
	lastStep = currentStep;
}
function buildXMLFromEvents(?newInitEvents = null, ?packaged = false, ?bakeRepeats = false, ?convertEvent = null) {
	if (packaged == null) packaged = false;
	if (bakeRepeats == null) bakeRepeats = false;
	var newXml = Xml.createElement("Modchart");
	var initEvents = newInitEvents == null ? Xml.createElement("Init") : newInitEvents;
	var xmlEvents = Xml.createElement("Events");
	if (xml != null && newInitEvents == null) {
		for (list in xml.elementsNamed("Init")) {
			for (name => script in itemScripts) {
				script.call("copyXMLItems", [list, initEvents, packaged]);
			}
		}
	}
	var exportEvents = bakeRepeats ? expandRepeatEvents(makeBakedCopy) : events;
	if (convertEvent != null) exportEvents = [for (e in exportEvents) convertEvent(makeBakedCopy(e))];
	for (i in 0...exportEvents.length) {
		var e = exportEvents[i];
		var node = Xml.createElement("Event");
		node.set("type", e.type);
		node.set("step", e.step);
		if (!bakeRepeats) {
			node.set("repeat", (e.repeat == true) ? "true" : "false");
			node.set("repeatCount", Std.string(e.repeatCount != null ? e.repeatCount : 1));
			node.set("repeatBeatGap", Std.string(e.repeatBeatGap != null ? e.repeatBeatGap : 1.0));
		}
		callEventScriptFromEvent(e, "eventToXMLEditor", [node, e]);
		xmlEvents.addChild(node);
	}
	newXml.addChild(initEvents);
    newXml.addChild(xmlEvents);
	refreshEventTimings();
	return newXml;
}
function _save() {
	xml = buildXMLFromEvents();
	var path = Paths.getAssetsRoot() + '/songs/'+PlayState.SONG.meta.name+'/modchart.xml';
	if (Assets.exists(Paths.getPath("songs/"+PlayState.SONG.meta.name+"/modchart-" + PlayState.difficulty + ".xml"))) {
		path = Paths.getAssetsRoot() + '/songs/'+PlayState.SONG.meta.name+"/modchart-" + PlayState.difficulty + ".xml";
	}
	CoolUtil.safeSaveFile(path, Printer.print(xml, true));
	hasUnsavedChanges = false;
}
function _save_with_repeats() {
	xml = buildXMLFromEvents(null, false, true);
	var path = Paths.getAssetsRoot() + '/songs/'+PlayState.SONG.meta.name+'/modchart.xml';
	if (Assets.exists(Paths.getPath("songs/"+PlayState.SONG.meta.name+"/modchart-" + PlayState.difficulty + ".xml"))) {
		path = Paths.getAssetsRoot() + '/songs/'+PlayState.SONG.meta.name+"/modchart-" + PlayState.difficulty + ".xml";
	}
	CoolUtil.safeSaveFile(path, Printer.print(xml, true));
}
function _export_for_bpm() {
	BPM_EXPORT_SOURCE_BPM = Conductor.bpm;
	BPM_EXPORT_CALLBACK = exportForBpm;
	var win = new UISubstateWindow(true, 'ModchartBPMExportSubstate');
	FlxG.sound.music.pause();
	pauseVocals();
	openSubState(win);
}
function exportForBpm(targetBpm:Float) {
	if (targetBpm == null || targetBpm <= 0) return "Enter a BPM above 0.";
	var targetStepMs = 60000 / targetBpm / Conductor.stepsPerBeat;
	var converted = buildXMLFromEvents(null, false, true, function(e) {
		var newStep = Conductor.getTimeForStep(e.step) / targetStepMs;
		if (e.time != null && e.time > 0) {
			var newEnd = Conductor.getTimeForStep(e.step + e.time) / targetStepMs;
			e.time = FlxMath.roundDecimal(newEnd - newStep, 4);
		}
		e.step = FlxMath.roundDecimal(newStep, 4);
		return e;
	});
	var fileName = "modchart-" + StringTools.replace(Std.string(targetBpm), ".", "_") + "bpm.xml";
	var path = Paths.getAssetsRoot() + '/songs/' + PlayState.SONG.meta.name + '/' + fileName;
	CoolUtil.safeSaveFile(path, Printer.print(converted, true));
	var count = 0;
	for (list in converted.elementsNamed("Events")) {
		for (node in list.elementsNamed("Event")) count++;
	}
	return "Saved " + fileName + " (" + count + " events, " + Conductor.bpm + " -> " + targetBpm + " BPM)";
}
function _save_opt() {
	xml = buildXMLFromEvents();
	var path = Paths.getAssetsRoot() + '/songs/'+PlayState.SONG.meta.name+'/modchart.xml';
	if (Assets.exists(Paths.getPath("songs/"+PlayState.SONG.meta.name+"/modchart-" + PlayState.difficulty + ".xml"))) {
		path = Paths.getAssetsRoot() + '/songs/'+PlayState.SONG.meta.name+"/modchart-" + PlayState.difficulty + ".xml";
	}
	CoolUtil.safeSaveFile(path, Printer.print(xml, false));
	hasUnsavedChanges = false;
}
function _export_package() {
	var packagedXML = buildXMLFromEvents(null, true);
	CoolUtil.safeSaveFile("testpackage.xml", Printer.print(packagedXML, true));
}
function _confirmExit(onConfirm) {
	if (!hasUnsavedChanges) {
		onConfirm();
		return;
	}
	var substate;
	substate = new UIWarningSubstate("Unsaved Changes!", "Your changes will be lost if you don't save them. (Can't be recovered)\n\nWould you like to cancel?", [
		{
			label: "Cancel",
			onClick: function(t) {
				substate.close();
			}
		},
		{
			label: "Exit To Menu",
			onClick: function(t) {
				onConfirm();
			}
		},
		{
			label: "Save & Exit To Menu",
			onClick: function(t) {
				_save();
				onConfirm();
			}
		}
	]);
	openSubState(substate);
}
function _goto_charter() {
	_confirmExit(function() {
		FlxG.switchState(new Charter(PlayState.SONG.meta.name, PlayState.difficulty, PlayState.SONG.meta.variant));
	});
}
function _exit() {
	_confirmExit(function() {
		var state = new EditorTreeMenu();
		state.scriptName = "ModchartEditorSongSelectState";
		FlxG.switchState(state);
	});
}
function _modchart_edititems() {
	CURRENT_XML = xml;
	ITEM_EDIT_LOADED_SCRIPTS = itemScripts;
	ITEM_EDIT_SAVE_CALLBACK = function() {
		var oldInit = "<Init/>";
		if (xml != null) {
			for (list in xml.elementsNamed("Init")) oldInit = list.toString();
		}
		var newInit = ITEM_EDIT_SAVED_INIT_EVENTS.toString();
		xml = buildXMLFromEvents(ITEM_EDIT_SAVED_INIT_EVENTS);
		xml = buildXMLFromEvents(); 
		loadEvents(true);
		hasUnsavedChanges = true;
		if (oldInit != newInit) pushUndo({type: "editItems", oldInit: oldInit, newInit: newInit});
	}
	var win = new UISubstateWindow(true, 'ModchartEditDataSubstate');
	FlxG.sound.music.pause();
	pauseVocals();
	openSubState(win);
}
function _view_fullscreen() {
	_fullscreen = !_fullscreen;
	for (name => script in itemScripts) {
		script.call("onFullscreen", [_fullscreen]);
	}
}
function _view_downscroll() {
	downscroll = !downscroll;
	camHUD.downscroll = downscroll;
	refreshEventTimings();
	for (name => script in itemScripts) {
		script.call("onFlipScroll", [downscroll]);
	}
}
function _view_shownotes(t) {
	showNotesToggle = !showNotesToggle;
	t.icon = showNotesToggle ? 1 : 0;
}
function _view_shownotesplashes(t) {
	showSplashesToggle = !showSplashesToggle;
	t.icon = showSplashesToggle ? 1 : 0;
}
function _view_showcharacters(t) {
	showCharactersToggle = !showCharactersToggle;
	t.icon = showCharactersToggle ? 1 : 0;
}
function _view_showhud(t) {
	showHudToggle = !showHudToggle;
	t.icon = showHudToggle ? 1 : 0;
}
function _view_scrollspeed_change(change) {
	var v = scrollSpeedValue + change;
	if (v < 0.1) v = 0.1;
	if (v > 10) v = 10;
	scrollSpeedValue = v;
}
function _view_scrollspeed_raise(_) _view_scrollspeed_change(0.1);
function _view_scrollspeed_reset(_) scrollSpeedValue = 1.0;
function _view_scrollspeed_lower(_) _view_scrollspeed_change(-0.1);
function _song_start(_) {
	if (FlxG.sound.music.playing) return;
	Conductor.songPosition = 0;
}
function _song_end(_) {
	if (FlxG.sound.music.playing) return;
	Conductor.songPosition = FlxG.sound.music.length;
}
function _song_muteinst(t) {
	FlxG.sound.music.volume = FlxG.sound.music.volume > 0 ? 0 : 1;
	t.icon = 1 - Std.int(Math.ceil(FlxG.sound.music.volume));
}
function _song_mutevoices(t) {
	var volume = t.icon == 1 ? 1 : 0;
	vocals.volume = volume;
	for (track in strumVocals) track.volume = volume;
	t.icon = 1 - volume;
}
function _playback_speed_change(change) {
	var v = FlxG.sound.music.pitch + change;
	if (v < 0.25) v = 0.25;
	if (v > 2.0) v = 2.0;
	FlxG.sound.music.pitch = vocals.pitch = v;
	for (track in strumVocals) track.pitch = v;
}
function _playback_speed_raise(_) _playback_speed_change(0.25);
function _playback_speed_reset(_) {
	FlxG.sound.music.pitch = vocals.pitch = 1;
	for (track in strumVocals) track.pitch = 1;
}
function _playback_speed_lower(_) _playback_speed_change(-0.25);
function _playback_play() {
	if (Conductor.songPosition >= FlxG.sound.music.length - Conductor.songOffset) return;
	var sounds = [FlxG.sound.music];
	if (FlxG.sound.music.playing) {
		for (track in getAllVocals()) sounds.push(track);
		FlxSound.pauseSounds(sounds);
	} else {
		// prepare everything first so all tracks start in sync
		var time = Conductor.songPosition + Conductor.songOffset;
		sounds = [FlxG.sound.music.prepare(time)];
		for (track in getAllVocals()) sounds.push(track.prepare(time));
		FlxSound.playSounds(sounds);
	}
}
function _playback_back(_) {
	if (FlxG.sound.music.playing) return;
	Conductor.songPosition -= (Conductor.beatsPerMeasure * __crochet);
}
function _playback_forward(_) {
	if (FlxG.sound.music.playing) return;
	Conductor.songPosition += (Conductor.beatsPerMeasure * __crochet);
}
function selectEvent(e, reset:Bool) {
	if (reset) {
		resetSelection();
	}
	SortedArrayUtil.addSorted(selectedEvents, e, function(n){return n.step;});
	e.selected = true;
}
function resetSelection() {
	for (event in selectedEvents) {
		event.selected = false;
	}
	selectedEvents = [];
}
function pushUndo(entry) {
	undoStack.push(entry);
	redoStack = [];
}
function _applyUndoEntry(entry, isUndo:Bool) {
	switch (entry.type) {
		case "create":
			if (isUndo) events.remove(entry.event);
			else SortedArrayUtil.addSorted(events, entry.event, function(n){return n.step;});
		case "createMultiple":
			if (isUndo) { for (e in entry.events) events.remove(e); }
			else { for (e in entry.events) SortedArrayUtil.addSorted(events, e, function(n){return n.step;}); }
		case "delete":
			if (isUndo) SortedArrayUtil.addSorted(events, entry.event, function(n){return n.step;});
			else events.remove(entry.event);
		case "deleteMultiple":
			if (isUndo) { for (e in entry.events) SortedArrayUtil.addSorted(events, e, function(n){return n.step;}); }
			else { for (e in entry.events) events.remove(e); }
		case "edit":
			var snap = isUndo ? entry.oldSnapshot : entry.newSnapshot;
			for (key in Reflect.fields(snap)) {
				Reflect.setField(entry.event, key, Reflect.field(snap, key));
			}
		case "editMultiple":
			for (edit in entry.edits) {
				var editSnap = isUndo ? edit.oldSnapshot : edit.newSnapshot;
				for (key in Reflect.fields(editSnap)) {
					Reflect.setField(edit.event, key, Reflect.field(editSnap, key));
				}
			}
		case "editItems":
			var initNode = Xml.parse(isUndo ? entry.oldInit : entry.newInit).firstElement();
			xml = buildXMLFromEvents(initNode);
			xml = buildXMLFromEvents();
			loadEvents(true);
		case "editSteps":
			for (change in entry.changes) {
				change.event.step = isUndo ? change.oldStep : change.newStep;
			}
		case "moveEvents":
			for (change in entry.changes) {
				change.event.step = isUndo ? change.oldStep : change.newStep;
			}
			for (r in entry.replacements) {
				events.remove(isUndo ? r.newEvent : r.oldEvent);
				var restored = isUndo ? r.oldEvent : r.newEvent;
				restored.step = isUndo ? r.oldStep : r.newStep;
				SortedArrayUtil.addSorted(events, restored, function(n){return n.step;});
			}
	}
	resetSelection();
	sortAllEvents();
	refreshEventTimings();
	hasUnsavedChanges = true;
}
function _edit_undo() {
	if (undoStack.length == 0) return;
	var entry = undoStack.pop();
	_applyUndoEntry(entry, true);
	redoStack.push(entry);
}
function _edit_redo() {
	if (redoStack.length == 0) return;
	var entry = redoStack.pop();
	_applyUndoEntry(entry, false);
	undoStack.push(entry);
}
function _edit_copy() {
	clipboard = [];
	for (event in selectedEvents) {
		clipboard.push(callEventScriptFromEvent(event, "copyEventEditor", [event]));
	}
	clipboard.sort(function(a, b) {
		if(a.step < b.step) return -1;
		else if(a.step > b.step) return 1;
		else return 0;
	});
}
function _edit_paste() {
	resetSelection();
	if (clipboard.length > 0) {
		var diff = curStep - clipboard[0].step; 
		var pastedEvents = [];
		for (event in clipboard) {
			var e = callEventScriptFromEvent(event, "copyEventEditor", [event]);
			e.step += diff;
			SortedArrayUtil.addSorted(events, e, function(n){return n.step;});
			selectEvent(e, false);
			pastedEvents.push(e);
		}
		refreshEventTimings();
		if (pastedEvents.length > 0) {
			pushUndo({type: "createMultiple", events: pastedEvents});
			hasUnsavedChanges = true;
		}
	}
}
function _edit_paste_to_row() {
	if (clipboard.length == 0 || hoveredItemIndex < 0 || hoveredItemIndex >= timelineItems.length) return;
	var sourceIndexes = [];
	var minSource = timelineItems.length;
	for (c in clipboard) {
		var srcIdx = timelineIndexMap.get(callEventScriptFromEvent(c, "getItemName", [c]));
		sourceIndexes.push(srcIdx);
		if (srcIdx != null && srcIdx >= 0 && srcIdx < minSource) minSource = srcIdx;
	}
	if (minSource >= timelineItems.length) return;
	resetSelection();
	var diff = curStep - clipboard[0].step;
	var pastedEvents = [];
	for (k => c in clipboard) {
		var srcIdx = sourceIndexes[k];
		if (srcIdx == null || srcIdx < 0) continue;
		var destIdx = hoveredItemIndex + (srcIdx - minSource);
		if (destIdx >= timelineItems.length) continue;
		var destItem = timelineItems[destIdx];
		var e = callEventScriptFromItem(destItem, "createEventEditor", [destItem.name, c.step + diff, destItem]);
		if (e == null) continue;
		for (field in PASTE_ROW_FIELDS) {
			if (Reflect.hasField(e, field) && Reflect.hasField(c, field)) Reflect.setField(e, field, Reflect.field(c, field));
		}
		e.step = c.step + diff;
		e.repeat = c.repeat == true;
		e.repeatCount = c.repeatCount == null ? 1 : c.repeatCount;
		e.repeatBeatGap = c.repeatBeatGap == null ? 1.0 : c.repeatBeatGap;
		SortedArrayUtil.addSorted(events, e, function(n){return n.step;});
		selectEvent(e, false);
		pastedEvents.push(e);
	}
	refreshEventTimings();
	if (pastedEvents.length > 0) {
		pushUndo({type: "createMultiple", events: pastedEvents});
		hasUnsavedChanges = true;
	}
}
function _edit_cut() {
	_edit_copy();
	_edit_delete();
}
function _edit_delete() {
	if (selectedEvents.length > 0) {
		var deleted = selectedEvents.copy();
		for (e in selectedEvents) {
			events.remove(e);
		}
		pushUndo({type: "deleteMultiple", events: deleted});
		hasUnsavedChanges = true;
	}
	selectedEvents = [];
	refreshEventTimings();
}
function _edit_shiftleft() {
	var changes = [];
	for (event in selectedEvents) {
		var oldStep = event.step;
		event.step -= 1;
		if (event.step < 0) event.step = 0;
		changes.push({event: event, oldStep: oldStep, newStep: event.step});
	}
	if (changes.length > 0) {
		pushUndo({type: "editSteps", changes: changes});
		hasUnsavedChanges = true;
	}
	sortAllEvents();
	refreshEventTimings();
}
function _edit_shiftright() {
	var changes = [];
	for (event in selectedEvents) {
		var oldStep = event.step;
		event.step += 1;
		changes.push({event: event, oldStep: oldStep, newStep: event.step});
	}
	if (changes.length > 0) {
		pushUndo({type: "editSteps", changes: changes});
		hasUnsavedChanges = true;
	}
	sortAllEvents();
	refreshEventTimings();
}
function sortAllEvents() {
	events.sort(function(a, b) {
		if(a.step < b.step) return -1;
		else if(a.step > b.step) return 1;
		else return 0;
	});
}
inline function _snap_increasesnap(_) changequant(1);
inline function _snap_decreasesnap(_) changequant(-1);
inline function _snap_resetsnap(_) setquant(16);
inline function changequant(change:Int) {quant = quants[FlxMath.wrap(quants.indexOf(quant) + change, 0, quants.length-1)]; buildSnapsUI();};
inline function setquant(newquant:Int) {quant = newquant; buildSnapsUI();}
function buildSnapsUI() {
	var snapsTopButton = topMenuSpr.members[snapIndex];
	var newChilds:Array<UIContextMenuOption> = [
		{
			label: "↑ Grid Snap",
			keybind: [FlxKey.X],
			onSelect: _snap_increasesnap
		},
		{
			label: "Reset Grid Snap",
			onSelect: _snap_resetsnap
		},
		{
			label: "↓ Grid Snap",
			keybind: [FlxKey.C],
			onSelect: _snap_decreasesnap
		},
		null
	];
	for (_quant in quants)
		newChilds.push({
			label: _quant + 'x Grid Snap',
			onSelect: (_) -> {setquant(_quant); buildSnapsUI();},
			icon: _quant == quant ? 1 : 0
		});
	topMenu[snapIndex].childs = newChilds;
	if (snapsTopButton != null) snapsTopButton.contextMenu = newChilds;
	return newChilds;
}
