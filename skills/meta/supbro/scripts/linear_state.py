#!/usr/bin/env python3
"""Read-only Linear lookups for supbro, through the `linear` CLI (schpet/linear-cli).

  linear_state.py find NAME          projects and teams whose name matches NAME
  linear_state.py tickets ID...      every ticket in these project IDs, with blockers

Names match ignoring case, spaces and punctuation. Sends queries only, never mutations.
Exit 3 means the CLI is missing or failed (not logged in, no network): use the fallback.
"""
import json, re, shutil, subprocess, sys

CLOSED = {"completed", "canceled", "duplicate"}

PROJECTS = """query($after: String) { projects(first: 100, after: $after) {
  pageInfo { hasNextPage endCursor }
  nodes { id name url status { name type } teams(first: 5) { nodes { key name } } } } }"""

TEAMS = """query($after: String) { teams(first: 100, after: $after) {
  pageInfo { hasNextPage endCursor } nodes { key name } } }"""

ISSUES = """query($ids: [ID!], $after: String) {
  issues(first: 50, after: $after, filter: {project: {id: {in: $ids}}}) {
    pageInfo { hasNextPage endCursor }
    nodes {
      identifier title priority updatedAt branchName
      state { name type } projectMilestone { name } assignee { displayName }
      labels(first: 10) { nodes { name } }
      attachments(first: 10) { nodes { url } }
      inverseRelations(first: 50) { nodes { type issue { identifier state { type } } } }
    } } }"""


def api(query, **variables):
    if not shutil.which("linear"):
        print("linear CLI not installed", file=sys.stderr); sys.exit(3)
    r = subprocess.run(["linear", "--no-input", "api", "--paginate", "--variables-json", json.dumps(variables)],
                       input=query, capture_output=True, text=True)
    if r.returncode:
        print(r.stderr.strip() or "linear api failed", file=sys.stderr); sys.exit(3)
    return json.loads(r.stdout)


def norm(s):
    return re.sub(r"[\W_]+", "", s).lower()


def find(name):
    projects, teams, want = api(PROJECTS), api(TEAMS), norm(name)

    def show(kind, p):
        keys = ",".join(t["key"] for t in p["teams"]["nodes"])
        print("\t".join([kind, p["id"], p["name"], p["status"]["name"], keys, p["url"]]))

    hits = [p for p in projects if norm(p["name"]) == want]
    for p in hits:
        show("project", p)
    if hits:
        return
    keys = {t["key"] for t in teams if want in (norm(t["name"]), norm(t["key"]))}
    for p in projects:
        if keys & {t["key"] for t in p["teams"]["nodes"]} and p["status"]["type"] not in CLOSED:
            show("team-project", p); hits.append(p)
    if hits:
        return
    print("no match")
    for p in projects:
        n = norm(p["name"])
        if n and want and (n in want or want in n):
            show("near-miss", p)


def tickets(ids):
    issues = api(ISSUES, ids=ids)
    blockers, frees = {}, {}
    for i in issues:
        b = [r["issue"] for r in i["inverseRelations"]["nodes"] if r["type"] == "blocks"]
        blockers[i["identifier"]] = [x["identifier"] for x in b if x["state"]["type"] not in CLOSED]
        if i["state"]["type"] not in CLOSED:
            for x in blockers[i["identifier"]]:
                frees.setdefault(x, set()).add(i["identifier"])

    def downstream(k):
        seen, todo = set(), [k]
        while todo:
            for n in frees.get(todo.pop(), ()):
                if n not in seen and n != k:
                    seen.add(n); todo.append(n)
        return len(seen)

    counted = [i for i in issues if i["state"]["type"] not in ("canceled", "duplicate")]
    done = sum(i["state"]["type"] == "completed" for i in counted)
    print(f"# {done} of {len(counted)} done")
    waiting = [i["identifier"] for i in counted if i["state"]["type"] not in CLOSED | {"started"}]
    num = lambda k: int(k.rsplit("-", 1)[1])
    ready = sorted((k for k in waiting if not blockers[k]), key=lambda k: (-downstream(k), num(k)))
    blocked = sorted((k for k in waiting if blockers[k]), key=num)
    print(f"# not started, ready: {len(ready)}: {' '.join(ready) or '-'}  (most frees first)")
    print(f"# not started, blocked: {len(blocked)}: {' '.join(blocked) or '-'}")
    print("id\tstate\topen_blockers\tfrees\tpriority\tmilestone\tassignee\tlabels\tlinks\tupdated\ttitle")
    for i in sorted(counted, key=lambda i: int(i["identifier"].rsplit("-", 1)[1])):
        k = i["identifier"]
        print("\t".join([
            k, i["state"]["name"], ",".join(blockers[k]) or "-", str(downstream(k)), str(i["priority"] or "-"),
            (i["projectMilestone"] or {}).get("name", "-"), (i["assignee"] or {}).get("displayName", "-"),
            ",".join(l["name"] for l in i["labels"]["nodes"]) or "-",
            ",".join(a["url"] for a in i["attachments"]["nodes"]) or "-",
            i["updatedAt"][:10], " ".join(i["title"].split())]))


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "find":
        find(sys.argv[2])
    elif len(sys.argv) >= 3 and sys.argv[1] == "tickets":
        tickets(sys.argv[2:])
    else:
        sys.exit(__doc__)
