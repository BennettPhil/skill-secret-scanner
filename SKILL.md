---
name: secret-scanner
description: Scan codebases for accidentally committed secrets like API keys, tokens, passwords, and private keys.
version: 0.1.0
license: Apache-2.0
---

# Secret Scanner

Scan a directory for accidentally committed secrets and credentials.

## When to Use

Use this skill when you need to audit a codebase for leaked secrets before committing, pushing, or reviewing code. Catches common patterns like AWS keys, private keys, password assignments, bearer tokens, and connection strings.

## Usage

```bash
# Scan current directory
./scripts/run.sh

# Scan a specific directory
./scripts/run.sh /path/to/project

# JSON output for programmatic use
./scripts/run.sh /path/to/project --format=json

# Exclude directories
./scripts/run.sh --exclude=vendor --exclude=test
```

## Inputs

| Argument | Required | Description |
|----------|----------|-------------|
| DIRECTORY | No | Path to scan (default: current directory) |
| --format=FORMAT | No | Output format: text (default) or json |
| --exclude=PATTERN | No | Directory name to exclude (repeatable) |

## Outputs

- Exit 0: no secrets found
- Exit 1: secrets found (findings printed to stdout)
- Exit 2: error (e.g., directory not found)

## Detected Patterns

- AWS access keys (AKIA...)
- RSA/DSA/EC private key headers
- Password assignments in config files
- Bearer tokens
- Database connection strings with credentials
- GitHub personal access tokens
- Generic secret key assignments

## Limitations

- Pattern-based detection may produce false positives
- Does not decode base64 or other encodings
- Does not scan git history (only working tree)
- Binary files are skipped automatically

## Verification

```bash
./scripts/run_tests.sh
```
