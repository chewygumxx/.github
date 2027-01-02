// vim:set expandtab shiftwidth=4 filetype=typescript:
// SPDX-License-Identifier: (0BSD OR CC0-1.0)

//
//
// ~chewygumxx/.github.git
// ::: :/test/files.test.ts
//
//

// tracked.sh, filetype.sh, scope.sh and managed.sh: which files a lint
// sees, and how much of them.

import { afterAll, describe, expect, it } from "bun:test";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { cleanup, commit, lib, repo, run } from "./helpers.ts";

afterAll(cleanup);

const list = (stdout: string) => stdout.split("\0").filter(Boolean).sort();

describe("tracked.sh", () => {
    it("lists tracked files matching a pathspec, leaving out symlinks", () => {
        const { root } = repo({
            "a.yaml": "",
            "b.toml": "",
            "c.yaml": { link: "a.yaml" },
        });
        const result = run(root, join(lib, "tracked.sh"), ["*.yaml"]);
        expect(list(result.stdout)).toEqual(["a.yaml"]);
    });

    it("lists only what changed since LINT_BASE, deletions aside", () => {
        const { root, head } = repo({
            "a.yaml": "",
            "b.yaml": "",
            "c.yaml": "",
        });
        commit(root, { "a.yaml": "x: 1\n", "b.yaml": null, "d.yaml": "" });
        const result = run(root, join(lib, "tracked.sh"), [], {
            LINT_BASE: head,
        });
        expect(list(result.stdout)).toEqual(["a.yaml", "d.yaml"]);
    });
});

describe("filetype.sh", () => {
    const { root } = repo({
        "a.sh": "",
        "b.bash": "",
        "c.zsh": "",
        ".zshrc": "",
        "bin/sh-shebang": "#!/bin/sh\n",
        "bin/env-bash": "#!/usr/bin/env bash\n",
        "bin/zsh-shebang": "#!/usr/bin/env zsh\n",
        "functions/modeline": "echo hi\n# vim:set filetype=zsh:\n",
        "notes.md": "# vim:set filetype=zsh:\n",
        plain: "no shebang\n",
        "link.sh": { link: "a.sh" },
    });

    it("sorts sh, bash, dash and ksh into sh", () => {
        const result = run(root, join(lib, "filetype.sh"), ["sh"]);
        expect(list(result.stdout)).toEqual([
            "a.sh",
            "b.bash",
            "bin/env-bash",
            "bin/sh-shebang",
        ]);
    });

    it("finds zsh by extension, startup name, shebang and modeline", () => {
        const result = run(root, join(lib, "filetype.sh"), ["zsh"]);
        expect(list(result.stdout)).toEqual([
            ".zshrc",
            "bin/zsh-shebang",
            "c.zsh",
            "functions/modeline",
        ]);
    });
});

describe("scope.sh", () => {
    const scope = (root: string, kind: string, base?: string) =>
        run(
            root,
            join(lib, "scope.sh"),
            [kind],
            base === undefined ? {} : { LINT_BASE: base },
        ).stdout.trim();

    it("checks everything without a base, or with one not in the checkout", () => {
        const { root } = repo({ "a.toml": "" });
        expect(scope(root, "toml")).toBe("all");
        expect(scope(root, "toml", "0".repeat(40))).toBe("all");
    });

    it("checks only what changed, or nothing", () => {
        const { root, head } = repo({ "a.toml": "", "a.yaml": "" });
        commit(root, { "a.toml": "a = 1\n" });
        expect(scope(root, "toml", head)).toBe("changed");
        expect(scope(root, "yaml", head)).toBe("none");
    });

    it("checks everything when a file configuring the linter changed", () => {
        for (const lockfile of ["bun.lock", "package-lock.json"]) {
            const { root, head } = repo({ "a.yaml": "", [lockfile]: "{}" });
            commit(root, { [lockfile]: "{ }" });
            for (const kind of [
                "actions",
                "shell",
                "toml",
                "yaml",
                "editorconfig",
            ])
                expect([lockfile, kind, scope(root, kind, head)]).toEqual([
                    lockfile,
                    kind,
                    "all",
                ]);
        }
    });

    // An unchanged script, an extensionless completion found by its
    // modeline, and a root shuck configuration (chewygumxx/.github#25).
    const shucked = () =>
        repo({
            "a.sh": "#!/bin/sh\necho a\n",
            "completions/_x": "#compdef x\n# vim:set filetype=zsh:\n_files\n",
            ".shuck.toml": '[format]\nindent-style = "space"\n',
        });

    it("checks every zsh script when a nested shuck configuration changes", () => {
        const { root, head } = shucked();
        const added = commit(root, {
            "completions/.shuck.toml": "[format]\nindent-width = 2\n",
        });
        expect(scope(root, "zsh", head)).toBe("all");
        const edited = commit(root, {
            "completions/.shuck.toml": "[format]\nindent-width = 8\n",
        });
        expect(scope(root, "zsh", added)).toBe("all");
        commit(root, { "completions/.shuck.toml": null });
        expect(scope(root, "zsh", edited)).toBe("all");
    });

    it("hands every sh script back when the root shuck configuration goes", () => {
        const { root, head } = shucked();
        commit(root, { ".shuck.toml": null });
        expect(scope(root, "zsh", head)).toBe("all");
        expect(scope(root, "shell", head)).toBe("all");
    });

    it("checks only an edited completion", () => {
        const { root, head } = shucked();
        commit(root, {
            "completions/_x":
                "#compdef x\n# vim:set filetype=zsh:\n_files -g '*.md'\n",
        });
        expect(scope(root, "zsh", head)).toBe("changed");
        expect(scope(root, "shell", head)).toBe("none");
    });

    it("says in the job's summary when it checks less than every file", () => {
        const { root, head } = repo({ "a.toml": "", "a.yaml": "" });
        commit(root, { "a.toml": "a = 1\n" });
        const summary = join(root, ".summary");
        for (const kind of ["toml", "yaml"])
            run(root, join(lib, "scope.sh"), [kind], {
                LINT_BASE: head,
                GITHUB_STEP_SUMMARY: summary,
            });
        run(root, join(lib, "scope.sh"), ["toml"], {
            GITHUB_STEP_SUMMARY: summary,
        });
        expect(readFileSync(summary, "utf8")).toBe(
            `toml: only the files changed since ${head} (changed)\n` +
                `yaml: only the files changed since ${head} (none)\n`,
        );
    });

    it("rejects an unknown kind", () => {
        const { root, head } = repo();
        expect(
            run(root, join(lib, "scope.sh"), ["nope"], { LINT_BASE: head })
                .status,
        ).toBe(2);
    });
});

describe("managed.sh", () => {
    const managed = (files: Record<string, string>) =>
        run(repo(files).root, join(lib, "managed.sh")).stdout.trim();

    it("is true when bun.lock resolves hk-config, hoisted or nested", () => {
        const entry = (key: string) =>
            `{\n  "packages": {\n    "${key}": ["@chewygumxx/hk-config@0.8.0", "", {}, "sha512-x"],\n  },\n}\n`;
        expect(managed({ "bun.lock": entry("@chewygumxx/hk-config") })).toBe(
            "true",
        );
        expect(
            managed({
                "bun.lock": entry(
                    "@chewygumxx/validate-config/@chewygumxx/hk-config",
                ),
            }),
        ).toBe("true");
    });

    it("is true when package-lock.json installs hk-config", () => {
        const lock = JSON.stringify(
            {
                packages: {
                    "node_modules/@chewygumxx/hk-config": { version: "0.8.0" },
                },
            },
            null,
            2,
        );
        expect(managed({ "package-lock.json": lock })).toBe("true");
        const compact = JSON.stringify(JSON.parse(lock));
        expect(managed({ "package-lock.json": compact })).toBe("true");
    });

    it("is false otherwise", () => {
        expect(managed({})).toBe("false");
        expect(
            managed({ "bun.lock": '{ "packages": { "other": ["other@1"] } }' }),
        ).toBe("false");
    });
});

describe("managed-zsh.sh", () => {
    const probe = (files: Record<string, string>) =>
        run(repo(files).root, join(lib, "managed-zsh.sh")).stdout;
    const bunLock = (version: string, key = "@chewygumxx/hk-config") =>
        `{\n  "packages": {\n    "${key}": ["@chewygumxx/hk-config@${version}", "", {}, "sha512-x"],\n  },\n}\n`;
    const packageLock = (
        version: string,
        key = "node_modules/@chewygumxx/hk-config",
    ) => JSON.stringify({ packages: { [key]: { version } } });

    it("has the zsh step from hk-config 0.9.0, as bun.lock resolves it", () => {
        expect(probe({ "bun.lock": bunLock("0.9.0") })).toBe("0.9.0\ntrue\n");
        expect(probe({ "bun.lock": bunLock("0.10.1") })).toBe("0.10.1\ntrue\n");
        expect(
            probe({
                "bun.lock": bunLock(
                    "1.0.0",
                    "@chewygumxx/validate-config/@chewygumxx/hk-config",
                ),
            }),
        ).toBe("1.0.0\ntrue\n");
        expect(probe({ "bun.lock": bunLock("0.8.0") })).toBe("0.8.0\nfalse\n");
        expect(probe({ "bun.lock": bunLock("0.9.0-rc.1") })).toBe(
            "0.9.0-rc.1\ntrue\n",
        );
    });

    it("reads package-lock.json, nested installs included", () => {
        expect(probe({ "package-lock.json": packageLock("0.9.2") })).toBe(
            "0.9.2\ntrue\n",
        );
        expect(
            probe({
                "package-lock.json": packageLock(
                    "0.3.0",
                    "node_modules/@chewygumxx/validate-config/node_modules/@chewygumxx/hk-config",
                ),
            }),
        ).toBe("0.3.0\nfalse\n");
    });

    it("is false, whatever the order, when the lockfile resolves more than one", () => {
        const two = (first: [string, string], second: [string, string]) =>
            JSON.stringify({
                packages: {
                    [first[0]]: { version: first[1] },
                    [second[0]]: { version: second[1] },
                },
            });
        const root: [string, string] = [
            "node_modules/@chewygumxx/hk-config",
            "0.8.0",
        ];
        const nested: [string, string] = [
            "node_modules/@chewygumxx/validate-config/node_modules/@chewygumxx/hk-config",
            "0.9.4",
        ];
        for (const lock of [two(root, nested), two(nested, root)])
            expect(probe({ "package-lock.json": lock })).toBe(
                "0.8.0,0.9.4\nfalse\n",
            );
        const bun = (a: string, b: string) =>
            `{\n  "packages": {\n    "@chewygumxx/hk-config": ["@chewygumxx/hk-config@${a}", "", {}, "sha512-x"],\n    "@chewygumxx/validate-config/@chewygumxx/hk-config": ["@chewygumxx/hk-config@${b}", "", {}, "sha512-y"],\n  },\n}\n`;
        for (const lock of [bun("0.8.0", "0.9.4"), bun("0.9.4", "0.8.0")])
            expect(probe({ "bun.lock": lock })).toBe("0.8.0,0.9.4\nfalse\n");
        expect(probe({ "bun.lock": bun("0.9.4", "0.9.4") })).toBe(
            "0.9.4\ntrue\n",
        );
    });

    it("resolves nothing without hk-config", () => {
        expect(probe({})).toBe("\nfalse\n");
        expect(
            probe({ "bun.lock": '{ "packages": { "other": ["other@1"] } }' }),
        ).toBe("\nfalse\n");
    });
});
