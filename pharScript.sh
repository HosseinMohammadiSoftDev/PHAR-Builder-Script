#!/usr/bin/env bash
# build_phar.sh
# Usage: ./build_phar.sh <project_dir> <output_phar>

set -euo pipefail

PROJECT_DIR="${1:-.}"
OUTPUT_PHAR="${2:-$(basename "$PROJECT_DIR").phar}"

# resolve absolute paths
PROJECT_DIR="$(cd "$PROJECT_DIR" && pwd)"
OUTPUT_PHAR="$(realpath -m "$OUTPUT_PHAR")"

BUILD_BASE="$(mktemp -d /tmp/laravel_phar_build.XXXXXX)"
BUILD_DIR="$BUILD_BASE/src"

echo "Project:       $PROJECT_DIR"
echo "Output PHAR:   $OUTPUT_PHAR"
echo "Build dir:     $BUILD_DIR"
echo


# excludes
EXCLUDES=( ".git/" ".env" "storage/" "node_modules/" "tests/" "phpunit.xml*" ".idea/" ".vscode/" "*.log" )
RSYNC_EXCLUDES=()
for e in "${EXCLUDES[@]}"; do RSYNC_EXCLUDES+=(--exclude="$e"); done


# copy files
mkdir -p "$BUILD_DIR"
echo "Copying project files..."
rsync -a "${RSYNC_EXCLUDES[@]}" "$PROJECT_DIR/" "$BUILD_DIR/"

# remove env files for safety
rm -f "$BUILD_DIR/.env" "$BUILD_DIR/.env.*" || true

# create php helper to build phar
CREATE_PHP="$BUILD_BASE/create_phar.php"
cat > "$CREATE_PHP" <<PHP
<?php
if (\$argc < 3) { fwrite(STDERR, "Usage: php create_phar.php <build_dir> <output_phar>\\n"); exit(1); }
\$build = \$argv[1];
\$out = \$argv[2];
\$alias = basename(\$out);

if (file_exists(\$out)) @unlink(\$out);

try {
    \$phar = new Phar(\$out, 0, \$alias);
    \$phar->buildFromDirectory(\$build);

    // stub
    \$stub = "#!/usr/bin/env php\n<?php\nPhar::mapPhar('\$alias');\n"
          . "if (php_sapi_name() === 'cli') { require 'phar://\$alias/artisan'; exit(0); }\n"
          . "require 'phar://\$alias/public/index.php';\n"
          . "__HALT_COMPILER();\n";

    \$phar->setStub(\$stub);
    echo "PHAR created: \$out\\n";
} catch (Exception \$e) {
    fwrite(STDERR, "Error: " . \$e->getMessage() . "\\n");
    exit(1);
}
PHP

echo "Building PHAR..."
php -d phar.readonly=0 "$CREATE_PHP" "$BUILD_DIR" "$OUTPUT_PHAR"

chmod +x "$OUTPUT_PHAR" || true
rm -rf "$BUILD_BASE"

echo
echo "Done! PHAR: $OUTPUT_PHAR"
echo
echo "Creator : Hossein Mohammadi,  gitHub : HosseinMohammadiSoftDev"
