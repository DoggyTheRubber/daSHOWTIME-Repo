function new() {
    FlxG.save.data.charterVisMode              ??= "bars";
    FlxG.save.data.charterNoteHitColorEnabled   ??= true;
    FlxG.save.data.charterVisCameraAlpha        ??= 1.0;
    FlxG.save.data.charterPlaytestAlpha         ??= 0.5;

    FlxG.save.data.charterVisNumBars       ??= 12;
    FlxG.save.data.charterVisMaxBarWidth   ??= 100;
    FlxG.save.data.charterVisBarGap        ??= 1.5;
    FlxG.save.data.charterVisSpeed         ??= 1.0;
    FlxG.save.data.charterVisHeatMin       ??= 0.0;
    FlxG.save.data.charterVisHeatMax       ??= 0.2;
    FlxG.save.data.charterVisPulseAlpha    ??= 0.6;
    FlxG.save.data.charterVisDynamicExpand ??= 1.2;
    FlxG.save.data.charterVisPeakDecay     ??= 0.05;

    FlxG.save.data.charterVisWaveSamples     ??= 64;
    FlxG.save.data.charterVisWaveMaxWidth    ??= 100;
    FlxG.save.data.charterVisWaveScrollSpeed ??= 1;
    FlxG.save.data.charterVisWaveHeatMin     ??= 0.0;
    FlxG.save.data.charterVisWaveHeatMax     ??= 0.2;
    FlxG.save.data.charterVisWavePulseAlpha  ??= 0.6;
    FlxG.save.data.charterVisWaveDynamicExpand ??= 1.2;

    FlxG.save.data.charterLockWindowSize   ??= false;
}
