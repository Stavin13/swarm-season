using Godot;

// Owner: B (presentation). HUD, banners, screens.
public partial class Hud : CanvasLayer
{
    // Debug: fire fake signals so B never waits on A. Remove before demo build.
    public override void _UnhandledInput(InputEvent e)
    {
        if (e is not InputEventKey { Pressed: true } k) return;
        var c = new Vector2(640, 360);
        switch (k.Keycode)
        {
            case Key.F1: Events.I.EmitSignal(Events.SignalName.TowerFlipped, c); break;
            case Key.F2: Events.I.EmitSignal(Events.SignalName.EnemyKilled, "bug", c); break;
            case Key.F3: Events.I.EmitSignal(Events.SignalName.WaveStarted, 3, "WAVE 3 — REGRESSIONS INCOMING"); break;
            case Key.F4: Events.I.EmitSignal(Events.SignalName.BaseHit, 10, 90); break;
            case Key.F5: Events.I.EmitSignal(Events.SignalName.InjectionPending); break;
            case Key.F6: Events.I.EmitSignal(Events.SignalName.NukeFired); break;
        }
    }
}
