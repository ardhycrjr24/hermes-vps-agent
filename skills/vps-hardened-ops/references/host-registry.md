# Host Registry Template

Keep this note OUTSIDE application repos and OUT of version control. One entry
per VPS. Never put real secrets here — only the *location* where secrets live.

## <host-alias>

- **Role:** web / db / monitoring / gateway
- **IP:** <public-ip>
- **User:** <non-root-user>
- **SSH key:** <path-to-private-key-on-controller>
- **Domain(s):** <primary-domain>, <optional-agent-subdomain>
- **OS:** <distro + version>
- **Stack:** <runtime / reverse proxy / database>
- **Secrets location:** <env file or secret manager, never values>
- **Always-on services:** <list — never stop without approval>
- **Destructive commands:** explicit approval required
- **Last verified:** <date + actual command output summary>
