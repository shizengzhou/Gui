//! Command-line launch arguments understood by the app
//! (`Gui.Core/Config/LaunchArguments.cs`).

use crate::config::config_syntax::is_known_option;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct LaunchArguments {
    pub command: Option<String>,
    pub directory: Option<String>,
    pub overrides: Vec<String>,
    pub config_files: Vec<String>,
    pub default_files: bool,
    pub no_session_save: bool,
}

impl Default for LaunchArguments {
    fn default() -> Self {
        Self {
            command: None,
            directory: None,
            overrides: Vec::new(),
            config_files: Vec::new(),
            default_files: true,
            no_session_save: false,
        }
    }
}

impl LaunchArguments {
    pub fn parse(args: &[String]) -> Self {
        parse(args)
    }

    pub fn to_json(&self) -> String {
        to_json(self)
    }
}

pub fn parse(args: &[String]) -> LaunchArguments {
    let mut result = LaunchArguments::default();

    let mut i = 0usize;
    while i < args.len() {
        let arg = &args[i];
        let mut handled = true;
        if arg == "-e" || arg == "--command" {
            if i + 1 < args.len() {
                result.command = Some(args[i + 1].clone());
                i += 1;
            }
        } else if let Some(rest) = arg.strip_prefix("--command=") {
            result.command = Some(rest.to_string());
        } else if let Some(rest) = arg.strip_prefix("--working-directory=") {
            result.directory = Some(rest.to_string());
        } else if arg == "--no-session-save" {
            result.no_session_save = true;
        } else if let Some(rest) = arg.strip_prefix("--config-file=") {
            result.config_files.push(rest.to_string());
        } else if let Some(rest) = arg.strip_prefix("--config-default-files=") {
            if let Some(flag) = parse_bool_net(rest) {
                result.default_files = flag;
            } else {
                // C# `else if` condition fails: falls through to the generic `--key=` branch.
                handled = false;
            }
        } else {
            handled = false;
        }

        if !handled && arg.starts_with("--") {
            if let Some(eq) = arg.find('=') {
                if eq > 2 {
                    let key = &arg[2..eq];
                    if is_known_option(key) {
                        result.overrides.push(arg[2..].to_string());
                    }
                }
            }
        }
        i += 1;
    }

    result
}

/// .NET `bool.TryParse`: trims whitespace (and NUL chars), case-insensitive True/False only.
fn parse_bool_net(s: &str) -> Option<bool> {
    let t = s.trim_matches(|c: char| c.is_whitespace() || c == '\0');
    if t.eq_ignore_ascii_case("true") {
        Some(true)
    } else if t.eq_ignore_ascii_case("false") {
        Some(false)
    } else {
        None
    }
}

/// Compact JSON object used across the C ABI for launch arguments.
pub fn to_json(args: &LaunchArguments) -> String {
    let mut out = String::from("{\"command\":");
    push_json_opt_string(&mut out, args.command.as_deref());
    out.push_str(",\"directory\":");
    push_json_opt_string(&mut out, args.directory.as_deref());
    out.push_str(",\"overrides\":");
    push_json_array(&mut out, &args.overrides);
    out.push_str(",\"config_files\":");
    push_json_array(&mut out, &args.config_files);
    out.push_str(",\"default_files\":");
    out.push_str(if args.default_files { "true" } else { "false" });
    out.push_str(",\"no_session_save\":");
    out.push_str(if args.no_session_save {
        "true"
    } else {
        "false"
    });
    out.push('}');
    out
}

fn push_json_opt_string(out: &mut String, value: Option<&str>) {
    match value {
        Some(s) => push_json_string(out, s),
        None => out.push_str("null"),
    }
}

fn push_json_array(out: &mut String, items: &[String]) {
    out.push('[');
    for (i, item) in items.iter().enumerate() {
        if i > 0 {
            out.push(',');
        }
        push_json_string(out, item);
    }
    out.push(']');
}

fn push_json_string(out: &mut String, s: &str) {
    out.push('"');
    for ch in s.chars() {
        match ch {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\u{08}' => out.push_str("\\b"),
            '\u{0C}' => out.push_str("\\f"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if (c as u32) < 0x20 => {
                out.push_str(&format!("\\u{:04X}", c as u32));
            }
            c => out.push(c),
        }
    }
    out.push('"');
}
