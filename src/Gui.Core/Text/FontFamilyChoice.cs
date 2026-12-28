namespace Gui.Term;

/// <summary>
/// A picker entry: <paramref name="Name"/> is the en-us family name a config stores and the
/// renderer resolves, <paramref name="DisplayName"/> is the localized name shown for it.
/// </summary>
public readonly record struct FontFamilyChoice(string Name, string DisplayName);
