# -------------------------------------------------------------------------------------
#
# Copyright (c) 2026, WSO2 LLC. (https://www.wso2.com) All Rights Reserved.
#
# WSO2 LLC. licenses this file to you under the Apache License,
# Version 2.0 (the "License"); you may not use this file except
# in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing,
# software distributed under the License is distributed on an
# "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
# KIND, either express or implied. See the License for the
# specific language governing permissions and limitations
# under the License.
#
# --------------------------------------------------------------------------------------

"""Checks Terraform style conventions on the lines a change adds, so existing code is not flagged."""

import re
import subprocess
import sys

HEADER_MARKER = "apache.org/licenses/LICENSE-2.0"
BLOCK_START = re.compile(r'^\s*[A-Za-z_][\w-]*(\s+"[^"]*")*\s*\{\s*$')
CODE_BLOCK = re.compile(r'^(resource|data|module|provider)\b')
TOP_LEVEL = re.compile(r'^(resource|data|module|variable|output|locals|provider|terraform|moved|import|removed|check)\b')
FORBIDDEN = re.compile(r'^(moved|import|removed)\s*\{')
COMMENT = re.compile(r'^\s*(#|//)')
ALLOWED_COMMENT_RUN = re.compile(r'^\s*#\s*(Ignore:|Reason:|trivy:ignore)')
VARIABLE_ORDER = ["description", "type", "default"]


def git(*args):
    return subprocess.run(["git", *args], check=True, capture_output=True, text=True).stdout


def changed_files(base):
    out = git("diff", "--name-status", "--diff-filter=AM", f"{base}...HEAD", "--", "*.tf")
    return [(line.split("\t")[0], line.split("\t")[-1]) for line in out.splitlines() if line]


def added_lines(base, path):
    added, line_no = set(), 0
    for line in git("diff", "-U0", f"{base}...HEAD", "--", path).splitlines():
        hunk = re.match(r"^@@ -\S+ \+(\d+)(?:,(\d+))? @@", line)
        if hunk:
            line_no = int(hunk.group(1))
            continue
        if line.startswith("+") and not line.startswith("+++"):
            added.add(line_no)
            line_no += 1
    return added


def header_end(lines):
    # The license header runs from the first dashed comment line to the next one
    if lines and lines[0].startswith("# ---"):
        for i in range(1, len(lines)):
            if lines[i].startswith("# ---"):
                return i + 1
    return 0


def is_nested_block_start(lines, i):
    # A nested block, or the comment lines directly above one
    while i < len(lines) and COMMENT.match(lines[i]):
        i += 1
    return i < len(lines) and bool(BLOCK_START.match(lines[i]))


def check_file(path, status, added):
    errors = []
    lines = open(path, encoding="utf-8").read().split("\n")
    start = header_end(lines)
    if status == "A" and HEADER_MARKER not in "\n".join(lines[:start]):
        errors.append((1, "new file needs the Apache-2.0 license header"))

    depth, kind, var_start, var_attrs = 0, None, None, []
    for i, line in enumerate(lines):
        n, text = i + 1, line.strip()
        opens, closes = line.count("{"), line.count("}")

        if depth == 0 and text:
            kind = "code" if CODE_BLOCK.match(text) else "other"

        if depth == 0 and FORBIDDEN.match(text) and n in added:
            errors.append((n, "no moved, import or removed blocks; callers handle state changes"))

        if depth == 0 and n in added and TOP_LEVEL.match(text) and i > 0 and lines[i - 1].strip() == "}":
            errors.append((n, "leave one blank line between top-level blocks"))

        if depth >= 1 and kind == "code" and text == "" and n in added:
            prev = lines[i - 1].strip() if i > 0 else ""
            if not (is_nested_block_start(lines, i + 1) or (prev == "}" and depth >= 1)):
                errors.append((n, "blank lines inside a block only separate nested blocks such as dynamic or lifecycle"))

        if i >= start and COMMENT.match(line) and n in added and not ALLOWED_COMMENT_RUN.match(line):
            if i > start and COMMENT.match(lines[i - 1]) and not ALLOWED_COMMENT_RUN.match(lines[i - 1]):
                errors.append((n, "use a single-line comment"))

        if depth == 0 and text.startswith('variable "') and n in added:
            var_start, var_attrs = n, []
        elif depth == 1 and var_start:
            attr = re.match(r"^(\w+)\s*=", text)
            if attr and attr.group(1) in VARIABLE_ORDER:
                var_attrs.append(attr.group(1))

        depth += opens - closes
        if depth == 0 and var_start:
            expected = [a for a in VARIABLE_ORDER if a in var_attrs]
            if var_attrs != expected:
                errors.append((var_start, "variable attributes go in the order description, type, default"))
            var_start = None
    return errors


def main():
    base = git("merge-base", sys.argv[1] if len(sys.argv) > 1 else "origin/main", "HEAD").strip()
    failed = False
    for status, path in changed_files(base):
        for n, msg in check_file(path, status, added_lines(base, path)):
            print(f"::error file={path},line={n}::{msg}")
            failed = True
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
