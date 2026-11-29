**Shared CLI tools on this host (kubectl).** ai-sandbox installs `kubectl` at one pinned version
for every repo (`~/.local/bin/kubectl`). Use it; never install, download or build another kubectl
(or any tool ai-sandbox provides), in your home directory, a repo, `/tmp` or `/usr/local/bin`, and tell subagents the same. If it is
missing or you think you need a different version, stop and ask the owner.
