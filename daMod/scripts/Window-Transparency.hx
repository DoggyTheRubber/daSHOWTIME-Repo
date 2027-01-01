//Potential of absolute bullshit to happen, works in both songs/[song name]/scripts/ and in base songs folder -Note by NovaChrex

var Borderless:Bool = false;

function create() {
    Borderless = window.borderless;
    window.borderless = true;
    FlxG.stage.color = null;
    camGame.bgColor = 0;
}

function destroy() {
    window.borderless = Borderless;
}