//Shortened code by NotEnszo (<-- Fuck this guy /jk)

if (FlxG.save.data.hudState == null)
{
    trace("CAUGHT NULL HUD DATA.\nMAKING NEW DEFAULTS"); 
    FlxG.save.data.hudState = "default"; 
    FlxG.save.flush(); 
    FlxG.save.flush();
}

var hudOption = FlxG.save.data.hudState;
public var newHealthBarBG:FlxSprite;

var iconP1Pos = [];
var iconP2Pos = [];
function postCreate(){
    if (hudOption == "hideHUD"){
		for(e in [healthBar, healthBarBG, iconP1, iconP2, scoreTxt, missesTxt, accuracyTxt]){
            e.visible = false;
        }
    }
}