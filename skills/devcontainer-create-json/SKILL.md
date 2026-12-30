---
name: devcontainer-create-json
description: Create a git worktree of hrmano_product for a new feature, with its own .devcontainer/devcontainer.json (latest agent image pulled), and open it in Zed to reopen in a dev container. Use when the user runs /devcontainer-create-json <feature-name> or asks for a dev container for a feature.
argument-hint: <feature-name>
disable-model-invocation: true
allowed-tools: Bash(@HRMANO_DEVCONTAINER@/scripts/host/hrmano-feature *), Bash(zed *)
---

Feature name: $ARGUMENTS

1. If no feature name was given, ask for one (lowercase letters, digits and dashes) and stop.
   If it has spaces or capitals, propose the dashed lowercase form and wait for the user to confirm.
2. Run, on the host (this skill doesn't work inside a dev container):

   ```
   @HRMANO_DEVCONTAINER@/scripts/host/hrmano-feature create <feature-name>
   ```

   It fetches origin, creates the worktree `../hrmano_features/<feature-name>` on branch
   `feature/<feature-name>` from `origin/main` (or reuses it), pulls the latest agent image,
   and writes `.devcontainer/devcontainer.json` (excluded from git).
3. If it succeeds, open the worktree in Zed: `zed <worktree path printed by the script>`.
4. Tell the user, in two or three lines: the worktree path and branch, that Zed will offer
   "Reopen in Dev Container" (or: command palette → "Project: Open Remote" → "Connect Dev
   Container"), and that the first start runs hrmano-post-create (several minutes).
   If it fails, show the error and don't retry with other options.
