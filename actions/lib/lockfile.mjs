// vim:set expandtab shiftwidth=4 filetype=javascript:
// SPDX-License-Identifier: (0BSD OR CC0-1.0)

//
//
// ~chewygumxx/.github.git
// ::: :/actions/lib/lockfile.mjs
//
//

// @ts-check

// Usage: bun lockfile.mjs NAME
//
// Prints how the repository in the working directory resolves the package
// NAME, as "VERSION INTEGRITY": from `bun.lock`, or else
// `package-lock.json`, wherever in the tree the lock places it, so a package
// a collection depends on counts. A package `package.json` declares but no
// lock resolves prints its version, "VERSION -", when the declaration is an
// exact one, and "latest -" for a range. Exits 1 when the repository does
// not declare the package at all, and 2 on a lockfile it cannot read.

import { existsSync, readFileSync } from "node:fs";

/**
 * @typedef {{ version: string, integrity: string }} Resolution
 */

/**
 * bun.lock: `packages` maps a path of names, such as `a/b/NAME`, to
 * `["NAME@VERSION", registry, info, integrity]`.
 * @param {string} text
 * @param {string} name
 * @returns {Resolution | undefined}
 */
export function fromBunLock(text, name) {
    const lock = /** @type {{ packages?: Record<string, unknown[]> }} */ (
        Bun.JSONC.parse(text)
    );
    const entries = Object.entries(lock.packages ?? {});
    const match =
        entries.find(([key]) => key === name) ??
        entries.find(([key]) => key.endsWith(`/${name}`));
    if (!match) return undefined;
    const [spec, , , integrity] = match[1];
    if (typeof spec !== "string" || !spec.startsWith(`${name}@`))
        return undefined;
    return {
        version: spec.slice(name.length + 1),
        integrity: typeof integrity === "string" ? integrity : "",
    };
}

/**
 * package-lock.json (lockfileVersion 2 or 3): `packages` maps an install
 * path, such as `node_modules/a/node_modules/NAME`, to its metadata.
 * @param {string} text
 * @param {string} name
 * @returns {Resolution | undefined}
 */
export function fromPackageLock(text, name) {
    /** @type {{ packages?: Record<string, { version?: string, integrity?: string }> }} */
    const lock = JSON.parse(text);
    const entries = Object.entries(lock.packages ?? {});
    const match =
        entries.find(([key]) => key === `node_modules/${name}`) ??
        entries.find(([key]) => key.endsWith(`/node_modules/${name}`));
    if (!match?.[1].version) return undefined;
    return { version: match[1].version, integrity: match[1].integrity ?? "" };
}

/**
 * The specifier `package.json` declares the package with, if any.
 * @param {string} text
 * @param {string} name
 * @returns {string | undefined}
 */
export function declares(text, name) {
    /** @type {Record<string, Record<string, string> | undefined>} */
    const manifest = JSON.parse(text);
    for (const field of [
        "dependencies",
        "devDependencies",
        "optionalDependencies",
    ]) {
        const spec = manifest[field]?.[name];
        if (spec !== undefined) return spec;
    }
    return undefined;
}

const exact = /^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?$/;

/**
 * @param {string} name
 * @returns {Resolution | "latest" | undefined}
 */
export function resolve(name) {
    if (!existsSync("package.json")) return undefined;
    const locked = existsSync("bun.lock")
        ? fromBunLock(readFileSync("bun.lock", "utf8"), name)
        : existsSync("package-lock.json")
          ? fromPackageLock(readFileSync("package-lock.json", "utf8"), name)
          : undefined;
    if (locked) return locked;
    const spec = declares(readFileSync("package.json", "utf8"), name);
    if (spec === undefined) return undefined;
    return exact.test(spec) ? { version: spec, integrity: "" } : "latest";
}

if (import.meta.main) {
    const name = process.argv[2];
    if (!name) {
        console.error("Usage: bun lockfile.mjs NAME");
        process.exit(2);
    }
    try {
        const resolution = resolve(name);
        if (!resolution) process.exit(1);
        console.log(
            resolution === "latest"
                ? "latest -"
                : `${resolution.version} ${resolution.integrity || "-"}`,
        );
    } catch (error) {
        console.error(`lockfile.mjs: ${error}`);
        process.exit(2);
    }
}
