# Format the package, tests, and examples. Pass --check to verify without writing.
fmt *args:
    #!/usr/bin/env sh
    set -eu
    roc fmt {{args}} package
    for dir in tests examples; do
        if [ -d "$dir" ]; then
            roc fmt {{args}} "$dir"
        fi
    done

# Type-check the package and every example.
lint:
    #!/usr/bin/env sh
    set -eu
    roc check package/main.roc
    for example in examples/*.roc; do
        if [ -e "$example" ]; then
            roc check "$example"
        fi
    done

# Run package tests and every integration test in tests/.
test:
    #!/usr/bin/env sh
    set -eu
    roc test package/main.roc
    for file in tests/*.roc; do
        if [ -e "$file" ]; then
            roc test "$file"
        fi
    done

# Run all checks the same way CI does.
ci: (fmt "--check") lint test
