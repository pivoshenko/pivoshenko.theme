# the private monorepo only: the public mirror has no site/
mod? site

morok_lib_url := "https://gist.githubusercontent.com/pivoshenko/a4b48bfdc60be6a6a35ea5f3da732be1/raw/de01ccf4193989fb3731e3eeac80111d3044f488/lib.less"
popil_lib_url := "https://gist.githubusercontent.com/pivoshenko/ee8090a682bb964031d51705d9ffd697/raw/d6643cabce8f204b7a7addf0a9596d3b4381823f/popil.less"
vatra_lib_url := "https://gist.githubusercontent.com/pivoshenko/4966a9fda130dbd531f9884c11ae156b/raw/28b6e1c661399de32e242c02af85d7116d375d1b/vatra.less"

default:
    @just --list

audit: audit-package audit-leaks

build: build-package

check: lint audit test build

format: format-package

install: install-package

lint: lint-package

refresh: install update format check

test: test-package

update: update-package

audit-package:
    uv audit --preview-features audit-command

audit-leaks:
    betterleaks git . --no-banner --redact

build-package:
    uv run scripts/render.py --palette themes/palettes/morok.json
    uv run scripts/bundle.py --styles-dir themes/userstyles/styles --output themes/dist/stylus/morok.json
    uv run scripts/render.py --palette themes/palettes/popil.json
    uv run scripts/bundle.py --styles-dir themes/userstyles/styles --output themes/dist/stylus/popil.json --rewrite-import "{{ morok_lib_url }}" "{{ popil_lib_url }}"
    uv run scripts/render.py --palette themes/palettes/vatra.json
    uv run scripts/bundle.py --styles-dir themes/userstyles/styles --output themes/dist/stylus/vatra.json --rewrite-import "{{ morok_lib_url }}" "{{ vatra_lib_url }}"

format-package:
    uv run ruff check --fix .
    uv run ruff format .

install-package:
    uv sync --all-groups --all-extras

lint-package:
    uv run ruff check .
    uv run ty check .

test-package:
    uv run pytest .

update-package:
    uv lock --upgrade
    uvx uv-upsync@latest
