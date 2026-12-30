---
name: devcontainer-list
description: List the hrmano_product feature worktrees with their branch and dev container state. Use when the user runs /devcontainer-list or asks which feature dev containers exist or are running.
disable-model-invocation: true
allowed-tools: Bash(@HRMANO_DEVCONTAINER@/scripts/host/hrmano-feature list)
---

Run, on the host (this skill doesn't work inside a dev container):

```
@HRMANO_DEVCONTAINER@/scripts/host/hrmano-feature list
```

Show the table as it is. If there are no features, say so and mention `/devcontainer-create-json <feature-name>`.
