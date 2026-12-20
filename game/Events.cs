using Godot;

// THE CONTRACT. Shared by both people; change only by agreement.
// Autoload "Events" (project.godot). Emit: Events.I.EmitSignal(Events.SignalName.X, ...)
// Listen: Events.I.X += ...;  unsubscribe in _ExitTree or restart double-fires.
public partial class Events : Node
{
    public static Events I { get; private set; }
    public override void _EnterTree() => I = this;

    // gameplay -> presentation
    [Signal] public delegate void EnemyHitEventHandler(Vector2 pos, int dmg);
    [Signal] public delegate void EnemyKilledEventHandler(string type, Vector2 pos);
    [Signal] public delegate void BaseHitEventHandler(int dmg, int hpLeft);
    [Signal] public delegate void CommitsChangedEventHandler(int total);
    [Signal] public delegate void TokensChangedEventHandler(int count);
    [Signal] public delegate void WaveStartedEventHandler(int n, string title);
    [Signal] public delegate void WaveClearedEventHandler(int n);
    [Signal] public delegate void TowerPlacedEventHandler(string type, Vector2 pos);
    [Signal] public delegate void TowerFlippedEventHandler(Vector2 pos);
    [Signal] public delegate void InjectionPendingEventHandler();
    [Signal] public delegate void InjectionContainedEventHandler();
    [Signal] public delegate void EmpPulseEventHandler(Vector2 pos, float radius);
    [Signal] public delegate void NukeFiredEventHandler();
    [Signal] public delegate void GameOverEventHandler(bool won, int commits, int towers, bool contained);

    // presentation -> gameplay (the only reverse direction)
    [Signal] public delegate void AuthorizePressedEventHandler();
    [Signal] public delegate void TowerSelectedEventHandler(string type);
    [Signal] public delegate void RestartPressedEventHandler();
}
