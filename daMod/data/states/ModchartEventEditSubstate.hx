import funkin.editors.ui.UISubstateWindow;
import funkin.editors.ui.UIButton;
import funkin.editors.ui.UIText;
import funkin.editors.ui.UINumericStepper;
import funkin.editors.ui.UIDropDown;
import funkin.editors.ui.UIButton;
import funkin.editors.ui.UICheckbox;
import funkin.editors.ui.UIState;

public static var easeList = [
	"linear",

	"quadIn",
	"quadOut",
	"quadInOut",

	"cubeIn",
	"cubeOut",
	"cubeInOut",

	"quartIn",
	"quartOut",
	"quartInOut",

	"quintIn",
	"quintOut",
	"quintInOut",

	"sineIn",
	"sineOut",
	"sineInOut",

	"bounceIn",
	"bounceOut",
	"bounceInOut",

	"circIn",
	"circOut",
	"circInOut",

	"expoIn",
	"expoOut",
	"expoInOut",

	"backIn",
	"backOut",
	"backInOut",

	"elasticIn",
	"elasticOut",
	"elasticInOut",

	"smoothStepIn",
	"smoothStepOut",
	"smoothStepInOut",

	"smootherStepIn",
	"smootherStepOut",
	"smootherStepInOut"
];

var propertyMap = ["" => null];

var eventEditWindowData = {
	curX: 0,
	curY: 0
};

// extra vertical space reserved for the generic "Repeat" controls added below,
// on top of whatever height the event-type script asks for
var REPEAT_UI_HEIGHT = 100;

function create() {	
	var roundedSkin = "editors/modchart/rounded-popup";
	if (Assets.exists(Paths.getPath("images/" + roundedSkin + ".png"))) winSkin = roundedSkin;
	winTitle = "Edit Modchart Event - " + EVENT_EDIT_EVENT_SCRIPT.call("getDisplayName", [CURRENT_EVENT]);
	winWidth = EVENT_EDIT_EVENT_SCRIPT.call("getEventWindowWidth", []);
	winHeight = EVENT_EDIT_EVENT_SCRIPT.call("getEventWindowHeight", []) + REPEAT_UI_HEIGHT;
}
function addLabelOn(ui:UISprite, text:String)
	add(new UIText(ui.x, ui.y - 24, 0, text));

function addStepperButtons(stepper:UINumericStepper, change1:Float, change2:Float = 0.0, w:Float = 32.0) {

	var leftButton = new UIButton(stepper.x-w, stepper.y, "<", function() {
		stepper.onChange(Std.string(stepper.value-change1));
	}, w);
	leftButton.frames = Paths.getFrames((Assets.exists(Paths.getPath("images/editors/modchart/rounded-button.png")) ? "editors/modchart/rounded-button" : "editors/ui/button")); add(leftButton);

	if (change2 != 0.0) {
		var leftButton2 = new UIButton(leftButton.x-w, stepper.y, "<<", function() {
			stepper.onChange(Std.string(stepper.value-change2));
		}, w);
		leftButton2.frames = Paths.getFrames((Assets.exists(Paths.getPath("images/editors/modchart/rounded-button.png")) ? "editors/modchart/rounded-button" : "editors/ui/button")); add(leftButton2);
	}

	var rightButton = new UIButton(stepper.x+stepper.bWidth, stepper.y, ">", function() {
		stepper.onChange(Std.string(stepper.value+change1));
	}, w);
	rightButton.frames = Paths.getFrames((Assets.exists(Paths.getPath("images/editors/modchart/rounded-button.png")) ? "editors/modchart/rounded-button" : "editors/ui/button")); add(rightButton);

	if (change2 != 0.0) {
		var rightButton2 = new UIButton(rightButton.x+rightButton.bWidth, stepper.y, ">>", function() {
			stepper.onChange(Std.string(stepper.value+change2));
		}, w);
		rightButton2.frames = Paths.getFrames((Assets.exists(Paths.getPath("images/editors/modchart/rounded-button.png")) ? "editors/modchart/rounded-button" : "editors/ui/button")); add(rightButton2);
	}
}

class EaseDropDown extends UIDropDown {
	public var favoriteEases = [];
	public var menuTopY = 10;
	public var onPreview = null;
	var previewMenu = null;
	var hoverTargets = [];
	var lastPreview = null;

	public function new(x, y, width, height, menuOptions, startIndex) {
		super(x, y, width, height, menuOptions, startIndex);
	}

	function easeFamily(name:String):String {
		if (StringTools.endsWith(name, "InOut")) return name.substr(0, name.length - 5);
		if (StringTools.endsWith(name, "In")) return name.substr(0, name.length - 2);
		if (StringTools.endsWith(name, "Out")) return name.substr(0, name.length - 3);
		return name;
	}

	function makeEntry(name, k) {
		return {icon: (k == index) ? 1 : 0, label: name, onCreate: function(spr) {
			hoverTargets.push({spr: spr, name: name});
		}};
	}

	public override function openContextMenu() {
		var cam = __lastDrawCameras[0] == null ? FlxG.camera : __lastDrawCameras[0];
		var screenPos = getScreenPosition(null, cam);
		var menuEntries = [];
		var menuIndexes = [];
		hoverTargets = [];
		lastPreview = null;
		if (favoriteEases.length > 0) {
			menuEntries.push({label: "- Favorites -", closeOnSelect: false});
			menuIndexes.push(-1);
			for (name in favoriteEases) {
				var k = options.indexOf(name);
				if (k == -1) continue;
				menuEntries.push(makeEntry(name, k));
				menuIndexes.push(k);
			}
			menuEntries.push(null);
			menuIndexes.push(-1);
			menuEntries.push({label: "- All Eases -", closeOnSelect: false});
			menuIndexes.push(-1);
		}
		var previousFamily = null;
		for (k => item in items) {
			var family = easeFamily(item.label);
			if (previousFamily != null && family != previousFamily) {
				menuEntries.push(null);
				menuIndexes.push(-1);
			}
			previousFamily = family;
			menuEntries.push(makeEntry(item.label, k));
			menuIndexes.push(k);
		}
		previewMenu = UIState.state.openContextMenu(menuEntries, function(menu, i, option) {
			var picked = menuIndexes[i];
			if (picked >= 0) setOption(picked);
		}, cam.x + screenPos.x, menuTopY);
	}

	public override function update(elapsed:Float) {
		super.update(elapsed);
		if (previewMenu == null) return;
		if (UIState.state.curContextMenu != previewMenu) {
			previewMenu = null;
			hoverTargets = [];
			if (lastPreview != null && onPreview != null) onPreview(options[index]);
			lastPreview = null;
			return;
		}
		for (target in hoverTargets) {
			if (target.spr.hovered && lastPreview != target.name) {
				lastPreview = target.name;
				if (onPreview != null) onPreview(target.name);
			}
		}
	}
}

var easeDropdownRef = null;
var favoriteButton = null;

function getFavoriteEases() {
	var saved = FlxG.save.data.modchartFavoriteEases;
	if (saved == null) return [];
	return [for (name in easeList) if (saved.contains(name)) name];
}

function refreshFavoriteUI() {
	if (easeDropdownRef == null) return;
	var favorites = getFavoriteEases();
	easeDropdownRef.favoriteEases = favorites;
	favoriteButton.field.text = favorites.contains(easeList[easeDropdownRef.index]) ? "Unfavorite" : "Favorite";
}

function toggleFavoriteEase() {
	var name = easeList[easeDropdownRef.index];
	var favorites = getFavoriteEases();
	if (favorites.contains(name)) favorites.remove(name);
	else favorites.push(name);
	FlxG.save.data.modchartFavoriteEases = favorites;
	FlxG.save.flush();
	refreshFavoriteUI();
}

function replaceEaseDropdown() {
	var oldDropdown = propertyMap.get("ease");
	if (oldDropdown == null) return;
	var newDropdown = new EaseDropDown(oldDropdown.x, oldDropdown.y, oldDropdown.bWidth + oldDropdown.bHeight, oldDropdown.bHeight, easeList, oldDropdown.index);
	var baseOnChange = oldDropdown.onChange;
	newDropdown.onChange = function(index) {
		if (baseOnChange != null) baseOnChange(index);
		refreshFavoriteUI();
	};
	newDropdown.onPreview = function(name) {
		changeEaseFunc(CoolUtil.flxeaseFromString(name, ""));
	};
	remove(oldDropdown, true);
	oldDropdown.destroy();
	add(newDropdown);
	propertyMap.set("ease", newDropdown);
	easeDropdownRef = newDropdown;

	favoriteButton = new UIButton(newDropdown.x - 128, newDropdown.y, "Favorite", toggleFavoriteEase, 120);
	favoriteButton.frames = Paths.getFrames((Assets.exists(Paths.getPath("images/editors/modchart/rounded-button.png")) ? "editors/modchart/rounded-button" : "editors/ui/button"));
	add(favoriteButton);
	refreshFavoriteUI();
}

var useEaseBoxes = false;
var easeBoxes = [];
var easeWidth = 300;
var easeBoxWidth = 5;
var easeFunc = FlxEase.linear;

function postCreate() {
	propertyMap.clear();

	eventEditWindowData.curX = windowSpr.x + 20;
	eventEditWindowData.curY = windowSpr.y + 41;
	eventEditWindowData.state = this;
	eventEditWindowData.windowSpr = windowSpr;
	eventEditWindowData.addStepper = addStepper; //uhh maybe could have this better but just transferring funcs through the struct for easy access
	eventEditWindowData.addCheckbox = addCheckbox;
	eventEditWindowData.createEaseBoxes = createEaseBoxes;
	eventEditWindowData.changeEaseFunc = changeEaseFunc;

	EVENT_EDIT_EVENT_SCRIPT.call("setupEventWindow", [CURRENT_EVENT, propertyMap, eventEditWindowData]);
	replaceEaseDropdown();

	//trace(CURRENT_EVENT);

	// --- Generic repeat controls (apply to every event type, not just this one) ---
	if (CURRENT_EVENT.repeat == null) CURRENT_EVENT.repeat = false;
	if (CURRENT_EVENT.repeatCount == null) CURRENT_EVENT.repeatCount = 1;
	if (CURRENT_EVENT.repeatBeatGap == null) CURRENT_EVENT.repeatBeatGap = 1.0;

	var easeDropdown = propertyMap.get("ease");
	var startStepper = propertyMap.get("startValue");
	var endStepper = propertyMap.get("value");
	if (easeDropdown != null && startStepper != null && endStepper != null) {
		eventEditWindowData.curX = easeDropdown.x;
		eventEditWindowData.curY = easeDropdown.y + easeDropdown.bHeight + 14;
		addCheckbox("repeat", "Repeat Event", CURRENT_EVENT.repeat);
		var repeatBox = propertyMap.get("repeat");
		repeatBox.x = easeDropdown.x + (easeDropdown.bWidth - (repeatBox.field.width + 30)) / 2;
		eventEditWindowData.curY += 34;
		var repeatRowY = eventEditWindowData.curY;
		eventEditWindowData.curX = startStepper.x;
		addStepper("repeatCount", "Repeat Count", CURRENT_EVENT.repeatCount, 1, 4);
		eventEditWindowData.curX = endStepper.x;
		eventEditWindowData.curY = repeatRowY;
		addStepper("repeatBeatGap", "Repeat Beat Gap", CURRENT_EVENT.repeatBeatGap, 0.25, 1.0);
	} else {
		eventEditWindowData.curY += 10;
		addCheckbox("repeat", "Repeat Event", CURRENT_EVENT.repeat);
		eventEditWindowData.curY += 30;
		addStepper("repeatCount", "Repeat Count", CURRENT_EVENT.repeatCount, 1, 4);
		addStepper("repeatBeatGap", "Repeat Beat Gap", CURRENT_EVENT.repeatBeatGap, 0.25, 1.0);
	}
	// --- end generic repeat controls ---

	var saveButton = new UIButton(windowSpr.x + windowSpr.bWidth - 20, windowSpr.y + windowSpr.bHeight - 16 - 32, "Save & Close", saveAndClose);
	saveButton.frames = Paths.getFrames((Assets.exists(Paths.getPath("images/editors/modchart/rounded-button.png")) ? "editors/modchart/rounded-button" : "editors/ui/button"));
	saveButton.x -= saveButton.bWidth;
	add(saveButton);

	var closeButton = new UIButton(saveButton.x - 10, saveButton.y, "Close", function() {
		EVENT_EDIT_CANCEL_CALLBACK();
		close();
	});
	closeButton.frames = Paths.getFrames((Assets.exists(Paths.getPath("images/editors/modchart/rounded-button.png")) ? "editors/modchart/rounded-button" : "editors/ui/button"));
	closeButton.color = 0xFFFF0000;
	closeButton.x -= closeButton.bWidth;
	add(closeButton);

	var deleteButton = new UIButton(windowSpr.x + 20, windowSpr.y + windowSpr.bHeight - 16 - 32, "Delete", function() {
		EVENT_DELETE_CALLBACK();
		close();
	});
	deleteButton.frames = Paths.getFrames((Assets.exists(Paths.getPath("images/editors/modchart/rounded-button.png")) ? "editors/modchart/rounded-button" : "editors/ui/button"));
	add(deleteButton);

}

function saveAndClose() {
	EVENT_EDIT_EVENT_SCRIPT.call("saveEventWindow", [CURRENT_EVENT, propertyMap]);
	if (propertyMap.exists("repeat")) CURRENT_EVENT.repeat = propertyMap.get("repeat").checked;
	if (propertyMap.exists("repeatCount")) CURRENT_EVENT.repeatCount = Std.int(propertyMap.get("repeatCount").value);
	if (propertyMap.exists("repeatBeatGap")) CURRENT_EVENT.repeatBeatGap = propertyMap.get("repeatBeatGap").value;
	EVENT_EDIT_CALLBACK();
	close();
}

function addStepper(name, label, value, ?stepperV1, ?stepperV2) {

	if (stepperV1 == null) stepperV1 = 0.1;
	if (stepperV2 == null) stepperV2 = 1;
	
	var text = new UIText(eventEditWindowData.curX, eventEditWindowData.curY, 0, label);
	add(text);
	eventEditWindowData.curY += 28;

	var numericStepper = new UINumericStepper(eventEditWindowData.curX, eventEditWindowData.curY, value, 1, 3, null, null, 120);
	add(numericStepper);
	eventEditWindowData.curY += 50;

	addStepperButtons(numericStepper, stepperV1, stepperV2, 32);

	text.x += numericStepper.bWidth/2;
	text.x -= text.width/2;

	propertyMap.set(name, numericStepper);
}

function addCheckbox(name, label, value) {
	var checkbox = new UICheckbox(eventEditWindowData.curX, eventEditWindowData.curY, label, value);
	add(checkbox);
	propertyMap.set(name, checkbox);
}


function createEaseBoxes() {
	useEaseBoxes = true;

	var easeText = new UIText(windowSpr.x+(windowSpr.bWidth/2), eventEditWindowData.curY, 0, "Ease");
	add(easeText);
	easeText.x -= easeText.width/2;

	for (i in 0...(easeWidth/easeBoxWidth)) {
		var spr = new FlxSprite();
		spr.makeSolid(easeBoxWidth, easeBoxWidth, -1);
		add(spr);
		spr.x = windowSpr.x + ((windowSpr.bWidth/2) - 150) + (easeBoxWidth/2) + (i * easeBoxWidth);
		spr.y = eventEditWindowData.curY + 40;
		easeBoxes.push(spr);
	}
	easeFunc = CoolUtil.flxeaseFromString(CURRENT_EVENT.ease, "");
}
function changeEaseFunc(newFunc) {
	easeFunc = newFunc;
}
var outsideCloseArmed = false;

function update(elapsed) {

	if (!outsideCloseArmed) {
		outsideCloseArmed = !FlxG.mouse.pressed;
	} else if (subState == null && FlxG.mouse.justPressed && !windowSpr.hoveredByChild) {
		saveAndClose();
		return;
	}

	if (useEaseBoxes) {
		for (i in 0...easeBoxes.length) {
			var spr = easeBoxes[i];
	
			var value = easeFunc(i/easeBoxes.length)*100;
			if (propertyMap.get("value").value < propertyMap.get("startValue").value) value = -value + 100;
	
			spr.offset.y = CoolUtil.fpsLerp(spr.offset.y, value - 100, 0.1);
		}
	}
}