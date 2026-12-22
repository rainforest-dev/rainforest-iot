"""Write the Terraform-managed Google Home entries into Home Assistant's config.

Runs inside the homeassistant container: `python3 - <base64 JSON>`, with this file on stdin.
Payload: {"template_block": "...", "entities": {entity_id: {...}}, "remove": [entity_id, ...]}

- configuration.yaml: keeps the template switches between marker comments under `template:`.
- google_assistant.yaml: keeps the managed `entity_config` entries between marker comments and
  drops the `remove` entries. Everything else in that hand-edited file is left alone.

Both files are restored if HA's check_config finds an error or a new warning. The caller restarts HA only on exit 0.
"""

import base64
import json
import subprocess
import sys

BEGIN = "# google-home:begin (managed by terraform, rainforest-iot modules/homeassistant)"
END = "# google-home:end"


def drop_region(lines):
    marks = [line.strip() for line in lines]
    if (BEGIN in marks) != (END in marks):
        sys.exit("google-home markers are unbalanced; fix the file by hand")
    if BEGIN in marks:
        del lines[marks.index(BEGIN) : marks.index(END) + 1]


def insert_under(lines, key, block, indent):
    if key not in lines:
        sys.exit(f"no top-level '{key}' line found")
    at = lines.index(key) + 1
    lines[at:at] = [indent + BEGIN, *block, indent + END]


def indent_of(line):
    return line[: len(line) - len(line.lstrip())]


def child_indent(lines, key):
    """Indent of the first entry under a top-level key, so new entries match it."""
    if key in lines:
        for line in lines[lines.index(key) + 1 :]:
            if line.strip() and not line.lstrip().startswith("#"):
                return indent_of(line) or "  "
    return "  "


def drop_entry(lines, entity_id, indent):
    """Delete one entity_config entry: its key line and everything nested under it."""
    keys = [f"{indent}{q}{entity_id}{q}:" for q in ("", '"', "'")]
    start = next((i for i, line in enumerate(lines) if line.startswith(tuple(keys))), None)
    if start is None:
        return
    end = start + 1
    while end < len(lines) and len(indent_of(lines[end])) > len(indent):
        end += 1
    del lines[start:end]


def edit_configuration(text, payload):
    lines = text.split("\n")
    drop_region(lines)
    insert_under(lines, "template:", payload["template_block"].split("\n"), "  ")
    return "\n".join(lines)


def edit_google_assistant(text, payload):
    lines = text.split("\n")
    drop_region(lines)
    indent = child_indent(lines, "entity_config:")
    for entity_id in [*payload["remove"], *payload["entities"]]:
        drop_entry(lines, entity_id, indent)
    # A JSON object is valid YAML flow syntax, so no quoting rules to get wrong.
    block = [
        f"{indent}{entity_id}: {json.dumps(config, ensure_ascii=False)}"
        for entity_id, config in payload["entities"].items()
    ]
    insert_under(lines, "entity_config:", block, indent)
    return "\n".join(lines)


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def write(path, text):
    # In place, so the file keeps its owner and mode.
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


def check_config(config_dir):
    """Return (errors, warnings) as {domain: count}.

    check_config exits 0 when a domain is invalid (it counts as a warning), and its report quotes
    the failing config, service account key included. So read the JSON and keep only the counts.
    """
    cmd = [sys.executable, "-m", "homeassistant", "--script", "check_config", "--json", "-c", config_dir]
    out = subprocess.run(cmd, check=False, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True).stdout
    try:
        report = json.loads(out[out.index("{") :])
    except ValueError:
        return {"check_config did not run": 1}, {}
    return tuple({k: len(v) for k, v in report[part].items()} for part in ("errors", "warnings"))


def main(config_dir="/config"):
    payload = json.loads(base64.b64decode(sys.argv[1]))
    editors = {
        f"{config_dir}/configuration.yaml": edit_configuration,
        f"{config_dir}/google_assistant.yaml": edit_google_assistant,
    }
    before = {path: read(path) for path in editors}
    # Compute both edits before writing either, so a bad file changes nothing.
    after = {path: edit(before[path], payload) for path, edit in editors.items()}

    _, old_warnings = check_config(config_dir)

    ok = False
    try:
        for path, text in after.items():
            write(path, text)
        errors, warnings = check_config(config_dir)
        new = [d for d, n in warnings.items() if n > old_warnings.get(d, 0)]
        ok = not errors and not new
    finally:
        if not ok:
            for path, text in before.items():
                write(path, text)
    if not ok:
        sys.exit(f"HA config check FAILED in {[*errors, *new]}: both files restored, do NOT restart")


if __name__ == "__main__":
    main(*sys.argv[2:])
