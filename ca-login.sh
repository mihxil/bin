aws sts get-caller-identity --profile ATeamDeveloper-917951871879 >/dev/null 2>&1 || aws sso login --profile ATeamDeveloper-917951871879
export CODEARTIFACT_AUTH_TOKEN=$(aws codeartifact get-authorization-token \
    --domain nisv-ateam --domain-owner 917951871879 \
    --region eu-west-1 --profile ATeamDeveloper-917951871879 \
    --query authorizationToken --output text)
echo "CodeArtifact-token gezet"

# Also write the token (encrypted via settings-security.xml master password) straight into
# ~/.m2/settings.xml, so IDEs that don't inherit this shell's env (e.g. IntelliJ) can use it too.
ENCRYPTED=$(mvn --encrypt-password "$CODEARTIFACT_AUTH_TOKEN" 2>/dev/null | tail -1)
if [[ "$ENCRYPTED" == \{*\} ]]; then
    python3 - "$ENCRYPTED" <<'PYEOF'
import os
import re
import sys

encrypted = sys.argv[1]
settings_path = os.path.expanduser("~/.m2/settings.xml")

with open(settings_path) as f:
    content = f.read()

for server_id in ("codeartifact-ateam-releases", "nisv-ateam-releases", "codeartifact-ateam-snapshots"):
    pattern = re.compile(
        r"(<id>" + re.escape(server_id) + r"</id>\s*<username>aws</username>\s*<password>)[^<]*(</password>)"
    )
    content, count = pattern.subn(lambda m: m.group(1) + encrypted + m.group(2), content)
    if count != 1:
        print(f"WARNING: expected 1 match for {server_id}, found {count}; settings.xml left unchanged for it", file=sys.stderr)

with open(settings_path, "w") as f:
    f.write(content)

print("settings.xml CodeArtifact passwords updated")
PYEOF
else
    echo "WARNING: mvn --encrypt-password did not return an encrypted value, settings.xml not updated" >&2
fi
