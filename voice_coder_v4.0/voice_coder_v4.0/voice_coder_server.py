"""Voice Coder helper server (localhost only).
- serves voice_coder.html
- optional local engine: faster-whisper, model can be switched at runtime
- keeps the spoken-command list (voice_commands.txt) shared by page and launcher
- bridge between the HTML page and the AHK launcher
Usage: python voice_coder_server.py [model]
"""
import http.server, json, os, sys, tempfile, threading

HERE = os.path.dirname(os.path.abspath(__file__))

# Keep downloads quiet: harmless Hugging Face warnings and any errors go to a log file,
# not a console window. The log can be turned off with "log=off" in voice_settings.txt
# (launcher: Settings tab). Not recommended: without it errors are hard to diagnose.
os.environ["HF_HUB_DISABLE_SYMLINKS_WARNING"] = "1"


def _log_enabled():
    try:
        with open(os.path.join(HERE, "voice_settings.txt"), "r", encoding="utf-8") as f:
            for line in f:
                if line.strip().lower().replace(" ", "") in ("log=off", "log=0", "log=no", "log=false"):
                    return False
    except OSError:
        pass
    return True


try:
    if _log_enabled():
        sys.stderr = open(os.path.join(HERE, "voice_coder_server.log"), "a", encoding="utf-8", buffering=1)
    else:
        sys.stderr = open(os.devnull, "w")
except OSError:
    pass

PORT = 8765
SEP = "\x1f"
COMMANDS = os.path.join(HERE, "voice_commands.txt")
LANGUAGES = os.path.join(HERE, "voice_languages.txt")
SETTINGS = os.path.join(HERE, "voice_settings.txt")
ENGINES_DIR = os.path.join(HERE, "engines")
DEFAULT_LANGS = "# code | name | Google speech code\nen | English | en-US\nhu | Magyar | hu-HU\n"
ALLOWED = {"tiny", "base", "small", "medium", "large-v3"}

model = None
model_name = sys.argv[1] if len(sys.argv) > 1 and (sys.argv[1] in ALLOWED or os.path.isdir(sys.argv[1])) else "small"
model_err = ""
loading = False
device_used = "cpu"
load_lock = threading.Lock()

lock = threading.Lock()
out_queue = []
cmd_queue = []
state = "0" + SEP + "-" + SEP + "-" + SEP + ""
engine_list = ""
options = "keep|0"


def read_settings():
    d = {}
    try:
        with open(SETTINGS, "r", encoding="utf-8") as f:
            for line in f:
                if "=" in line:
                    k, v = line.split("=", 1)
                    d[k.strip()] = v.strip()
    except OSError:
        pass
    return d


def load_model(name):
    global model, model_name, model_err, loading, device_used
    with load_lock:
        loading = True
        model = None
        model_err = ""
        model_name = name
        try:
            from faster_whisper import WhisperModel
            cfg = read_settings()
            root = cfg.get("models_dir") or None   # where downloaded models are stored
            device_used = "cpu"
            if cfg.get("device", "cpu").lower() == "cuda":
                try:
                    model = WhisperModel(name, device="cuda", compute_type="float16", download_root=root)
                    device_used = "gpu"
                except Exception as gpu_error:   # no NVIDIA GPU / missing CUDA libraries
                    print("GPU failed, falling back to CPU: %s" % gpu_error, file=sys.stderr)
            if model is None:
                model = WhisperModel(name, device="cpu", compute_type="int8", download_root=root)
        except Exception as e:  # not installed / cannot load / download failed
            model_err = "%s: %s" % (type(e).__name__, e)
        finally:
            loading = False


threading.Thread(target=load_model, args=(model_name,), daemon=True).start()


class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k):
        super().__init__(*a, directory=HERE, **k)

    def log_message(self, *a):
        pass

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def reply(self, text, ctype="text/plain; charset=utf-8"):
        b = text.encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(b)))
        self.end_headers()
        self.wfile.write(b)

    def body(self):
        n = int(self.headers.get("Content-Length", 0))
        return self.rfile.read(n)

    def do_GET(self):
        global out_queue, cmd_queue
        p = self.path.split("?")[0]
        if p == "/status":
            self.reply(json.dumps({"ready": model is not None, "error": model_err,
                                   "model": model_name, "loading": loading, "device": device_used}), "application/json")
        elif p == "/out":
            with lock:
                items, out_queue = out_queue, []
            self.reply(SEP.join(items))
        elif p == "/cmd":
            with lock:
                items, cmd_queue = cmd_queue, []
            self.reply("\n".join(items))
        elif p == "/state":
            self.reply(state)
        elif p == "/engines":
            try:
                names = sorted(n for n in os.listdir(ENGINES_DIR) if n.lower().endswith(".js"))
            except OSError:
                names = []
            self.reply("\n".join(names))
        elif p == "/engine-list":
            self.reply(engine_list)
        elif p == "/options":
            self.reply(options)
        elif p == "/settings":
            try:
                with open(SETTINGS, "r", encoding="utf-8") as f:
                    self.reply(f.read())
            except OSError:
                self.reply("")
        elif p == "/languages":
            try:
                with open(LANGUAGES, "r", encoding="utf-8") as f:
                    text = f.read()
            except OSError:
                text = ""
            self.reply(text if text.strip() else DEFAULT_LANGS)
        elif p == "/commands":
            try:
                with open(COMMANDS, "r", encoding="utf-8") as f:
                    self.reply(f.read())
            except OSError:
                self.reply("")
        else:
            super().do_GET()

    def do_POST(self):
        global state, engine_list, options
        p = self.path.split("?")[0]
        data = self.body()
        if p == "/out":
            with lock:
                out_queue.append(data.decode("utf-8", "replace"))
            self.reply("ok")
        elif p == "/cmd":
            with lock:
                cmd_queue.append(data.decode("utf-8", "replace").strip())
            self.reply("ok")
        elif p == "/clear":
            with lock:
                out_queue.clear()
            self.reply("ok")
        elif p == "/model":
            name = data.decode("utf-8", "replace").strip()
            if name in ALLOWED or os.path.isdir(name):
                threading.Thread(target=load_model, args=(name,), daemon=True).start()
                self.reply("ok")
            else:
                self.reply("bad model")
        elif p == "/engine-list":
            engine_list = data.decode("utf-8", "replace")
            self.reply("ok")
        elif p == "/options":
            options = data.decode("utf-8", "replace").strip()
            self.reply("ok")
        elif p == "/settings":
            try:
                with open(SETTINGS, "w", encoding="utf-8", newline="\n") as f:
                    f.write(data.decode("utf-8", "replace"))
            except OSError:
                pass
            self.reply("ok")
        elif p == "/languages":
            text = data.decode("utf-8", "replace")
            try:
                with open(LANGUAGES, "w", encoding="utf-8", newline="\n") as f:
                    f.write(text)
            except OSError:
                pass
            with lock:
                cmd_queue.append("reload-langs")
            self.reply("ok")
        elif p == "/commands":
            text = data.decode("utf-8", "replace")
            try:
                if text.strip():
                    with open(COMMANDS, "w", encoding="utf-8", newline="\n") as f:
                        f.write(text)
                elif os.path.exists(COMMANDS):
                    os.remove(COMMANDS)
            except OSError:
                pass
            with lock:
                cmd_queue.append("reload")
            self.reply("ok")
        elif p == "/state":
            try:
                s = json.loads(data.decode("utf-8", "replace"))
                heard = str(s.get("heard", "")).replace("\n", " ").replace(SEP, " ")
                state = SEP.join(["1" if s.get("listening") else "0",
                                  str(s.get("engine", "-")), str(s.get("lang", "-")), heard])
            except Exception:
                pass
            self.reply("ok")
        elif p == "/transcribe":
            if model is None:
                msg = "model still loading" if loading else (model_err or "no local model")
                self.reply(json.dumps({"error": msg}), "application/json")
                return
            lang = self.headers.get("X-Lang", "en")
            f = tempfile.NamedTemporaryFile(delete=False, suffix=".webm")
            f.write(data)
            f.close()
            try:
                fast = read_settings().get("fast", "on").lower() != "off"   # greedy decoding is faster
                segs, _ = model.transcribe(f.name, language=lang, vad_filter=True,
                                           beam_size=1 if fast else 5)
                text = " ".join(s.text.strip() for s in segs).strip()
                self.reply(json.dumps({"text": text}), "application/json")
            except Exception as e:
                self.reply(json.dumps({"error": str(e)}), "application/json")
            finally:
                try:
                    os.remove(f.name)
                except OSError:
                    pass
        else:
            self.reply("unknown")


if __name__ == "__main__":
    http.server.ThreadingHTTPServer.allow_reuse_address = True
    http.server.ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
