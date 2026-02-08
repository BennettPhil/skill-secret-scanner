#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFEST="$SCRIPT_DIR/test_manifest.json"

if [ ! -f "$MANIFEST" ]; then
  echo "Error: test_manifest.json not found" >&2
  exit 2
fi

TOTAL_PASS=0
TOTAL_FAIL=0

run_tests() {
python3 << 'PYTEST'
import json, subprocess, sys, os

script_dir = os.environ.get('SCRIPT_DIR', os.path.dirname(os.path.abspath(__file__)))
manifest_path = os.path.join(script_dir, 'test_manifest.json')

with open(manifest_path) as f:
    manifest = json.load(f)

total_pass = 0
total_fail = 0

print(f"Test Results: {manifest['skill_name']}")

for group in manifest['test_groups']:
    group_pass = 0
    group_fail = 0
    group_name = group['group']
    
    for case in group['cases']:
        name = case['name']
        cmd = case['command'].replace('$SCRIPT_DIR', script_dir)
        setup = case.get('setup', '').replace('$SCRIPT_DIR', script_dir)
        teardown = case.get('teardown', '')
        repeat = case.get('repeat', 1)
        assertions = case['assertions']
        
        passed = True
        fail_reason = ""
        
        try:
            # Run setup
            if setup:
                subprocess.run(setup, shell=True, check=True, capture_output=True)
            
            outputs = []
            last_exit_code = 0
            last_stdout = ""
            last_stderr = ""
            
            for i in range(repeat):
                result = subprocess.run(cmd, shell=True, capture_output=True, text=True)
                last_exit_code = result.returncode
                last_stdout = result.stdout
                last_stderr = result.stderr
                outputs.append(result.stdout)
            
            # Check exit_code
            if 'exit_code' in assertions:
                expected = assertions['exit_code']
                if last_exit_code != expected:
                    passed = False
                    fail_reason = f"exit_code: expected {expected}, got {last_exit_code}"
            
            # Check stdout_contains
            if 'stdout_contains' in assertions:
                for needle in assertions['stdout_contains']:
                    if needle.lower() not in last_stdout.lower():
                        passed = False
                        fail_reason = f"stdout missing '{needle}'"
                        break
            
            # Check stdout_not_contains
            if 'stdout_not_contains' in assertions:
                for needle in assertions['stdout_not_contains']:
                    if needle.lower() in last_stdout.lower():
                        passed = False
                        fail_reason = f"stdout should not contain '{needle}'"
                        break
            
            # Check stderr_contains
            if 'stderr_contains' in assertions:
                for needle in assertions['stderr_contains']:
                    if needle.lower() not in last_stderr.lower():
                        passed = False
                        fail_reason = f"stderr missing '{needle}'"
                        break
            
            # Check output_is_valid_json
            if assertions.get('output_is_valid_json'):
                try:
                    json.loads(last_stdout)
                except (json.JSONDecodeError, ValueError):
                    passed = False
                    fail_reason = "output is not valid JSON"
            
            # Check all_outputs_identical
            if assertions.get('all_outputs_identical'):
                if len(set(outputs)) != 1:
                    passed = False
                    fail_reason = "outputs differ across repeated runs"
            
            # Check stderr_empty
            if assertions.get('stderr_empty'):
                if last_stderr.strip():
                    passed = False
                    fail_reason = f"stderr not empty: {last_stderr[:50]}"
        
        except Exception as e:
            passed = False
            fail_reason = str(e)
        finally:
            if teardown:
                subprocess.run(teardown, shell=True, capture_output=True)
        
        if passed:
            group_pass += 1
            print(f"  PASS: [{group_name}] {name}")
        else:
            group_fail += 1
            print(f"  FAIL: [{group_name}] {name} -- {fail_reason}")
    
    total_pass += group_pass
    total_fail += group_fail
    print(f"  {group_name}: {group_pass}/{group_pass + group_fail} passed")

total = total_pass + total_fail
print(f"  TOTAL: {total_pass}/{total} passed")

if total_fail > 0:
    sys.exit(1)
PYTEST
}

export SCRIPT_DIR
run_tests
