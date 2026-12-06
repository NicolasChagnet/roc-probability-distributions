# Format the package, tests, benchmarks, and examples. Pass --check to verify without writing.
fmt *args:
    #!/usr/bin/env sh
    set -eu
    roc fmt {{args}} package
    for dir in tests examples benchmarks; do
        if [ -d "$dir" ]; then
            roc fmt {{args}} "$dir"
        fi
    done

# Type-check the package, benchmarks, and every example.
lint:
    #!/usr/bin/env sh
    set -eu
    roc check package/main.roc
    roc check benchmarks/main.roc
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

# Run the distribution speed benchmarks with optimizations enabled.
bench:
    roc run --opt=speed benchmarks/main.roc

# Generate package documentation.
docs:
    roc docs package/main.roc

# Build the release bundle into dist/.
bundle:
    mkdir -p dist
    roc bundle package/main.roc --output-dir dist

# Run every check and build the release bundle.
release-check: ci bundle

# Run all checks the same way CI does.
ci: (fmt "--check") lint test docs
