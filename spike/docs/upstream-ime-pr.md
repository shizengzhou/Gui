# Upstream draft: TextBox text composition events for windows-reactor

> Draft only. Do not open the PR from this spike; this file is the review copy for the Gui owner.

## Summary

`windows-reactor` 0.101 exposes `TextBox::on_text_changed`, but not the XAML
`TextCompositionStarted` / `TextCompositionChanged` / `TextCompositionEnded` events. An IME
composition therefore looks like ordinary text changes: the raw preedit (`n`, `ni`, `ni'h`, ...
`ni'hao`) is indistinguishable from committed text, so an app that forwards `TextChanged` to a
custom text surface (a terminal, an editor) leaks pinyin before the user picks a candidate.

This patch adds the three composition events with the XAML semantics, a payload carrying the
composition range and the current text, and the matching builder methods.

## API

```rust
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct TextCompositionEventInfo {
    pub start_index: i32,
    pub length: i32,
    pub text: Rc<str>,
}

impl TextBox {
    pub fn on_text_composition_started(self, callback: RoutedCallback<TextCompositionEventInfo>) -> Self;
    pub fn on_text_composition_changed(self, callback: RoutedCallback<TextCompositionEventInfo>) -> Self;
    pub fn on_text_composition_ended(self, callback: RoutedCallback<TextCompositionEventInfo>) -> Self;
}

impl ElementRef<TextBox> {
    pub fn request_text(&self, completion: impl Fn(Result<Rc<str>, IntegrationError>) + 'static) -> bool;
    pub fn request_set_text(&self, text: impl Into<Rc<str>>, completion: impl Fn(Result<(), IntegrationError>) + 'static) -> bool;
}
```

`request_text`/`request_set_text` are the missing piece that makes composition usable: XAML's
ENDED event still carries the preedit on cancel, so the final text has to be read (one dispatcher
turn later, as the current C# Gui does) and the sink cleared.

The payload values come straight from `TextComposition*EventArgs.StartIndex/Length` plus the
TextBox's `Text` property at the moment of the event.

## Native plumbing (0.101.0)

- `src/declaration.rs`: payload struct and `EventValue::TextCompositionEventInfo`.
- `src/ir.rs`: `ValueType::TextCompositionEventInfo` and validation.
- `src/generated.rs`: three `EventId` variants; add them to the TextBox event contract.
- `src/generated_declarations.rs`: three builder methods.
- `src/native/bindings.rs`:
  - `ITextBox`'s real vtable continues after `RemoveTextChanged` with
    `SelectionChanged`, `ContextMenuOpening`, `Paste`, then the three composition events (found in
    `Microsoft.UI.Xaml.winmd` 2.6.5). The projection in 0.101 stops at `RemoveTextChanged`;
    the patch appends the slots in that order (the unused events stay `usize` placeholders) and
    adds the three typed `TextComposition*` add/remove pairs.
  - the three event methods are added to `impl ITextBox` using
    `TypedEventHandler<TextBox, TextComposition*EventArgs>`.
  - the args interfaces/classes (`ITextComposition*EventArgs`, `TextComposition*EventArgs`) are
    generated from `Microsoft.UI.Xaml.winmd`; the checked-in `native/ime_args.rs` is a spike
    shortcut. Upstream should include them in the regular metadata projection instead.
- `src/native/winui/mod.rs`: `NativeTextCompositionEvent` alias.
- `src/native/generated.rs`: subscribe the three events when a TextBox is created, store the
  callbacks, dispatch on the UI thread, and clear them in `set_events`; `GeneratedTextBox`
  read/write helpers for the imperative requests.
- `src/reference.rs`: `ImperativeRequest::ReadText/SetText` and the typed
  `ElementRef<TextBox>` methods.
- `src/native/winui/adapter.rs`: execute the read/write requests on the UI thread.

The patch does not mark the composition events as handled; the TextBox keeps its own composition
processing.

## Verification

Windows 10 1909, Microsoft Pinyin, reactor window with a focused TextBox. Observed:

```
COMPOSITION START   { start_index: 0, length: 0, text: "" }
COMPOSITION CHANGED { start_index: 0, length: 1, text: "n" }
COMPOSITION CHANGED { start_index: 0, length: 2, text: "ni" }
COMPOSITION CHANGED { start_index: 0, length: 4, text: "ni'h" }
COMPOSITION CHANGED { start_index: 0, length: 5, text: "ni'ha" }
COMPOSITION CHANGED { start_index: 0, length: 6, text: "ni'hao" }
COMPOSITION CHANGED { start_index: 0, length: 2, text: "你好" }   // commit
COMPOSITION ENDED   { start_index: 0, length: 0, text: "你好" }
```

Esc during composition ends the composition and clears the TextBox; the ENDED event still carries
the preedit text (`ni'hao`). With the read/clear API added above, the app waits two frames, reads
the final text and clears the sink:

```
commit: ime read base="echo "      text="echo 你好"      suffix="你好"
cancel: ime read base="echo "      text="echo "          suffix=""
mixed:  ime read base="abcecho "   text="abcecho 你好"   suffix="你好"
```

All three were verified end-to-end in a reactor Win2D pane (`echo 你好`, `echo abc`,
`echo 你好xyz`). The base text must only be recorded by the first START of a composition; the IME
may emit another START while a candidate/cancel is handled, and overwriting it there leaks the
whole pre-composition text on cancel.

## Why not use TextChanged?

`TextChanged` fires for every preedit update in 0.101 (and its native observation can reset the
TextBox when the declared `text` property is stale). Without composition events there is no safe
way to know that the text is not committed. Verified sequence without composition events:

```
TEXT "n" -> "ni" -> "ni'h" -> "ni'ha" -> "ni'hao"
```

## Test plan

- Windows 10 1809/1909 and Windows 11; Microsoft Pinyin and Japanese IME.
- START/CHANGED/ENDED ordering; candidate selection; commit; Esc cancel; focus loss mid-composition.
- No behavior change for `TextChanged`; an app that only listens to it still compiles and runs.
- `cargo test -p windows-reactor` plus the gallery TextBox sample.

## Notes

The patch is against the published `windows-reactor` 0.101.0 source (MIT/Apache-2.0). The
`ITextBox` IID is unchanged (`{873af7c2-ab89-5d76-8dbe-3d6325669df5}`), so the appended slots are
source-compatible with the existing projection.

## Spike verification (2026-12-02, Win10 1909, 200% DPI)

Vendored 0.101 with the patch, driven through a real ConPTY shell at 192 DPI:

- Composition start/changed/ended fire for Microsoft Pinyin (`a'b'c`, `ni'hao`); the raw preedit
  never reaches the shell.
- Commit: Shift to English, type `echo `, Shift back, pinyin `nihao`, Space ->
  `ime ended text="echo 你好"`, then `request_text` two frames later ->
  `ime read base="echo " text="echo 你好" suffix="你好"` -> shell prints `你好`.
- Cancel: Esc on `a'b'c` -> a second START, then ENDED with the pre-composition text;
  `ime read ... suffix=""` -> nothing sent.
- Double START (candidate selection/cancel) is real; `base_text` must only be taken on the first
  START of a composition.
- ASCII mixed input keeps working through `TextChanged` while no composition is open; a
  composition consumes every key until it ends, so a custom terminal must let Enter/Space/Esc
  through to the IME while composing.

Two app-level notes that are easy to get wrong (not part of the API):

1. The composition events are useless without `request_text`/`request_set_text`; the ENDED
   payload still contains the preedit on cancel, and the sink has to be cleared after each read.
2. Do not apply `AppWindow`/`OverlappedPresenter` from `create` before the XAML content exists:
   on Win10 that silently stops TextBox TextChanged/Composition and Button Click (routed events
   still work). Defer it one frame; see `docs/reactor-dpi-findings.md`.

No PR has been opened from the spike; this draft is the review copy for the Gui owner.
