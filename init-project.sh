#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
# ============================================================================
# init-project.sh - Initialize a new project from this template
#
# Run without arguments for an interactive, step-by-step setup:
#
#   ./init-project.sh
#
# Or pass everything on the command line:
#
#   ./init-project.sh <app-name> <group-id> <org-name> [options]
#
# Options:
#   --features LIST      Comma-separated optional modules to include:
#                        api, db, ai, filestore, worker (or "all" / "none")
#   --ai | --no-ai       Shortcut to add or drop the AI module
#   --ui TYPE            Frontend: none, angular or react
#   -y, --yes            Do not ask for confirmation
#   -h, --help           Show help
#
# Always included: common-domain, common-adapter, domain, usecase, application.
# Defaults when not given and not interactive: --features api,db --ui none
#
# Example:
#   ./init-project.sh arkivo com.catuslabs.arkivo CatusLabs \
#       --features api,db,ai --ui react
#
# This script:
#   1. Removes the modules/features you did not select
#   2. Replaces all {{PLACEHOLDER}} tokens in file contents
#   3. Renames directories/files containing placeholders
#   4. Creates the proper Java package directory structure
#   5. Generates a project README and removes itself
# ============================================================================

FEATURE_KEYS="api db ai filestore worker"

usage() {
    cat <<EOF
Usage: $0                       (interactive)
       $0 <app-name> <group-id> <org-name> [options]

  app-name   Hyphenated app name (e.g., arkivo, software-center)
  group-id   Maven groupId / Java base package (e.g., com.catuslabs.arkivo)
  org-name   GitHub organization name (e.g., CatusLabs)

Options:
  --features LIST   Optional modules: api, db, ai, filestore, worker, all, none
  --ai | --no-ai    Add or drop the AI module
  --ui TYPE         Frontend: none, angular, react
  -y, --yes         Skip the confirmation prompt
  -h, --help        Show this help

Optional modules:
  api         REST API (Spring Web, OpenAPI codegen, Swagger UI)         [default]
  db          PostgreSQL persistence (JPA, Flyway, Docker Compose)       [default]
  ai          AI / LLM adapter (Spring AI, Ollama)
  filestore   File storage adapter
  worker      Async pipeline orchestration

Example: $0 arkivo com.catuslabs.arkivo CatusLabs --features api,db,ai --ui react
EOF
}

die() { echo "Error: $*" >&2; echo "" >&2; usage >&2; exit 1; }

feature_desc() {
    case "$1" in
        api)       echo "REST API (Spring Web, OpenAPI codegen, Swagger UI)" ;;
        db)        echo "PostgreSQL persistence (JPA, Flyway, Docker Compose)" ;;
        ai)        echo "AI / LLM adapter (Spring AI, Ollama)" ;;
        filestore) echo "File storage adapter" ;;
        worker)    echo "Async pipeline orchestration" ;;
    esac
}
feature_default() {
    case "$1" in api|db) echo y ;; *) echo n ;; esac
}
# Feature selection state lives in SEL_<key> variables (bash 3.2 compatible).
# Keys are always validated against FEATURE_KEYS before reaching eval.
sel_get() { eval "echo \"\${SEL_$1:-}\""; }
sel_set() { eval "SEL_$1=$2"; }
has_feature() { [ "$(sel_get "$1")" = "yes" ]; }
has_ui() { [ "$UI_FRAMEWORK" != "none" ]; }
valid_feature() { case " $FEATURE_KEYS " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }

set_features() {
    local list="$1" k f
    for k in $FEATURE_KEYS; do sel_set "$k" no; done
    list="${list//,/ }"
    for f in $list; do
        case "$f" in
            none) ;;
            all) for k in $FEATURE_KEYS; do sel_set "$k" yes; done ;;
            *) valid_feature "$f" || die "unknown feature '$f' (valid: ${FEATURE_KEYS// /, })"
               sel_set "$f" yes ;;
        esac
    done
}

ask() { # ask <prompt> <default> -> echoes answer
    local ans=""
    read -r -p "$1" ans || ans=""
    echo "${ans:-$2}"
}
ask_yes_no() { # ask_yes_no <prompt> <y|n>
    local hint ans
    [ "$2" = "y" ] && hint="Y/n" || hint="y/N"
    ans=$(ask "$1 [$hint] " "$2")
    case "$ans" in [yY]|[yY][eE][sS]) return 0 ;; *) return 1 ;; esac
}

# ---------------------------------------------------------------------------
# Parse arguments
# ---------------------------------------------------------------------------
APP_NAME=""
GROUP_ID=""
ORG_NAME=""
UI_FRAMEWORK=""
ASSUME_YES="no"
for k in $FEATURE_KEYS; do sel_set "$k" ""; done

while [ $# -gt 0 ]; do
    case "$1" in
        --features)
            [ $# -ge 2 ] || die "--features requires a value"
            set_features "$2"; shift ;;
        --features=*) set_features "${1#--features=}" ;;
        --ai) sel_set ai yes ;;
        --no-ai) sel_set ai no ;;
        --ui)
            [ $# -ge 2 ] || die "--ui requires a value"
            UI_FRAMEWORK="$2"; shift ;;
        --ui=*) UI_FRAMEWORK="${1#--ui=}" ;;
        -y|--yes) ASSUME_YES="yes" ;;
        -h|--help) usage; exit 0 ;;
        -*) die "unknown option $1" ;;
        *)
            if [ -z "$APP_NAME" ]; then APP_NAME="$1"
            elif [ -z "$GROUP_ID" ]; then GROUP_ID="$1"
            elif [ -z "$ORG_NAME" ]; then ORG_NAME="$1"
            else die "too many arguments"
            fi ;;
    esac
    shift
done

INTERACTIVE="no"
[ -t 0 ] && INTERACTIVE="yes"

# Refuse to run twice
if [ ! -d "./{{APP_NAME}}-domain" ]; then
    echo "Error: this project looks already initialized (no {{APP_NAME}}-domain directory)." >&2
    exit 1
fi

# ---------------------------------------------------------------------------
# Gather missing answers (interactive) or fall back to defaults
# ---------------------------------------------------------------------------
if [ "$INTERACTIVE" = "yes" ] && { [ -z "$APP_NAME" ] || [ -z "$GROUP_ID" ] || [ -z "$ORG_NAME" ]; }; then
    echo "Let's set up your new project."
    echo ""
fi
if [ -z "$APP_NAME" ]; then
    [ "$INTERACTIVE" = "yes" ] || die "missing <app-name>"
    APP_NAME=$(ask "App name (e.g. software-center): " "")
fi
if [ -z "$ORG_NAME" ]; then
    [ "$INTERACTIVE" = "yes" ] || die "missing <org-name>"
    ORG_NAME=$(ask "GitHub organization (e.g. CatusLabs): " "")
fi
if [ -z "$GROUP_ID" ]; then
    [ "$INTERACTIVE" = "yes" ] || die "missing <group-id>"
    default_group="com.$(echo "$ORG_NAME" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9').$(echo "$APP_NAME" | tr -cd 'a-z0-9')"
    GROUP_ID=$(ask "Group id / base package [$default_group]: " "$default_group")
fi

[[ "$APP_NAME" =~ ^[a-z][a-z0-9]*(-[a-z0-9]+)*$ ]] \
    || die "app-name must be lowercase letters/digits separated by single hyphens (got '$APP_NAME')"
[[ "$GROUP_ID" =~ ^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)*$ ]] \
    || die "group-id must be a valid Java package, e.g. com.example.app (got '$GROUP_ID')"
[[ "$ORG_NAME" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] \
    || die "org-name contains invalid characters (got '$ORG_NAME')"

# Optional modules
need_features="no"
for k in $FEATURE_KEYS; do [ -n "$(sel_get "$k")" ] || need_features="yes"; done
if [ "$need_features" = "yes" ] && [ "$INTERACTIVE" = "yes" ]; then
    echo ""
    echo "Select the modules you need (domain, usecase and application are always included):"
    for k in $FEATURE_KEYS; do
        if [ -z "$(sel_get "$k")" ]; then
            if ask_yes_no "  $(printf '%-10s' "$k") $(feature_desc "$k")?" "$(feature_default "$k")"; then
                sel_set "$k" yes
            else
                sel_set "$k" no
            fi
        fi
    done
else
    for k in $FEATURE_KEYS; do
        if [ -z "$(sel_get "$k")" ]; then
            [ "$(feature_default "$k")" = "y" ] && sel_set "$k" yes || sel_set "$k" no
        fi
    done
fi

if [ -z "$UI_FRAMEWORK" ]; then
    if [ "$INTERACTIVE" = "yes" ]; then
        echo ""
        answer=$(ask "Frontend: [1] None  [2] Angular  [3] React (default 1): " "1")
        case "$answer" in
            2|[aA]*) UI_FRAMEWORK="angular" ;;
            3|[rR]*) UI_FRAMEWORK="react" ;;
            *) UI_FRAMEWORK="none" ;;
        esac
    else
        UI_FRAMEWORK="none"
    fi
fi
UI_FRAMEWORK=$(echo "$UI_FRAMEWORK" | tr '[:upper:]' '[:lower:]')
case "$UI_FRAMEWORK" in
    none)
        UI_NAME=""; UI_DIR=""; UI_TEST_ARGS=""; UI_SCAFFOLD="" ;;
    angular)
        UI_NAME="Angular"; UI_DIR="angular"; UI_TEST_ARGS="test -- --watch=false"
        UI_SCAFFOLD="npx @angular/cli new $APP_NAME --directory $APP_NAME-ui/src/angular" ;;
    react)
        UI_NAME="React"; UI_DIR="react"; UI_TEST_ARGS="test -- --run"
        UI_SCAFFOLD="npm create vite@latest $APP_NAME-ui/src/react -- --template react-ts" ;;
    *) die "--ui must be none, angular or react (got '$UI_FRAMEWORK')" ;;
esac

# Derive PascalCase from hyphenated name (portable: BSD sed lacks \U)
# e.g., "software-center" -> "SoftwareCenter"
APP_NAME_PASCAL=$(echo "$APP_NAME" | perl -pe 's/(^|-)([a-z0-9])/\U$2/g')
# Derive package path from group-id
# e.g., "com.catuslabs.arkivo" -> "com/catuslabs/arkivo"
BASE_PACKAGE="$GROUP_ID"
BASE_PACKAGE_PATH=$(echo "$GROUP_ID" | tr '.' '/')

SELECTED=""
for k in $FEATURE_KEYS; do has_feature "$k" && SELECTED="$SELECTED $k"; done
SELECTED="${SELECTED# }"

echo ""
echo "==========================================================="
echo " Initializing project"
echo "==========================================================="
echo "  APP_NAME:          $APP_NAME"
echo "  APP_NAME_PASCAL:   $APP_NAME_PASCAL"
echo "  GROUP_ID:          $GROUP_ID"
echo "  BASE_PACKAGE_PATH: $BASE_PACKAGE_PATH"
echo "  ORG_NAME:          $ORG_NAME"
echo "  MODULES:           domain usecase ${SELECTED:-}"
echo "  UI:                $UI_FRAMEWORK"
echo "==========================================================="
echo ""

if [ "$INTERACTIVE" = "yes" ] && [ "$ASSUME_YES" = "no" ]; then
    ask_yes_no "Generate the project?" "y" || { echo "Aborted. Nothing was changed."; exit 1; }
    echo ""
fi

# ---------------------------------------------------------------------------
# Helpers for removing unselected modules (run before placeholder replacement)
# ---------------------------------------------------------------------------
# Remove <dependency> block: pom_remove_dep <file> <groupId> <artifactId>
pom_remove_dep() {
    G="$2" A="$3" perl -0pi -e '
        my ($g, $a) = ($ENV{G}, $ENV{A});
        s{\s*<dependency>\s*<groupId>\Q$g\E</groupId>\s*<artifactId>\Q$a\E</artifactId>.*?</dependency>}{}gs;
    ' "$1"
}
# Remove <module> entry: pom_remove_module <file> <module>
pom_remove_module() {
    M="$2" perl -ni -e 'print unless /^\s*<module>\Q$ENV{M}\E<\/module>\s*$/' "$1"
}
# Remove a block under spring: in application.yml: yml_remove_block <key>
yml_remove_block() {
    K="$1" perl -0pi -e 's{^  \Q$ENV{K}\E:\n(?:    .*\n|\n)*}{}m' \
        application/src/main/resources/application.yml
}
# Remove "## Title" section from a markdown file: md_remove_section <file> <title>
md_remove_section() {
    T="$2" perl -0pi -e 's{## \Q$ENV{T}\E\n(?:.*\n)*?(?=## )}{}' "$1"
}
# Remove lines matching a literal-ish regex: md_remove_lines <regex> <files...>
remove_lines() {
    local re="$1"; shift
    RE="$re" perl -ni -e 'print unless /$ENV{RE}/' "$@"
}

remove_module() {
    local m="$1" mod="{{APP_NAME}}-$1" arch
    rm -rf "./$mod"
    pom_remove_module pom.xml "$mod"
    pom_remove_dep pom.xml '${project.groupId}' "$mod"
    pom_remove_dep application/pom.xml '${project.groupId}' "$mod"
    remove_lines "\\{\\{APP_NAME\\}\\}-$m(?![\\w-])" .kiro/steering/structure.md
    arch=$(find application/src/test -name HexagonalArchitectureTest.java | head -n 1)
    if [ -n "$arch" ]; then
        M="$m" perl -0pi -e '
            my $m = $ENV{M};
            s{\n    \@ArchTest\n    static final ArchRule \Q$m\E_adapter_should_not_depend_on_other_adapters =.*?allowEmptyShould\(true\);\n}{}s;
            s{[ \t]*"\{\{BASE_PACKAGE\}\}\.\Q$m\E\.\.",?\n}{}g;
            s{,(\n\s*\))}{$1}g;
            s{\n    \@ArchTest\n    static final ArchRule \w+ =(?:(?!\@ArchTest).)*?resideInAnyPackage\(\s*\)\.allowEmptyShould\(true\);\n}{}s;
        ' "$arch"
    fi
    echo "  - removed module $m"
}

remove_db_extras() {
    find application/src/main -name JpaAuditingConfig.java -delete
    rm -f docker-compose.yml
    pom_remove_dep application/pom.xml org.springframework.boot spring-boot-flyway
    pom_remove_dep application/pom.xml org.springframework.boot spring-boot-testcontainers
    pom_remove_dep application/pom.xml org.testcontainers postgresql
    pom_remove_dep application/pom.xml org.testcontainers junit-jupiter
    pom_remove_dep pom.xml org.testcontainers testcontainers-bom
    perl -ni -e 'print unless /<testcontainers\.version>/' pom.xml
    yml_remove_block datasource
    yml_remove_block jpa
    yml_remove_block flyway
    local t
    t=$(find application/src/test -name '*ApplicationTest.java' | head -n 1)
    cat > "$t" <<'EOF'
package {{BASE_PACKAGE}};

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;

@SpringBootTest
class {{APP_NAME_PASCAL}}ApplicationTest {

    @Test
    void contextLoads() {
    }
}
EOF
    # Docs
    md_remove_section .kiro/steering/tech.md "Database"
    remove_lines 'Testcontainers\*\* for .*PostgreSQL' .kiro/steering/tech.md .kiro/steering/testing.md
    perl -0pi -e 's{# Run locally \(requires PostgreSQL via Docker Compose\)\ndocker compose up postgres -d\n}{# Run locally\n}' .kiro/steering/tech.md
    remove_lines '^- Docker & Docker Compose$' CONTRIBUTING.md
    perl -0pi -e 's{# Start infrastructure\ndocker compose up postgres -d\n\n}{}' CONTRIBUTING.md
    echo "  - removed PostgreSQL/JPA/Flyway wiring and docker-compose.yml"
}

# ---------------------------------------------------------------------------
# Step 1: Remove unselected modules
# ---------------------------------------------------------------------------
echo "[1/5] Applying module selection..."
for k in $FEATURE_KEYS; do
    if ! has_feature "$k"; then
        remove_module "$k"
        case "$k" in
            db) remove_db_extras ;;
            ai) yml_remove_block ai
                md_remove_section .kiro/steering/tech.md "AI" ;;
            api) md_remove_section .kiro/steering/tech.md "API"
                 remove_lines '^- \*\*REST API\*\*' .kiro/steering/product.md ;;
        esac
    fi
done
if ! has_ui; then
    remove_module ui
    md_remove_section .kiro/steering/tech.md "Frontend"
    remove_lines '^- \*\*Web UI\*\*' .kiro/steering/product.md
    remove_lines '^- Node\.js' CONTRIBUTING.md
fi
# Product doc: drop the empty Interfaces section, refresh the infrastructure list
perl -0pi -e 's{## Interfaces\n\n\n}{}' .kiro/steering/product.md
INFRA="Spring Boot"
has_feature db && INFRA="$INFRA, PostgreSQL, Flyway"
INFRA="$INFRA, Docker"
has_feature ai && INFRA="$INFRA, Spring AI"
INFRA="$INFRA" perl -pi -e 's{\(Spring Boot, PostgreSQL, Flyway, Docker, Spring AI\)}{($ENV{INFRA})}' .kiro/steering/product.md
echo "  ✓ Modules: domain usecase ${SELECTED:-}$(has_ui && echo " ui($UI_FRAMEWORK)")"

# Generate a project README (replaces the template's README)
{
    echo "# $APP_NAME_PASCAL"
    echo ""
    echo "Hexagonal (ports & adapters) Spring Boot 4 application. Java 21, Maven multi-module."
    echo ""
    echo "## Modules"
    echo ""
    echo "| Module | Role |"
    echo "|---|---|"
    echo "| \`common-domain\` | Shared validation, events, pagination |"
    echo "| \`common-adapter\` | Shared adapter utilities |"
    echo "| \`$APP_NAME-domain\` | Domain entities and ports |"
    echo "| \`$APP_NAME-usecase\` | Use case implementations |"
    has_feature api && echo "| \`$APP_NAME-api\` | REST controllers, OpenAPI spec |"
    has_feature db && echo "| \`$APP_NAME-db\` | JPA entities, repositories, Flyway migrations |"
    has_feature ai && echo "| \`$APP_NAME-ai\` | LLM adapter (Spring AI, Ollama) |"
    has_feature filestore && echo "| \`$APP_NAME-filestore\` | File storage adapter |"
    has_feature worker && echo "| \`$APP_NAME-worker\` | Async pipeline orchestration |"
    has_ui && echo "| \`$APP_NAME-ui\` | $UI_NAME frontend, built through Maven |"
    echo "| \`application\` | Spring Boot entry point and wiring |"
    echo ""
    echo "## Getting started"
    echo ""
    echo '```bash'
    echo "# Build and test"
    echo "./mvnw clean install"
    echo ""
    echo "# Run locally"
    has_feature db && echo "docker compose up postgres -d"
    echo "./mvnw spring-boot:run -pl application"
    echo '```'
    if has_ui; then
        echo ""
        echo "## Frontend"
        echo ""
        echo "Create the $UI_NAME app once. The Maven build picks it up when \`package.json\` exists:"
        echo ""
        echo '```bash'
        echo "$UI_SCAFFOLD"
        echo '```'
    fi
    echo ""
    echo "See [CONTRIBUTING.md](CONTRIBUTING.md) for the release process."
} > README.md

# ---------------------------------------------------------------------------
# Step 2: Replace placeholders in all text files
# ---------------------------------------------------------------------------
echo ""
echo "[2/5] Replacing placeholders in file contents..."
find . -type f \
    ! -path './.git/*' \
    ! -path './init-project.sh' \
    ! -name '*.jar' \
    ! -name '*.class' \
    -exec grep -l '{{' {} \; | while read -r file; do
    if [ "$(uname)" = "Darwin" ]; then
        SED_INPLACE=(-i '')
    else
        SED_INPLACE=(-i)
    fi
    sed "${SED_INPLACE[@]}" \
        -e "s|{{APP_NAME_PASCAL}}|$APP_NAME_PASCAL|g" \
        -e "s|{{APP_NAME}}|$APP_NAME|g" \
        -e "s|{{GROUP_ID}}|$GROUP_ID|g" \
        -e "s|{{BASE_PACKAGE_PATH}}|$BASE_PACKAGE_PATH|g" \
        -e "s|{{BASE_PACKAGE}}|$BASE_PACKAGE|g" \
        -e "s|{{ORG_NAME}}|$ORG_NAME|g" \
        -e "s|{{UI_TEST_ARGS}}|$UI_TEST_ARGS|g" \
        -e "s|{{UI_NAME}}|$UI_NAME|g" \
        -e "s|{{UI_DIR}}|$UI_DIR|g" \
        "$file"
    echo "  ✓ $file"
done

# ---------------------------------------------------------------------------
# Step 3: Rename directories/files containing placeholders
# ---------------------------------------------------------------------------
echo ""
echo "[3/5] Renaming module directories and files..."
for dir in $(find . -maxdepth 1 -type d -name '*{{APP_NAME}}*' | sort); do
    newdir=$(echo "$dir" | sed "s/{{APP_NAME}}/$APP_NAME/g")
    mv "$dir" "$newdir"
    echo "  ✓ $dir -> $newdir"
done
# Nested directories/files with {{APP_NAME}}
find . -depth -name '*{{APP_NAME}}*' ! -path './.git/*' | while read -r path; do
    newpath=$(echo "$path" | sed "s/{{APP_NAME}}/$APP_NAME/g")
    mv "$path" "$newpath"
    echo "  ✓ $path -> $newpath"
done
# Files named after the PascalCase app name (e.g. MyAppApplication.java)
find . -depth -name '*{{APP_NAME_PASCAL}}*' ! -path './.git/*' | while read -r path; do
    base=$(basename "$path")
    newbase="${base//\{\{APP_NAME_PASCAL\}\}/$APP_NAME_PASCAL}"
    mv "$path" "$(dirname "$path")/$newbase"
    echo "  ✓ $path -> $(dirname "$path")/$newbase"
done

# ---------------------------------------------------------------------------
# Step 4: Create proper Java package directories and move source files
# ---------------------------------------------------------------------------
echo ""
echo "[4/5] Setting up Java package structure..."
for src_dir in $(find . -path '*/src/main/java' -type d ! -path './.git/*') \
               $(find . -path '*/src/test/java' -type d ! -path './.git/*'); do
    placeholder_dir="$src_dir/{{BASE_PACKAGE_PATH}}"
    if [ -d "$placeholder_dir" ]; then
        target_dir="$src_dir/$BASE_PACKAGE_PATH"
        mkdir -p "$target_dir"
        if [ "$(ls -A "$placeholder_dir" 2>/dev/null)" ]; then
            cp -r "$placeholder_dir/"* "$target_dir/" 2>/dev/null || true
        fi
        rm -rf "$src_dir/{{BASE_PACKAGE_PATH}}"
        echo "  ✓ $target_dir"
    fi
    mkdir -p "$src_dir/$BASE_PACKAGE_PATH"
done

# ---------------------------------------------------------------------------
# Step 5: Clean up
# ---------------------------------------------------------------------------
echo ""
echo "[5/5] Cleaning up..."
rm -f init-project.sh
echo "  ✓ Removed init-project.sh"

echo ""
echo "==========================================================="
echo " Done! Your project '$APP_NAME' is ready."
echo "==========================================================="
echo ""
echo "Next steps:"
echo "  1. Review the generated files"
echo "  2. Run: mvn wrapper:wrapper   (the template ships a placeholder ./mvnw)"
echo "  3. Run: ./mvnw clean install"
step=4
if has_ui; then
    echo "  $step. Create the $UI_NAME app: $UI_SCAFFOLD"
    step=$((step + 1))
fi
echo "  $step. Start coding in the domain module!"
echo ""
