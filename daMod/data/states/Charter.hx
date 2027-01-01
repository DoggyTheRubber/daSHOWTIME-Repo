import funkin.backend.system.Conductor;
import funkin.backend.system.Conductor.BeatType;
import funkin.editors.charter.Charter;
import funkin.backend.MusicBeatGroup;
import funkin.backend.MusicBeatState;
import funkin.game.Stage;
import flixel.FlxObject;
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.math.FlxPoint;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;
import flixel.util.FlxTimer;
import funkin.backend.system.Flags;
import flixel.text.FlxText;
import openfl.Lib;
import openfl.display.Shape;
import funkin.backend.shaders.CustomShader;
import funkin.backend.utils.AudioAnalyzer;
import funkin.editors.ui.UITopMenu.UITopMenuButton;
import funkin.editors.ui.UISoftcodedWindow;
import funkin.game.Note;
import funkin.game.StrumLine;

public var PLAY_CHARTER_TRANSITION:Bool = false;
var stage:Stage = null;
var curStage:String = "";
var characterGroups:Array<Array<Character>> = [];
var characterGroupData:Array<Dynamic> = [];

// -------------------------------------------------- VISUALIZER SETTINGS -----------------------------------------------------

// General
var visMode(get, never):String;          function get_visMode():String          { if (FlxG.save.data.charterVisMode == null)          FlxG.save.data.charterVisMode          = "bars"; return FlxG.save.data.charterVisMode; }
var noteHitColorEnabled(get, never):Bool; function get_noteHitColorEnabled():Bool { if (FlxG.save.data.charterNoteHitColorEnabled == null) FlxG.save.data.charterNoteHitColorEnabled = true; return FlxG.save.data.charterNoteHitColorEnabled; }
var visCameraAlpha(get, never):Float;    function get_visCameraAlpha():Float    { if (FlxG.save.data.charterVisCameraAlpha == null)   FlxG.save.data.charterVisCameraAlpha   = 1.0;  return FlxG.save.data.charterVisCameraAlpha; }
var charterPlaytestAlpha(get, never):Float; function get_charterPlaytestAlpha():Float { if (FlxG.save.data.charterPlaytestAlpha == null) FlxG.save.data.charterPlaytestAlpha = 0.5; return FlxG.save.data.charterPlaytestAlpha; }

var visColor:Int = 0xFFFFFFFF;

// Bars
var visNumBars(get, never):Int;          function get_visNumBars():Int          { if (FlxG.save.data.charterVisNumBars == null)       FlxG.save.data.charterVisNumBars       = 12;   return FlxG.save.data.charterVisNumBars; }
var visMaxBarWidth(get, never):Float;    function get_visMaxBarWidth():Float    { if (FlxG.save.data.charterVisMaxBarWidth == null)   FlxG.save.data.charterVisMaxBarWidth   = 100;  return FlxG.save.data.charterVisMaxBarWidth; }
var visBarGap(get, never):Float;         function get_visBarGap():Float         { if (FlxG.save.data.charterVisBarGap == null)        FlxG.save.data.charterVisBarGap        = 1.5;  return FlxG.save.data.charterVisBarGap; }
var visSpeed(get, never):Float;          function get_visSpeed():Float          { if (FlxG.save.data.charterVisSpeed == null)         FlxG.save.data.charterVisSpeed         = 1.0;  return FlxG.save.data.charterVisSpeed; }
var visHeatMin(get, never):Float;        function get_visHeatMin():Float        { if (FlxG.save.data.charterVisHeatMin == null)       FlxG.save.data.charterVisHeatMin       = 0.0;  return FlxG.save.data.charterVisHeatMin; }
var visHeatMax(get, never):Float;        function get_visHeatMax():Float        { if (FlxG.save.data.charterVisHeatMax == null)       FlxG.save.data.charterVisHeatMax       = 0.2;  return FlxG.save.data.charterVisHeatMax; }
var visPulseAlpha(get, never):Float;     function get_visPulseAlpha():Float     { if (FlxG.save.data.charterVisPulseAlpha == null)    FlxG.save.data.charterVisPulseAlpha    = 0.6;  return FlxG.save.data.charterVisPulseAlpha; }
var visDynamicExpand(get, never):Float;  function get_visDynamicExpand():Float  { if (FlxG.save.data.charterVisDynamicExpand == null) FlxG.save.data.charterVisDynamicExpand = 1.2;  return FlxG.save.data.charterVisDynamicExpand; }
var visPeakDecay(get, never):Float;      function get_visPeakDecay():Float      { if (FlxG.save.data.charterVisPeakDecay == null)     FlxG.save.data.charterVisPeakDecay     = 0.05; return FlxG.save.data.charterVisPeakDecay; }

// Real FFT-based frequency analysis (replaces the old fake sine-noise approximation)
var visFFTSize:Int = 2048; 
//                   ^^^ samples per FFT, must be a power of two — higher = more frequency resolution, more performance cost.
// low = 512, medium = 1024, high = 2048, ultra = 4096. set any of these values to visFFTSize variable, do not mess up on the number, put the exact number in, or a custom power of two number
var visFFTMinDb:Float = -63.0;
var visFFTMaxDb:Float = -10.0;
var audioAnalyzer:AudioAnalyzer = null;
var _fftLeftSamples:Array<Float> = [];
var _fftRightSamples:Array<Float> = [];
var _fftLeftFreqs:Array<Float> = [];
var _fftRightFreqs:Array<Float> = [];
var _fftLeftLevels:Array<Float> = [];
var _fftRightLevels:Array<Float> = [];

var needsVisualizerReload:Bool = false;
var visReloadNotice:FlxText = null;
var visExperimentalNotice:FlxText = null;
var visMenuButton:UITopMenuButton = null;
var _createdNumBars:Int = 0;
var _createdWaveSamples:Int = 0;
var _lastAppliedVisMode:String = null;
var _lastZoomHundredths:Int = -999999;
var _lastZoomModType:String = null;
var _lastZoomModInterval:Int = -999999;
var _lastZoomTimeSig:Int = -999999;

var visWaveSamples(get, never):Int;         function get_visWaveSamples():Int         { if (FlxG.save.data.charterVisWaveSamples == null)     FlxG.save.data.charterVisWaveSamples     = 64;   return FlxG.save.data.charterVisWaveSamples; }
var visWaveMaxWidth(get, never):Float;      function get_visWaveMaxWidth():Float      { if (FlxG.save.data.charterVisWaveMaxWidth == null)    FlxG.save.data.charterVisWaveMaxWidth    = 100;  return FlxG.save.data.charterVisWaveMaxWidth; }
var visWaveScrollSpeed(get, never):Int;     function get_visWaveScrollSpeed():Int     { if (FlxG.save.data.charterVisWaveScrollSpeed == null) FlxG.save.data.charterVisWaveScrollSpeed = 1;    return FlxG.save.data.charterVisWaveScrollSpeed; }
var visWaveHeatMin(get, never):Float;       function get_visWaveHeatMin():Float       { if (FlxG.save.data.charterVisWaveHeatMin == null)     FlxG.save.data.charterVisWaveHeatMin     = 0.0;  return FlxG.save.data.charterVisWaveHeatMin; }
var visWaveHeatMax(get, never):Float;       function get_visWaveHeatMax():Float       { if (FlxG.save.data.charterVisWaveHeatMax == null)     FlxG.save.data.charterVisWaveHeatMax     = 0.2;  return FlxG.save.data.charterVisWaveHeatMax; }
var visWavePulseAlpha(get, never):Float;    function get_visWavePulseAlpha():Float    { if (FlxG.save.data.charterVisWavePulseAlpha == null)  FlxG.save.data.charterVisWavePulseAlpha  = 0.6;  return FlxG.save.data.charterVisWavePulseAlpha; }
var visWaveDynamicExpand(get, never):Float; function get_visWaveDynamicExpand():Float { if (FlxG.save.data.charterVisWaveDynamicExpand == null) FlxG.save.data.charterVisWaveDynamicExpand = 1.2;  return FlxG.save.data.charterVisWaveDynamicExpand; }

var leftWaveSprite:FlxSprite = null;
var rightWaveSprite:FlxSprite = null;
var visWaveTotalWidth:Float = 0;
var _leftWaveShape:Shape = new Shape();
var _rightWaveShape:Shape = new Shape();

var leftWaveHistory:Array<Float> = [];
var rightWaveHistory:Array<Float> = [];
var _waveHeadIndex:Int = 0;

// note.id order: 0 = left, 1 = down, 2 = up, 3 = right
var noteDirColors:Array<Int> = [0xFFC24BEE, 0xFF00B4FF, 0xFF2BFF3C, 0xFFF9393F]; // purple, blue, green, red
var noteDirPositions:Array<Float> = [0.0, 0.3333, 0.6667, 1.0];
var noteDirFlash:Array<Float> = [0.0, 0.0, 0.0, 0.0];
var noteDirFlashDecay:Float = 0.09;
var noteDirZoneWidth:Float = 0.4;

var visBloomShader:CustomShader = null;
var visBloomMinRadius:Float = 0;
var visBloomMaxRadius:Float = 2;
var visBloomSmoothing:Float = 0.1;
var _bloomAmp:Float = 1.0;

// ---------------------------------------------------- PULSE CHARTER -----------------------------------------------------

var lockWindowSize(get, never):Bool;     function get_lockWindowSize():Bool     { if (FlxG.save.data.charterLockWindowSize == null)   FlxG.save.data.charterLockWindowSize   = false; return FlxG.save.data.charterLockWindowSize; }

var visCamera:FlxCamera;
var visPeakCamera:FlxCamera;
var visStrumsCamera:FlxCamera;
var visStrumsGroup:FlxTypedGroup<FlxSprite> = new FlxTypedGroup<FlxSprite>();
var visStrumLines:Array<Array<FlxSprite>> = [];
var visStrumMeta:Array<Dynamic> = [];
var visNotesGroup:FlxTypedGroup<FlxSprite> = new FlxTypedGroup<FlxSprite>();
var visStrumNoteLists:Array<Array<Dynamic>> = [];
var visStrumWinStart:Array<Int> = [];
var visStrumWinEnd:Array<Int> = [];
var visStrumsPendingRevert:Array<FlxSprite> = [];
var visNoteWindowRefreshTimer:Float = 0;
var visSplashesGroup:FlxTypedGroup<FlxSprite> = new FlxTypedGroup<FlxSprite>();
var visSplashPool:Array<FlxSprite> = [];
var visSplashPoolIndex:Int = 0;
var VIS_SPLASH_POOL_SIZE:Int = 12;
var visNoteColors:Array<String> = ["purple", "blue", "green", "red"]; // matches left, down, up, right
var leftBars:Array<FlxSprite> = [];
var rightBars:Array<FlxSprite> = [];
var leftPeaks:Array<FlxSprite> = [];
var rightPeaks:Array<FlxSprite> = [];
var barScales:Array<Float> = [];
var rightBarScales:Array<Float> = [];
var peakScales:Array<Float> = [];

var stageCamera:FlxCamera;
var camFollow:FlxObject;
var curCameraTarget:Int = 0;
var camMoveTween:FlxTween;
var camZoomTween:FlxTween;
var camHUDZoomTween:FlxTween;
public var defaultCamZoom:Float = Flags.DEFAULT_CAM_ZOOM;
public var defaultHudZoom:Float = Flags.DEFAULT_HUD_ZOOM;
var defaultZoom:Float = Flags.DEFAULT_ZOOM;
var camGameZoomLerp:Float = Flags.DEFAULT_CAM_ZOOM_LERP;
var camGameZoomMult:Float = Flags.DEFAULT_CAM_ZOOM_MULT;
var camHUDZoomLerp:Float = Flags.DEFAULT_HUD_ZOOM_LERP;
var camHUDZoomMult:Float = Flags.DEFAULT_HUD_ZOOM_MULT;
var camZoomLerp:Float = Flags.DEFAULT_ZOOM_LERP;
var visCurrentScrollSpeed:Float = 1;
var visScrollSpeedTween:FlxTween;

var camZooming:Bool = false;
var camZoomingInterval:Float = Flags.DEFAULT_CAM_ZOOM_INTERVAL;
var camZoomingOffset:Float = Flags.DEFAULT_CAM_ZOOM_OFFSET;
var camZoomingEvery:BeatType = BeatType.BEAT;
var camZoomingLastBeat:Float = 0;
var camZoomingStrength:Float = Flags.DEFAULT_CAM_ZOOM_STRENGTH;
var maxCamZoomMult:Float = Flags.MAX_CAMERA_ZOOM_MULT;
var useCamZoomMult:Bool = Flags.USE_CAM_ZOOM_MULT;
var camZoomingMult:Float = Flags.DEFAULT_ZOOM;
var maxCamZoom:Float = Math.NaN;

var nextNoteIndex:Int = 0;
var nextEventLeftIndex:Int = 0;
var nextEventRightIndex:Int = 0;
var _eventsToTrigger:Array<Dynamic> = [];
var _eventsToTriggerRewind:Array<Dynamic> = [];

var transitioningOut:Bool = false;
var currentPulse:Float = 0.0;
var zoomText:FlxText;
var zoomTextShadow:FlxText;
var _wasMusicPlaying:Bool = false;

var camEditorActive:Bool = false;
var camEditorTransitioning:Bool = false;
var camEditorPanLastX:Float = 0;
var camEditorPanLastY:Float = 0;
var camEditorPanning:Bool = false;
var camEditorMouseDown:Bool = false;
var camEditorZoom:Float = 0.0;
var camEditorInfoText:FlxText;
var camEditorInfoTextShadow:FlxText;
var camEditorUIHidden:Bool = false;

function get_maxCamZoom():Float {
	return Math.isNaN(maxCamZoom) ? defaultCamZoom + (camZoomingMult * camGameZoomMult) : maxCamZoom;
}

function postCreate() {
	topMenu[2].childs[0].onSelect = _chart_playtest_override;
	topMenu[2].childs[1].onSelect = _chart_playtest_here_override;
	topMenu[2].childs[3].onSelect = _chart_playtest_opponent_override;
	topMenu[2].childs[4].onSelect = _chart_playtest_opponent_here_override;

	var visMenuChilds = [
		{ label: "Style: Bars", onSelect: _vis_style_bars },
		{ label: "Style: Waveform", onSelect: _vis_style_waveform },
		null,
		{ label: "Visualizer Settings...", onSelect: _vis_open_settings }
	];
	topMenu.push({ label: "Visualizer", childs: visMenuChilds });

	var visMenuX:Float = 0;
	for (m in topMenuSpr.members) visMenuX += m.bWidth;
	visMenuButton = new UITopMenuButton(visMenuX, 0, topMenuSpr, "Visualizer", visMenuChilds);
	topMenuSpr.members.push(visMenuButton);

	visReloadNotice = new FlxText(20, FlxG.height - 24, 500, "Press 'F5' to reload the state to apply the changed settings");
	visReloadNotice.setFormat(null, 12, 0xFFFFFF00, "left");
	visReloadNotice.scrollFactor.set(0, 0);
	visReloadNotice.cameras = [uiCamera];
	visReloadNotice.visible = false;
	add(visReloadNotice);

	visExperimentalNotice = new FlxText(FlxG.width - 410, FlxG.height - 20, 400, "Experimental, Everything is subject to change");
	visExperimentalNotice.setFormat(null, 12, 0xFFFFFFFF, "right");
	visExperimentalNotice.scrollFactor.set(0, 0);
	visExperimentalNotice.cameras = [uiCamera];
	visExperimentalNotice.alpha = 0.1;
	add(visExperimentalNotice);

	remove(charterBG);
	charterCamera.bgColor = 0;

	stageCamera = new FlxCamera();
	stageCamera.bgColor = 0;
	FlxG.cameras.insert(stageCamera, 0, false);

	visStrumsCamera = new FlxCamera();
	visStrumsCamera.bgColor = 0;
	visStrumsCamera.alpha = visCameraAlpha;
	visStrumsCamera.zoom = defaultHudZoom;
	FlxG.cameras.insert(visStrumsCamera, 1, false);

	visCamera = new FlxCamera();
	visCamera.bgColor = 0;
	visCamera.alpha = visCameraAlpha;
	FlxG.cameras.insert(visCamera, 2, false);

	visPeakCamera = new FlxCamera();
	visPeakCamera.bgColor = 0;
	visPeakCamera.alpha = visCameraAlpha;
	FlxG.cameras.insert(visPeakCamera, 3, false);

	visBloomShader = new CustomShader('bloom');
	visBloomShader.uRadius = visBloomMinRadius;
	visCamera.addShader(visBloomShader);



    add(visStrumsGroup);
    add(visNotesGroup);
    add(visSplashesGroup);
    _rebuildVisStrums();

    {
        var slotH:Int = Math.floor(FlxG.height / visNumBars);
        var barH:Int = Std.int(slotH - visBarGap);
        var peakH:Int = barH > 2 ? barH - 2 : barH;
        var mw:Int = Std.int(visMaxBarWidth);
        _createdNumBars = visNumBars;

        for (i in 0...visNumBars) {
            var y:Int = i * slotH;

            var lb = new FlxSprite(0, y).makeGraphic(mw, barH, 0xFFFFFFFF);
            lb.color = visColor;
            lb.origin.set(0, 0);
            lb.scale.x = 0.01;
            lb.cameras = [visCamera];
            add(lb);
            leftBars.push(lb);

            var rb = new FlxSprite(FlxG.width - mw, y).makeGraphic(mw, barH, 0xFFFFFFFF);
            rb.color = visColor;
            rb.origin.set(mw, 0);
            rb.scale.x = 0.01;
            rb.cameras = [visCamera];
            add(rb);
            rightBars.push(rb);

            var lp = new FlxSprite(0, y + 1).makeGraphic(3, peakH, 0xFFFFFFFF);
            lp.color = 0xFFFFFFFF;
            lp.alpha = 0;
            lp.cameras = [visPeakCamera];
            add(lp);
            leftPeaks.push(lp);

            var rp = new FlxSprite(FlxG.width - 3, y + 1).makeGraphic(3, peakH, 0xFFFFFFFF);
            rp.color = 0xFFFFFFFF;
            rp.alpha = 0;
            rp.cameras = [visPeakCamera];
            add(rp);
            rightPeaks.push(rp);

            barScales.push(0.0);
            rightBarScales.push(0.0);
            peakScales.push(0.0);
        }
    }

    {
        var mw:Int = Std.int(visWaveMaxWidth);
        var totalW:Int = Std.int(mw * (1 + visWaveDynamicExpand));
        visWaveTotalWidth = totalW;

        leftWaveSprite = new FlxSprite(0, 0).makeGraphic(totalW, FlxG.height, 0x00000000, true);
        leftWaveSprite.cameras = [visCamera];
        add(leftWaveSprite);

        rightWaveSprite = new FlxSprite(FlxG.width - totalW, 0).makeGraphic(totalW, FlxG.height, 0x00000000, true);
        rightWaveSprite.cameras = [visCamera];
        add(rightWaveSprite);

        _createdWaveSamples = visWaveSamples;
        _waveHeadIndex = 0;
        for (i in 0...visWaveSamples) {
            leftWaveHistory.push(0.0);
            rightWaveHistory.push(0.0);
        }
    }

    _updateVisModeUI();

    camFollow = new FlxObject(0, 0, 2, 2);
	add(camFollow);

	zoomTextShadow = new FlxText(1, FlxG.height - 21, FlxG.width, "Zoom: 1.00");
	zoomTextShadow.setFormat(null, 14, 0xFF000000, "center");
	zoomTextShadow.scrollFactor.set(0, 0);
	zoomTextShadow.cameras = [uiCamera];
	zoomTextShadow.alpha = 0.7;
	add(zoomTextShadow);

	zoomText = new FlxText(0, FlxG.height - 22, FlxG.width, "Zoom: 1.00");
	zoomText.setFormat(null, 14, 0xFFFFFFFF, "center");
	zoomText.scrollFactor.set(0, 0);
	zoomText.cameras = [uiCamera];
	zoomText.alpha = 0.7;
	add(zoomText);

	camEditorInfoTextShadow = new FlxText(11, 1, FlxG.width - 20, "");
	camEditorInfoTextShadow.setFormat(null, 15, 0xFF000000, "left");
	camEditorInfoTextShadow.scrollFactor.set(0, 0);
	camEditorInfoTextShadow.cameras = [uiCamera];
	camEditorInfoTextShadow.visible = false;
	add(camEditorInfoTextShadow);

	camEditorInfoText = new FlxText(10, 0, FlxG.width - 20, "");
	camEditorInfoText.setFormat(null, 15, 0xFFFFFFFF, "left");
	camEditorInfoText.scrollFactor.set(0, 0);
	camEditorInfoText.cameras = [uiCamera];
	camEditorInfoText.visible = false;
	add(camEditorInfoText);

	if (PLAY_CHARTER_TRANSITION) {
		uiCamera.alpha = 0;
		charterCamera.alpha = 0;
		visCamera.alpha = 0;
		visPeakCamera.alpha = 0;
		visStrumsCamera.alpha = 0;
		stageCamera.alpha = 0;
		FlxTween.tween(charterCamera, {alpha: 1}, 1, {ease: FlxEase.quintOut});
		FlxTween.tween(uiCamera, {alpha: 1}, 1, {ease: FlxEase.quintOut});
		FlxTween.tween(visCamera, {alpha: visCameraAlpha}, 1, {ease: FlxEase.quintOut});
		FlxTween.tween(visPeakCamera, {alpha: visCameraAlpha}, 1, {ease: FlxEase.quintOut});
		FlxTween.tween(visStrumsCamera, {alpha: visCameraAlpha}, 1, {ease: FlxEase.quintOut});
		FlxTween.tween(stageCamera, {alpha: 1}, 1, {ease: FlxEase.quintOut});
	}
	PLAY_CHARTER_TRANSITION = false;
	camZoomingInterval = PlayState.SONG.meta.beatsPerMeasure != null ? PlayState.SONG.meta.beatsPerMeasure : 4;
	
    reloadStage(true);
}

function destroy() {
	FlxG.animationTimeScale = 1;
	FlxG.cameras.reset();
	if (stageCamera != null) stageCamera.destroy();
    if (visCamera != null) visCamera.destroy();
    if (visPeakCamera != null) visPeakCamera.destroy();
    if (visStrumsCamera != null) visStrumsCamera.destroy();
}

function clearStage() {
	if (stage != null) {
		for (obj in stage.stageSprites) {
			remove(obj);
			obj.destroy();
		}
		remove(stage);
		stage.destroy();
		stage = null;
	}

	for (grp in characterGroups) {
		for (char in grp) {
			remove(char);
			char.destroy();
		}
	}
	characterGroups = [];
	characterGroupData = [];
}

function reloadStage(firstLoad:Bool) {
	if (!firstLoad) clearStage();

	curStage = (chart.stage == null || StringTools.trim(chart.stage) == "") ? "stage" : chart.stage;
	stage = new Stage(curStage);

	for (obj in stage.stageSprites) obj.cameras = [stageCamera];
	add(stage);

	if (stage.stageXML.exists("startCamPosX")) {
		var parsedX = Std.parseFloat(stage.stageXML.get("startCamPosX"));
		if (!Math.isNaN(parsedX)) camFollow.x = parsedX;
	}
	if (stage.stageXML.exists("startCamPosY")) {
		var parsedY = Std.parseFloat(stage.stageXML.get("startCamPosY"));
		if (!Math.isNaN(parsedY)) camFollow.y = parsedY;
	}
	if (stage.stageXML.exists("zoom")) {
		var parsedZoom = Std.parseFloat(stage.stageXML.get("zoom"));
		if (!Math.isNaN(parsedZoom)) defaultCamZoom = parsedZoom;
	}

	stageCamera.follow(camFollow, 0x00, 0.04);
	stageCamera.zoom = defaultCamZoom;
	for (i => strumLineGrp in strumLines.members) {
		var strumLine = strumLineGrp.strumLine;
		if (strumLine == null) continue;
		var chars:Array<Character> = [];
		var charPosName:String = strumLine.position == null ?
			(switch(strumLine.type) {
				case 0: "dad";
				case 1: "boyfriend";
				case 2: "girlfriend";
				default: "dad";
			}) : strumLine.position;
		if (strumLine.characters != null) {
			for (k => charName in strumLine.characters) {
				var isFlipped = stage.isCharFlipped(stage.characterPoses[charName] != null ? charName : charPosName, strumLine.type == 1);
				var char = new Character(0, 0, charName, isFlipped, true, true);
				stage.applyCharStuff(char, charPosName, k);
				char.cameras = [stageCamera];
				chars.push(char);
			}
		}
		
		characterGroups.push(chars);
		characterGroupData.push({
			animSuffix: "",
			lastHit: { time: 0, endTime: 0, dir: -1, animSuffix: "" },
			characterList: Std.string(strumLine.characters)
		});
	}

	if (firstLoad) {
		if (PlayState.smoothTransitionData != null && PlayState.smoothTransitionData.stage == curStage) {
			stageCamera.scroll.set(PlayState.smoothTransitionData.camX, PlayState.smoothTransitionData.camY);
			stageCamera.zoom = PlayState.smoothTransitionData.camZoom;
			MusicBeatState.skipTransIn = true;
			camFollow.setPosition(PlayState.smoothTransitionData.camFollowX, PlayState.smoothTransitionData.camFollowY);
		} else {
			stageCamera.focusOn(camFollow.getPosition(FlxPoint.weak()));
		}
		PlayState.smoothTransitionData = null;
	}
}

function _vis_style_bars(_) {
	FlxG.save.data.charterVisMode = "bars";
	_updateVisModeUI();
}

function _vis_style_waveform(_) {
	FlxG.save.data.charterVisMode = "waveform";
	_updateVisModeUI();
}

function _vis_open_settings(_) {
	var vars:Map<String, Dynamic> = [
		"oldNumBars"        => visNumBars,
		"oldMaxBarWidth"    => visMaxBarWidth,
		"oldBarGap"         => visBarGap,
		"oldBarSpeed"       => visSpeed,
		"oldHeatMin"        => visHeatMin,
		"oldHeatMax"        => visHeatMax,
		"oldPulseAlpha"     => visPulseAlpha,
		"oldDynamicExpand"  => visDynamicExpand,
		"oldPeakDecay"      => visPeakDecay,

		"oldWaveSamples"       => visWaveSamples,
		"oldWaveMaxWidth"      => visWaveMaxWidth,
		"oldWaveScrollSpeed"   => visWaveScrollSpeed,
		"oldWaveHeatMin"       => visWaveHeatMin,
		"oldWaveHeatMax"       => visWaveHeatMax,
		"oldWavePulseAlpha"    => visWavePulseAlpha,
		"oldWaveDynamicExpand" => visWaveDynamicExpand,

		"oldNoteHitColor"  => noteHitColorEnabled,
		"oldCamAlpha"      => visCameraAlpha,
		"oldPlaytestAlpha" => charterPlaytestAlpha,

		"markNeedsReload" => function() { needsVisualizerReload = true; }
	];
	FlxG.state.openSubState(new UISoftcodedWindow("charter/visualizerSettings", vars));
}

function _updateVisModeUI() {
	var mode:String = visMode;
	if (mode == _lastAppliedVisMode) return;
	_lastAppliedVisMode = mode;

	var isWave:Bool = mode == "waveform";

	for (lb in leftBars) lb.visible = !isWave;
	for (rb in rightBars) rb.visible = !isWave;
	for (lp in leftPeaks) lp.visible = !isWave;
	for (rp in rightPeaks) rp.visible = !isWave;
	if (leftWaveSprite != null) leftWaveSprite.visible = isWave;
	if (rightWaveSprite != null) rightWaveSprite.visible = isWave;
}

function _rebuildVisStrums() {
	for (arr in visStrumLines) for (s in arr) { visStrumsGroup.remove(s); s.destroy(); }
	visStrumLines = [];
	visStrumMeta = [];
	visStrumsPendingRevert = [];
	visNoteWindowRefreshTimer = 0;

	if (visScrollSpeedTween != null) visScrollSpeedTween.cancel();
	visCurrentScrollSpeed = PlayState.SONG != null && PlayState.SONG.scrollSpeed != null ? PlayState.SONG.scrollSpeed : 1;

	if (visSplashPool.length == 0) _buildSplashPool();

	if (PlayState.SONG == null || PlayState.SONG.strumLines == null) return;

	var strumAnimPrefix = ["left", "down", "up", "right"];

	for (sl in PlayState.SONG.strumLines) {
		if (sl == null || sl.visible == false) {
			visStrumLines.push([]);
			visStrumMeta.push(null);
			continue;
		}

		var keyCount:Int   = sl.keyCount     == null ? 4 : sl.keyCount;
		var scale:Float    = sl.strumScale   == null ? 1 : sl.strumScale;
		var spacing:Float  = sl.strumSpacing == null ? 1 : sl.strumSpacing;
		var scrollSpeedOverride:Null<Float> = sl.scrollSpeed;
		var isPlayer:Bool = sl.type == 1;

		var strOffset:Float = sl.strumLinePos != null ? sl.strumLinePos : (sl.type == 1 ? 0.75 : 0.25);
		var xStart:Float = StrumLine.calculateStartingXPos(strOffset, scale, spacing, keyCount);
		if (sl.strumPos != null && sl.strumPos[0] != 0) xStart = sl.strumPos[0];

		var hudY:Float = sl.strumPos != null ? sl.strumPos[1] : 50;

		var sprites:Array<FlxSprite> = [];
		var slIndexLocal:Int = visStrumLines.length;

		for (i in 0...keyCount) {
			var strum = new FlxSprite();
			strum.frames = Paths.getFrames("GameUI/default");
			strum.setGraphicSize(Std.int((strum.width * Flags.DEFAULT_NOTE_SCALE) * scale));
			strum.updateHitbox();

			var animPrefix = strumAnimPrefix[i % 4];
			strum.animation.addByPrefix('static', 'arrow${animPrefix.toUpperCase()}');
			strum.animation.addByPrefix('confirm', '${animPrefix} confirm', 24, false);
			strum.animation.callback = function(name:String, frameNumber:Int, frameIndex:Int) {
				strum.centerOffsets();
			};
			strum.animation.finishCallback = function(name:String) {
				if (name == "confirm") visStrumsPendingRevert.push(strum);
			};
			strum.animation.play('static');
			strum.centerOffsets();

			strum.x = xStart + (Note.swagWidth * scale * spacing * i);
			strum.y = hudY + (Note.swagWidth * 0.5) - (Note.swagWidth * scale * 0.5);
			strum.alpha = 0.5;
			strum.cameras = [visStrumsCamera];

			visStrumsGroup.add(strum);
			sprites.push(strum);
		}
		visStrumLines.push(sprites);
		var scrollSpeedEstimate:Float = scrollSpeedOverride != null ? scrollSpeedOverride : visCurrentScrollSpeed;
		var windowMs:Float = Math.min(6000, ((FlxG.height + 700) / (0.45 * Math.max(0.1, scrollSpeedEstimate))) + 1500);
		visStrumMeta.push({
			keyCount: keyCount,
			scale: scale,
			scrollSpeedOverride: scrollSpeedOverride,
			isPlayer: isPlayer,
			windowMs: windowMs
		});
	}

	_rebuildVisNotes();
}

function _rebuildVisNotes() {
	for (list in visStrumNoteLists) {
		for (n in list) {
			if (n.head != null) { visNotesGroup.remove(n.head, true); n.head.destroy(); }
			if (n.piece != null) { visNotesGroup.remove(n.piece, true); n.piece.destroy(); }
			if (n.cap != null) { visNotesGroup.remove(n.cap, true); n.cap.destroy(); }
		}
	}
	visStrumNoteLists = [];
	visStrumWinStart = [];
	visStrumWinEnd = [];

	if (PlayState.SONG == null || PlayState.SONG.strumLines == null) return;

	for (slIndex in 0...PlayState.SONG.strumLines.length) {
		var sl = PlayState.SONG.strumLines[slIndex];
		var meta = visStrumMeta[slIndex];
		var strums = visStrumLines[slIndex];

		if (sl == null || sl.notes == null || meta == null || strums == null) {
			visStrumNoteLists.push([]);
			visStrumWinStart.push(0);
			visStrumWinEnd.push(0);
			continue;
		}

		var noteList:Array<Dynamic> = [];

		for (note in sl.notes) {
			var laneID:Int = note.id % meta.keyCount;
			var strum = strums[laneID];
			if (strum == null) continue;

			var color:String = visNoteColors[note.id % 4];
			var sLen:Float = note.sLen == null ? 0 : note.sLen;
			var hasSustain:Bool = sLen > 50;

			var head = new FlxSprite();
			head.frames = Paths.getFrames("GameUI/default");
			head.animation.addByPrefix('idle', '${color}0');
			head.animation.play('idle');
			head.setGraphicSize(Std.int((head.width * Flags.DEFAULT_NOTE_SCALE) * meta.scale));
			head.updateHitbox();
			head.cameras = [visStrumsCamera];
			head.exists = false;
			visNotesGroup.add(head);

			var piece:FlxSprite = null;
			var cap:FlxSprite = null;
			var pieceNaturalHeight:Float = 0;
			var pieceWidthScaled:Float = 0;
			var sustainHeightFull:Float = 0;

			if (hasSustain) {
				var pieceFrame = '${color} hold piece0';
				var capFrame = color == "purple" ? "pruple end hold0" : '${color} hold end0';

				piece = new FlxSprite();
				piece.frames = Paths.getFrames("GameUI/default");
				piece.animation.addByPrefix('idle', pieceFrame);
				piece.animation.play('idle');
				piece.antialiasing = true;
				piece.scale.x = meta.scale;
				pieceNaturalHeight = piece.frameHeight;
				var initialScrollSpeed:Float = meta.scrollSpeedOverride != null ? meta.scrollSpeedOverride : visCurrentScrollSpeed;
				sustainHeightFull = sLen * 0.45 * initialScrollSpeed;
				piece.scale.y = Math.max(0.001, sustainHeightFull / pieceNaturalHeight);
				piece.updateHitbox(); 
				pieceWidthScaled = piece.width; 
				piece.origin.set(0, 0);
				piece.offset.set(0, 0);
				piece.cameras = [visStrumsCamera];
				piece.exists = false;
				visNotesGroup.add(piece);

				cap = new FlxSprite();
				cap.frames = Paths.getFrames("GameUI/default");
				cap.animation.addByPrefix('idle', capFrame);
				cap.animation.play('idle');
				cap.antialiasing = true;
				cap.scale.set(meta.scale, meta.scale);
				cap.updateHitbox();
				cap.cameras = [visStrumsCamera];
				cap.exists = false;
				visNotesGroup.add(cap);
			}

			noteList.push({
				sl: slIndex,
				lane: laneID,
				id: note.id,
				color: color,
				time: note.time,
				sLen: sLen,
				hasSustain: hasSustain,
				pieceNaturalHeight: pieceNaturalHeight,
				pieceWidthScaled: pieceWidthScaled,
				scrollSpeedOverride: meta.scrollSpeedOverride,
				isPlayer: meta.isPlayer,
				strum: strum,
				head: head,
				piece: piece,
				cap: cap,
				hit: false
			});
		}

		noteList.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));

		visStrumNoteLists.push(noteList);
		visStrumWinStart.push(0);
		visStrumWinEnd.push(0);
	}
}

function _deactivateVisNote(n:Dynamic, songPos:Float) {
	n.head.exists = false;
	if (n.piece != null) n.piece.exists = false;
	if (n.cap != null) n.cap.exists = false;
	if (n.hit && songPos < n.time) n.hit = false;
}

function _processVisNote(n:Dynamic, songPos:Float) {
	var scrollSpeed:Float = n.scrollSpeedOverride != null ? n.scrollSpeedOverride : visCurrentScrollSpeed;
	var headOffset:Float = (n.time - songPos) * 0.45 * scrollSpeed;
	var headY:Float = n.strum.y + headOffset;
	var anchorY:Float = n.strum.y + n.head.height * 0.5;

	n.head.x = n.strum.x;
	n.head.y = headY;

	if (n.piece != null || n.cap != null) {
		var sustainHeightFull:Float = n.sLen * 0.45 * scrollSpeed;
		var pieceTopNatural:Float = headY + n.head.height * 0.5;
		var pieceBottomY:Float = pieceTopNatural + sustainHeightFull;

		if (n.piece != null) {

			var clippedTop:Float = Math.max(pieceTopNatural, anchorY);
			var visibleHeight:Float = pieceBottomY - clippedTop;

			if (visibleHeight > 1) {
				n.piece.scale.y = visibleHeight / n.pieceNaturalHeight;
				n.piece.x = n.strum.x + (n.strum.width - n.pieceWidthScaled) * 0.5;
				n.piece.y = clippedTop;
				n.piece.exists = true;
			} else {
				n.piece.exists = false;
			}
		}

		if (n.cap != null) {
			var capReached:Bool = pieceBottomY <= anchorY;
			n.cap.x = n.strum.x + (n.strum.width - n.cap.width) * 0.5;
			n.cap.y = pieceBottomY;
			n.cap.exists = !capReached;
		}
	}

	var onScreen:Bool = headOffset > -400 && headOffset < FlxG.height + 400;
	n.head.visible = onScreen && !n.hit;

	if (!n.hit && songPos >= n.time) {
		n.hit = true;
		n.strum.animation.play("confirm", true);
		if (n.isPlayer) _spawnHitSplash(n.strum, n.color);
	} else if (n.hit && songPos < n.time) {

		n.hit = false;
	}
}

function _updateVisNotes(elapsed:Float) {
	if (visStrumsPendingRevert.length > 0) {
		for (s in visStrumsPendingRevert) s.animation.play("static");
		visStrumsPendingRevert = [];
	}

	if (PlayState.SONG == null) return;
	var songPos:Float = Conductor.songPosition;

	visNoteWindowRefreshTimer -= elapsed;
	var refreshWindow:Bool = visNoteWindowRefreshTimer <= 0;
	if (refreshWindow) visNoteWindowRefreshTimer = 1.0;

	for (slIndex in 0...visStrumNoteLists.length) {
		var list = visStrumNoteLists[slIndex];
		if (list == null || list.length == 0) continue;

		var meta = visStrumMeta[slIndex];
		var windowMs:Float = meta != null ? meta.windowMs : 2500;

		if (refreshWindow) {
			var start:Int = visStrumWinStart[slIndex];
			var end:Int = visStrumWinEnd[slIndex];


			while (start < end && (list[start].time + list[start].sLen) < songPos - windowMs) {
				_deactivateVisNote(list[start], songPos);
				start++;
			}

			while (start > 0 && (list[start - 1].time + list[start - 1].sLen) >= songPos - windowMs) {
				start--;
			}

			while (end < list.length && list[end].time - songPos < windowMs) {
				end++;
			}

			while (end > start && (list[end - 1].time - songPos) >= windowMs) {
				end--;
				_deactivateVisNote(list[end], songPos);
			}

			visStrumWinStart[slIndex] = start;
			visStrumWinEnd[slIndex] = end;
		}

		var start = visStrumWinStart[slIndex];
		var end = visStrumWinEnd[slIndex];
		for (idx in start...end) {
			var n = list[idx];
			n.head.exists = true;
			_processVisNote(n, songPos);
		}
	}
}

function _buildSplashPool() {
	for (s in visSplashPool) { visSplashesGroup.remove(s, true); s.destroy(); }
	visSplashPool = [];
	visSplashPoolIndex = 0;

	var frames = Paths.getFrames("GameUI/splashes/default");

	for (i in 0...VIS_SPLASH_POOL_SIZE) {
		var splash = new FlxSprite();
		splash.frames = frames;

		for (variant in 1...3) {
			for (c in visNoteColors) {
				splash.animation.addByPrefix('splash_${variant}_${c}', 'note impact ${variant} ${c}', 24, false);
			}
		}

		splash.antialiasing = true;
		splash.cameras = [visStrumsCamera];
		splash.alpha = 0;
		splash.exists = false;

		splash.animation.finishCallback = function(name:String) {
			splash.alpha = 0;
			splash.exists = false;
		};

		visSplashesGroup.add(splash);
		visSplashPool.push(splash);
	}
}

function _spawnHitSplash(strum:FlxSprite, color:String) {
	if (visSplashPool.length == 0) return;

	var splash = visSplashPool[visSplashPoolIndex];
	visSplashPoolIndex = (visSplashPoolIndex + 1) % visSplashPool.length;

	var variant:Int = FlxG.random.int(1, 2);
	splash.animation.play('splash_${variant}_${color}', true);

	splash.setGraphicSize(Std.int(strum.width * 1.8));
	splash.updateHitbox();
	splash.x = strum.x + strum.width * 0.5 - splash.width * 0.5;
	splash.y = strum.y + strum.height * 0.5 - splash.height * 0.5;
	splash.alpha = 0.9;
	splash.exists = true;
}

function update(elapsed:Float) {
	if (FlxG.keys.justPressed.R || FlxG.keys.justPressed.F5) {
		clearStage();
		reloadStage(false);
		needsVisualizerReload = false;
		_rebuildVisStrums();
		return;
	}

	if (visReloadNotice != null) visReloadNotice.visible = needsVisualizerReload;

	_updateVisModeUI();
	_updateVisNotes(elapsed);

	var doReload = false;
	var stageName = (chart.stage == null || StringTools.trim(chart.stage) == "") ? "stage" : chart.stage;
	if (curStage != stageName || gridBackdrops.strumlinesAmount != characterGroupData.length) {
		doReload = true;
	} else {
		for (i => data in characterGroupData) {
			if (strumLines.members[i] == null || data.characterList != Std.string(strumLines.members[i].strumLine.characters)) {
				doReload = true;
				break;
			}
		}
	}

	if (doReload) reloadStage(false);

    if (leftBars.length > 0) {
        var ampLeft:Float = 0.0;
        var ampRight:Float = 0.0;
        if (FlxG.sound.music != null && FlxG.sound.music.playing) {
            ampLeft  = FlxG.sound.music.amplitudeLeft;
            ampRight = FlxG.sound.music.amplitudeRight;
        }

        var loudness:Float = ampLeft > ampRight ? ampLeft : ampRight;
        if (loudness > 1) loudness = 1;
        _bloomAmp = CoolUtil.fpsLerp(_bloomAmp, loudness, visBloomSmoothing);

        if (visMode == "waveform") {
            var waveLen:Int = leftWaveHistory.length;
            for (s in 0...visWaveScrollSpeed) {
                leftWaveHistory[_waveHeadIndex] = ampLeft;
                rightWaveHistory[_waveHeadIndex] = ampRight;
                _waveHeadIndex = (_waveHeadIndex + 1) % waveLen;
            }
        }

        if (visBloomShader != null) {
            visBloomShader.uRadius = visBloomMinRadius + (visBloomMaxRadius - visBloomMinRadius) * _bloomAmp;
        }

        if (visMode == "bars") {
            var _sr:Int = (visColor >> 16) & 0xFF;
            var _sg:Int = (visColor >> 8)  & 0xFF;
            var _sb:Int =  visColor        & 0xFF;

            if (FlxG.sound.music != null && FlxG.sound.music.playing) {
                if (audioAnalyzer == null) audioAnalyzer = new AudioAnalyzer(FlxG.sound.music, visFFTSize, false);
                else audioAnalyzer.sound = FlxG.sound.music;

                var samplePos:Float = FlxG.sound.music.time;
                audioAnalyzer.getSamples(samplePos, visFFTSize, false, 0, 1.0, _fftLeftSamples);
                audioAnalyzer.getSamples(samplePos, visFFTSize, false, 1, 1.0, _fftRightSamples);

                AudioAnalyzer.getFrequenciesFromSamples(_fftLeftSamples, visFFTSize, false, _fftLeftFreqs);
                AudioAnalyzer.getFrequenciesFromSamples(_fftRightSamples, visFFTSize, false, _fftRightFreqs);

                var sr:Int = audioAnalyzer.buffer.sampleRate;
                AudioAnalyzer.getLevelsFromFrequencies(_fftLeftFreqs, sr, _createdNumBars, _fftLeftLevels, 0.0, visFFTMinDb, visFFTMaxDb);
                AudioAnalyzer.getLevelsFromFrequencies(_fftRightFreqs, sr, _createdNumBars, _fftRightLevels, 0.0, visFFTMinDb, visFFTMaxDb);
            }

            var anyFlashActive:Bool = false;
            if (noteHitColorEnabled) {
                for (d in 0...noteDirFlash.length) {
                    if (noteDirFlash[d] > 0.0) { anyFlashActive = true; break; }
                }
            }

            for (i in 0..._createdNumBars) {
                var lb = leftBars[i];
                var rb = rightBars[i];
                var lp = leftPeaks[i];
                var rp = rightPeaks[i];

                var targetL:Float = 0.0;
                var targetR:Float = 0.0;
                if (ampLeft > 0.015 && _fftLeftLevels[i] != null)
                    targetL = _fftLeftLevels[i];
                if (ampRight > 0.015 && _fftRightLevels[i] != null)
                    targetR = _fftRightLevels[i];
                if (targetL > 1) targetL = 1;
                if (targetR > 1) targetR = 1;

                if (targetL > barScales[i])
                    barScales[i] = CoolUtil.fpsLerp(barScales[i], targetL, visSpeed);
                else
                    barScales[i] = CoolUtil.fpsLerp(barScales[i], targetL, 0.2);

                if (targetR > rightBarScales[i])
                    rightBarScales[i] = CoolUtil.fpsLerp(rightBarScales[i], targetR, visSpeed);
                else
                    rightBarScales[i] = CoolUtil.fpsLerp(rightBarScales[i], targetR, 0.2);

                var lDynMult:Float = 1.0 + (barScales[i] * ampLeft * visDynamicExpand);
                var rDynMult:Float = 1.0 + (rightBarScales[i] * ampRight * visDynamicExpand);
                lb.scale.x = barScales[i] * lDynMult;
                rb.scale.x = rightBarScales[i] * rDynMult;

                var amplitude:Float = (ampLeft + ampRight) * 0.5;
                var heat:Float = visHeatMin + barScales[i] * (visHeatMax - visHeatMin);
                if (heat > 1) heat = 1;
                var hr:Int = Std.int(_sr + (255 - _sr) * heat);
                var hg:Int = Std.int(_sg + (255 - _sg) * heat);
                var hb:Int = Std.int(_sb + (255 - _sb) * heat);

                var barPos:Float = _createdNumBars > 1 ? i / (_createdNumBars - 1) : 0.5;
                var flashR:Float = 0.0, flashG:Float = 0.0, flashB:Float = 0.0, flashW:Float = 0.0;
                if (anyFlashActive) {
                    for (d in 0...noteDirFlash.length) {
                        var fw:Float = noteDirFlash[d];
                        if (fw <= 0.0) continue;
                        var proximity:Float = 1.0 - Math.abs(barPos - noteDirPositions[d]) / noteDirZoneWidth;
                        if (proximity <= 0) continue;
                        var w:Float = proximity * fw;
                        var dc:Int = noteDirColors[d];
                        flashR += ((dc >> 16) & 0xFF) * w;
                        flashG += ((dc >> 8) & 0xFF) * w;
                        flashB += (dc & 0xFF) * w;
                        flashW += w;
                    }
                }

                if (flashW > 0) {
                    var mixR:Float = flashR / flashW;
                    var mixG:Float = flashG / flashW;
                    var mixB:Float = flashB / flashW;
                    var blend:Float = flashW > 1 ? 1 : flashW;
                    hr = Std.int(hr + (mixR - hr) * blend);
                    hg = Std.int(hg + (mixG - hg) * blend);
                    hb = Std.int(hb + (mixB - hb) * blend);
                }

                var heatColor:Int = 0xFF000000 | (hr << 16) | (hg << 8) | hb;
                lb.color = heatColor;
                rb.color = heatColor;

                var barAlpha:Float = visHeatMin + barScales[i] * (visHeatMax - visHeatMin) + currentPulse;
                if (flashW > 0) barAlpha += flashW * visPulseAlpha;
                if (barAlpha < visHeatMin) barAlpha = visHeatMin;
                if (barAlpha > 1) barAlpha = 1;
                lb.alpha = barAlpha;
                rb.alpha = barAlpha;

                var lVisual:Float = barScales[i] * lDynMult;
                var rVisual:Float = rightBarScales[i] * rDynMult;
                var maxVisual:Float = lVisual > rVisual ? lVisual : rVisual;

                if (maxVisual >= peakScales[i])
                    peakScales[i] = maxVisual;

                peakScales[i] = Math.max(0, peakScales[i] - visPeakDecay * elapsed * 60);

                var peakX:Float = peakScales[i] * visMaxBarWidth;
                lp.x = peakX - 3;
                lp.alpha = peakScales[i] > 0.02 ? 0.7 : 0;
                lp.color = heatColor;
                rp.x = FlxG.width - peakX;
                rp.alpha = lp.alpha;
                rp.color = heatColor;
            }
        }

        if (visMode == "waveform") {
            var mw:Float = visWaveMaxWidth;
            var tw:Float = visWaveTotalWidth;

            var waveColor:Int = visColor;
            var totalFlash:Float = 0.0;
            if (noteHitColorEnabled) {
                var fr:Float = 0.0, fg:Float = 0.0, fb:Float = 0.0;
                for (d in 0...noteDirFlash.length) {
                    var fw:Float = noteDirFlash[d];
                    if (fw <= 0.0) continue;
                    var dc:Int = noteDirColors[d];
                    fr += ((dc >> 16) & 0xFF) * fw;
                    fg += ((dc >> 8) & 0xFF) * fw;
                    fb += (dc & 0xFF) * fw;
                    totalFlash += fw;
                }
                if (totalFlash > 0) {
                    var mixR:Float = fr / totalFlash, mixG:Float = fg / totalFlash, mixB:Float = fb / totalFlash;
                    var blend:Float = totalFlash > 1 ? 1 : totalFlash;
                    var vr:Int = (visColor >> 16) & 0xFF, vg:Int = (visColor >> 8) & 0xFF, vb:Int = visColor & 0xFF;
                    var nr:Int = Std.int(vr + (mixR - vr) * blend);
                    var ng:Int = Std.int(vg + (mixG - vg) * blend);
                    var nb:Int = Std.int(vb + (mixB - vb) * blend);
                    waveColor = 0xFF000000 | (nr << 16) | (ng << 8) | nb;
                }
            }

            var waveAlpha:Float = visWaveHeatMin + loudness * (visWaveHeatMax - visWaveHeatMin) + currentPulse;
            if (totalFlash > 0) waveAlpha += totalFlash * visWavePulseAlpha;
            if (waveAlpha < visWaveHeatMin) waveAlpha = visWaveHeatMin;
            if (waveAlpha > 1) waveAlpha = 1;
            leftWaveSprite.alpha = waveAlpha;
            rightWaveSprite.alpha = waveAlpha;

            var rowH:Float = FlxG.height / _createdWaveSamples;

            _leftWaveShape.graphics.clear();
            _leftWaveShape.graphics.beginFill(waveColor, 1);
            _leftWaveShape.graphics.moveTo(0, 0);
            for (i in 0..._createdWaveSamples) {
                var sample:Float = leftWaveHistory[(_waveHeadIndex + i) % _createdWaveSamples];
                if (sample < 0) sample = 0;
                if (sample > 1) sample = 1;
                var dynMult:Float = 1.0 + (sample * sample * visWaveDynamicExpand);
                var px:Float = sample * dynMult * mw;
                if (px > tw) px = tw;
                var py:Float = i * rowH + rowH / 2;
                _leftWaveShape.graphics.lineTo(px, py);
            }
            _leftWaveShape.graphics.lineTo(0, FlxG.height);
            _leftWaveShape.graphics.endFill();

            leftWaveSprite.pixels.lock();
            leftWaveSprite.pixels.fillRect(leftWaveSprite.pixels.rect, 0x00000000);
            leftWaveSprite.pixels.draw(_leftWaveShape);
            leftWaveSprite.pixels.unlock();
            leftWaveSprite.dirty = true;

            _rightWaveShape.graphics.clear();
            _rightWaveShape.graphics.beginFill(waveColor, 1);
            _rightWaveShape.graphics.moveTo(tw, 0);
            for (i in 0..._createdWaveSamples) {
                var sample:Float = rightWaveHistory[(_waveHeadIndex + i) % _createdWaveSamples];
                if (sample < 0) sample = 0;
                if (sample > 1) sample = 1;
                var dynMult:Float = 1.0 + (sample * sample * visWaveDynamicExpand);
                var deflect:Float = sample * dynMult * mw;
                if (deflect > tw) deflect = tw;
                var px:Float = tw - deflect;
                var py:Float = i * rowH + rowH / 2;
                _rightWaveShape.graphics.lineTo(px, py);
            }
            _rightWaveShape.graphics.lineTo(tw, FlxG.height);
            _rightWaveShape.graphics.endFill();

            rightWaveSprite.pixels.lock();
            rightWaveSprite.pixels.fillRect(rightWaveSprite.pixels.rect, 0x00000000);
            rightWaveSprite.pixels.draw(_rightWaveShape);
            rightWaveSprite.pixels.unlock();
            rightWaveSprite.dirty = true;
        }
    }

	if (camZooming) {
		var beat = Conductor.getBeats(camZoomingEvery, camZoomingInterval, camZoomingOffset);
		if (camZoomingLastBeat != beat) {
			camZoomingLastBeat = beat;
			if (useCamZoomMult && camZoomingMult < maxCamZoomMult) {
				camZoomingMult += camZoomingStrength;
			} else if (!useCamZoomMult) {
				if (stageCamera.zoom < maxCamZoom) stageCamera.zoom += camGameZoomMult * camZoomingStrength;
				visStrumsCamera.zoom += camHUDZoomMult * camZoomingStrength;
			}
			if (!transitioningOut) {
				currentPulse = visPulseAlpha;
				if (!camEditorActive) stageCamera.zoom += 0.015;
			}
		}
		
		if (useCamZoomMult) {
			camZoomingMult = CoolUtil.fpsLerp(camZoomingMult, defaultZoom, camZoomLerp) - defaultZoom;
			stageCamera.zoomMultiplier = (camZoomingMult * camGameZoomMult) + defaultZoom;
			visStrumsCamera.zoomMultiplier = (camZoomingMult * camHUDZoomMult) + defaultZoom;
			camZoomingMult += defaultZoom;
		}
		stageCamera.zoom = CoolUtil.fpsLerp(stageCamera.zoom, defaultCamZoom, camGameZoomLerp * playBackSlider.value);
		visStrumsCamera.zoom = CoolUtil.fpsLerp(visStrumsCamera.zoom, defaultHudZoom, camHUDZoomLerp * playBackSlider.value);
	}

	if (curCameraTarget != -1) onCameraMove();

	var _isMusicPlaying:Bool = FlxG.sound.music != null && FlxG.sound.music.playing;
	if (_isMusicPlaying && !_wasMusicPlaying) {
		resolveCameraFromHistory();
		FlxTween.cancelTweensOf(charterCamera, ["alpha"]);
		FlxTween.tween(charterCamera, {alpha: charterPlaytestAlpha}, 0.4, {ease: FlxEase.quartOut});
	} else if (!_isMusicPlaying && _wasMusicPlaying) {
		FlxTween.cancelTweensOf(charterCamera, ["alpha"]);
		FlxTween.tween(charterCamera, {alpha: 1.0}, 0.4, {ease: FlxEase.quartOut});
	}
	_wasMusicPlaying = _isMusicPlaying;

	if (lockWindowSize) _enforceWindowSize();

	FlxG.animationTimeScale = playBackSlider.value;
	if (nextNoteIndex > notesGroup.members.length) nextNoteIndex = notesGroup.members.length;
	while (nextNoteIndex < notesGroup.members.length && curStepFloat >= notesGroup.members[nextNoteIndex].step) {
		_onEditorNoteHit(notesGroup.members[nextNoteIndex], false);
		nextNoteIndex++;
	}
	while (nextNoteIndex > 0 && curStepFloat < notesGroup.members[nextNoteIndex - 1].step) {
		nextNoteIndex--;
		_onEditorNoteHit(notesGroup.members[nextNoteIndex], true);
	}

	if (nextNoteIndex == 0 && (notesGroup.members[0] == null || notesGroup.members[0].step > curStepFloat)) {
		camZooming = false;
	}

	_eventsToTrigger.resize(0);
	_eventsToTriggerRewind.resize(0);
	nextEventLeftIndex  = _processEvents(leftEventsGroup,  nextEventLeftIndex,  true,  false);
	nextEventLeftIndex  = _processEvents(leftEventsGroup,  nextEventLeftIndex,  true,  true);
	nextEventRightIndex = _processEvents(rightEventsGroup, nextEventRightIndex, false, false);
	nextEventRightIndex = _processEvents(rightEventsGroup, nextEventRightIndex, false, true);
	if (_eventsToTrigger.length > 1)       _eventsToTrigger.sort((a, b)       -> Std.int(a.step - b.step));
	if (_eventsToTriggerRewind.length > 1) _eventsToTriggerRewind.sort((a, b) -> Std.int(b.step - a.step));
	for (e in _eventsToTrigger)       _onEditorEventHit(e.ev, false);
	for (e in _eventsToTriggerRewind) _onEditorEventHit(e.ev, true);

	if (!transitioningOut) {
		currentPulse = CoolUtil.fpsLerp(currentPulse, 0.0, 0.07);
	}

	for (d in 0...noteDirFlash.length) {
		noteDirFlash[d] = CoolUtil.fpsLerp(noteDirFlash[d], 0.0, noteDirFlashDecay);
		if (noteDirFlash[d] < 0.005) noteDirFlash[d] = 0.0;
	}

	for (grp in characterGroupData) {
		var dir:Int = grp.lastHit.dir;
		if (dir >= 0 && dir < noteDirFlash.length
			&& Conductor.songPosition >= grp.lastHit.time
			&& Conductor.songPosition < grp.lastHit.endTime) {
			noteDirFlash[dir] = 1.0;
		}
	}

	var modType:String = switch(camZoomingEvery) {
		case BeatType.STEP: "Step:";
		case BeatType.MEASURE: "Measure:";
		default: "Beat:";
	};
	var modInterval:Int = Std.int(camZoomingInterval);
	var timeSig:Int = PlayState.SONG != null && PlayState.SONG.meta != null && PlayState.SONG.meta.beatsPerMeasure != null ? Std.int(PlayState.SONG.meta.beatsPerMeasure) : 4;
	var zoomHundredths:Int = Std.int(Math.round(stageCamera.zoom * 100));

	if (zoomHundredths != _lastZoomHundredths || modType != _lastZoomModType || modInterval != _lastZoomModInterval || timeSig != _lastZoomTimeSig) {
		_lastZoomHundredths = zoomHundredths;
		_lastZoomModType = modType;
		_lastZoomModInterval = modInterval;
		_lastZoomTimeSig = timeSig;

		var zoomStr:String = Math.round(stageCamera.zoom * 100) / 100 + "";
		if (zoomStr.indexOf(".") == -1) zoomStr += ".00";
		else if (zoomStr.indexOf(".") == zoomStr.length - 2) zoomStr += "0";
		zoomText.text = "Zoom: " + zoomStr + " | " + modType + " " + modInterval + "/" + timeSig;
		zoomTextShadow.text = zoomText.text;
	}

	if (camEditorActive && !camEditorTransitioning) {
		if (FlxG.keys.justPressed.W) {
			camEditorUIHidden = !camEditorUIHidden;
			var a:Float = camEditorUIHidden ? 0.0 : 1.0;
			camEditorInfoText.alpha = a;
			camEditorInfoTextShadow.alpha = a;
		}

		var songPlaying:Bool = FlxG.sound.music != null && FlxG.sound.music.playing;
		if (songPlaying) {
			camEditorZoom = stageCamera.zoom;
		} else {
			if (FlxG.keys.justPressed.E) camEditorZoom = Math.max(0.1, Math.round((camEditorZoom + 0.05) * 1000) / 1000);
			if (FlxG.keys.justPressed.Q) camEditorZoom = Math.max(0.1, Math.round((camEditorZoom - 0.05) * 1000) / 1000);
		}

		if (FlxG.keys.justPressed.S) {
			var posX:Float = Math.round(stageCamera.scroll.x + stageCamera.width * 0.5);
			var posY:Float = Math.round(stageCamera.scroll.y + stageCamera.height * 0.5);
			Charter.instance.addEventAtCurrentStep("Camera Position", [posX, posY, false, null, null, null, false], true, false);
			var lastZoom:Float = Math.round(resolveZoomFromHistory() * 1000) / 1000;
			var curZoom:Float = Math.round(camEditorZoom * 1000) / 1000;
			if (curZoom != lastZoom) {
				Charter.instance.addEventAtCurrentStep("Camera Zoom", [false, curZoom, null, 0, null, null, null, false], true, false);
			}
			closeCamEditor();
		} else if (FlxG.keys.justPressed.F1) {
			closeCamEditor();
		}
	} else if (!camEditorActive && !camEditorTransitioning && FlxG.keys.justPressed.F1) {
		openCamEditor();
	}

	if (camEditorActive && !camEditorTransitioning) updateCamEditor(elapsed);
}

function openCamEditor() {
	if (camEditorTransitioning) return;
	camEditorTransitioning = true;
	camEditorMouseDown = false;
	camEditorPanning = false;
	camEditorZoom = stageCamera.zoom;

	FlxG.mouse.enabled = false;
	Lib.current.stage.addEventListener("mouseDown", _camEditorMouseDown);
	Lib.current.stage.addEventListener("mouseUp", _camEditorMouseUp);

	var fadeDur:Float = 0.35;
	FlxTween.tween(charterCamera, {alpha: 0}, fadeDur, {ease: FlxEase.quartOut});
	FlxTween.tween(visPeakCamera, {alpha: 0}, fadeDur, {ease: FlxEase.quartOut});
	FlxTween.tween(visStrumsCamera, {alpha: 0}, fadeDur, {ease: FlxEase.quartOut});
	FlxTween.tween(visCamera, {alpha: 0}, fadeDur, {
		ease: FlxEase.quartOut,
		onComplete: function(_) {
			camEditorInfoText.visible = true;
			camEditorInfoTextShadow.visible = true;
			zoomText.visible = false;
			zoomTextShadow.visible = false;
			camEditorActive = true;
			camEditorTransitioning = false;
		}
	});
}

function closeCamEditor() {
	if (camEditorTransitioning) return;
	camEditorTransitioning = true;
	camEditorActive = false;
	camEditorPanning = false;
	camEditorMouseDown = false;
	camEditorUIHidden = false;
	camEditorInfoText.alpha = 1;
	camEditorInfoTextShadow.alpha = 1;
	stageCamera.zoom = defaultCamZoom;
	stageCamera.followEnabled = true;
	visStrumsCamera.zoom = defaultHudZoom;

	FlxG.mouse.enabled = true;
	Lib.current.stage.removeEventListener("mouseDown", _camEditorMouseDown);
	Lib.current.stage.removeEventListener("mouseUp", _camEditorMouseUp);

	camEditorInfoText.visible = false;
	camEditorInfoTextShadow.visible = false;
	zoomText.visible = true;
	zoomTextShadow.visible = true;

	var fadeDur:Float = 0.35;
	var targetCharterAlpha:Float = (FlxG.sound.music != null && FlxG.sound.music.playing) ? charterPlaytestAlpha : 1.0;
	FlxTween.cancelTweensOf(charterCamera, ["alpha"]);
	FlxTween.tween(charterCamera, {alpha: targetCharterAlpha}, fadeDur, {ease: FlxEase.quartOut});
	FlxTween.tween(visPeakCamera, {alpha: visCameraAlpha}, fadeDur, {ease: FlxEase.quartOut});
	FlxTween.tween(visStrumsCamera, {alpha: visCameraAlpha}, fadeDur, {ease: FlxEase.quartOut});
	FlxTween.tween(visCamera, {alpha: visCameraAlpha}, fadeDur, {
		ease: FlxEase.quartOut,
		onComplete: function(_) { camEditorTransitioning = false; }
	});
}

function _camEditorMouseDown(e) {
	camEditorMouseDown = true;
	camEditorPanning = true;
	camEditorPanLastX = FlxG.mouse.screenX;
	camEditorPanLastY = FlxG.mouse.screenY;
}

function _camEditorMouseUp(e) {
	camEditorMouseDown = false;
	camEditorPanning = false;
}

function updateCamEditor(elapsed:Float) {
	var songPlaying:Bool = FlxG.sound.music != null && FlxG.sound.music.playing;

	stageCamera.zoom = camEditorZoom;

	if (!songPlaying && camEditorPanning && camEditorMouseDown) {
		var dx:Float = (FlxG.mouse.screenX - camEditorPanLastX) / stageCamera.zoom;
		var dy:Float = (FlxG.mouse.screenY - camEditorPanLastY) / stageCamera.zoom;
		stageCamera.scroll.x -= dx;
		stageCamera.scroll.y -= dy;
		stageCamera.followEnabled = false;
		camFollow.setPosition(
			stageCamera.scroll.x + stageCamera.width * 0.5,
			stageCamera.scroll.y + stageCamera.height * 0.5
		);
		camEditorPanLastX = FlxG.mouse.screenX;
		camEditorPanLastY = FlxG.mouse.screenY;
	}

	var scrollX:Float = Math.round(stageCamera.scroll.x + stageCamera.width * 0.5);
	var scrollY:Float = Math.round(stageCamera.scroll.y + stageCamera.height * 0.5);
	var camZ:Float = Math.round(camEditorZoom * 100) / 100;
	var followX:Float = Math.round(camFollow.x);
	var followY:Float = Math.round(camFollow.y);
	var lockStr:String = songPlaying ? "  [stop song to pan]" : "";

	camEditorInfoText.text =
		"CAMERA MODE  [F1 to exit]" + lockStr + "\n" +
		"Camera Center:  X=" + scrollX + "  Y=" + scrollY + "\n" +
		"Follow Target:  X=" + followX + "  Y=" + followY + "\n" +
		"Zoom: " + camZ + "x\n" +
		"[S] Save position  [Q/E] Zoom  [W] Hide UI";
	camEditorInfoText.y = FlxG.height - camEditorInfoText.height - 8;
	camEditorInfoTextShadow.text = camEditorInfoText.text;
	camEditorInfoTextShadow.y = camEditorInfoText.y + 1;
}

function _processEvents(group:Dynamic, index:Int, isLeft:Bool, isRewind:Bool):Int {
	if (index > group.members.length) index = group.members.length;
	if (!isRewind) {
		while (index < group.members.length && curStepFloat >= group.members[index].step) {
			_eventsToTrigger.push({ step: group.members[index].step, ev: group.members[index], isLeft: isLeft });
			index++;
		}
	} else {
		while (index > 0 && curStepFloat < group.members[index - 1].step) {
			index--;
			_eventsToTriggerRewind.push({ step: group.members[index].step, ev: group.members[index], isLeft: isLeft });
		}
	}
	return index;
}

function onCameraMove() {
	if (curCameraTarget >= 0 && characterGroups[curCameraTarget] != null) {
		var pos = FlxPoint.get();
		var validChars = 0;
		for (c in characterGroups[curCameraTarget]) {
			if (c == null || !c.visible) continue;
			var cpos = c.getCameraPosition();
			pos.addPoint(cpos);
			cpos.put();
			validChars++;
		}
		if (validChars > 0) {
			pos.scale(1 / validChars);
			camFollow.setPosition(pos.x, pos.y);
		}
		pos.put();
	}
}

function _onEditorNoteHit(note:Dynamic, rewind:Bool) {
	var noteType = noteTypes[note.type - 1];
	var animSuffix = characterGroupData[note.strumLineID].animSuffix;
	var animCancelled = false;
	var enableCamZooming = true;

	if (noteType == "Alt Anim Note") animSuffix = "-alt";
	if (noteType == "No Anim Note") animCancelled = true;

	if (!animCancelled) {
		var time = Conductor.getTimeForStep(note.step);
		var data = characterGroupData[note.strumLineID];
		if (!(time >= data.lastHit.time && data.lastHit.endTime > time)) {
			data.lastHit.time = time;
			data.lastHit.endTime = time + (Conductor.stepCrochet * note.susLength);
			data.lastHit.dir = note.id;
			data.lastHit.animSuffix = animSuffix;
		}
		for (char in characterGroups[note.strumLineID]) {
			char.playSingAnim(note.id, animSuffix, "SING", true);
			char.lastHit = data.lastHit.endTime;
		}

		if (note.id >= 0 && note.id < noteDirFlash.length) noteDirFlash[note.id] = 1.0;
	}
	if (enableCamZooming) camZooming = true;
}

function _onEditorEventHit(event:Dynamic, rewind:Bool) {
	for (e in event.events) {
		onEditorEventHit({event: e, rewind: rewind});
	}
}

function onEditorEventHit(e:Dynamic) {
	var ev = e.event;
	var p = ev.params;

	switch (ev.name) {
		case "Camera Movement":
			if (camMoveTween != null) camMoveTween.cancel();
			if (e.rewind) {
				resolveCameraFromHistory();
			} else {
				curCameraTarget = p[0];
				onCameraMove();
				stageCamera.followEnabled = true;
				if (p[1] == false) {
					stageCamera.scroll.set(camFollow.x - stageCamera.width * 0.5, camFollow.y - stageCamera.height * 0.5);
					stageCamera.snapToTarget();
				}
				if (p[3] != null && p[3] != "CLASSIC") {
					var oldFollow = stageCamera.followEnabled;
					stageCamera.followEnabled = false;
					camMoveTween = FlxTween.tween(stageCamera.scroll,
						{x: camFollow.x - stageCamera.width * 0.5, y: camFollow.y - stageCamera.height * 0.5},
						(Conductor.stepCrochet / 1000) * (p[2] == null ? 4 : p[2]),
						{
							ease: CoolUtil.flxeaseFromString(p[3], p[4]),
							onComplete: (_) -> stageCamera.followEnabled = oldFollow
						});
				}
			}

		case "Camera Position":
			if (camMoveTween != null) camMoveTween.cancel();
			if (e.rewind) {
				resolveCameraFromHistory();
			} else {
				var isOffset = p[6] == true;
				camFollow.setPosition(isOffset ? (camFollow.x + p[0]) : p[0], isOffset ? (camFollow.y + p[1]) : p[1]);
				curCameraTarget = -1;
				if (p[2] == false) {
					stageCamera.scroll.set(camFollow.x, camFollow.y);
					stageCamera.snapToTarget();
				}
				if (p[4] == "CLASSIC") {
					stageCamera.followEnabled = true;
				} else if (p[4] != null) {
					camMoveTween = FlxTween.tween(stageCamera.scroll,
						{x: camFollow.x - stageCamera.width * 0.5, y: camFollow.y - stageCamera.height * 0.5},
						(Conductor.stepCrochet / 1000) * (p[3] == null ? 4 : p[3]),
						{ ease: CoolUtil.flxeaseFromString(p[4], p[5]) });
				}
			}

		case "Camera Zoom":
			if (p[2] == "camHUD") {
				if (camHUDZoomTween != null) camHUDZoomTween.cancel();

				if (e.rewind) {
					var resolvedZoom:Float = resolveHudZoomFromHistory();
					defaultHudZoom = resolvedZoom;
					visStrumsCamera.zoom = resolvedZoom;
				} else {
					var finalZoom:Float;
					if (p[7] == true) {
						finalZoom = resolveHudZoomFromHistory();
					} else {
						finalZoom = p[1];
					}

					if (p[0] == true) {
						var timeAhh = (Conductor.stepCrochet / 1000) * p[3];
						camHUDZoomTween = FlxTween.num(defaultHudZoom, finalZoom, timeAhh,
							{ ease: CoolUtil.flxeaseFromString(p[4], p[5]) },
							(value:Float) -> {
								defaultHudZoom = value;
								visStrumsCamera.zoom = value;
							});
					} else {
						defaultHudZoom = finalZoom;
						visStrumsCamera.zoom = finalZoom;
					}
				}
			} else {
				if (camZoomTween != null) camZoomTween.cancel();

				if (e.rewind) {
					var resolvedZoom:Float = resolveZoomFromHistory();
					defaultCamZoom = resolvedZoom;
					stageCamera.zoom = resolvedZoom;
				} else {
					var finalZoom:Float;
					if (p[7] == true) {
						finalZoom = resolveZoomFromHistory();
					} else {
						finalZoom = p[1];
					}

					if (p[0] == true) {
						var timeAhh = (Conductor.stepCrochet / 1000) * p[3];
						camZoomTween = FlxTween.num(defaultCamZoom, finalZoom, timeAhh,
							{ ease: CoolUtil.flxeaseFromString(p[4], p[5]) },
							(value:Float) -> {
								defaultCamZoom = value;
								stageCamera.zoom = value;
							});
					} else {
						defaultCamZoom = finalZoom;
						stageCamera.zoom = finalZoom;
					}
				}
			}

		case "Play Animation":
			if (!e.rewind && characterGroups[p[0]] != null) {
				for (char in characterGroups[p[0]]) char.playAnim(p[1], p[2]);
			}

		case "Alt Animation Toggle":
			var singSuffix = "";
			var idleSuffix = "";
			if (!e.rewind) {
				singSuffix = p[0] ? "-alt" : "";
				idleSuffix = p[1] ? "-alt" : "";
			} else {
				var prev = findPrevEventWithMatchingParam(ev.name, 2, p[2]);
				if (prev != null) {
					singSuffix = prev.params[0] ? "-alt" : "";
					idleSuffix = prev.params[1] ? "-alt" : "";
				}
			}

			if (characterGroupData[p[2]] != null) {
				characterGroupData[p[2]].animSuffix = singSuffix;
				for (char in characterGroups[p[2]]) char.idleSuffix = idleSuffix;
			}

		case "Add Camera Zoom":
			if (!e.rewind) {
				if (p[1] == "camHUD") visStrumsCamera.zoom += p[0];
				else stageCamera.zoom += p[0];
			}

		case "Scroll Speed Change":
			if (visScrollSpeedTween != null) visScrollSpeedTween.cancel();

			if (e.rewind) {
				visCurrentScrollSpeed = resolveScrollSpeedFromHistory();
			} else {
				var finalScroll:Float = p[1];
				if (p[5] == true) finalScroll *= visCurrentScrollSpeed;

				if (p[0] == true) {
					var timeAhh = (Conductor.stepCrochet / 1000) * p[2];
					var startScroll:Float = visCurrentScrollSpeed;
					visScrollSpeedTween = FlxTween.num(startScroll, finalScroll, timeAhh,
						{ ease: CoolUtil.flxeaseFromString(p[3], p[4]) },
						(value:Float) -> { visCurrentScrollSpeed = value; });
				} else {
					visCurrentScrollSpeed = finalScroll;
				}
			}

		case "Camera Bop":
			camZoomingMult += e.rewind ? -p[0] : p[0];
            if (!e.rewind && !transitioningOut) currentPulse = visPulseAlpha;

		case "Camera Modulo Change":
			var interval = e.rewind ? Flags.DEFAULT_CAM_ZOOM_INTERVAL : p[0];
			var strength = e.rewind ?
			Flags.DEFAULT_CAM_ZOOM_STRENGTH : p[1];
			var every = BeatType.BEAT;
			var offset = Flags.DEFAULT_CAM_ZOOM_OFFSET;

			if (e.rewind) {
				var prev = findPrevEvent(ev.name);
				if (prev != null) {
					interval = prev.params[0];
					strength = prev.params[1];
					if (prev.params[2] != null) every = _parseBeatType(prev.params[2]);
					if (prev.params[3] != null) offset = prev.params[3];
				} else {
					interval = PlayState.SONG.meta.beatsPerMeasure != null ? PlayState.SONG.meta.beatsPerMeasure : 4;
				}
			} else {
				if (p[2] != null) every = _parseBeatType(p[2]);
				if (p[3] != null) offset = p[3];
			}

			camZoomingInterval = interval;
			camZoomingStrength = strength;
			camZoomingEvery = every;
			camZoomingOffset = offset;

		case "Camera Flash":
			if (!e.rewind) {
				if (p[0]) {
					stageCamera.fade(p[1], (Conductor.stepCrochet / 1000) * p[2], false, () -> { stageCamera._fxFadeAlpha = 0; }, true);
				} else {
					stageCamera.flash(p[1], (Conductor.stepCrochet / 1000) * p[2], null, true);
				}
			}
	}
}

function resolveCameraFromHistory() {
	if (nextEventLeftIndex > leftEventsGroup.members.length) nextEventLeftIndex = leftEventsGroup.members.length;
	if (nextEventRightIndex > rightEventsGroup.members.length) nextEventRightIndex = rightEventsGroup.members.length;
	var allCamEvents:Array<Dynamic> = [];

	for (i in 0...nextEventLeftIndex) {
		var slot = leftEventsGroup.members[i];
		if (slot == null || slot.events == null) continue;
		for (ev in slot.events)
			if (ev.name == "Camera Movement" || ev.name == "Camera Position")
				allCamEvents.push({ step: slot.step, ev: ev });
	}
	for (i in 0...nextEventRightIndex) {
		var slot = rightEventsGroup.members[i];
		if (slot == null || slot.events == null) continue;
		for (ev in slot.events)
			if (ev.name == "Camera Movement" || ev.name == "Camera Position")
				allCamEvents.push({ step: slot.step, ev: ev });
	}

	allCamEvents.sort((a, b) -> Std.int(a.step - b.step));

	if (allCamEvents.length == 0) {
		curCameraTarget = 0;
		onCameraMove();
		stageCamera.scroll.set(camFollow.x - stageCamera.width * 0.5, camFollow.y - stageCamera.height * 0.5);
		stageCamera.snapToTarget();
		return;
	}

	for (item in allCamEvents) {
		var ev = item.ev;
		var p = ev.params;
		if (ev.name == "Camera Movement") {
			curCameraTarget = p[0];
			onCameraMove();
			stageCamera.followEnabled = true;
		} else if (ev.name == "Camera Position") {
			var isOffset = p[6] == true;
			camFollow.setPosition(
				isOffset ? (camFollow.x + p[0]) : p[0],
				isOffset ? (camFollow.y + p[1]) : p[1]
			);
			curCameraTarget = -1;
		}
	}

	stageCamera.scroll.set(camFollow.x - stageCamera.width * 0.5, camFollow.y - stageCamera.height * 0.5);
	stageCamera.snapToTarget();
}

function resolveZoomFromHistory():Float {
	var allZoomEvents:Array<Dynamic> = [];
	for (i in 0...nextEventLeftIndex) {
		var slot = leftEventsGroup.members[i];
		if (slot == null || slot.events == null) continue;
		for (ev in slot.events) {
			if (ev.name == "Camera Zoom" && ev.params[2] != "camHUD")
				allZoomEvents.push({ step: slot.step, ev: ev });
		}
	}

	for (i in 0...nextEventRightIndex) {
		var slot = rightEventsGroup.members[i];
		if (slot == null || slot.events == null) continue;
		for (ev in slot.events) {
			if (ev.name == "Camera Zoom" && ev.params[2] != "camHUD")
				allZoomEvents.push({ step: slot.step, ev: ev });
		}
	}

	allZoomEvents.sort((a, b) -> Std.int(a.step - b.step));

	var zoom:Float = Flags.DEFAULT_CAM_ZOOM;
	for (item in allZoomEvents) {
		var params = item.ev.params;
		var isMultiplicative:Bool = params[7] == true;
		if (isMultiplicative)
			zoom = params[1] * zoom;
		else
			zoom = params[1];
	}
	return zoom;
}

function resolveHudZoomFromHistory():Float {
	var allZoomEvents:Array<Dynamic> = [];
	for (i in 0...nextEventLeftIndex) {
		var slot = leftEventsGroup.members[i];
		if (slot == null || slot.events == null) continue;
		for (ev in slot.events) {
			if (ev.name == "Camera Zoom" && ev.params[2] == "camHUD")
				allZoomEvents.push({ step: slot.step, ev: ev });
		}
	}

	for (i in 0...nextEventRightIndex) {
		var slot = rightEventsGroup.members[i];
		if (slot == null || slot.events == null) continue;
		for (ev in slot.events) {
			if (ev.name == "Camera Zoom" && ev.params[2] == "camHUD")
				allZoomEvents.push({ step: slot.step, ev: ev });
		}
	}

	allZoomEvents.sort((a, b) -> Std.int(a.step - b.step));

	var zoom:Float = Flags.DEFAULT_HUD_ZOOM;
	for (item in allZoomEvents) {
		var params = item.ev.params;
		var isMultiplicative:Bool = params[7] == true;
		if (isMultiplicative)
			zoom = params[1] * zoom;
		else
			zoom = params[1];
	}
	return zoom;
}

function resolveScrollSpeedFromHistory():Float {
	var allEvents:Array<Dynamic> = [];
	for (i in 0...nextEventLeftIndex) {
		var slot = leftEventsGroup.members[i];
		if (slot == null || slot.events == null) continue;
		for (ev in slot.events)
			if (ev.name == "Scroll Speed Change")
				allEvents.push({ step: slot.step, ev: ev });
	}

	for (i in 0...nextEventRightIndex) {
		var slot = rightEventsGroup.members[i];
		if (slot == null || slot.events == null) continue;
		for (ev in slot.events)
			if (ev.name == "Scroll Speed Change")
				allEvents.push({ step: slot.step, ev: ev });
	}

	allEvents.sort((a, b) -> Std.int(a.step - b.step));

	var speed:Float = PlayState.SONG != null && PlayState.SONG.scrollSpeed != null ? PlayState.SONG.scrollSpeed : 1;
	for (item in allEvents) {
		var p = item.ev.params;
		var finalScroll:Float = p[1];
		if (p[5] == true) finalScroll *= speed;
		speed = finalScroll;
	}
	return speed;
}

function _parseBeatType(str:String):BeatType {
	return switch (str.toUpperCase()) {
		case "STEP": BeatType.STEP;
		case "MEASURE": BeatType.MEASURE;
		default: BeatType.BEAT;
	};
}

function _enforceWindowSize() {
	var win = Lib.application.window;
	if (win.width != 1280 || win.height != 720 ) {
		win.width  = 1280 ;
		win.height = 720 ;
	}
}

function stepHit() {
	for (id => grp in characterGroupData) {
		if (Conductor.songPosition > grp.lastHit.time && Conductor.songPosition < grp.lastHit.endTime) {
			for (char in characterGroups[id]) {
				char.playSingAnim(grp.lastHit.dir, grp.lastHit.animSuffix, "SING", true);
				char.lastHit = grp.lastHit.endTime;
			}
		} else if (Conductor.songPosition < grp.lastHit.time) {
			for (char in characterGroups[id]) {
				if (char.lastAnimContext == "SING") char.dance();
			}
		}
	}
}

function beatHit() {
}

function findPrevEvent(name:String):Dynamic {
	for (index in [nextEventLeftIndex - 1, nextEventRightIndex - 1]) {
		var grp = index == nextEventLeftIndex - 1 ?
		leftEventsGroup : rightEventsGroup;
		var i = index;
		while (i >= 0) {
			if (grp.members[i] != null && grp.members[i].events != null) {
				for (e in grp.members[i].events) if (e.name == name) return e;
			}
			i--;
		}
	}
	return null;
}

function findPrevEventWithMatchingParam(name:String, pid:Int, pValue:Dynamic):Dynamic {
	for (index in [nextEventLeftIndex - 1, nextEventRightIndex - 1]) {
		var grp = index == nextEventLeftIndex - 1 ?
		leftEventsGroup : rightEventsGroup;
		var i = index;
		while (i >= 0) {
			if (grp.members[i] != null && grp.members[i].events != null) {
				for (e in grp.members[i].events) {
					if (e.name == name && e.params[pid] == pValue) return e;
				}
			}
			i--;
		}
	}
	return null;
}

function _chart_playtest_override(_) playtestChart_override(0, false, false);
function _chart_playtest_here_override(_) playtestChart_override(Conductor.songPosition, false, true);
function _chart_playtest_opponent_override(_) playtestChart_override(0, true, false);
function _chart_playtest_opponent_here_override(_) playtestChart_override(Conductor.songPosition, true, true);

function playtestChart_override(time:Float, opponentMode:Bool, here:Bool) {
	buildChart();
	Charter.startHere = here;
	Charter.startTime = Conductor.songPosition;
	PlayState.opponentMode = opponentMode;
	PlayState.chartingMode = true;

	MusicBeatState.skipTransIn = true;
	MusicBeatState.skipTransOut = true;
	persistentUpdate = false;
	for (grp in characterGroups) for (char in grp) char.dance();

	FlxG.animationTimeScale = 1;
	
	transitioningOut = true;
	FlxTween.tween(uiCamera, {alpha: 0}, 0.5, {ease: FlxEase.quintOut});
	FlxTween.tween(charterCamera, {alpha: 0}, 0.5, {ease: FlxEase.quintOut});
    FlxTween.tween(visCamera, {alpha: 0}, 0.5, {ease: FlxEase.quintOut});
    FlxTween.tween(visPeakCamera, {alpha: 0}, 0.5, {ease: FlxEase.quintOut});
    FlxTween.tween(visStrumsCamera, {alpha: 0}, 0.5, {ease: FlxEase.quintOut});

	new FlxTimer().start(0.5, function(tmr) {
		PlayState.smoothTransitionData = {
			stage: curStage,
			camX: stageCamera.scroll.x,
			camY: stageCamera.scroll.y,
			camFollowX: camFollow.x,
			camFollowY: camFollow.y,
			camZoom: stageCamera.zoom
		};
		FlxG.switchState(new PlayState());
	});
}