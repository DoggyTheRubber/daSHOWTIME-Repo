import funkin.editors.ui.UISubstateWindow;
import funkin.editors.ui.UIButton;
import funkin.editors.ui.UIText;
import funkin.editors.ui.UINumericStepper;
import funkin.editors.ui.UIDropDown;
import funkin.editors.ui.UIButton;
import funkin.editors.ui.UISprite;
import haxe.io.Path;
import funkin.editors.ui.UICheckbox;
import funkin.editors.ui.UIColorwheel;
import funkin.editors.ui.UIWindow;
import funkin.editors.ui.UITextBox;
import funkin.editors.ui.UIAutoCompleteTextBox;
import funkin.backend.utils.IniUtil;

import flixel.FlxCamera;
import flixel.math.FlxPoint;
import flixel.util.FlxSort;
import flixel.math.FlxMath;
import haxe.xml.Printer;
import haxe.Timer;
import Xml;

import funkin.backend.MusicBeatGroup;


//edit of UIButtonList
class ModchartEditUIButtonList extends UIWindow {
	public var buttons:MusicBeatGroup = new MusicBeatGroup();

	public var draggedButton = null;
	public var nextUid = 0;
	public var removedButtons = [];
	public var itemBuiltHook = null;

	public function removeItem(button) {
		if (draggedButton == button) draggedButton = null;
		remove(button);
		button.exists = false;
		removedButtons.push(button);
	}

	var filesCacheScripts = [];
	var filesCacheValues = [];
	public function getAvailableFilesCached(scr) {
		var idx = filesCacheScripts.indexOf(scr);
		if (idx == -1) {
			filesCacheScripts.push(scr);
			filesCacheValues.push(scr.call("getAvailableFiles", []));
			idx = filesCacheScripts.length - 1;
		}
		return filesCacheValues[idx];
	}

	public var addButtons = [];
	public function setupAddButton(text, callback) {
		var addButton = new UIButton(25, 16, text, null, Std.int(this.buttonSize.x));
		addButton.frames = Paths.getFrames((Assets.exists(Paths.getPath("images/editors/modchart/rounded-button.png")) ? "editors/modchart/rounded-button" : "editors/ui/button"));
		addButton.autoAlpha = false;
		addButton.color = 0xFF00FF00;
		addButton.cameras = [buttonCameras];
		addButton.callback = callback;

		addButton.field.fieldWidth = 0;

		var addIcon = new FlxSprite(addButton.x + addButton.bHeight / 2, addButton.y + (32/2) - 8).loadGraphic(Paths.image('editors/charter/add-button'));
		addIcon.antialiasing = false;
		addButton.members.push(addIcon);
		members.push(addButton);

		addButtons.push({
			button: addButton,
			icon: addIcon
		});
	}

	public var buttonCameras:FlxCamera;
	public var cameraSpacing = 30;

	public var buttonSpacing:Float = 16;
	public var buttonSize:FlxPoint = FlxPoint.get();
	public var buttonOffset:FlxPoint = FlxPoint.get();

	public function new(x:Float, y:Float, width:Int, height:Int, windowName:String, buttonSize:FlxPoint, ?buttonOffset:FlxPoint, ?buttonSpacing:Float) {
		if (buttonSpacing != null) this.buttonSpacing = buttonSpacing;
		this.buttonSize = buttonSize;
		if (buttonOffset != null) this.buttonOffset = buttonOffset;
		super(x, y, width, height, windowName);

		buttonCameras = new FlxCamera(Std.int(x), Std.int(y+cameraSpacing), width, height-cameraSpacing-1);
		FlxG.cameras.add(buttonCameras, false);
		buttonCameras.bgColor = 0;

		members.push(buttons);
		nextscrollY = buttonCameras.scroll.y = -this.buttonSpacing;
	}

	public function updateDrag(button) {
		var centerY = button.y + button.bHeight / 2;
		var others = [for (b in buttons.members) if (b != null && b != button) b];
		var insertAt = -1;
		var lastVisible = -1;
		for (i => b in others) {
			if (!b.exists) continue;
			lastVisible = i;
			if (b.y + b.bHeight / 2 > centerY) {
				insertAt = i;
				break;
			}
		}
		if (lastVisible == -1) return;
		if (insertAt == -1) insertAt = lastVisible + 1;
		if (insertAt != buttons.members.indexOf(button)) {
			buttons.members.remove(button);
			buttons.members.insert(insertAt, button);
		}
	}

	public function filterButtons(query:String) {
		var q = query.toLowerCase();
		for (button in buttons.members) {
			if (button == null) continue;
			button.exists = q == "" || button.matchesSearch(q);
		}
	}

	public function add(button:T) {
		button.exists = true;
		button.ID = buttons.members.length-1;
		buttons.add(button);
		nextscrollY += button.bHeight;
	}

	public function insert(button:T, position:Int) {
		button.exists = true;
		button.ID = position;
		buttons.insert(position, button);
		nextscrollY += button.bHeight;
	}

	public function remove(button:T) {
		nextscrollY -= button.bHeight;
		buttons.members.remove(button);
		//button.destroy();
	}

	public function updateButtonsPos(elapsed:Float) {
		var yVal = 0;
		for (i => button in buttons.members) {
			if (button == null || !button.exists) continue;

			button.cameras = [buttonCameras];

			if (button == draggedButton) {
				yVal += (button.bHeight+buttonSpacing);
				continue;
			}

			button.setPosition(
				(bWidth/2) - (buttonSize.x/2) + buttonOffset.x,
				CoolUtil.fpsLerp(button.y, yVal + buttonOffset.y, 0.25));

			yVal += (button.bHeight+buttonSpacing);
		}

		for (data in addButtons) {

			data.button.setPosition(
				(bWidth/2) - (buttonSize.x/2) + buttonOffset.x,
				CoolUtil.fpsLerp(data.button.y, yVal + buttonOffset.y, 0.25));

			data.button.field.offset.x = -(data.button.bWidth / 2 - data.button.field.width / 2);
			data.icon.x = (data.button.x + data.button.bWidth / 2 - data.icon.width / 2) - (data.button.field.width/2) - 12;
			data.icon.y = data.button.y + data.button.bHeight / 2 - data.icon.height / 2;

			data.button.selectable = (hovered);

			yVal += (data.button.bHeight+buttonSpacing);
		}


	}
	public var nextscrollY:Float = 0;
	public override function update(elapsed:Float) {
		updateButtonsPos(elapsed);

		super.update(elapsed);

		var maxY = 0;
		if (addButtons.length > 0) {
			maxY = (addButtons[addButtons.length-1].button.y + 32 + (buttonSpacing*1.5));
		} else {
			for (i => button in buttons.members) {
				if (button == null) continue;

				maxY += (button.bHeight+buttonSpacing);
			}
		}

		var autoScroll = 0.0;
		if (draggedButton != null) {
			var mousePos = FlxG.mouse.getScreenPosition(buttonCameras);
			if (mousePos.y < 40) autoScroll = -600 * elapsed;
			else if (mousePos.y > buttonCameras.height - 40) autoScroll = 600 * elapsed;
			mousePos.put();
		}

		nextscrollY = FlxMath.bound(buttonCameras.scroll.y - (hovered ? FlxG.mouse.wheel : 0) * 32 + autoScroll, -buttonSpacing, Math.max(maxY - buttonCameras.height, -buttonSpacing));

		buttonCameras.scroll.y = nextscrollY;
		

		if (__lastDrawCameras[0] != null) {
			buttonCameras.height = bHeight - cameraSpacing - 1; // -1 for the little gap at the bottom of the window
			buttonCameras.x = __lastDrawCameras[0].x + x - __lastDrawCameras[0].scroll.x;
			buttonCameras.y = __lastDrawCameras[0].y + y + cameraSpacing - __lastDrawCameras[0].scroll.y;
			buttonCameras.zoom = __lastDrawCameras[0].zoom;
		}
	}

	//custom class workaround
	public function actuallydestroy() {

		if(buttonCameras != null) {
			if (FlxG.cameras.list.contains(buttonCameras))
				FlxG.cameras.remove(buttonCameras);
			buttonCameras = null;
		}
	}
}

class ModchartEditButton extends UIButton {
	public var topText:UIText;
	public var itemDisplayName:String = "";
	public var expandButton:UIButton;

	public var nameInput:UITextBox;
	public var fileInput:UIAutoCompleteTextBox;
	public var descText:UIText;

	public var menuObjects = ["" => null];
	
	public var colorInput:UIColorwheel;

	public var dragging = false;
	var dragPending = false;
	var dragOffsetY = 0.0;
	var dragStartMouseY = 0.0;

	public var deleteButton:UIButton;
	public var deleteIcon:FlxSprite;

	public var labels = [];

	public var xml = null;

	public var expanded = false;

	public var itemData = {
		name: "",
		type: "modifier",
		color: 0xFF545454,		
		file: ""
	}
	public var modList = [];

	public function addLabelOn(ui:UISprite, text:String, ?size:Int):UIText {
		var uiText:UIText = new UIText(ui.x, ui.y - 24, 0, text, size);
		members.push(uiText); labels.push([ui, uiText]);
		return uiText;
	}

	public var script = null;
	public var itemList = null;

	public var built = false;
	public var uid = 0;
	var sourceNode = null;
	var sourceString = null;
	var folderDisplayName = "";

	public function new(id, modType, node, list, scr) {
		super(0, 0, '', function () {}, 928, 280);
		script = scr;
		itemList = list;
		sourceNode = node;
		uid = list.nextUid;
		list.nextUid++;

		if (node != null) {
			itemData.name = node.get("name");
			itemData.type = modType;

			script.call("setupItemData", [itemData, node]);

			itemData.color = FlxColor.fromString(node.get("color"));
		} else {
			itemData.type = modType;
			script.call("setupDefaultItemData", [itemData]);
		}
		
		field.text = "";
		resize(928, 280);

		autoAlpha = false; 
		frames = Paths.getFrames('editors/ui/inputbox');

		modList = list.getAvailableFilesCached(scr);

		itemDisplayName = script.call("getEditDisplayName", []);
		folderDisplayName = script.call("getFolderDisplayName", []);

		topText = new UIText(16, 12, 0, itemData.name + " (" + itemDisplayName + ")");
		members.push(topText);

		expandButton = new UIButton(16, 12, "↑", function () {
			expanded = !expanded;
			if (expanded && !built) buildExpandedUI();
			updateExpand();
		}, 32, 24);
		expandButton.frames = Paths.getFrames((Assets.exists(Paths.getPath("images/editors/modchart/rounded-button.png")) ? "editors/modchart/rounded-button" : "editors/ui/button"));
		members.push(expandButton);

		if (node == null) {
			buildExpandedUI();
		} else {
			updateExpand();
		}

	}

	public function nodeString():String {
		if (!built) {
			if (sourceString == null) sourceString = sourceNode.toString();
			return sourceString;
		}
		return saveToNode().toString();
	}

	public function buildExpandedUI() {
		if (built) return;
		var previousString = null;
		if (sourceNode != null) previousString = nodeString();
		built = true;

		nameInput = new UITextBox(16, 34, itemData.name, 200);
		addLabelOn(nameInput, itemDisplayName + " Name");
		members.push(nameInput);

		fileInput = new UIAutoCompleteTextBox(16 + 216, 34, itemData.file, 200, 32, modList);
		fileInput.suggestItems = modList;
		addLabelOn(fileInput, itemDisplayName + " File " + folderDisplayName);
		members.push(fileInput);

		fileInput.onChange = function(newfile) {
			if (itemData.file != newfile) {
				itemData.file = newfile;
				updateMod();
			}
		}

		descText = new UIText(16 + 216, 100, 300, "test");
		members.push(descText);

		menuObjects.clear();
		script.call("setupEditMenu", [itemData, this]);

		colorInput = new UIColorwheel(560, 34, itemData.color);
		addLabelOn(colorInput, "Editor Color");
		members.push(colorInput);

		deleteButton = new UIButton(16, 280-32-11, "", function () {
			itemList.removeItem(this);
		}, 64);
		deleteButton.frames = Paths.getFrames((Assets.exists(Paths.getPath("images/editors/modchart/rounded-button.png")) ? "editors/modchart/rounded-button" : "editors/ui/button"));
		deleteButton.color = 0xFFFF0000;
		deleteButton.autoAlpha = false;
		members.push(deleteButton);

		deleteIcon = new FlxSprite(deleteButton.x + ((deleteButton.bWidth/2)-(15/2)), deleteButton.y + ((deleteButton.bHeight/2)-(16/2))).loadGraphic(Paths.image('editors/delete-button'));
		deleteIcon.antialiasing = false;
		members.push(deleteIcon);

		updateMod();

		if (previousString != null && itemList.itemBuiltHook != null) itemList.itemBuiltHook(this, previousString, nodeString());
	}

	public function matchesSearch(q:String):Bool {
		var nameText = built ? nameInput.label.text : itemData.name;
		var fileText = built ? fileInput.label.text : itemData.file;
		if (nameText == null) nameText = "";
		if (fileText == null) fileText = "";
		return nameText.toLowerCase().indexOf(q) != -1
			|| itemDisplayName.toLowerCase().indexOf(q) != -1
			|| fileText.toLowerCase().indexOf(q) != -1;
	}

	public function follow(parent, obj, X, Y) {
		obj.x = parent.x + X;
		obj.y = parent.y + Y;
	}

	public function getMouseWorldY():Float {
		var cam = itemList.buttonCameras;
		var mousePos = FlxG.mouse.getScreenPosition(cam);
		var worldY = mousePos.y + cam.scroll.y;
		mousePos.put();
		return worldY;
	}

	public function deleteOnCtrlClick(wasHovered:Bool):Bool {
		if (expanded || !wasHovered || !FlxG.mouse.justPressed || !FlxG.keys.pressed.CONTROL) return false;
		itemList.removeItem(this);
		return true;
	}

	public function updateDrag(wasHovered:Bool) {
		if (!FlxG.mouse.pressed) {
			dragPending = false;
			if (dragging) {
				dragging = false;
				itemList.draggedButton = null;
			}
			return;
		}
		if (expanded) return;

		var mouseY = getMouseWorldY();
		if (FlxG.mouse.justPressed && wasHovered) {
			dragPending = true;
			dragStartMouseY = mouseY;
			dragOffsetY = mouseY - y;
		}
		if (dragPending && !dragging && Math.abs(mouseY - dragStartMouseY) > 6) {
			dragging = true;
			itemList.draggedButton = this;
		}
		if (dragging) {
			y = mouseY - dragOffsetY;
			itemList.updateDrag(this);
		}
	}

	public override function update(elapsed:Float) {
		var wasHovered = hovered;
		super.update(elapsed);
		if (deleteOnCtrlClick(wasHovered)) return;
		updateDrag(wasHovered);

		follow(this, topText, 16, 10);
		follow(this, expandButton, 880, 8);

		if (expanded) {
			follow(this, nameInput, 16, 34);
			follow(this, fileInput, 232, 34);
			follow(this, descText, 232, 100-24);

			var lastHeight = script.call("getMenuHeight", []);
			script.call("updateMenuPositions", [this]);

			for (obj in extraValues) {
				follow(this, obj, 16, lastHeight);
				lastHeight += 66;
			}

			follow(this, colorInput, 560, 34);
			fixColorWheelPos(colorInput);

			follow(this, deleteButton, 16, bHeight-32-11);
			follow(this, deleteIcon, 16 + ((deleteButton.bWidth/2)-(15/2)), (bHeight-32-11) + ((deleteButton.bHeight/2)-(16/2)));

			for (shit in labels) {
				follow(shit[0], shit[1], 0, -24);
				shit[1].visible = expanded;
			}
			for (i => label in extraLabels) {
				follow(extraValues[i], label, 0, -24);
				label.visible = expanded;
			}
		}
	}

	public var extraValuesList = []; //make sure order is correct
	public var extraValues = [];
	public var extraLabels = [];

	public function updateMod() {
		script.call("updateEditItem", [itemData, this]);
		updateExpand();
	}

	public function getHeight() {
		var h = script.call("getBaseWindowHeight", []);
		h += extraValuesList.length * 66;
		return h;
	}

	public function updateExpand() {
		if (expanded) {
			resize(bWidth, getHeight());
		} else {
			resize(bWidth, 40);
		}

		if (built) {
			var expandedItems = [nameInput, fileInput, descText, colorInput, deleteButton, deleteIcon];
			for (name => obj in menuObjects) {
				expandedItems.push(obj);
			}
			for (obj in extraValues) {
				expandedItems.push(obj);
			}
			for (obj in extraLabels) {
				expandedItems.push(obj);
			}

			for (item in expandedItems) {
				if (item is UISprite) {
					item.selectable = expanded;
				}
				if (item is UIColorwheel) {
					for (thing in item.rgbNumSteppers) thing.selectable = expanded;
					item.colorHexTextBox.selectable = expanded;
				}
				item.visible = expanded;
			}
		}

		expandButton.field.text = expanded ? "↑" : "<";
		topText.visible = !expanded;
		if (built) topText.text = nameInput.label.text + " (" + itemDisplayName + ")";

		if (built) {
			for (shit in labels) {
				shit[1].visible = expanded;
			}
		}
	}

	public function fixColorWheelPos(wheel) {
		wheel.colorPicker.setPosition(wheel.x + 12.5, (wheel.y + 125/2) - (100/2));
		wheel.colorSlider.setPosition(wheel.colorPicker.x + 100 + 12.5, wheel.colorPicker.y);
		wheel.colorHexTextBox.setPosition(wheel.colorSlider.x + 16 + 12.5, wheel.colorSlider.y + 16);

		for (i in 0...3) { //numStepper
			wheel.members[i].setPosition(wheel.colorSlider.x + 18 + 12.5 + (i * 44), wheel.colorHexTextBox.y + 28 + 6 + 13 + 6 + 0.5);
		}
		wheel.updateColorPickerSelector();
		wheel.updateColorSliderPickerSelector();

		wheel.members[wheel.members.length-2].setPosition(wheel.colorHexTextBox.x - 2, wheel.colorHexTextBox.y - 18); //hexlabel
		wheel.members[wheel.members.length-1].setPosition(wheel.rgbNumSteppers[0].x - 2, wheel.rgbNumSteppers[0].y - 18); //rgblabel
	}

	public function saveToNode() {
		if (!built && sourceNode != null) return Xml.parse(sourceNode.toString()).firstElement();

		itemData.name = nameInput.label.text;
		itemData.file = fileInput.label.text;
		itemData.color = colorInput.curColor;
		itemData.colorString = colorInput.curColorString;
		script.call("setDataValues", [itemData, this]);

		return script.call("createNodeFromData", [itemData]);
	}
}

var itemList = null;
var searchBox = null;
var lastSearchText = "";

var outsideCloseArmed = false;

var undoStack = [];
var redoStack = [];
var currentSnapshot = null;
var currentSignature = "";
var captureCountdown = 0;
var captureFromKeyboard = false;
var lastChangeFromKeyboard = false;
var lastChangeTime = -10.0;

function takeSnapshot() {
	return [for (b in itemList.buttons.members) if (b != null) {uid: b.uid, modType: b.itemData.type, script: b.script, node: b.nodeString(), button: b}];
}

function signatureOf(snapshot) {
	return [for (entry in snapshot) entry.uid + "|" + entry.node].join("\n");
}

function rebaseline() {
	currentSnapshot = takeSnapshot();
	currentSignature = signatureOf(currentSnapshot);
	lastChangeFromKeyboard = false;
}

function checkForChanges(fromKeyboard) {
	var snapshot = takeSnapshot();
	var signature = signatureOf(snapshot);
	if (signature == currentSignature) return;
	var now = Timer.stamp();
	var coalesce = fromKeyboard && lastChangeFromKeyboard && now - lastChangeTime < 0.8;
	if (!coalesce) {
		undoStack.push(currentSnapshot);
		redoStack = [];
		if (undoStack.length > 100) undoStack.shift();
	}
	currentSnapshot = snapshot;
	currentSignature = signature;
	lastChangeFromKeyboard = fromKeyboard;
	lastChangeTime = now;
}

function onItemBuilt(button, oldString, newString) {
	if (currentSnapshot == null) return;
	for (stack in [undoStack, redoStack, [currentSnapshot]]) {
		for (snapshot in stack) {
			for (entry in snapshot) {
				if (entry.button == button && entry.node == oldString) entry.node = newString;
			}
		}
	}
	currentSignature = signatureOf(currentSnapshot);
}

function applySnapshot(snapshot) {
	var previous = itemList.buttons.members.copy();
	var restored = [];
	for (entry in snapshot) {
		var button = null;
		if (entry.button != null && entry.button.nodeString() == entry.node) {
			button = entry.button;
			itemList.removedButtons.remove(button);
		} else {
			button = new ModchartEditButton(0, entry.modType, Xml.parse(entry.node).firstElement(), itemList, entry.script);
		}
		restored.push(button);
	}
	for (button in previous) {
		if (button != null && !restored.contains(button)) {
			button.exists = false;
			itemList.removedButtons.push(button);
		}
	}
	itemList.draggedButton = null;
	itemList.buttons.members.splice(0, itemList.buttons.members.length);
	for (button in restored) itemList.add(button);
	itemList.filterButtons(searchBox.label.text);
	rebaseline();
}

function undoItems() {
	checkForChanges(false);
	if (undoStack.length == 0) return;
	redoStack.push(currentSnapshot);
	applySnapshot(undoStack.pop());
}

function redoItems() {
	checkForChanges(false);
	if (redoStack.length == 0) return;
	undoStack.push(currentSnapshot);
	applySnapshot(redoStack.pop());
}

function saveAndClose() {
	save();
	close();
	ITEM_EDIT_SAVE_CALLBACK();
}

function update(elapsed) {
	if (!outsideCloseArmed) {
		outsideCloseArmed = !FlxG.mouse.pressed;
	} else if (subState == null && FlxG.mouse.justPressed && !windowSpr.hoveredByChild) {
		saveAndClose();
		return;
	}

	if (subState == null) {
		if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.Z) {
			if (FlxG.keys.pressed.SHIFT) redoItems();
			else undoItems();
		} else if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.Y) {
			redoItems();
		}
		if (FlxG.mouse.justReleased) {
			captureCountdown = 2;
			captureFromKeyboard = false;
		} else if (FlxG.keys.justReleased.ANY) {
			captureCountdown = 2;
			captureFromKeyboard = true;
		}
		if (captureCountdown > 0) {
			captureCountdown--;
			if (captureCountdown == 0) checkForChanges(captureFromKeyboard);
		}
	}

	if (searchBox != null && searchBox.label.text != lastSearchText) {
		lastSearchText = searchBox.label.text;
		itemList.filterButtons(lastSearchText);
	}
}

function create() {
	var roundedSkin = "editors/modchart/rounded-popup";
	if (Assets.exists(Paths.getPath("images/" + roundedSkin + ".png"))) winSkin = roundedSkin;
	winTitle = "Edit Modchart Data";
	winWidth = 960;
}

function _addEveryOfType(targetTypeName:String) {
	var script = ITEM_EDIT_LOADED_SCRIPTS.get(targetTypeName);
	if (script == null) return;
	var files:Array<String> = script.call("getAvailableFiles", []);
	if (files == null) return;
	var existingFiles = [];
	for (button in itemList.buttons.members) {
		if (button == null) continue;
		if (button.itemData.type == targetTypeName) {
			existingFiles.push(button.itemData.file);
		}
	}
	for (file in files) {
		if (existingFiles.contains(file)) continue;
		var data = script.call("buildBulkAddData", [file]);
		if (data == null) continue;
		var node = script.call("createNodeFromData", [data]);
		itemList.add(new ModchartEditButton(itemList.buttons.length, targetTypeName, node, itemList, script));
	}
}

function postCreate() {

	itemList = new ModchartEditUIButtonList(windowSpr.x + 16, windowSpr.y + 80, 928, 404, "", FlxPoint.get(928, 280), FlxPoint.get(0, 0), 0);
	itemList.frames = Paths.getFrames('editors/ui/inputbox');
	itemList.cameraSpacing = 0;

	for (name => script in ITEM_EDIT_LOADED_SCRIPTS) {
		if (script.call("isEditable", []) == true) {
			var itemScript = script;
			var itemName = name;
			itemList.setupAddButton(script.call("getEditButtonText", []), function() {
				itemList.add(new ModchartEditButton(itemList.buttons.length, itemName, null, itemList, itemScript));
			});
		}
	}

	for (list in CURRENT_XML.elementsNamed("Init")) {
		for (name => script in ITEM_EDIT_LOADED_SCRIPTS) {
			if (script.call("isEditable", []) == true) {
				for (node in list.elementsNamed(script.call("getXMLNodeName", []))) {
					itemList.add(new ModchartEditButton(itemList.buttons.length, name, node, itemList, script));
				}
			}
		}
	}

	add(itemList);

	var searchLabel = new UIText(windowSpr.x + 16, windowSpr.y + 38, 0, "Search");
	searchLabel.y += (32 - searchLabel.height) / 2;
	add(searchLabel);

	searchBox = new UITextBox(windowSpr.x + 16 + searchLabel.width + 16, windowSpr.y + 38, "", Std.int(928 - searchLabel.width - 16));
	add(searchBox);

	var saveButton = new UIButton(windowSpr.x + windowSpr.bWidth - 20, windowSpr.y + windowSpr.bHeight - 16 - 32, "Save & Close", saveAndClose);
	saveButton.frames = Paths.getFrames((Assets.exists(Paths.getPath("images/editors/modchart/rounded-button.png")) ? "editors/modchart/rounded-button" : "editors/ui/button"));
	saveButton.x -= saveButton.bWidth;
	add(saveButton);

	var closeButton = new UIButton(saveButton.x - 10, saveButton.y, "Close", function() {
		close();
	});
	closeButton.frames = Paths.getFrames((Assets.exists(Paths.getPath("images/editors/modchart/rounded-button.png")) ? "editors/modchart/rounded-button" : "editors/ui/button"));
	closeButton.color = 0xFFFF0000;
	closeButton.x -= closeButton.bWidth;
	add(closeButton);

	itemList.itemBuiltHook = onItemBuilt;
	rebaseline();
}

function save() {
	var initEvents = Xml.createElement("Init");
	for (button in itemList.buttons.members) {
		initEvents.addChild(button.saveToNode());
	}
	ITEM_EDIT_SAVED_INIT_EVENTS = initEvents;
}

function destroy() {
	for (button in itemList.removedButtons) button.destroy();
	itemList.actuallydestroy();
}