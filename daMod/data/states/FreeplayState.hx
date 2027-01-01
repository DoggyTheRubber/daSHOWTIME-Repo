import flixel.FlxSprite;
import flixel.FlxG;
import funkin.menus.FreeplayState;
import funkin.system.Paths;

var customBG:FlxSprite;

function postCreate()
{
    // Cria o sprite de fundo
    customBG = new FlxSprite(0, 0);
    customBG.loadGraphic(Paths.image("menus/freeplayBG"));
    // Ajusta para cobrir a tela inteira
    customBG.setGraphicSize(FlxG.width, FlxG.height);
    customBG.updateHitbox();
    customBG.scrollFactor.set(0, 0); // fixa o fundo

    // Insere atrás de tudo
    try {
        insert(0, customBG);
    } catch (e:Dynamic) {
        add(customBG);
    }

    // Se FreeplayState tem o campo bg, define
    var fp = cast FlxG.state, FreeplayState;
    if (fp != null) {
        fp.bg = customBG;
    }
}

function update(elapsed:Float)
{
    // chamada normal de update para manter estado do Freeplay
    // (não precisa fazer nada especial aqui pra BG)
}
