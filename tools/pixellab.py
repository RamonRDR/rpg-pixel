"""Cliente mínimo da API REST do PixelLab (v2).

A chave é lida da configuração local do Claude Code (~/.claude.json, servidor MCP
"pixellab") ou da variável PIXELLAB_API_KEY. Ela nunca é impressa nem salva no repo.

Uso:
  python tools/pixellab.py balance
  python tools/pixellab.py characters
  python tools/pixellab.py animate <character_id> <template_id> <nome> [direcoes...]
  python tools/pixellab.py wait <job_id> [...]
  python tools/pixellab.py export <character_id> <pasta_saida>
"""
import io
import json
import os
import sys
import time
import urllib.error
import urllib.request
import zipfile

API = "https://api.pixellab.ai/v2"


def _auth():
    key = os.environ.get("PIXELLAB_API_KEY")
    if key:
        return {"Authorization": "Bearer " + key}
    cfg = json.load(open(os.path.expanduser("~/.claude.json"), encoding="utf-8"))
    srv = cfg.get("mcpServers", {}).get("pixellab")
    if not srv:
        sys.exit("Chave do PixelLab não encontrada (MCP 'pixellab' ou PIXELLAB_API_KEY).")
    return dict(srv["headers"])


def req(method, path, body=None, raw=False):
    headers = {**_auth(), "Accept": "application/json"}
    data = None
    if body is not None:
        data = json.dumps(body).encode()
        headers["Content-Type"] = "application/json"
    r = urllib.request.Request(API + path, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(r, timeout=120) as resp:
            content = resp.read()
    except urllib.error.HTTPError as e:
        sys.exit("HTTP %s: %s" % (e.code, e.read()[:800].decode(errors="replace")))
    return content if raw else json.loads(content)


def cmd_balance():
    print(json.dumps(req("GET", "/balance"), indent=1))


def cmd_characters():
    for c in req("GET", "/characters")["characters"]:
        print(c["id"], "|", c["name"], "|", c.get("size"), "|", c.get("directions"), "dir")


def cmd_animate(char_id, template, name, *dirs):
    body = {"character_id": char_id, "mode": "template", "template_animation_id": template,
            "animation_name": name}
    if dirs:
        body["directions"] = list(dirs)
    res = req("POST", "/animate-character", body)
    print(json.dumps(res, indent=1))


def cmd_wait(*job_ids):
    pending = set(job_ids)
    while pending:
        for j in list(pending):
            st = req("GET", "/background-jobs/" + j)
            status = st.get("status")
            if status not in ("pending", "processing", "queued", "running"):
                print(j, status, json.dumps(st)[:300])
                pending.discard(j)
        if pending:
            time.sleep(10)


def cmd_export(char_id, out):
    data = req("GET", "/characters/%s/zip" % char_id, raw=True)
    os.makedirs(out, exist_ok=True)
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        z.extractall(out)
        print("\n".join(z.namelist()[:60]))


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    globals()["cmd_" + sys.argv[1]](*sys.argv[2:])
