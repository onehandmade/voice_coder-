# Voice Coder: adding a new language

You do not have to edit any code. Adding a language is two quick steps: add it in the launcher, then add its spoken commands. The example below adds German (`de`).

## 1. Add the language in the launcher

Open the **Languages** tab.

**Easy way:** pick the language from the list ("Deutsch (de)") and press **Add**. The list covers about 25 common languages.

**Custom way:** if your language is not in the list, type three things and press **Add**:

| Field | What it is | German example |
|---|---|---|
| code | Whisper language code (2 or 3 lowercase letters) | `de` |
| name | the name shown in the dropdowns | `Deutsch` |
| Google speech code | browser speech code (language-REGION), used by the Google engine | `de-DE` |

The new language shows up straight away in the launcher's dropdown and in the voice window. To remove one, select it in the list and press **Remove** (at least one language must stay).

Other common codes: French `fr` / `fr-FR`, Spanish `es` / `es-ES`, Italian `it` / `it-IT`, Polish `pl` / `pl-PL`, Slovak `sk` / `sk-SK`, Romanian `ro` / `ro-RO`.

Whisper supports about 100 languages, but only the multilingual models. All the models listed in the launcher (tiny to large-v3) are multilingual. Larger models are noticeably better at less common languages.

### Editing the file by hand

The launcher saves the list in `voice_languages.txt`, one language per line:

```
# code | name | Google speech code
en | English | en-US
hu | Magyar | hu-HU
de | Deutsch | de-DE
```

You can edit this file in any text editor and restart the launcher. If the Google speech code is left out, the code itself is used.

## 2. Add spoken commands for the new language

Open the **Commands** tab in the launcher (or the list at the bottom of the voice window) and add lines in the new language. There is one shared list for all languages, so just add the new lines below the existing ones.

German example:

```
öffne klammer => ( | open
schließe klammer => ) | close
komma => , | punct
punkt => . | punct
neue zeile => \n | raw
löschen => key:^{Backspace} | raw
```

Press **Save list**. The voice window picks the change up within a second.

### Writing the phrases

- Write the phrase exactly the way the recognizer spells it. Say it once and look at the **Heard** log in the voice window. That log shows the text the recognizer produced, so copy the spelling from there.
- Matching ignores capital letters and punctuation at the end of a word.
- Longer phrases win over shorter ones. "delete word" is matched before "delete".
- A phrase works anywhere inside a spoken sentence, so avoid command words you also say as normal dictation.
- If two languages share a word with different meanings, only one meaning can be used. The list is shared.

## Command line format

```
spoken phrase => output | spacing
```

**Output**

| Output | Meaning |
|---|---|
| any text, e.g. `(` | typed as text |
| `\n` | Enter |
| `\t` | Tab |
| `\\` | a backslash |
| `key:` followed by keys | pressed as keystrokes, e.g. `key:{Backspace}` |

Key examples (AutoHotkey key names): `key:^{Backspace}` deletes the previous word, `key:{Backspace}` deletes one character, `key:{Delete}` deletes forward, `key:+{Home}{Delete}` deletes to the start of the line, `key:^z` is undo. `^` is Ctrl, `+` is Shift, `!` is Alt.

**Spacing** controls the spaces around the output:

| Spacing | Behavior | Example |
|---|---|---|
| `tight` | no space before or after | `.` in `a.b`, `_`, `/` |
| `open` | space before, none after | `(`, `[`, `{`, `@` |
| `close` | none before, space after | `)`, `]`, `}` |
| `punct` | none before, space after | `,`  `.`  `;`  `:` |
| `op` | space before and after | `=`, `+`, `==` |
| `raw` | no spaces added | Enter, Tab, key actions |

Lines without `=>` are ignored, so you can use them as notes. The first line (`# v3`) is a version marker, so leave it in place.

## Built-in delete commands

| Say (English) | Say (Hungarian) | Effect |
|---|---|---|
| delete, delete word | törlés, szó törlése | deletes the previous word |
| delete character | karakter törlése | deletes one character |
| delete line | sor törlése | deletes back to the start of the line |
| delete forward | | deletes the character after the cursor |

## Testing a new language

1. Choose the language in the launcher or in the voice window.
2. With the Google engine, say a sentence and check the Heard log.
3. With the local engine, load a model first. If the language comes out poorly, try a larger model.
4. Say each command once and check that it shows an arrow (`→`) in the log with the right output.
