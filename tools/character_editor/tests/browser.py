"""Exercise the local editor on an ephemeral port, never using personal mods."""
from pathlib import Path
import os
import subprocess
import sys
import tempfile
import threading
import time

HERE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(HERE))
import studio


def run(work):
    with studio.Server(("127.0.0.1",0),studio.Handler) as srv:
        srv.desk = studio.Studio(work/"mods",work/"play",True)
        thread = threading.Thread(target=srv.serve_forever,daemon=True)
        thread.start()
        try:
            subprocess.run(["node",str(HERE/"tests/studio.cjs")], check=True,
                           env=dict(os.environ,STUDIO_URL=srv.url,STUDIO_DIR=str(work)),
                           cwd=studio.ROOT)
        finally:
            srv.shutdown()
            session = srv.desk.session
            while session.busy:
                time.sleep(.25)
            if session.status()["active"]:
                session.enqueue()
                while session.busy:
                    time.sleep(.25)
            if session.game and session.game.poll() is None:
                session.game.terminate()
                session.game.wait(timeout=10)


if __name__ == "__main__":
    root = studio.ROOT / ".rift-work"
    root.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=root,prefix="character-tests-") as temp:
        run(Path(temp).resolve())
