// vim:set expandtab shiftwidth=4 filetype=typescript:
// SPDX-License-Identifier: (0BSD OR CC0-1.0)

//
//
// ~chewygumxx/.github.git
// ::: :/test/lockfile.test.ts
//
//

import { afterAll, describe, expect, it } from "bun:test";
import { join } from "node:path";
import {
    declares,
    fromBunLock,
    fromPackageLock,
} from "../actions/lib/lockfile.mjs";
import { cleanup, lib, repo, run } from "./helpers.ts";

afterAll(cleanup);

const name = "@chewygumxx/tombi-config";

// As Bun writes it: JSONC, with trailing commas.
const bunLock = `{
  "lockfileVersion": 1,
  "packages": {
    "@chewygumxx/validate-config": ["@chewygumxx/validate-config@0.3.0", "", {}, "sha512-collection=="],
    "@chewygumxx/validate-config/@chewygumxx/tombi-config": ["@chewygumxx/tombi-config@0.0.2", "", {}, "sha512-nested=="],
  },
}
`;

const packageLock = JSON.stringify({
    lockfileVersion: 3,
    packages: {
        "": { devDependencies: { "@chewygumxx/validate-config": "0.3.0" } },
        "node_modules/@chewygumxx/validate-config/node_modules/@chewygumxx/tombi-config":
            {
                version: "0.0.2",
                integrity: "sha512-npm==",
            },
    },
});

describe("fromBunLock", () => {
    it("finds a package a collection places, by its own name", () => {
        expect(fromBunLock(bunLock, name)).toEqual({
            version: "0.0.2",
            integrity: "sha512-nested==",
        });
    });

    it("prefers the hoisted entry", () => {
        const hoisted = bunLock.replace(
            '"packages": {',
            `"packages": {\n    "${name}": ["${name}@0.0.1", "", {}, "sha512-hoisted=="],`,
        );
        expect(fromBunLock(hoisted, name)?.version).toBe("0.0.1");
    });

    it("does not take a package whose name ends the same", () => {
        expect(fromBunLock(bunLock, "tombi-config")).toBeUndefined();
    });
});

describe("fromPackageLock", () => {
    it("finds a nested install path", () => {
        expect(fromPackageLock(packageLock, name)).toEqual({
            version: "0.0.2",
            integrity: "sha512-npm==",
        });
    });

    it("misses an absent package", () => {
        expect(
            fromPackageLock(packageLock, "@chewygumxx/none"),
        ).toBeUndefined();
    });
});

describe("declares", () => {
    it("reads every dependency field", () => {
        const manifest = JSON.stringify({
            optionalDependencies: { [name]: "1" },
        });
        expect(declares(manifest, name)).toBe("1");
        expect(declares("{}", name)).toBeUndefined();
    });
});

describe("lockfile.mjs", () => {
    const cli = join(lib, "lockfile.mjs");

    it("prints the locked version and integrity", () => {
        const { root } = repo({ "package.json": "{}", "bun.lock": bunLock });
        expect(run(root, "bun", [cli, name]).stdout).toBe(
            "0.0.2 sha512-nested==\n",
        );
    });

    it("reads package-lock.json without a bun.lock", () => {
        const { root } = repo({
            "package.json": "{}",
            "package-lock.json": packageLock,
        });
        expect(run(root, "bun", [cli, name]).stdout).toBe(
            "0.0.2 sha512-npm==\n",
        );
    });

    it("prints latest for a range declared but not locked", () => {
        const manifest = JSON.stringify({
            devDependencies: { [name]: "^1.0.0" },
        });
        const { root } = repo({ "package.json": manifest });
        expect(run(root, "bun", [cli, name]).stdout).toBe("latest -\n");
    });

    it("prints the exact version declared but not locked", () => {
        const manifest = JSON.stringify({
            devDependencies: { [name]: "2.4.3" },
        });
        const { root } = repo({ "package.json": manifest });
        expect(run(root, "bun", [cli, name]).stdout).toBe("2.4.3 -\n");
    });

    it("exits 1 for an undeclared package, or no package.json", () => {
        expect(
            run(repo({ "package.json": "{}" }).root, "bun", [cli, name]).status,
        ).toBe(1);
        expect(run(repo().root, "bun", [cli, name]).status).toBe(1);
    });

    it("exits 2 on a lockfile it cannot read", () => {
        const { root } = repo({
            "package.json": "{}",
            "bun.lock": "{ not json",
        });
        const result = run(root, "bun", [cli, name]);
        expect(result.status).toBe(2);
        expect(result.stderr).toContain("lockfile.mjs");
    });
});
