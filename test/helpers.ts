// vim:set expandtab shiftwidth=4 filetype=typescript:
// SPDX-License-Identifier: (0BSD OR CC0-1.0)

//
//
// ~chewygumxx/.github.git
// ::: :/test/helpers.ts
//
//

// Scratch git repositories for the tests of actions/lib, and a runner for
// its scripts. Git's own variables, which a hook running the tests sets,
// are dropped, so git acts on the scratch repository.

import { spawnSync } from "node:child_process";
import {
    mkdirSync,
    mkdtempSync,
    rmSync,
    symlinkSync,
    writeFileSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";

export const lib = resolve(import.meta.dir, "../actions/lib");

const env = Object.fromEntries(
    Object.entries(process.env).filter(([name]) => !name.startsWith("GIT_")),
);

/** A file's text, or `{ link }` for a symlink to `link`. */
export type Files = Record<string, string | { link: string }>;

export interface Result {
    status: number;
    stdout: string;
    stderr: string;
}

export function run(
    cwd: string,
    command: string,
    args: string[] = [],
    extra: Record<string, string> = {},
): Result {
    const result = spawnSync(command, args, {
        cwd,
        encoding: "utf8",
        env: { ...env, ...extra },
    });
    return {
        status: result.status ?? -1,
        stdout: result.stdout,
        stderr: result.stderr,
    };
}

/** As run, but without blocking, so a server in this process can answer. */
export async function runAsync(
    cwd: string,
    command: string,
    args: string[] = [],
    extra: Record<string, string> = {},
): Promise<Result> {
    const child = Bun.spawn([command, ...args], {
        cwd,
        env: { ...env, ...extra },
        stdout: "pipe",
        stderr: "pipe",
    });
    const [stdout, stderr, status] = await Promise.all([
        new Response(child.stdout).text(),
        new Response(child.stderr).text(),
        child.exited,
    ]);
    return { status, stdout, stderr };
}

function git(cwd: string, ...args: string[]): string {
    const result = run(cwd, "git", args);
    if (result.status !== 0)
        throw new Error(`git ${args.join(" ")}: ${result.stderr}`);
    return result.stdout.trim();
}

function write(root: string, files: Files): void {
    for (const [path, content] of Object.entries(files)) {
        const target = join(root, path);
        mkdirSync(dirname(target), { recursive: true });
        rmSync(target, { force: true });
        if (typeof content === "string") writeFileSync(target, content);
        else symlinkSync(content.link, target);
    }
}

/** Commits the files given, removing those mapped to null; returns HEAD. */
export function commit(
    root: string,
    files: Record<string, string | null>,
): string {
    for (const [path, content] of Object.entries(files)) {
        if (content === null) git(root, "rm", "-q", "--", path);
        else write(root, { [path]: content });
    }
    git(root, "add", "-A");
    git(root, "commit", "-q", "--allow-empty", "-m", "test");
    return git(root, "rev-parse", "HEAD");
}

const scratch: string[] = [];

/** A git repository holding the files given, committed once. */
export function repo(files: Files = {}): { root: string; head: string } {
    const root = mkdtempSync(join(tmpdir(), "chewygumxx-actions-"));
    scratch.push(root);
    git(root, "init", "-q", "-b", "main");
    git(root, "config", "user.name", "test");
    git(root, "config", "user.email", "test@example.invalid");
    git(root, "config", "commit.gpgsign", "false");
    write(root, files);
    git(root, "add", "-A");
    git(root, "commit", "-q", "--allow-empty", "-m", "initial");
    return { root, head: git(root, "rev-parse", "HEAD") };
}

export function cleanup(): void {
    for (const root of scratch.splice(0))
        rmSync(root, { recursive: true, force: true });
}
