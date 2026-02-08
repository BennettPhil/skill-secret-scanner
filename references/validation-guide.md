# Validation Guide

## Quick Smoke Test

```bash
mkdir -p /tmp/ss-smoke && echo 'AKIAIOSFODNN7EXAMPLE' > /tmp/ss-smoke/test.txt
./scripts/run.sh /tmp/ss-smoke
rm -rf /tmp/ss-smoke
```

Expected: exit code 1, output mentions AWS and test.txt.

## Fallback Behavior

- If the target directory does not exist, exit 2 with an error message
- If no secrets are found, print a clean message and exit 0
- Binary files are automatically skipped
- .git, node_modules, and __pycache__ are excluded by default
