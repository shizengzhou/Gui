//! IME probe: records what a reactor TextBox reports while an IME composes.
//! No composition events are exposed in 0.101, so this logs on_text_changed only.

use std::time::Duration;

use windows_reactor::*;

#[derive(Clone, Copy)]
enum Message {
    Focus,
}

struct Probe {
    focus: ElementRef<TextBox>,
    _timer: ComponentTimer,
}

impl Component for Probe {
    type Input = ();
    type Message = Message;

    fn create(_: &(), context: &ComponentContext<Self>) -> Self {
        let timer = context.set_timeout(Duration::from_millis(800), Message::Focus);
        Self {
            focus: ElementRef::new(),
            _timer: timer,
        }
    }

    fn update(&mut self, message: Message, _: &ComponentContext<Self>) {
        match message {
            Message::Focus => {
                eprintln!("update focus");
                let queued = self.focus.request_focus();
                eprintln!("focus queued={queued}");
                let _ = self.focus.request_focus_result(|result| {
                    eprintln!("FOCUS {result:?}");
                });
            }
        }
    }

    fn view(&self, _: &(), context: &mut ViewContext<Self>) -> View {
        let text_box = TextBox::new()
            .placeholder_text("Win+Space, type nihao")
            .element_ref(&self.focus)
            .on_text_composition_started(RoutedCallback::new(|info| {
                eprintln!("COMPOSITION START {:?}", info);
                false
            }))
            .on_text_composition_changed(RoutedCallback::new(|info| {
                eprintln!("COMPOSITION CHANGED {:?}", info);
                false
            }))
            .on_text_composition_ended(RoutedCallback::new(|info| {
                eprintln!("COMPOSITION ENDED {:?}", info);
                false
            }));

        context.window_frame("Reactor IME probe", text_box)
    }
}

fn main() {
    eprintln!("ime probe starting");
    App::run_component::<Probe>(()).unwrap();
}
