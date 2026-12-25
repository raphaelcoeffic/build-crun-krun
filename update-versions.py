#!/usr/bin/env python3
"""Sets the newest versions in the Dockerfile. With --kernel-only, just the kernel."""
import datetime
import json
import os
import re
import sys
import urllib.request

KERNEL_SERIES = "6.12"  # the one libkrunfw 5.x is made for
# Major versions that fit together, see the Dockerfile
PROJECTS = {
    "LIBKRUN": ("libkrun/libkrun", 1),
    "LIBKRUNFW": ("libkrun/libkrunfw", 5),
    "CRUN": ("containers/crun", 1),
}
MIN_AGE = datetime.timedelta(days=3)


def get(url):
    headers = {"User-Agent": "build-crun-krun"}
    if url.startswith("https://api.github.com/") and os.environ.get("GH_TOKEN"):
        headers["Authorization"] = "Bearer " + os.environ["GH_TOKEN"]
    with urllib.request.urlopen(urllib.request.Request(url, headers=headers), timeout=30) as r:
        return json.load(r)


def number(version):
    return tuple(int(n) for n in version.split("."))


def newest_kernel():
    for release in get("https://www.kernel.org/releases.json")["releases"]:
        if re.fullmatch(re.escape(KERNEL_SERIES) + r"\.\d+", release["version"]):
            return release["version"]
    sys.exit("no %s kernel on kernel.org" % KERNEL_SERIES)


def newest_release(repo, major):
    now = datetime.datetime.now(datetime.timezone.utc)
    found = []
    for release in get("https://api.github.com/repos/%s/releases?per_page=50" % repo):
        version = release["tag_name"].removeprefix("v")
        if release["draft"] or release["prerelease"] or not re.fullmatch(r"\d+(\.\d+)+", version):
            continue
        age = now - datetime.datetime.fromisoformat(release["published_at"].replace("Z", "+00:00"))
        if number(version)[0] == major and age >= MIN_AGE:
            found.append(version)
    return max(found, key=number, default=None)


def main():
    with open("Dockerfile") as f:
        text = f.read()
    versions = {"KERNEL": newest_kernel()}
    if "--kernel-only" not in sys.argv:
        versions.update((name, newest_release(*project)) for name, project in PROJECTS.items())
    for name, new in versions.items():
        old = re.search(r"^ARG %s=(\S+)$" % name, text, re.M).group(1)
        # never go back, for example when a release was withdrawn
        if new and number(new) > number(old):
            print("%s %s -> %s" % (name.lower(), old, new))
            text = text.replace("ARG %s=%s\n" % (name, old), "ARG %s=%s\n" % (name, new), 1)
    with open("Dockerfile", "w") as f:
        f.write(text)


if __name__ == "__main__":
    main()
