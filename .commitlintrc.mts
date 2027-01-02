// vim:set expandtab shiftwidth=4 filetype=typescript:
// SPDX-License-Identifier: (0BSD OR CC0-1.0)

//
//
// ~chewygumxx/.github.git
// ::: :/.commitlintrc.mts
//
//

import { defineConfig } from "@chewygumxx/commitlint-config";

// The types, the limits and the commit prompt are shared; only the scopes
// are this repository's own.
const config = defineConfig({
    scopes: [
        {
            name: "agent",
            fullName: "Agentic",
            description: "Agent assets eg. instructions, skills, mcp",
        },
    ],
});

export default config;
