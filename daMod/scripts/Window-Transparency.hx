//Potential of absolute bullshit to happen, works in both songs/[song name]/scripts/ and in base songs folder -Note by NovaChrex
//Update to this script: Made it go back to normal! -NovaChrex

var wasBorderless:Bool = false;
var oldStageColor = null;

function create() {
    wasBorderless = window.borderless;
    oldStageColor = FlxG.stage.color;

    window.borderless = true;
    FlxG.stage.color = null;
    camGame.bgColor = 0;
}

function destroy() {
    window.borderless = wasBorderless;
    // falls back to black if the color was already stuck on null
    FlxG.stage.color = oldStageColor != null ? oldStageColor : 0xFF000000;
}