# Voice Coder

Hands-free dictation for Windows that types into **any** application, with spoken commands for symbols, Enter, Tab and deleting. It works in English and Hungarian, and new languages can be added in the launcher with a few clicks. It was built as an accessibility tool for people who cannot use a keyboard comfortably.

> **AI-generated code: please read**
> Most of this project's code and documentation was written with the help of an AI assistant (Claude by Anthropic), directed and tested by the author. AI-written code can contain bugs, mistakes and unexpected behavior, and some parts may not have been tested on every setup.
>
> - Read the code before you run it. The launcher types keystrokes into whatever window has focus, starts a local server, and can start and close programs on your computer.
> - Do not use it where a wrong keystroke could cause harm or data loss (for example in a terminal with administrator rights, or when handling important documents) unless you have tested it there first.
> - The software is provided as is, without warranty of any kind. You use it at your own risk.
> - Found a bug? Please open an issue.

You can speak with either of two engines and switch between them at any time:

| Engine | How it works | Needs internet |
|---|---|---|
| **Google** (browser speech) | Uses the speech recognition built into Chrome or Edge | Yes |
| **Local** (faster-whisper) | Runs a Whisper model on your own PC | No (only to download a model once) |

## Features

- Types recognized text into whatever window has focus
- Two engines: browser speech and local faster-whisper
- Several local models: tiny, base, small, medium, large-v3 (switchable at runtime)
- English and Hungarian built in; add more languages in the launcher with a few clicks, no code editing ([guide](ADDING_A_LANGUAGE.md))
- Spoken commands for symbols and keys: "open paren", "new line", "delete word", "nyitó zárójel", "új sor", "törlés"
- Editable command list, shared by the launcher and the voice window
- Control window with engine, language, model, hotkeys, language list and command editor
- Topmost, click-through HUD showing listening status and the last phrase
- Global toggle hotkey and an emergency kill switch that releases held keys

## Requirements

- Windows 10 or 11
- [AutoHotkey v2](https://www.autohotkey.com/)
- [Python 3](https://www.python.org/downloads/) (available as `pythonw`, `python` or `py`)
- Google Chrome or Microsoft Edge
- Optional, for the local engine: `pip install faster-whisper`

## Install and run

1. Put these files in one folder:
   - `voice_coder_launcher.ahk`
   - `voice_coder.html`
   - `voice_coder_server.py`
2. *(Optional, for the local engine)* run `pip install faster-whisper`.
3. Double-click `voice_coder_launcher.ahk`.

The launcher starts a small helper server that only listens on your own computer (`127.0.0.1:8765`), opens the voice window in its own browser window, and shows the control window. Allow the microphone the first time the browser asks. The launcher uses its own browser profile, so the permission is remembered.

## Using it

1. Click into the application you want to type in.
2. Press **F5** (or use the button in the voice window or the launcher) to start listening.
3. Speak. The text appears where your cursor is.
4. Press **F5** again to stop.

If your first choice fails (for example the local model is not ready), the voice window says why and you can switch the engine to Google.

### Hotkeys

| Default | Action |
|---|---|
| `F5` | Start or stop listening |
| `Ctrl+Shift+F12` | Emergency kill switch: quits everything and releases held keys |

Change them in the launcher's **Hotkeys** tab. They are saved in `voice_coder.ini`.

### Local models

Pick a model in the launcher and press **Load model**. The first time you use a model, it is downloaded from Hugging Face. Larger models are more accurate, especially for languages other than English, but they are slower and need more memory.

| Model | Download size (approx.) | Notes |
|---|---|---|
| tiny | ~75 MB | fastest, least accurate |
| base | ~150 MB | |
| small | ~500 MB | default |
| medium | ~1.5 GB | |
| large-v3 | ~3 GB | most accurate, heaviest |

The launcher's status line shows whether the model is loading, ready, or not detected (with the reason).

## Spoken commands

Commands live in a plain list, one per line:

```
spoken phrase => output | spacing
```

Examples:

```
open paren => ( | open
comma => , | punct
new line => \n | raw
delete word => key:^{Backspace} | raw
nyitó zárójel => ( | open
új sor => \n | raw
```

- `\n` is Enter and `\t` is Tab.
- `key:` followed by AutoHotkey key names presses keys instead of typing text.
- Spacing is one of `tight`, `open`, `close`, `punct`, `op`, `raw`.

Edit the list in the launcher's **Commands** tab or at the bottom of the voice window. The full format and the built-in delete commands are described in [ADDING_A_LANGUAGE.md](ADDING_A_LANGUAGE.md).

Command words are recognized anywhere in a spoken sentence. If you say "delete" while dictating, it acts as the command and is not typed.

## Adding a language

Open the launcher's **Languages** tab, pick a language from the list (about 25 are included) and press **Add**. If yours is not listed, enter its Whisper code, a name and the Google speech code. Then add its spoken commands in the **Commands** tab. No code needs to be edited. See [ADDING_A_LANGUAGE.md](ADDING_A_LANGUAGE.md).

## Adding your own speech engine (current method)

Engines are defined in `voice_coder.html`, in the `ENGINES` list in the script, right after the two built-in engines (Google and Local). Each engine is one block:

```js
ENGINES.myengine = {
  name: "My engine",                       // shown in the engine dropdown
  async check() {                          // is it usable right now?
    return { ok: true, msg: "Ready." };    // or { ok: false, msg: "why not" }
  },
  async start(lang, ctx) {                 // begin listening
    // lang = language code from the Languages tab, e.g. "en" or "hu"
    // call ctx.emit("recognized text") for each finished phrase
    // ctx.status("message") shows a status line
    // ctx.fatal("message") stops listening and shows the message
  },
  stop() {                                 // stop listening and release the microphone
  }
};
```

What you get for free: the new engine appears in the voice window's dropdown, and everything after recognition (spoken commands, typing into other windows, the HUD, the toggle hotkey) works with it unchanged.

Good examples to copy:
- `ENGINES.google` wraps the browser's built-in speech recognition.
- `ENGINES.local` records audio in the page and posts it to the helper server (`/transcribe`). To add another local model (for example Vosk or whisper.cpp), copy this pattern and add a matching endpoint to `voice_coder_server.py`.

Current limits:
- The launcher's engine dropdown only lists Google and Local. Choose a custom engine in the voice window instead.
- The server only knows faster-whisper models.
- Engines are added by editing code. A simpler way (engine files and settings for engine and model locations) is planned for the next version.

## Privacy

- **Local engine:** audio stays on your computer.
- **Google engine:** the browser sends your speech to its online speech service (Chrome to Google, Edge to Microsoft). Use the local engine if that is not acceptable.
- The helper server only accepts connections from your own computer.

## Troubleshooting

| Problem | What to try |
|---|---|
| "Local engine not detected" | Run `pip install faster-whisper` with the same Python the launcher uses, then reload the model. The launcher shows the exact error. |
| Model download messages about Hugging Face or symlinks | Harmless warnings. The download still works. |
| Server does not start | Check that Python is installed and runs as `pythonw`, `python` or `py`. Errors from the server are written to `voice_coder_server.log`. |
| Port 8765 already in use | Close any other copy of Voice Coder, or end the leftover Python process. |
| Microphone blocked | Allow the microphone for the voice window in the browser, then press start again. |
| Text goes to the wrong window | Click into the target application first. Text is typed into whichever window has focus. |
| Poor Hungarian or other-language results with the local engine | Try a larger model. |

## Files

| File | Purpose |
|---|---|
| `voice_coder_launcher.ahk` | Control window (engine, language, model, hotkeys, languages, commands), HUD, starts the server, types the text |
| `voice_coder.html` | Voice window: engines, languages, spoken-command processing |
| `voice_coder_server.py` | Local helper server: serves the page, runs the local model, shares commands |
| `ADDING_A_LANGUAGE.md` | Guide to adding languages and writing commands |

Created while running (you may want to add them to `.gitignore`):

```
voice_coder.ini
voice_commands.txt
voice_languages.txt
voice_coder_server.log
vc_profile/
```

## About

Voice Coder was made by Dani, who is mobility-impaired (in Hungarian: *mozgássérült*), to give people like him accessibility tools where game and software companies do not.

Készítette: Dani, mozgássérült fejlesztő, mozgássérült embereknek.

## License

Add a license file of your choice before publishing (for example MIT).
