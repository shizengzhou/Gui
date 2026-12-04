using System.Diagnostics;
using System.Globalization;
using System.Text;

// Writes a fixed amount of terminal payload to stdout and records how long the write took next
// to how many bytes it pushed. The write is paced by the terminal: a pseudoconsole only accepts
// output as fast as its host drains it, so the elapsed time is how quickly the terminal swallows
// the flood. tests/perf-terminals.ps1 launches this inside each terminal; tests/perf-pty.ps1
// uses the scenario switch below to drive the vtebench-style escape-sequence workloads.
//
// Usage: emit.exe <megabytes> <result-path> [scenario] [cols] [rows]
//   scenario: plain | cursor | sgr | dense | light | scroll | scroll-full | scroll-top |
//             scroll-bottom | scroll-top-small | scroll-bottom-small | sync | unicode
// Result file stays a single line "<elapsedMs F1> <bytes>" for the existing harness.
int megabytes = args.Length > 0 ? int.Parse(args[0], CultureInfo.InvariantCulture) : 64;
string result = args.Length > 1 ? args[1] : "result.txt";
string scenario = args.Length > 2 ? args[2] : "plain";
int cols = args.Length > 3 ? int.Parse(args[3], CultureInfo.InvariantCulture) : 80;
int rows = args.Length > 4 ? int.Parse(args[4], CultureInfo.InvariantCulture) : 24;

byte[] payload = BuildBlock(scenario, cols, rows);
if (payload.Length == 0)
{
    Console.Error.WriteLine("unknown scenario: " + scenario);
    return 1;
}

Stream stdout = Console.OpenStandardOutput();
long total = 0;
var watch = Stopwatch.StartNew();
for (int i = 0; i < megabytes; i++)
{
    stdout.Write(payload, 0, payload.Length);
    total += payload.Length;
}
stdout.Flush();
watch.Stop();

File.WriteAllText(result,
    watch.Elapsed.TotalMilliseconds.ToString("F1", CultureInfo.InvariantCulture) + " " +
    total.ToString(CultureInfo.InvariantCulture));
return 0;

// ---------------- payload builders ----------------

// A ~1 MiB block of whole lines (or whole cursor-motion commands), so no UTF-8 sequence or
// escape sequence is ever cut at the block boundary when the block is repeated.
static byte[] BuildBlock(string scenario, int cols, int rows)
{
    var sb = new StringBuilder(1024 * 1024 + 256);
    int line = 0;
    switch (scenario)
    {
        case "plain":
            while (sb.Length < 1024 * 1024)
            {
                sb.Append(line.ToString("D8", CultureInfo.InvariantCulture))
                  .Append("  2026-11-13T12:00:00.000Z  INFO  worker  completed request  path=/api/v1/items/")
                  .Append((line % 100000).ToString(CultureInfo.InvariantCulture))
                  .Append("  duration=").Append((line % 977).ToString(CultureInfo.InvariantCulture)).Append("ms")
                  .Append("\r\n");
                line++;
            }
            break;

        case "cursor":
            // Snake the cursor around the grid, one positioned glyph per command.
            while (sb.Length < 1024 * 1024)
            {
                char glyph = (char)('A' + line % 26);
                int r = line % rows + 1;
                int c = line % cols + 1;
                sb.Append('\u001b').Append('[').Append(r).Append(';').Append(c).Append('H').Append(glyph);
                line++;
            }
            break;

        case "sgr":
            // Escape-heavy coloured segments: 24-bit fg, bold, reset.
            while (sb.Length < 1024 * 1024)
            {
                sb.Append("\u001b[38;2;").Append(line * 31 % 256).Append(';')
                  .Append(line * 53 % 256).Append(';').Append(line * 97 % 256)
                  .Append("mcolored segment ").Append(line % 1000)
                  .Append("\u001b[1m bold\u001b[0m plain tail text for the line\r\n");
                line++;
            }
            break;

        case "dense":
            // Every cell carries 256-colour fg/bg plus bold/italic/underline (vtebench dense_cells).
            while (sb.Length < 1024 * 1024)
            {
                sb.Append("\u001b[H");
                for (int r = 0; r < rows; r++)
                {
                    for (int c = 0; c < cols; c++)
                    {
                        int index = r + c + line;
                        int fg = index % 156 + 100;
                        int bg = 255 - index % 156 + 100;
                        sb.Append("\u001b[38;5;").Append(fg).Append(";48;5;").Append(bg)
                          .Append(";1;3;4m").Append((char)('A' + (r + c) % 26));
                    }
                }
                line++;
            }
            break;

        case "light":
            // Fill the whole grid repeatedly without scrolling (vtebench light_cells).
            while (sb.Length < 1024 * 1024)
            {
                sb.Append("\u001b[H");
                string row = new string('A', cols);
                for (int r = 0; r < rows; r++) sb.Append(row);
                line++;
            }
            break;

        case "scroll":
        case "scroll-full":
        case "scroll-top":
        case "scroll-bottom":
        case "scroll-top-small":
        case "scroll-bottom-small":
            sb.Append(ScrollRegion(scenario, cols, rows));
            while (sb.Length < 1024 * 1024)
            {
                if (scenario == "scroll-full")
                    sb.Append(new string('A', cols)).Append('\n');
                else
                    sb.Append('y').Append('\n');
                line++;
            }
            break;

        case "sync":
            // Vim-style dense escapes wrapped in a synchronised update (vtebench sync_medium_cells).
            while (sb.Length < 1024 * 1024)
            {
                sb.Append("\u001b[?2026h\u001b[H\u001b[2J");
                for (int r = 0; r < rows; r++)
                {
                    sb.Append("\u001b[38;5;").Append(r % 156 + 100).Append('m');
                    sb.Append(new string((char)('A' + r % 26), cols));
                    sb.Append("\u001b[K\r\n");
                }
                sb.Append("\u001b[?2026l");
                line++;
            }
            break;

        case "unicode":
            // CJK, kana, Hangul, emoji and combining marks: UTF-8 joined across chunks +
            // grapheme-width measurement (Gui.PerfTests BuildUnicode / vtebench unicode).
            string[] samples =
            {
                "\u65e5\u5fd7\u8f93\u51fa\uff1a\u4e2d\u6587\u6d4b\u8bd5 0123456789",
                "\u30c6\u30ad\u30b9\u30c8\u3092\u66f4\u65b0\u3057\u307e\u3057\u305f",
                "\ud55c\uad6d\uc5b4 \ud14c\uc2a4\ud2b8 \uc644\ub8cc",
                "\ud83d\ude80\ud83c\udf89 deployed \u2705 to production",
                "e\u0301 a\u0308 n\u0303 combining marks",
            };
            while (sb.Length < 1024 * 1024)
            {
                sb.Append(samples[line % samples.Length]).Append("\r\n");
                line++;
            }
            break;

        default:
            return Array.Empty<byte>();
    }

    return Encoding.UTF8.GetBytes(sb.ToString());
}

static string ScrollRegion(string scenario, int cols, int rows)
{
    // Set a scroll region then home, matching vtebench's scrolling* setups.
    int top = 1, bottom = rows;
    switch (scenario)
    {
        case "scroll-top": top = 2; break;
        case "scroll-bottom": bottom = rows - 1; break;
        case "scroll-top-small": top = rows / 2; break;
        case "scroll-bottom-small": bottom = rows / 2; break;
    }
    return "\u001b[?1049h" + (top != 1 || bottom != rows
        ? "\u001b[" + top + ";" + bottom + "r"
        : string.Empty);
}
