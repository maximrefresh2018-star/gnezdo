using System;
using UnityEditor;
using UnityEngine;

// A lost runner must not consume the entire free cloud budget.
// SessionState survives Unity's normal domain reload; it is not shipped with the game.
[InitializeOnLoad]
public static class CopperCrossingPlayModeWatchdog
{
    const string Key="Copper.PlayModeDeadline";
    static CopperCrossingPlayModeWatchdog() { EditorApplication.update += Check; }
    public static void Arm()
    {
        if(Application.isBatchMode)
            SessionState.SetString(Key,DateTime.UtcNow.AddMinutes(4).Ticks.ToString());
    }
    public static void Disarm() { SessionState.EraseString(Key); }
    static void Check()
    {
        if(!Application.isBatchMode || !long.TryParse(SessionState.GetString(Key,""),out long expiry))return;
        if(DateTime.UtcNow.Ticks<=expiry)return;
        Disarm();
        Debug.LogError("COPPER_PLAYMODE_WATCHDOG_TIMEOUT: no complete test result within four minutes");
        EditorApplication.Exit(1);
    }
}
