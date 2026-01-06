#!/usr/bin/env fish

while true
    echo "=== Starting loop at "(date)" ==="
    cat PROMPT.md | amp -x --dangerously-allow-all
    echo "=== Loop completed at "(date)" ==="
    sleep 5
end
