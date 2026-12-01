"""Cliente mínimo da API REST do PixelLab (v2).

A chave é lida da configuração local do Claude Code (~/.claude.json, servidor MCP
"pixellab") ou da variável PIXELLAB_API_KEY. Ela nunca é impressa nem salva no repo.

Uso:
  python tools/pixellab.py balance
  python tools/pixellab.py characters
  python tools/pixellab.py create_from_image <sprite_sul.png> <nome> [4|8]
  python tools/pixellab.py wait <job_id> [...]
  python tools/pixellab.py export <character_id> <pasta_saida>
"""
import base64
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
    """Chave do PixelLab, nesta ordem: variável PIXELLAB_API_KEY, configuração
    do app Claude Desktop (MCP "pixellab") ou MCP "pixellab" do Claude Code."""
    key = os.environ.get("PIXELLAB_API_KEY")
    if key:
        return {"Authorization": "Bearer " + key}
    import glob
    local = os.environ.get("LOCALAPPDATA", "")
    for path in glob.glob(os.path.join(local, "Claude-Data", "*", "claude_desktop_config.json")):
        srv = json.load(open(path, encoding="utf-8")).get("mcpServers", {}).get("pixellab")
        if srv and srv.get("env", {}).get("AUTH_HEADER"):
            return {"Authorization": srv["env"]["AUTH_HEADER"]}
    cfg_path = os.path.expanduser("~/.claude.json")
    if os.path.exists(cfg_path):
        srv = json.load(open(cfg_path, encoding="utf-8")).get("mcpServers", {}).get("pixellab")
        if srv:
            return dict(srv["headers"])
    sys.exit("Chave do PixelLab não encontrada (PIXELLAB_API_KEY, Claude Desktop ou Claude Code).")


def req(method, path, body=None, raw=False):
    headers = {**_auth(), "Accept": "application/json"}
    data = None
    if body is not None:
        data = json.dumps(body).encode()
        headers["Content-Type"] = "application/json"
    r = urllib.request.Request(API + path, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(r, timeout=180) as resp:
            content = resp.read()
    except urllib.error.HTTPError as e:
        sys.exit("HTTP %s: %s" % (e.code, e.read()[:800].decode(errors="replace")))
    return content if raw else json.loads(content)


def image_b64(path):
    return {"type": "base64", "base64": base64.b64encode(open(path, "rb").read()).decode(), "format": "png"}


def cmd_balance():
    print(json.dumps(req("GET", "/balance")["subscription"], indent=1))


def cmd_characters():
    for c in req("GET", "/characters")["characters"]:
        print(c["id"], "|", c["name"], "|", c.get("size"), "|", c.get("directions"), "dir")


def cmd_create_from_image(path, name, n_dirs="4", rotations_dir=None):
    """rotations_dir: pasta com <direcao>.png já aprovados, usados como estão
    (o PixelLab só gera as direções que faltarem)."""
    body = {"description": name, "name": name, "reference_image": image_b64(path),
            "n_directions": int(n_dirs), "view": "low top-down", "template_id": "mannequin",
            "no_background": True}
    if rotations_dir:
        body["direction_images"] = {
            f[:-4]: image_b64(os.path.join(rotations_dir, f))
            for f in os.listdir(rotations_dir) if f.endswith(".png") and f[:-4] != "south"}
    print(json.dumps(req("POST", "/create-character-v3", body), indent=1))


def animate(char_id, name, direction, template=None, action=None, frames=6, group=None):
    """Uma direção por chamada (o plano grátis só permite 1 geração em paralelo)."""
    body = {"character_id": char_id, "animation_name": name, "directions": [direction]}
    if template:
        body.update(mode="template", template_animation_id=template)
    else:
        body.update(mode="v3", action_description=action, frame_count=frames)
    if group:
        body["animation_group_id"] = group
    return req("POST", "/animate-character", body)


def cmd_wait(*job_ids):
    pending = set(job_ids)
    while pending:
        for j in list(pending):
            st = req("GET", "/background-jobs/" + j)
            if st.get("status") not in ("pending", "processing", "queued", "running"):
                print(j, st.get("status"), json.dumps(st.get("usage")))
                pending.discard(j)
        if pending:
            time.sleep(10)


def cmd_export(char_id, out):
    data = req("GET", "/characters/%s/zip" % char_id, raw=True)
    os.makedirs(out, exist_ok=True)
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        z.extractall(out)
        print("\n".join(z.namelist()[:80]))


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    globals()["cmd_" + sys.argv[1]](*sys.argv[2:])
