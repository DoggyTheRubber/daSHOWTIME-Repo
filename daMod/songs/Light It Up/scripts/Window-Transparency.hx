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