# hex-arch

Hexagonal Architecture (Ports & Adapters) skills: isolate the domain core behind ports, wire adapters in a composition root.

This repository is a **Claude Code plugin marketplace** containing the `hex-arch` plugin, which teaches the agent to build and refactor services around an isolated domain core.

## Scope

The plugin models **hexagonal architecture**, not any one stack. `hex-node-service` is the first (Node) skill:

- scaffold the domain core, define inbound and outbound ports
- implement HTTP/consumer inbound adapters and repository/API outbound adapters
- wire everything in a composition root
- strict (`adapters/inbound/` + `adapters/outbound/`) or pragmatic (`presentation/` + `infrastructure/`) layout

Future framework skills (e.g. a Python sibling) join as sibling skills under the same plugin.

## Installation

```bash
claude plugin marketplace add stiproot/hex-arch
claude plugin install hex-arch@hex-arch-marketplace
```
