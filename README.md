# YWCC-Capstone
Capstone Project for RDE Systems

Run locally from `coldfusion` with the Infisical CLI, CommandBox, and the configured Tailscale connection to the SQL Server:

```powershell
box install
infisical run -- box server start medical_management_app
```

Stop the server with `box server stop`.

develop in /coldfusion/src/...

start jitsi in ./jitsi/jitsi-docker-jitsi-meet-fca3e3a with `infisical run -- docker compose up`
stop jitsi with `docker compose down`