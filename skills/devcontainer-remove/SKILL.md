---
name: devcontainer-remove
description: Remove an hrmano_product feature's dev container, its volumes and its worktree, keeping the branch. Use when the user runs /devcontainer-remove <feature-name>.
argument-hint: <feature-name>
disable-model-invocation: true
allowed-tools: Bash(@HRMANO_DEVCONTAINER@/scripts/host/hrmano-feature list), Bash(@HRMANO_DEVCONTAINER@/scripts/host/hrmano-feature rm *)
---

Feature name: $ARGUMENTS

1. If no feature name was given, run `@HRMANO_DEVCONTAINER@/scripts/host/hrmano-feature list`,
   show it, ask which one to remove and stop.
2. Run, on the host (this skill doesn't work inside a dev container):

   ```
   @HRMANO_DEVCONTAINER@/scripts/host/hrmano-feature rm <feature-name>
   ```

   It removes the container, the feature's volumes (including its Postgres data) and the
   worktree `../hrmano_features/<feature-name>`. The branch `feature/<feature-name>` is kept.
3. If it refuses because of uncommitted changes or unpushed commits, show the message and stop.
   Never rerun it with `FORCE=1` yourself: tell the user they can run
   `FORCE=1 hrmano-feature rm <feature-name>` in a terminal if they really want to discard that work.
4. Report what was removed in one or two lines.
