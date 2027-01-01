package funkin.editors.modchart;

import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.math.FlxPoint;
import funkin.backend.shaders.FunkinShader;
import funkin.backend.system.Conductor;
import funkin.backend.assets.Paths;
import funkin.game.PlayState;
import openfl.Assets;

/**
 * Native port of `data/scripts/loaders/modchartManager.hx` +
 * `data/scripts/modchartEditorLegacyRuntime.hx`.
 *
 * Legacy note-modchart runtime for the ModchartEditor preview.
 * Runs compiled instead of interpreted (hscript) for higher FPS.
 */
class ModchartRuntime
{
	//[3D matrix stuff]/////////////////////////////////
	public var fov:Float = Math.PI / 2;
	public var focalLength:Float;
	public var perspectiveMatrix:Array<Float> = [];
	public var viewMatrix:Array<Float> = [];

	public var eye:Array<Float> = [0, 0, -0.71, 0];
	public var lookAt:Array<Float> = [0, 0, 0, 0];
	public var up:Array<Float> = [0, 1, 0, 0];

	var right:Array<Float> = [1, 0, 0, 0];
	var upv:Array<Float> = [0, 1, 0, 0];
	var forward:Array<Float> = [0, 0, 1, 0];

	//[different shader code for each strum]/////////////
	public var modShaderVertTable:Array<Array<String>> = [];
	public var modShaderFragTable:Array<Array<String>> = [];
	public var shaderPool:Array<Array<Array<FunkinShader>>> = [];

	//[modifiers]////////////////////////////////////////
	public var modifiers:Array<Dynamic> = [];
	public var modTable:Array<Array<Array<Dynamic>>> = [];

	public var MOD_NAME:Int = 0;
	public var MOD_VALUE:Int = 1;
	public var MOD_FUNC:Int = 2;
	public var MOD_DEFAULTVALUE:Int = 3;
	public var MOD_AUTODISABLE:Int = 4;
	public var MOD_ENABLED:Int = 5;
	public var MOD_STRUMLINEID:Int = 6;
	public var MOD_STRUMID:Int = 7;
	public var MOD_TYPE:Int = 8;

	public var MOD_TYPE_NOTE:Int = 0;
	public var MOD_TYPE_CUSTOM:Int = 1;
	public var MOD_TYPE_FRAG:Int = 2;

	var initialized:Bool = false;
	public var modchartManagerKeyCount:Int = 4;

	var editorNotePathGroup:Array<Dynamic> = [];
	var editorNotePathsReady:Bool = false;
	var editorModchartReady:Bool = false;

	var getStrumLines:Dynamic;
	var getCamHUD:Dynamic;
	var getDownscroll:Dynamic;
	var getStagePreviewMode:Dynamic;
	var insertSprite:Dynamic;

	public function new(getStrumLines:Dynamic, getCamHUD:Dynamic, getDownscroll:Dynamic, getStagePreviewMode:Dynamic, insertSprite:Dynamic)
	{
		this.getStrumLines = getStrumLines;
		this.getCamHUD = getCamHUD;
		this.getDownscroll = getDownscroll;
		this.getStagePreviewMode = getStagePreviewMode;
		this.insertSprite = insertSprite;

		focalLength = 1.0 * (1.0 / Math.tan(fov * 0.5));
		perspectiveMatrix = [focalLength, 0, 0, 0, 0, focalLength, 0, 0, 0, 0, 1.0, 1.0, 0, 0, 0, 0];
	}

	function camHUD():FlxCamera return cast getCamHUD();

	function normalize(vec:Array<Float>):Array<Float>
	{
		var mag:Float = Math.sqrt((vec[0] * vec[0]) + (vec[1] * vec[1]) + (vec[2] * vec[2]) + (vec[3] * vec[3]));
		vec[0] = vec[0] / mag;
		vec[1] = vec[1] / mag;
		vec[2] = vec[2] / mag;
		vec[3] = vec[3] / mag;
		return vec;
	}

	function cross(v1:Array<Float>, v2:Array<Float>):Array<Float>
	{
		var vec:Array<Float> = [0, 0, 0, 1];
		vec[0] = v1[1] * v2[2] - v1[2] * v2[1];
		vec[1] = v1[2] * v2[0] - v1[0] * v2[2];
		vec[2] = v1[0] * v2[1] - v1[1] * v2[0];
		return vec;
	}

	function dot(v1:Array<Float>, v2:Array<Float>):Float
	{
		return v1[0] * v2[0] + v1[1] * v2[1] + v1[2] * v2[2];
	}

	public function updateViewMatrix():Void
	{
		forward = [(lookAt[0] - eye[0]), (-lookAt[1] - -eye[1]), (lookAt[2] - eye[2]), 0];
		forward = normalize(forward);

		right = normalize(cross(up, forward));
		upv = cross(forward, right);
		var negEye:Array<Float> = [-eye[0], eye[1], -eye[2], -eye[3]];
		viewMatrix = [
			right[0], upv[0], forward[0], 0,
			right[1], upv[1], forward[1], 0,
			right[2], upv[2], forward[2], 0,
			dot(right, negEye), dot(upv, negEye), dot(forward, negEye), 1
		];
	}

	static function setData(shader:FunkinShader, name:String, value:Dynamic):Void
	{
		Reflect.field(Reflect.field(shader, "data"), name).value = value;
	}

	public function getPerspectiveShader(strumLineID:Int, strumID:Int):FunkinShader
	{
		var pool:Array<FunkinShader> = shaderPool[strumLineID][strumID];
		if (pool.length < 1)
		{
			var shader:FunkinShader = new FunkinShader(modShaderFragTable[strumLineID][strumID], modShaderVertTable[strumLineID][strumID]);
			setData(shader, "vertexID", [0, 1, 2, 3]);
			shader.hset("perspectiveMatrix", perspectiveMatrix);
			return shader;
		}
		else
			return pool.pop();
	}

	public function putPerspectiveShader(shader:FunkinShader, strumLineID:Int, strumID:Int):Void
	{
		shaderPool[strumLineID][strumID].push(shader);
	}

	public function createPerspectiveShader(obj:FlxSprite, strumLineID:Int, strumID:Int):Void
	{
		var shader:FunkinShader = new FunkinShader(modShaderFragTable[strumLineID][strumID], modShaderVertTable[strumLineID][strumID]);
		setData(shader, "vertexID", [0, 1, 2, 3]);
		shader.hset("perspectiveMatrix", perspectiveMatrix);
		shader.hset("viewMatrix", viewMatrix);
		obj.shader = shader;
	}

	public function isPerspectiveShader(shader:FunkinShader):Bool
	{
		if (shader == null) return false;
		return Reflect.hasField(Reflect.field(shader, "data"), "perspectiveMatrix");
	}

	public function postUpdate(elapsed:Float):Void
	{
		if (!initialized) return;
		updateViewMatrix();

		var strums:Dynamic = getStrumLines();
		if (strums == null) return;

		for (p in 0...strums.length)
		{
			if (strums[p] == null) continue;
			var arr:Array<Dynamic> = strums[p];
			for (strum in arr)
				if (strum != null)
					updateStrum(strum, p);
		}
	}

	public function updateStrum(strum:Dynamic, p:Int):Void
	{
		if (strum.shader == null)
			strum.shader = getPerspectiveShader(p, strum.ID);

		var shader:FunkinShader = cast strum.shader;
		if (shader == null) return;

		shader.hset("viewMatrix", viewMatrix);
		shader.hset("songPosition", Conductor.songPosition);
		shader.hset("curBeat", Conductor.curBeatFloat);
		shader.hset("strumID", strum.ID);
		shader.hset("strumLineID", p);
		setData(shader, "noteCurPos", [0.0, 0.0, 0.0, 0.0]);
		shader.hset("scrollSpeed", 0.0);

		if (strum.frame != null)
			shader.hset("frameUV", [strum.frame.uv.x, strum.frame.uv.y, strum.frame.uv.width, strum.frame.uv.height]);

		var point:FlxPoint = FlxPoint.weak();
		strum.getScreenPosition(point, camHUD());
		shader.hset("screenX", strum.origin.x + point.x - strum.offset.x);
		shader.hset("screenY", strum.origin.y + point.y - strum.offset.y);
		point.put();

		shader.hset("downscroll", getDownscroll());
		shader.hset("isSustainNote", false);

		applyModifierValuesToShader(shader, p, strum.ID);
	}

	public function applyModifierValuesToShader(shader:FunkinShader, p:Int, i:Int):Void
	{
		if (modTable[p] == null || modTable[p][i] == null) return;
		for (mod in modTable[p][i])
		{
			if (mod == null || mod[MOD_NAME] == null) continue;
			shader.hset(mod[MOD_NAME] + "_value", mod[MOD_VALUE]);
		}
	}

	public function onDeleteNote(e:Dynamic):Void
	{
		putPerspectiveShader(cast e.note.shader, e.note.strumLine.ID, e.note.strumID);
	}

	public function reconstructModTable():Void
	{
		modTable = [];
		var lines:Dynamic = Reflect.field(PlayState.SONG, "strumLines");
		if (lines == null) return;

		for (p in 0...lines.length)
		{
			modTable.push([]);
			for (i in 0...modchartManagerKeyCount)
			{
				modTable[p].push([]);
				for (mod in modifiers)
				{
					if (mod == null) continue;
					if ((mod[MOD_STRUMLINEID] == -1 || mod[MOD_STRUMLINEID] == p) && (mod[MOD_STRUMID] == -1 || mod[MOD_STRUMID] == i))
						modTable[p][i].push(mod);
				}
			}
		}
	}

	public function updateModifers():Void
	{
		for (mod in modifiers)
		{
			if (mod == null) continue;
			if (mod[MOD_AUTODISABLE])
				mod[MOD_ENABLED] = mod[MOD_VALUE] != mod[MOD_DEFAULTVALUE];

			if (mod[MOD_ENABLED] && mod[MOD_TYPE] == MOD_TYPE_CUSTOM)
				mod[MOD_FUNC](mod);
		}
	}

	public function initModchart():Void
	{
		initialized = true;
		reconstructModTable();
		generateShaderCode();

		var strums:Dynamic = getStrumLines();
		if (strums == null) return;

		for (p in 0...strums.length)
		{
			if (strums[p] == null) continue;
			var arr:Array<Dynamic> = strums[p];
			for (strum in arr)
				if (strum != null)
					strum.shader = getPerspectiveShader(p, strum.ID);
		}
	}

	public function generateShaderCode():Void
	{
		var name = "legacy/notePerspective";
		var fragShaderPath = Paths.fragShader(name);
		var vertShaderPath = Paths.vertShader(name);
		var fragCode:String = Assets.exists(fragShaderPath) ? Assets.getText(fragShaderPath) : null;
		var vertCode:String = Assets.exists(vertShaderPath) ? Assets.getText(vertShaderPath) : null;

		modShaderVertTable = [];
		modShaderFragTable = [];
		shaderPool = [];

		var lines:Dynamic = Reflect.field(PlayState.SONG, "strumLines");
		if (lines == null) return;

		for (p in 0...lines.length)
		{
			modShaderVertTable.push([]);
			modShaderFragTable.push([]);
			shaderPool.push([]);

			for (i in 0...modchartManagerKeyCount)
			{
				var modifierUniformsVertCode:String = "";
				var modifierFunctionsVertCode:String = "";
				var modifierUniformsFragCode:String = "";
				var modifierFunctionsFragCode:String = "";

				modShaderVertTable[p].push(vertCode);
				modShaderFragTable[p].push(fragCode);
				shaderPool[p].push([]);

				for (mod in modTable[p][i])
				{
					if (mod == null) continue;
					if (mod[MOD_TYPE] == MOD_TYPE_NOTE)
					{
						modifierUniformsVertCode += "uniform float " + mod[MOD_NAME] + "_value;\n";
						modifierFunctionsVertCode += buildFuncCode(mod);
					}
					else if (mod[MOD_TYPE] == MOD_TYPE_FRAG)
					{
						modifierUniformsFragCode += "uniform float " + mod[MOD_NAME] + "_value;\n";
						modifierFunctionsFragCode += buildFuncCode(mod);
					}
				}

				modShaderVertTable[p][i] = StringTools.replace(modShaderVertTable[p][i], "#pragma modifierUniforms", modifierUniformsVertCode);
				modShaderVertTable[p][i] = StringTools.replace(modShaderVertTable[p][i], "#pragma modifierFunctions", modifierFunctionsVertCode);

				modShaderFragTable[p][i] = StringTools.replace(modShaderFragTable[p][i], "#pragma modifierUniforms", modifierUniformsFragCode);
				modShaderFragTable[p][i] = StringTools.replace(modShaderFragTable[p][i], "#pragma modifierFunctions", modifierFunctionsFragCode);
			}
		}
	}

	function buildFuncCode(mod:Dynamic):String
	{
		var code:String = "";
		if (mod[MOD_AUTODISABLE])
		{
			var defaultValue:String = Std.string(mod[MOD_DEFAULTVALUE]);
			if (!StringTools.contains(defaultValue, "."))
				defaultValue += ".0";

			code += "if (" + mod[MOD_NAME] + "_value != " + defaultValue + ")";
			code += "{";
			code += mod[MOD_FUNC];
			code += "}";
		}
		else
			code += mod[MOD_FUNC];

		return code;
	}

	public function createModifier(name:String, value:Float, func:String, strumLineID:Int = -1, strumID:Int = -1, defaultValue:Float = 0.0, autoDisable:Bool = true, modType:Int = 0):Void
	{
		modifiers.push([name, value, func, defaultValue, autoDisable, true, strumLineID, strumID, modType]);
		reconstructModTable();
	}

	public function setModifierValue(name:String, value:Float):Void
	{
		for (m in modifiers)
		{
			if (m == null) continue;
			if (m[MOD_NAME] == name)
			{
				m[MOD_VALUE] = value;
				return;
			}
		}
	}

	public function createModifierFromEvent(event:Xml):Void
	{
		createModifier(
			event.get("name"),
			Std.parseFloat(event.get("value")),
			event.get("code"),
			event.exists("strumLineID") ? Std.parseInt(event.get("strumLineID")) : -1,
			event.exists("strumID") ? Std.parseInt(event.get("strumID")) : -1,
			event.exists("defaultValue") ? Std.parseFloat(event.get("defaultValue")) : 0.0,
			event.exists("autoDisable") ? event.get("autoDisable") == "true" : false
		);
	}

	public function prepareLoad(clearModifiers:Bool):Void
	{
		if (clearModifiers)
		{
			modifiers.splice(0, modifiers.length);
			clearNotePaths();
		}
		initialized = false;
		editorModchartReady = false;
	}

	public function syncKeyCounts():Void
	{
		var lines:Dynamic = Reflect.field(PlayState.SONG, "strumLines");
		if (lines == null) return;

		for (p in 0...lines.length)
		{
			var kc:Int = 4;
			if (lines[p] != null && Reflect.field(lines[p], "keyCount") != null)
				kc = Reflect.field(lines[p], "keyCount");
			else
			{
				var strums:Dynamic = getStrumLines();
				if (strums != null && strums[p] != null && strums[p].length > 0)
					kc = strums[p].length;
			}
			modchartManagerKeyCount = kc;
		}
	}

	public function clearNotePaths():Void
	{
		for (p in editorNotePathGroup)
		{
			if (p == null) continue;
			var lanes:Array<Dynamic> = p;
			for (lane in lanes)
			{
				if (lane == null) continue;
				var linesArr:Array<Dynamic> = lane;
				for (lineSpr in linesArr)
					if (lineSpr != null && lineSpr.exists)
						lineSpr.destroy();
			}
		}
		editorNotePathGroup = [];
		editorNotePathsReady = false;
	}

	public function createNotePaths():Void
	{
		if (!initialized || editorNotePathsReady) return;
		clearNotePaths();

		var speed:Float = Reflect.field(PlayState.SONG, "scrollSpeed") == null ? 1 : RefFlt(Reflect.field(PlayState.SONG, "scrollSpeed"));
		var segments:Int = Math.ceil((3500 / speed) / (Conductor.stepCrochet > 0 ? Conductor.stepCrochet : 125));

		var strums:Dynamic = getStrumLines();
		if (strums == null) { editorNotePathsReady = true; return; }

		for (p in 0...strums.length)
		{
			editorNotePathGroup.push([]);
			if (strums[p] == null) continue;

			var arr:Array<Dynamic> = strums[p];
			for (i in 0...arr.length)
			{
				var strum:Dynamic = arr[i];
				editorNotePathGroup[p].push([]);
				if (strum == null) continue;

				var curTime:Float = 0;
				for (l in 0...segments)
				{
					var lineSpr:FlxSprite = new FlxSprite(strum.x + 50, 56 + strum.y + (curTime * 0.45 * speed));
					lineSpr.makeGraphic(1, 1, 0xFFFFFFFF);
					lineSpr.setGraphicSize(10, Math.ceil(Conductor.stepCrochet * 0.45 * speed));
					lineSpr.updateHitbox();
					lineSpr.cameras = [camHUD()];
					lineSpr.scrollFactor.set();
					lineSpr.forceIsOnScreen = true;

					if (!getStagePreviewMode())
						insertSprite(0, lineSpr);

					editorNotePathGroup[p][i].push(lineSpr);
					curTime += Conductor.stepCrochet;
				}
			}
		}

		editorNotePathsReady = true;
	}

	public function updateNotePaths():Void
	{
		if (!initialized || !editorNotePathsReady) return;

		var speed:Float = Reflect.field(PlayState.SONG, "scrollSpeed") == null ? 1 : RefFlt(Reflect.field(PlayState.SONG, "scrollSpeed"));

		var strums:Dynamic = getStrumLines();
		if (strums == null) return;

		for (p in 0...strums.length)
		{
			if (strums[p] == null || editorNotePathGroup[p] == null) continue;

			var arr:Array<Dynamic> = strums[p];
			for (i in 0...arr.length)
			{
				var strum:Dynamic = arr[i];
				if (strum == null || editorNotePathGroup[p][i] == null) continue;

				var curTime:Float = 0;
				var pathLines:Array<Dynamic> = editorNotePathGroup[p][i];
				for (lineSpr in pathLines)
				{
					if (lineSpr == null || !lineSpr.exists) continue;

					var shader:FunkinShader = cast lineSpr.shader;
					if (shader == null)
					{
						lineSpr.shader = getPerspectiveShader(p, i);
						shader = cast lineSpr.shader;
					}
					if (shader == null) continue;

					shader.hset("viewMatrix", viewMatrix);
					shader.hset("perspectiveMatrix", perspectiveMatrix);
					shader.hset("songPosition", Conductor.songPosition);
					shader.hset("curBeat", Conductor.curBeatFloat);
					shader.hset("downscroll", getDownscroll());
					shader.hset("isSustainNote", true);

					if (lineSpr.frame != null)
						shader.hset("frameUV", [lineSpr.frame.uv.x, lineSpr.frame.uv.y, lineSpr.frame.uv.width, lineSpr.frame.uv.height]);

					var point:FlxPoint = FlxPoint.weak();
					lineSpr.getScreenPosition(point, camHUD());
					shader.hset("screenX", lineSpr.origin.x + point.x - lineSpr.offset.x);
					shader.hset("screenY", lineSpr.origin.y + point.y - lineSpr.offset.y);
					point.put();

					var time:Float = -curTime;
					var nextTime:Float = -(curTime + Conductor.stepCrochet);
					shader.hset("strumID", i);
					shader.hset("strumLineID", p);
					if (getDownscroll())
						setData(shader, "noteCurPos", [nextTime, nextTime, time, time]);
					else
						setData(shader, "noteCurPos", [time, time, nextTime, nextTime]);

					shader.hset("scrollSpeed", speed);
					applyModifierValuesToShader(shader, p, i);

					curTime += Conductor.stepCrochet;
				}
			}
		}
	}

	public function initEditor():Void
	{
		if (editorModchartReady) return;
		syncKeyCounts();
		initModchart();
		createNotePaths();
		editorModchartReady = true;
	}

	public function editorPostUpdate(elapsed:Float):Void
	{
		if (!editorModchartReady)
			initEditor();
		else if (!editorNotePathsReady)
			createNotePaths();

		updateNotePaths();
	}
}

private function RefFlt(v:Dynamic):Float return Std.parseFloat(Std.string(v));