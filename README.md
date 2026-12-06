# Voice Coder (v4.0)

Hands-free dictation for Windows that types into **any** application, with spoken commands for symbols, Enter, Tab and deleting. It works in English and Hungarian, and new languages can be added in the launcher with a few clicks. It was built as an accessibility tool for people who cannot use a keyboard comfortably. It also works as a regular speech-to-text tool for emails, documents, chat and notes.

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
- Several local models: tiny, base, small, medium, large-v3, or your own model folder (switchable at runtime)
- Engine files: add speech engines by dropping a `.js` file into the `engines` folder
- Settings for where models are stored
- Speed options: NVIDIA GPU support, faster decoding, adjustable pause before a phrase is sent
- English and Hungarian built in; add more languages in the launcher with a few clicks, no code editing ([guide](ADDING_A_LANGUAGE.md))
- Option to remove the punctuation that engines add by themselves (final period only, or all of it)
- Dictation mode: one switch turns the spoken commands off for plain speech-to-text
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

### Punctuation and dictation mode

Both settings are on the launcher's Control tab and in the voice window, and they stay in sync.

- **Punctuation:** engines, Whisper in particular, add periods and commas by themselves. Choose **Keep the engine's punctuation** (default), **Remove the final period**, or **Remove all engine punctuation**. Removing all of it keeps dots inside words and numbers (`3.5`, `file.txt`). Your spoken commands such as "comma" and "period" still work, because they are applied afterwards.
- **Dictation mode:** turns all spoken commands off, so every word is typed as it is heard. Use it for emails, documents and chat, where words like "delete", "enter" or "tab" should be typed and not obeyed.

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

## If dictation feels slow

Where the delay comes from, and what to change:

| Cause | What to do |
|---|---|
| Large local model (medium, large-v3) | Use `small`, `base` or `tiny`. This is usually the biggest factor on a CPU. |
| Local model running on the CPU | If you have an NVIDIA graphics card, choose **NVIDIA GPU (CUDA)** in the Settings tab. It needs the CUDA libraries that faster-whisper requires (see its documentation). If the GPU cannot be used, the CPU is used instead, and the reason is written to the server log. |
| Careful decoding | Keep **Faster, slightly less accurate decoding** ticked (default). Untick it for the most accurate text. |
| Waiting for the end of a phrase | The local engine waits for a pause before sending. Lower **Pause before sending** in the voice window. Too low and long sentences may be cut into pieces. |
| Google engine | The browser decides when a phrase is finished and needs the internet. Not much can be changed. Try the local engine with a small model. |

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

## Adding your own speech engine

Engines are plain JavaScript files. Put a `.js` file in the `engines` folder next to the launcher, restart the launcher, and the engine appears in the engine dropdown of both the launcher and the voice window. Spoken commands, typing, the HUD and the hotkeys all work with it unchanged. The launcher's Settings tab has an **Open engines folder** button.

A ready-made example is in `engines/custom_http_engine.js.example`. It sends each spoken phrase to a web service of your choice and expects `{"text": "..."}` back. Rename it to `custom_http_engine.js` and set its address to try it.

An engine file registers itself like this:

```js
ENGINES.myengine = {
  name: "My engine",                       // shown in the engine dropdowns
  sensitivity: true,                       // optional: show the microphone sensitivity slider
  async check() {                          // is it usable right now?
    return { ok: true, msg: "Ready." };    // or { ok: false, msg: "why not" }
  },
  async start(lang, ctx) {                 // begin listening
    // lang = language code from the Languages tab, e.g. "en" or "hu"
    // ctx.emit("recognized text")  for each finished phrase
    // ctx.status("message")        shows a status line
    // ctx.fatal("message")         stops listening and shows the message
  },
  stop() {                                 // stop listening and release the microphone
  }
};
```

Engine files can use `ENGINES`, `api()`, `$()`, `log()` and `setStatus()` from the voice window. Good built-in examples are `ENGINES.google` (wraps the browser's speech recognition) and `ENGINES.local` (records audio and posts it to the helper server) in `voice_coder.html`.

Notes:
- An engine file is ordinary code that runs inside the voice window. Only add engine files you trust and have read.
- Another local model (for example Vosk or whisper.cpp) needs a matching endpoint in `voice_coder_server.py`. The server only runs faster-whisper models itself.

## Settings: where models are stored

The launcher's **Settings** tab controls where speech models live.

- **Model storage folder:** where downloaded faster-whisper models are kept. Leave it empty for the default Hugging Face cache (`C:\Users\<you>\.cache\huggingface\hub`). Choose a folder, for example on a bigger drive, and press **Save and reload model**. Models already downloaded elsewhere are not moved, so copy them over or download again.
- **Use a model from a folder:** point to a model you already have on disk in faster-whisper (CTranslate2) format and press **Load this model**.
- **Open this folder** and **Open engines folder** open the folders in Explorer.
- **Local model runs on:** CPU (default) or NVIDIA GPU (CUDA). Changing it reloads the model. The GPU option needs an NVIDIA graphics card and extra libraries that Voice Coder does not install (the CUDA runtime libraries and cuDNN that faster-whisper requires; see its documentation for the exact versions). The launcher shows a warning before you switch. If the libraries are missing, the CPU is used instead and the reason is written to the server log. The status line shows whether the model is running on the GPU or the CPU.
- **Faster, slightly less accurate decoding:** on by default. Untick it for the best accuracy at the cost of speed.

- **Write a server log (recommended):** on by default. The log file `voice_coder_server.log` records errors and download messages from the helper server. You can turn it off, but this is **not recommended**: without the log, problems such as a model that fails to load are much harder to find and fix. The launcher asks you to confirm before turning it off, and the change applies the next time Voice Coder starts. **Open server log** opens the file.

The settings are saved in `voice_settings.txt`.

## The background server

Voice Coder runs a small helper server (`voice_coder_server.py`) in the background. It has no window, so you will not see it, but it is running whenever Voice Coder is.

- The launcher tells you when it starts: a notification, a status line on the Control tab, the tray icon tooltip, and a note at the top of the voice window.
- It listens only on your own computer (`127.0.0.1`, port 8765). Other computers cannot connect to it.
- It stops when you quit Voice Coder (**Quit and stop server**, the kill hotkey, or the tray menu).
- If the launcher is force-closed, the server can keep running. End the `pythonw` or `python` process in Task Manager, or just start the launcher again, which reuses it.
- If the server is stopped while Voice Coder is open, typing and the hotkeys stop working until you restart the launcher.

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
| `engines/` | Drop-in speech engine files (includes `custom_http_engine.js.example`) |

Created while running (you may want to add them to `.gitignore`):

```
voice_coder.ini
voice_commands.txt
voice_languages.txt
voice_settings.txt
voice_coder_server.log
vc_profile/
```

## About

Voice Coder was made by Dani, who is mobility-impaired (in Hungarian: *mozgássérült*), to give people like him accessibility tools where game and software companies do not.

Készítette: Dani, mozgássérült fejlesztő, mozgássérült embereknek.
