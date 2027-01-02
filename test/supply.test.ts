// vim:set expandtab shiftwidth=4 filetype=typescript:
// SPDX-License-Identifier: (0BSD OR CC0-1.0)

//
//
// ~chewygumxx/.github.git
// ::: :/test/supply.test.ts
//
//

// shared-config.sh: supplying a repository's own configuration package from
// a registry, checked against its lock, and falling back to the actions' own.

import { afterAll, beforeAll, describe, expect, it } from "bun:test";
import { createHash } from "node:crypto";
import { mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { cleanup, lib, repo, run, runAsync } from "./helpers.ts";

const name = "@chewygumxx/fake-config";
let tarball: Buffer<ArrayBuffer>;
let integrity: string;
let server: ReturnType<typeof Bun.serve>;

// A tarball that is not one, whose integrity nonetheless matches.
const broken = "@chewygumxx/broken-config";
const garbage = Buffer.from("not a tarball\n");
const garbageIntegrity = `sha512-${createHash("sha512").update(garbage).digest("base64")}`;

beforeAll(() => {
    const dir = mkdtempSync(join(tmpdir(), "chewygumxx-tarball-"));
    run(dir, "mkdir", ["package"]);
    writeFileSync(
        join(dir, "package/package.json"),
        JSON.stringify({ name, version: "1.2.3" }),
    );
    writeFileSync(join(dir, "package/config.txt"), "house\n");
    run(dir, "tar", ["-czf", "fake.tgz", "package"]);
    tarball = readFileSync(join(dir, "fake.tgz")) as Buffer<ArrayBuffer>;
    integrity = `sha512-${createHash("sha512").update(tarball).digest("base64")}`;

    server = Bun.serve({
        port: 0,
        fetch(request) {
            const path = decodeURIComponent(new URL(request.url).pathname);
            if (path === `/${name}/1.2.3` || path === `/${name}/latest`)
                return Response.json({
                    version: "1.2.3",
                    dist: { tarball: `${server.url}fake.tgz`, integrity },
                });
            if (path === "/fake.tgz") return new Response(tarball);
            if (path === `/${broken}/1.0.0`)
                return Response.json({
                    version: "1.0.0",
                    dist: {
                        tarball: `${server.url}broken.tgz`,
                        integrity: garbageIntegrity,
                    },
                });
            if (path === "/broken.tgz") return new Response(garbage);
            return new Response("not found", { status: 404 });
        },
    });
});

afterAll(() => {
    server.stop(true);
    cleanup();
});

// Sources shared-config.sh as an action does, then runs the commands given,
// listing what the supply left in node_modules before the trap clears it.
function harness(root: string, commands: string): ReturnType<typeof runAsync> {
    const script = `set -euo pipefail
source ${JSON.stringify(join(lib, "shared-config.sh"))}
${commands}
echo "files: $(find node_modules -type f 2>/dev/null | sort | tr '\\n' ' ')"`;
    return runAsync(root, "bash", ["-c", script], {
        CGXX_NPM_REGISTRY: server.url.href.replace(/\/$/, ""),
    });
}

const lock = (hash: string) => `{
  "lockfileVersion": 1,
  "packages": {
    "@chewygumxx/validate-config/${name}": ["${name}@1.2.3", "", {}, "${hash}"],
  },
}
`;

describe("supply", () => {
    it("fetches the version a collection's lock resolves, and cleans up", async () => {
        const { root } = repo({
            "package.json": "{}",
            "bun.lock": lock(integrity),
        });
        const result = await harness(
            root,
            "supply fake-config && echo supplied",
        );
        expect(result.stdout).toContain(
            `Supplied ${name}@1.2.3 from the npm registry`,
        );
        expect(result.stdout).toContain("supplied");
        expect(result.stdout).toContain(`node_modules/${name}/config.txt`);
        expect(run(root, "ls", ["node_modules"]).status).not.toBe(0);
    });

    it("fails a tarball that does not match the lock's integrity", async () => {
        const { root } = repo({
            "package.json": "{}",
            "bun.lock": lock("sha512-wrong=="),
        });
        const result = await harness(root, "supply fake-config");
        expect(result.status).toBe(1);
        expect(result.stderr).toContain("does not match its integrity");
    });

    it("fails a tarball it cannot extract, though its digest matches", async () => {
        const lockfile = `{
  "packages": {
    "${broken}": ["${broken}@1.0.0", "", {}, "${garbageIntegrity}"],
  },
}
`;
        const { root } = repo({ "package.json": "{}", "bun.lock": lockfile });
        // In a condition, as every caller runs it, where errexit is off.
        const result = await harness(
            root,
            "if supply broken-config; then echo supplied; fi",
        );
        expect(result.status).toBe(1);
        expect(result.stdout).not.toContain("supplied");
        expect(result.stderr).toContain("could not be extracted");
    });

    it("takes the registry's latest for a package declared but unlocked", async () => {
        const manifest = JSON.stringify({ devDependencies: { [name]: "*" } });
        const { root } = repo({ "package.json": manifest });
        expect((await harness(root, "supply fake-config")).stdout).toContain(
            `Supplied ${name}@1.2.3`,
        );
    });

    it("returns 1 for a package the repository does not declare", async () => {
        const { root } = repo({ "package.json": "{}" });
        const result = await harness(
            root,
            "supply fake-config || echo undeclared=$?",
        );
        expect(result.stdout).toContain("undeclared=1");
    });
});

describe("shared", () => {
    it("points at the repository's own package when it declares one", async () => {
        const { root } = repo({
            "package.json": "{}",
            "bun.lock": lock(integrity),
        });
        const result = await harness(
            root,
            'shared fake-config; echo "dir=$shared_dir"',
        );
        expect(result.stdout).toContain(`dir=${root}/node_modules/${name}`);
    });

    it("falls back to the actions' own package", async () => {
        const { root } = repo();
        const result = await harness(
            root,
            'shared fake-config; echo "dir=$shared_dir"',
        );
        expect(result.stdout).toContain(`dir=${lib}/../node_modules/${name}`);
    });
});
