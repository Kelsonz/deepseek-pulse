# Security

DeepSeek Pulse reads the DeepSeek Platform grant that DeepSeek Harness has
already stored locally, and uses it only to request billing data from
`platform.deepseek.com`.

- The token is read from `~/.dsh/.credentials.yaml` at runtime.
- It is kept in process memory, sent only to `platform.deepseek.com`, and is
  never written to logs, preferences, history files, or any third-party host.
- Usage history is stored locally under
  `~/Library/Application Support/DeepSeek Pulse/` and is never uploaded.
- The app has no telemetry and no analytics.

If you find a security issue, please **do not open a public issue**. Use
GitHub's private vulnerability reporting for this repository, or contact the
maintainer. Include the affected version, reproduction steps, and whether the
login token or account data could be exposed.

Please allow a reasonable window for a fix before public disclosure.
