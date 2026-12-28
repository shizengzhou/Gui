//! Shell command splitting and shell-integration launch planning.
//!
//! Modeled on `Gui.Mac/Sources/GuiMac/Terminal/ShellIntegration.swift` and
//! `PosixPty.swift` (`splitCommand`). Scripts are cached beneath an injectable
//! `cache_dir` and adapted with OSC 7 working-directory and OSC 133 prompt marks
//! for bash, zsh (via `ZDOTDIR` chaining) and fish.

use std::io;
use std::path::{Path, PathBuf};

/// Splits a command line into tokens using `PosixPty.splitCommand` semantics:
/// single and double quotes group, backslash escapes outside single quotes, and
/// whitespace outside quotes separates non-empty tokens.
pub fn split_command(cmd: &str) -> Vec<String> {
    let mut result: Vec<String> = Vec::new();
    let mut current = String::new();
    let mut in_single = false;
    let mut in_double = false;
    let mut escaping = false;

    for ch in cmd.chars() {
        if escaping {
            current.push(ch);
            escaping = false;
            continue;
        }
        if ch == '\\' && !in_single {
            escaping = true;
            continue;
        }
        if ch == '\'' && !in_double {
            in_single = !in_single;
            continue;
        }
        if ch == '"' && !in_single {
            in_double = !in_double;
            continue;
        }
        if ch.is_whitespace() && !in_single && !in_double {
            if !current.is_empty() {
                result.push(std::mem::take(&mut current));
            }
        } else {
            current.push(ch);
        }
    }
    if !current.is_empty() {
        result.push(current);
    }
    result
}

/// Lowercased file name of the shell without an extension (not stripping a leading dot).
pub fn shell_stem(path: &str) -> String {
    let last = Path::new(path)
        .file_name()
        .map(|s| s.to_string_lossy().into_owned())
        .unwrap_or_else(|| {
            path.trim_end_matches('/')
                .rsplit('/')
                .next()
                .unwrap_or("")
                .to_string()
        });
    let mut name = last.to_lowercase();
    if let Some(dot) = name.rfind('.') {
        if dot != 0 {
            name.truncate(dot);
        }
    }
    name
}

/// Swift `ShellIntegration.normalizeMode`.
pub fn normalize_shell_integration_mode(value: &str) -> String {
    let text = value.trim().to_lowercase();
    match text.as_str() {
        "" | "detect" | "auto" | "true" => "detect".to_string(),
        "none" | "false" => "none".to_string(),
        _ => text,
    }
}

/// Typed shell-integration mode. `Disabled` corresponds to Swift's `"none"`.
#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub enum ShellIntegrationMode {
    #[default]
    Detect,
    Disabled,
    Named(String),
}

impl ShellIntegrationMode {
    pub fn from_value(value: &str) -> Self {
        match normalize_shell_integration_mode(value).as_str() {
            "detect" => Self::Detect,
            "none" => Self::Disabled,
            other => Self::Named(other.to_string()),
        }
    }

    pub fn normalized(&self) -> String {
        match self {
            Self::Detect => "detect".to_string(),
            Self::Disabled => "none".to_string(),
            Self::Named(name) => normalize_shell_integration_mode(name),
        }
    }
}

impl From<&str> for ShellIntegrationMode {
    fn from(value: &str) -> Self {
        Self::from_value(value)
    }
}

impl std::str::FromStr for ShellIntegrationMode {
    type Err = std::convert::Infallible;
    fn from_str(s: &str) -> Result<Self, Self::Err> {
        Ok(Self::from_value(s))
    }
}

impl std::fmt::Display for ShellIntegrationMode {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(&self.normalized())
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct ShellIntegrationFeatures {
    pub cursor: bool,
    pub cursor_steady: bool,
    pub title: bool,
    pub sudo: bool,
    pub ssh_env: bool,
    pub ssh_terminfo: bool,
    pub path: bool,
}

impl Default for ShellIntegrationFeatures {
    fn default() -> Self {
        Self {
            cursor: false,
            cursor_steady: false,
            title: true,
            sudo: false,
            ssh_env: false,
            ssh_terminfo: false,
            path: true,
        }
    }
}

impl ShellIntegrationFeatures {
    /// Swift `ShellIntegrationFeatures.parse(_:)`.
    pub fn parse(value: &str) -> Self {
        Self::parse_opt(Some(value))
    }

    pub fn parse_opt(value: Option<&str>) -> Self {
        let mut features = Self::default();
        let Some(value) = value else {
            return features;
        };
        let lowered = value.to_lowercase();
        let tokens = lowered
            .split(|c| matches!(c, ',' | ' ' | '\t'))
            .filter(|t| !t.is_empty());
        for raw in tokens {
            if raw == "true" {
                features.cursor = true;
                features.title = true;
                features.sudo = true;
                features.ssh_env = true;
                features.ssh_terminfo = true;
                features.path = true;
                continue;
            }
            if raw == "false" {
                features.cursor = false;
                features.cursor_steady = false;
                features.title = false;
                features.sudo = false;
                features.ssh_env = false;
                features.ssh_terminfo = false;
                features.path = false;
                continue;
            }
            let (enable, mut token) = match raw.strip_prefix("no-") {
                Some(rest) => (false, rest),
                None => (true, raw),
            };
            let steady = token.contains(":steady");
            if let Some(colon) = token.find(':') {
                token = &token[..colon];
            }
            match token {
                "cursor" => {
                    features.cursor = enable;
                    features.cursor_steady = enable && steady;
                }
                "title" => features.title = enable,
                "sudo" => features.sudo = enable,
                "ssh-env" => features.ssh_env = enable,
                "ssh-terminfo" => features.ssh_terminfo = enable,
                "path" => features.path = enable,
                _ => {}
            }
        }
        features
    }
}

/// Resolved shell launch. `environment` entries override (or, when the value is empty,
/// remove) variables from the base environment, matching `PosixPty.swift`.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ShellLaunchPlan {
    pub executable: String,
    pub arguments: Vec<String>,
    pub argv0: String,
    pub environment: Vec<(String, String)>,
}

impl ShellLaunchPlan {
    /// Full argv including `argv[0]` (`PosixPty`: `[plan.argv0] + plan.arguments`).
    pub fn argv(&self) -> Vec<String> {
        let mut out = Vec::with_capacity(self.arguments.len() + 1);
        out.push(self.argv0.clone());
        out.extend(self.arguments.iter().cloned());
        out
    }

    /// Applies this plan's environment overlay on top of `base` (`PosixPty` rules:
    /// an empty value removes the variable from the environment).
    pub fn merged_environment(&self, base: &[(String, String)]) -> Vec<(String, String)> {
        let mut env: Vec<(String, String)> = base.to_vec();
        for (key, value) in &self.environment {
            if value.is_empty() {
                env.retain(|(k, _)| k != key);
            } else if let Some(slot) = env.iter_mut().find(|(k, _)| k == key) {
                slot.1 = value.clone();
            } else {
                env.push((key.clone(), value.clone()));
            }
        }
        env
    }
}

pub fn default_cache_dir() -> PathBuf {
    std::env::temp_dir().join("gui-shell-integration")
}

pub fn shell_arguments_allowed<S: AsRef<str>>(arguments: &[S]) -> bool {
    const BENIGN: &[&str] = &["-i", "--interactive", "-l", "--login", "-il", "-li"];
    arguments.iter().all(|a| BENIGN.contains(&a.as_ref()))
}

pub fn has_login_flag<S: AsRef<str>>(arguments: &[S]) -> bool {
    arguments
        .iter()
        .any(|a| matches!(a.as_ref(), "-l" | "--login" | "-il" | "-li"))
}

/// Builds a launch plan with shell integration, caching generated scripts under
/// `cache_dir`. Falls back to the plain executable/arguments whenever the command
/// line cannot safely take the integration wrapper (non-benign flags, unsupported
/// shell, or disabled/mismatched mode).
pub fn prepare_launch(
    executable_path: &str,
    arguments: &[String],
    mode: &str,
    features: &ShellIntegrationFeatures,
    environment: &[(String, String)],
    cache_dir: &Path,
) -> io::Result<ShellLaunchPlan> {
    let stem = shell_stem(executable_path);
    let normalized = normalize_shell_integration_mode(mode);
    let supported = matches!(stem.as_str(), "zsh" | "bash" | "fish");
    let wants_integration =
        normalized != "none" && (normalized == "detect" || normalized == stem) && supported;

    let base_name = Path::new(executable_path)
        .file_name()
        .map(|s| s.to_string_lossy().into_owned())
        .unwrap_or_else(|| stem.clone());
    let default_argv0 = if arguments.is_empty() {
        format!("-{base_name}")
    } else {
        executable_path.to_string()
    };

    let plain = || ShellLaunchPlan {
        executable: executable_path.to_string(),
        arguments: arguments.to_vec(),
        argv0: default_argv0.clone(),
        environment: Vec::new(),
    };

    if !wants_integration {
        return Ok(plain());
    }

    match stem.as_str() {
        "bash" => {
            if !shell_arguments_allowed(arguments) {
                return Ok(plain());
            }
            let script = render_template(BASH_TEMPLATE, features);
            let path = cache_dir.join(format!("bash-integration-{}.bash", fnv1a_hex(&script)));
            write_cached_script(&path, &script)?;
            Ok(ShellLaunchPlan {
                executable: executable_path.to_string(),
                arguments: vec![
                    "--rcfile".to_string(),
                    path.to_string_lossy().into_owned(),
                    "-i".to_string(),
                ],
                argv0: "bash".to_string(),
                environment: Vec::new(),
            })
        }
        "zsh" => {
            if !shell_arguments_allowed(arguments) {
                return Ok(plain());
            }
            let original_zdotdir = environment
                .iter()
                .filter(|(k, _)| k == "ZDOTDIR")
                .map(|(_, v)| v.as_str())
                .next_back()
                .unwrap_or("");
            let integration = render_template(ZSH_INTEGRATION_TEMPLATE, features);
            let dir = cache_dir.join(format!(
                "zsh-{}",
                fnv1a_hex(&format!("{integration}{original_zdotdir}"))
            ));
            write_zsh_directory(&dir, &integration)?;
            let login = arguments.is_empty() || has_login_flag(arguments);
            Ok(ShellLaunchPlan {
                executable: executable_path.to_string(),
                arguments: Vec::new(),
                argv0: if login {
                    format!("-{base_name}")
                } else {
                    base_name
                },
                environment: vec![
                    ("ZDOTDIR".to_string(), dir.to_string_lossy().into_owned()),
                    (
                        "__GUI_ORIG_ZDOTDIR".to_string(),
                        original_zdotdir.to_string(),
                    ),
                ],
            })
        }
        "fish" => {
            if !shell_arguments_allowed(arguments) {
                return Ok(plain());
            }
            let script = render_template(FISH_TEMPLATE, features);
            let path = cache_dir.join(format!("fish-integration-{}.fish", fnv1a_hex(&script)));
            write_cached_script(&path, &script)?;
            let login = arguments.is_empty() || has_login_flag(arguments);
            let quoted = fish_quote(&path.to_string_lossy());
            Ok(ShellLaunchPlan {
                executable: executable_path.to_string(),
                arguments: vec![format!("--init-command=source {quoted}")],
                argv0: if login {
                    format!("-{base_name}")
                } else {
                    base_name
                },
                environment: Vec::new(),
            })
        }
        _ => Ok(plain()),
    }
}

/// Like [`prepare_launch`] using the default cache directory under `std::env::temp_dir()`.
pub fn prepare_launch_default_cache(
    executable_path: &str,
    arguments: &[String],
    mode: &str,
    features: &ShellIntegrationFeatures,
    environment: &[(String, String)],
) -> io::Result<ShellLaunchPlan> {
    prepare_launch(
        executable_path,
        arguments,
        mode,
        features,
        environment,
        &default_cache_dir(),
    )
}

fn render_template(template: &str, features: &ShellIntegrationFeatures) -> String {
    template
        .replace("@CURSOR@", if features.cursor { "1" } else { "0" })
        .replace(
            "@CURSOR_STEADY@",
            if features.cursor_steady { "1" } else { "0" },
        )
        .replace("@TITLE@", if features.title { "1" } else { "0" })
}

fn fnv1a_hex(text: &str) -> String {
    let mut value: u32 = 2_166_136_261;
    for byte in text.as_bytes() {
        value ^= u32::from(*byte);
        value = value.wrapping_mul(16_777_619);
    }
    format!("{value:x}")
}

fn write_cached_script(path: &Path, content: &str) -> io::Result<()> {
    if let Some(parent) = path.parent() {
        std::fs::create_dir_all(parent)?;
    }
    if let Ok(existing) = std::fs::read_to_string(path) {
        if existing == content {
            return Ok(());
        }
    }
    std::fs::write(path, content)
}

fn shell_single_quote(value: &str) -> String {
    value.replace('\'', "'\\''")
}

fn fish_quote(path: &str) -> String {
    format!("'{}'", path.replace('\\', "\\\\").replace('\'', "\\'"))
}

fn write_zsh_directory(dir: &Path, integration: &str) -> io::Result<()> {
    std::fs::create_dir_all(dir)?;
    let dir_path = dir.to_string_lossy().into_owned();
    let dir_q = shell_single_quote(&dir_path);
    let user_dir = "${__GUI_ORIG_ZDOTDIR:-$HOME}";

    let zshenv = format!(
        "# Gui shell integration (zsh): source the user's .zshenv, then keep ZDOTDIR here\n\
         # for the rest of startup.\n\
         __gui_zdotdir=\"{user_dir}\"\n\
         if [ -f \"$__gui_zdotdir/.zshenv\" ]; then\n\
         \x20   ZDOTDIR=\"$__gui_zdotdir\"\n\
         \x20   . \"$__gui_zdotdir/.zshenv\"\n\
         fi\n\
         ZDOTDIR='{dir_q}'\n\
         export ZDOTDIR\n"
    );

    let zprofile = format!(
        "__gui_zdotdir=\"{user_dir}\"\n\
         if [ -f \"$__gui_zdotdir/.zprofile\" ]; then\n\
         \x20   ZDOTDIR=\"$__gui_zdotdir\"\n\
         \x20   . \"$__gui_zdotdir/.zprofile\"\n\
         \x20   ZDOTDIR='{dir_q}'\n\
         fi\n"
    );

    let zshrc = format!(
        "__gui_zdotdir=\"{user_dir}\"\n\
         if [ -f \"$__gui_zdotdir/.zshrc\" ]; then\n\
         \x20   ZDOTDIR=\"$__gui_zdotdir\"\n\
         \x20   . \"$__gui_zdotdir/.zshrc\"\n\
         fi\n\
         ZDOTDIR='{dir_q}'\n\
         . '{dir_q}/integration.zsh'\n\
         ZDOTDIR=\"$__gui_zdotdir\"\n\
         export ZDOTDIR\n"
    );

    let zlogin = format!(
        "__gui_zdotdir=\"{user_dir}\"\n\
         if [ -f \"$__gui_zdotdir/.zlogin\" ]; then\n\
         \x20   ZDOTDIR=\"$__gui_zdotdir\"\n\
         \x20   . \"$__gui_zdotdir/.zlogin\"\n\
         fi\n"
    );

    for (name, content) in [
        (".zshenv", zshenv.as_str()),
        (".zprofile", zprofile.as_str()),
        (".zshrc", zshrc.as_str()),
        (".zlogin", zlogin.as_str()),
        ("integration.zsh", integration),
    ] {
        write_cached_script(&dir.join(name), content)?;
    }
    Ok(())
}

const BASH_TEMPLATE: &str = r#"# Gui shell integration for bash (macOS).
# Passed to bash as --rcfile: run the login profile chain first, then install the
# OSC 133 prompt hooks and OSC 7 working-directory report.
if [ -f /etc/profile ]; then
    . /etc/profile
fi
if [ -f "$HOME/.bash_profile" ]; then
    . "$HOME/.bash_profile"
elif [ -f "$HOME/.bash_login" ]; then
    . "$HOME/.bash_login"
elif [ -f "$HOME/.profile" ]; then
    . "$HOME/.profile"
elif [ -f "$HOME/.bashrc" ]; then
    . "$HOME/.bashrc"
fi

__gui_esc=$'\e'
__gui_bel=$'\a'
__gui_cursor=@CURSOR@
__gui_cursor_steady=@CURSOR_STEADY@
__gui_title=@TITLE@
__gui_mark='\[\e]133;B\a\]'
__gui_running=0
__gui_armed=0
__gui_use_ps0=0

__gui_cursor_seq=''
if [ "$__gui_cursor" = 1 ]; then
    if [ "$__gui_cursor_steady" = 1 ]; then __gui_cursor_seq='\e[6 q'; else __gui_cursor_seq='\e[5 q'; fi
fi

if [ -n "${BASH_VERSINFO:-}" ]; then
    if [ "${BASH_VERSINFO[0]}" -gt 4 ] || { [ "${BASH_VERSINFO[0]}" -eq 4 ] && [ "${BASH_VERSINFO[1]}" -ge 4 ]; }; then
        __gui_use_ps0=1
    fi
fi

__gui_user_prompt_count=0
__gui_user_prompt=()
case "$(declare -p PROMPT_COMMAND 2>/dev/null)" in
    'declare -a'*)
        __gui_user_prompt=("${PROMPT_COMMAND[@]}")
        __gui_user_prompt_count=${#__gui_user_prompt[@]}
        ;;
    *)
        if [ -n "${PROMPT_COMMAND:-}" ]; then
            __gui_user_prompt=("$PROMPT_COMMAND")
            __gui_user_prompt_count=1
        fi
        ;;
esac

__gui_preexec() {
    if [ "${__gui_armed:-0}" = 1 ]; then
        __gui_armed=0
        trap - DEBUG
        __gui_running=1
        if [ "$__gui_cursor" = 1 ]; then printf "$__gui_cursor_seq"; fi
        printf '%s]133;C%s' "$__gui_esc" "$__gui_bel"
    fi
}

__gui_precmd() {
    local status=$?
    trap - DEBUG
    __gui_armed=0
    if [ "${__gui_running:-0}" = 1 ]; then
        printf '%s]133;D;%s%s' "$__gui_esc" "$status" "$__gui_bel"
        __gui_running=0
    elif [ "$__gui_use_ps0" = 1 ]; then
        printf '%s]133;D;%s%s' "$__gui_esc" "$status" "$__gui_bel"
    fi
    if [ "$__gui_user_prompt_count" -gt 0 ]; then
        local __gui_i
        for ((__gui_i=0; __gui_i<__gui_user_prompt_count; __gui_i++)); do
            eval "${__gui_user_prompt[$__gui_i]}"
        done
    fi
    local __gui_dir=${PWD//%/%25}
    __gui_dir=${__gui_dir// /%20}
    __gui_dir=${__gui_dir//#/%23}
    printf '%s]7;file://%s%s%s' "$__gui_esc" "${HOSTNAME:-localhost}" "$__gui_dir" "$__gui_bel"
    if [ "$__gui_title" = 1 ]; then
        printf '%s]2;%s%s' "$__gui_esc" "$PWD" "$__gui_bel"
    fi
    printf '%s]133;A%s' "$__gui_esc" "$__gui_bel"
    if [ "$__gui_cursor" = 1 ]; then printf "$__gui_cursor_seq"; fi
    case "$PS1" in
        *"$__gui_mark") ;;
        *) PS1="${PS1-}$__gui_mark" ;;
    esac
    if [ "$__gui_use_ps0" != 1 ]; then
        __gui_armed=1
        trap '__gui_preexec' DEBUG
    fi
}

if [ "$__gui_use_ps0" = 1 ]; then
    __gui_ps0='\[\e]133;C\a\]'
    if [ "$__gui_cursor" = 1 ]; then
        if [ "$__gui_cursor_steady" = 1 ]; then __gui_ps0='\[\e[6q\e]133;C\a\]'; else __gui_ps0='\[\e[5q\e]133;C\a\]'; fi
    fi
    PS0="${__gui_ps0}${PS0-}"
fi

PROMPT_COMMAND=__gui_precmd
"#;

const ZSH_INTEGRATION_TEMPLATE: &str = r#"# Gui shell integration for zsh.
__gui_esc=$'\e'
__gui_bel=$'\a'
__gui_cursor=@CURSOR@
__gui_cursor_steady=@CURSOR_STEADY@
__gui_title=@TITLE@
__gui_running=0
__gui_prompt_mark="%{${__gui_esc}]133;B${__gui_bel}%}"

__gui_precmd() {
    local __gui_status=$?
    if [ "${__gui_running:-0}" = 1 ]; then
        printf '%s]133;D;%s%s' "$__gui_esc" "$__gui_status" "$__gui_bel"
        __gui_running=0
    fi
    local __gui_dir=${PWD//%/%25}
    __gui_dir=${__gui_dir// /%20}
    __gui_dir=${__gui_dir//#/%23}
    printf '%s]7;file://%s%s%s' "$__gui_esc" "${HOST:-localhost}" "$__gui_dir" "$__gui_bel"
    if [ "$__gui_title" = 1 ]; then
        printf '%s]2;%s%s' "$__gui_esc" "$PWD" "$__gui_bel"
    fi
    printf '%s]133;A%s' "$__gui_esc" "$__gui_bel"
    if [ "$__gui_cursor" = 1 ]; then
        if [ "$__gui_cursor_steady" = 1 ]; then printf '\e[6 q'; else printf '\e[5 q'; fi
    fi
    return $__gui_status
}

__gui_preexec() {
    __gui_running=1
    if [ "$__gui_cursor" = 1 ]; then
        if [ "$__gui_cursor_steady" = 1 ]; then printf '\e[6 q'; else printf '\e[5 q'; fi
    fi
    printf '%s]133;C%s' "$__gui_esc" "$__gui_bel"
}

__gui_prompt_end() {
    local __gui_status=$?
    PROMPT="${PROMPT//$__gui_prompt_mark/}"
    PROMPT="${PROMPT}${__gui_prompt_mark}"
    return $__gui_status
}

typeset -ga precmd_functions preexec_functions
precmd_functions=(__gui_precmd ${precmd_functions:#__gui_precmd})
preexec_functions=(__gui_preexec ${preexec_functions:#__gui_preexec})
precmd_functions=(${precmd_functions:#__gui_prompt_end} __gui_prompt_end)
"#;

const FISH_TEMPLATE: &str = r#"# Gui shell integration for fish.
set -g __gui_esc (printf '\e')
set -g __gui_bel (printf '\a')
set -g __gui_cursor @CURSOR@
set -g __gui_cursor_steady @CURSOR_STEADY@
set -g __gui_title @TITLE@
set -g __gui_running 0

function __gui_set_cursor
    if test "$__gui_cursor" = 1
        if test "$__gui_cursor_steady" = 1
            printf '\e[6 q'
        else
            printf '\e[5 q'
        end
    end
end

function __gui_preexec --on-event fish_preexec
    set -g __gui_running 1
    __gui_set_cursor
    printf '%s]133;C%s' "$__gui_esc" "$__gui_bel"
end

function __gui_restore_status
    return $argv[1]
end

functions -q __gui_original_fish_prompt; or functions -c fish_prompt __gui_original_fish_prompt

function fish_prompt
    set -l __gui_status $status
    if test "$__gui_running" = 1
        printf '%s]133;D;%s%s' "$__gui_esc" "$__gui_status" "$__gui_bel"
        set -g __gui_running 0
    end
    set -l __gui_dir (string replace -a '%' '%25' -- "$PWD")
    set __gui_dir (string replace -a ' ' '%20' -- "$__gui_dir")
    set __gui_dir (string replace -a '#' '%23' -- "$__gui_dir")
    set -l __gui_host localhost
    set -l __gui_h (hostname 2>/dev/null)
    if test -n "$__gui_h"
        set __gui_host $__gui_h
    end
    printf '%s]7;file://%s%s%s' "$__gui_esc" "$__gui_host" "$__gui_dir" "$__gui_bel"
    if test "$__gui_title" = 1
        printf '%s]2;%s%s' "$__gui_esc" "$PWD" "$__gui_bel"
    end
    printf '%s]133;A%s' "$__gui_esc" "$__gui_bel"
    __gui_set_cursor
    __gui_restore_status $__gui_status
    if functions -q __gui_original_fish_prompt
        __gui_original_fish_prompt
    else
        printf '%s %s> ' (whoami) (prompt_pwd)
    end
    printf '%s]133;B%s' "$__gui_esc" "$__gui_bel"
end
"#;

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Write;
    use std::process::{Command, Stdio};

    fn strs(items: &[&str]) -> Vec<String> {
        items.iter().map(|s| (*s).to_string()).collect()
    }

    fn temp_root(tag: &str) -> PathBuf {
        let nanos = std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .unwrap()
            .as_nanos();
        let dir = std::env::temp_dir().join(format!(
            "gui-shell-test-{tag}-{}-{nanos}",
            std::process::id()
        ));
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn split_command_quotes_and_escapes() {
        assert_eq!(split_command("/bin/zsh"), vec!["/bin/zsh"]);
        assert_eq!(split_command("bash -i -l"), vec!["bash", "-i", "-l"]);
        assert_eq!(
            split_command("/bin/sh -c 'echo \"hi there\"' \"a b\" c\\ d"),
            vec!["/bin/sh", "-c", "echo \"hi there\"", "a b", "c d"]
        );
        assert_eq!(split_command("a\\'b 'c\\'"), vec!["a'b", "c\\"]);
        assert_eq!(split_command("  \t\n "), Vec::<String>::new());
        assert_eq!(shell_stem("/usr/local/bin/zsh"), "zsh");
        assert_eq!(shell_stem("/bin/BASH.EXE"), "bash");
        assert_eq!(shell_stem("fish"), "fish");
    }

    #[test]
    fn mode_and_features() {
        assert_eq!(normalize_shell_integration_mode(" Auto "), "detect");
        assert_eq!(normalize_shell_integration_mode("FALSE"), "none");
        assert_eq!(normalize_shell_integration_mode("zsh"), "zsh");
        assert_eq!(
            ShellIntegrationMode::from_value("none"),
            ShellIntegrationMode::Disabled
        );
        assert_eq!(
            ShellIntegrationMode::from_value("true"),
            ShellIntegrationMode::Detect
        );

        let f = ShellIntegrationFeatures::parse("true, no-sudo, cursor:steady");
        assert!(f.cursor && f.cursor_steady && f.title && f.path);
        assert!(!f.sudo);
        assert!(f.ssh_env && f.ssh_terminfo);
        let f2 = ShellIntegrationFeatures::parse("false,cursor");
        assert!(f2.cursor && !f2.title && !f2.path);
        assert!(!f2.cursor_steady);
    }

    #[test]
    fn bash_plan_and_script_run() {
        let root = temp_root("bash");
        let cache = root.join("cache");
        let features = ShellIntegrationFeatures::default();
        let plan = prepare_launch("/bin/bash", &[], "detect", &features, &[], &cache).unwrap();
        assert_eq!(plan.argv0, "bash");
        assert_eq!(plan.arguments.len(), 3);
        assert_eq!(plan.arguments[0], "--rcfile");
        assert_eq!(plan.arguments[2], "-i");

        let rc_path = &plan.arguments[1];
        assert!(Path::new(rc_path).is_file());
        let status = Command::new("/bin/bash")
            .arg("-n")
            .arg(rc_path)
            .status()
            .unwrap();
        assert!(status.success(), "bash -n rejected generated rc file");

        // Run interactive bash with the rcfile over pipes and look for OSC 133 A/B and OSC 7.
        let home = root.join("home");
        std::fs::create_dir_all(&home).unwrap();
        let mut child = Command::new("/bin/bash")
            .args(&plan.arguments)
            .env("HOME", &home)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::piped())
            .spawn()
            .unwrap();
        {
            let mut stdin = child.stdin.take().unwrap();
            stdin.write_all(b"echo MARKER_OK\nexit\n").unwrap();
        }
        let output = child.wait_with_output().unwrap();
        let stdout = String::from_utf8_lossy(&output.stdout);
        assert!(stdout.contains("MARKER_OK"), "stdout: {stdout}");
        assert!(
            stdout.contains("\x1b]133;A"),
            "missing OSC 133;A in {stdout:?}"
        );
        assert!(
            stdout.contains("\x1b]7;file://"),
            "missing OSC 7 in {stdout:?}"
        );

        // Non-benign flags fall back to the plain command.
        let plain = prepare_launch(
            "/bin/bash",
            &strs(&["-c", "echo hi"]),
            "detect",
            &features,
            &[],
            &cache,
        )
        .unwrap();
        assert_eq!(plain.arguments, strs(&["-c", "echo hi"]));
        assert_eq!(plain.argv0, "/bin/bash");

        std::fs::remove_dir_all(&root).ok();
    }

    #[cfg(unix)]
    #[test]
    fn zsh_plan_syntax_and_zdotdir_chaining() {
        use std::os::unix::process::CommandExt;
        if !Path::new("/bin/zsh").exists() {
            return;
        }
        let root = temp_root("zsh");
        let cache = root.join("cache with space"); // exercise quoting
        let user_zd = root.join("user-zdotdir");
        std::fs::create_dir_all(&user_zd).unwrap();
        let log = root.join("trace.log");
        std::fs::write(
            user_zd.join(".zshenv"),
            format!(
                "print -r -- \"zshenv_zd=$ZDOTDIR\" >> '{}'\n",
                log.display()
            ),
        )
        .unwrap();
        std::fs::write(
            user_zd.join(".zshrc"),
            format!("print -r -- \"zshrc_zd=$ZDOTDIR\" >> '{}'\n", log.display()),
        )
        .unwrap();

        let features = ShellIntegrationFeatures::default();
        let base_env = vec![
            (
                "ZDOTDIR".to_string(),
                user_zd.to_string_lossy().into_owned(),
            ),
            ("KEEP".to_string(), "1".to_string()),
        ];
        let plan = prepare_launch("/bin/zsh", &[], "detect", &features, &base_env, &cache).unwrap();
        assert_eq!(plan.argv0, "-zsh");
        assert!(plan.arguments.is_empty());

        let overlay_dir = plan
            .environment
            .iter()
            .find(|(k, _)| k == "ZDOTDIR")
            .map(|(_, v)| PathBuf::from(v))
            .unwrap();
        for name in [
            ".zshenv",
            ".zprofile",
            ".zshrc",
            ".zlogin",
            "integration.zsh",
        ] {
            let path = overlay_dir.join(name);
            assert!(path.is_file(), "missing {name}");
            let status = Command::new("/bin/zsh")
                .arg("-n")
                .arg(&path)
                .status()
                .unwrap();
            assert!(status.success(), "zsh -n failed for {name}");
        }

        let merged = plan.merged_environment(&base_env);
        let mut cmd = Command::new(&plan.executable);
        cmd.arg0(&plan.argv0)
            .args([
                "-i",
                "-c",
                "print -r -- \"after_zd=$ZDOTDIR\" >> \"$TRACE_LOG\"; exit",
            ])
            .envs(merged.iter().map(|(k, v)| (k, v)))
            .env("TRACE_LOG", &log)
            .env("HOME", root.join("home"))
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::piped());
        let out = cmd.output().unwrap();
        assert!(
            out.status.success(),
            "zsh failed: {}",
            String::from_utf8_lossy(&out.stderr)
        );

        let trace = std::fs::read_to_string(&log).unwrap();
        assert!(trace.contains("zshenv_zd="), "trace: {trace}");
        assert!(
            trace.contains(&format!("zshrc_zd={}", user_zd.display())),
            "user .zshrc should see its own ZDOTDIR: {trace}"
        );
        assert!(
            trace.contains(&format!("after_zd={}", user_zd.display())),
            "ZDOTDIR should be restored to original after startup: {trace}"
        );

        std::fs::remove_dir_all(&root).ok();
    }

    #[test]
    fn fish_plan_and_disabled_mode() {
        let root = temp_root("fish");
        let features = ShellIntegrationFeatures::default();
        let plan = prepare_launch(
            "/opt/homebrew/bin/fish",
            &strs(&["-i"]),
            "fish",
            &features,
            &[],
            &root,
        )
        .unwrap();
        assert_eq!(plan.argv0, "fish"); // non-empty benign args -> no leading dash in Swift
        assert_eq!(plan.arguments.len(), 1);
        assert!(plan.arguments[0].starts_with("--init-command=source '"));
        let script_path = plan.arguments[0]
            .trim_start_matches("--init-command=source '")
            .trim_end_matches('\'');
        assert!(Path::new(script_path).is_file());
        if let Ok(fish) = which_fish() {
            assert!(Command::new(fish)
                .arg("-n")
                .arg(script_path)
                .status()
                .unwrap()
                .success());
        }

        let disabled = prepare_launch("/bin/bash", &[], "none", &features, &[], &root).unwrap();
        assert_eq!(disabled.argv0, "-bash");
        assert!(disabled.arguments.is_empty());
        assert!(disabled.environment.is_empty());

        let mismatched = prepare_launch("/bin/bash", &[], "zsh", &features, &[], &root).unwrap();
        assert!(mismatched.arguments.is_empty());

        std::fs::remove_dir_all(&root).ok();
    }

    fn which_fish() -> io::Result<PathBuf> {
        for p in [
            "/opt/homebrew/bin/fish",
            "/usr/local/bin/fish",
            "/usr/bin/fish",
        ] {
            if Path::new(p).exists() {
                return Ok(PathBuf::from(p));
            }
        }
        Err(io::Error::new(
            io::ErrorKind::NotFound,
            "fish not installed",
        ))
    }
}
