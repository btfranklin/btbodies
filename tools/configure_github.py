"""Apply and verify BTHumanoids repository settings with an authenticated admin CLI."""

import json
import subprocess

REPO = "repos/btfranklin/bthumanoids"
SETTINGS = {
    "description": "Procedural humans, skeletons and robots for Godot. Generate and animate complete humanoids with BTFaces and Seedpath.",
    "default_branch": "main",
    "has_issues": True,
    "has_wiki": False,
    "has_projects": False,
    "has_discussions": False,
    "has_downloads": False,
    "delete_branch_on_merge": True,
    "allow_merge_commit": True,
    "allow_rebase_merge": True,
    "allow_squash_merge": True,
    "allow_auto_merge": True,
    "allow_update_branch": True,
}
TOPICS = {
    "godot",
    "gdscript",
    "procedural-generation",
    "character-generation",
    "3d",
    "gamedev",
    "humanoid-animation",
    "deterministic",
    "computational-creativity",
}
ACTIONS = {
    "default_workflow_permissions": "read",
    "can_approve_pull_request_reviews": False,
}


def api(path="", method="GET", data=None):
    cmd = ["gh", "api", REPO + path, "-X", method]
    if data is not None:
        cmd.extend(["--input", "-"])
    output = subprocess.check_output(
        cmd, text=True, input=json.dumps(data) if data is not None else None
    )
    return json.loads(output) if output.strip() else {}


def main():
    repo = api()
    if not repo["permissions"]["admin"] or repo["visibility"] != "public":
        raise SystemExit("Expected admin access to the public BTHumanoids repository.")
    topics = sorted(set(api("/topics")["names"]) | TOPICS)
    api(method="PATCH", data=SETTINGS)
    api("/topics", "PUT", {"names": topics})
    api("/actions/permissions/workflow", "PUT", ACTIONS)
    for path, expected in [("", SETTINGS), ("/actions/permissions/workflow", ACTIONS)]:
        current = api(path)
        for name, value in expected.items():
            if current.get(name) != value:
                raise SystemExit(f"Check the setting {name} on GitHub.")
    if not TOPICS.issubset(api("/topics")["names"]):
        raise SystemExit("Check the repository topics.")
    if api("/branches/main")["protected"]:
        raise SystemExit("Review existing protection on main. No rules were removed.")
    print("Verified GitHub settings. Check the social preview separately.")


if __name__ == "__main__":
    main()
