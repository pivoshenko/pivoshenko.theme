"""Module that contains tests for the palette renderer."""

from __future__ import annotations

import types
import pathlib

import jinja2
import pytest
import render


def test_hex_rgb_round_trip() -> None:
    assert render._hex_to_rgb("#df7c7b") == (223, 124, 123)
    assert render._rgb_to_hex((223, 124, 123)) == "#df7c7b"


@pytest.mark.parametrize(
    "value",
    ["#000000", {"hex": "#000000"}, types.SimpleNamespace(hex="#000000")],
)
def test_mix_accepts_str_dict_and_namespace(value: object) -> None:
    assert render._mix(value, "#ffffff", amount=0.0) == {"hex": "#000000"}
    assert render._mix(value, "#ffffff", amount=1.0) == {"hex": "#ffffff"}
    # 0.25 of 255 is 63.75, so no banker's rounding tie
    assert render._mix(value, "#ffffff", amount=0.25) == {"hex": "#404040"}


def test_rgb_filter() -> None:
    assert render._rgb(types.SimpleNamespace(hex="#0a141e")) == "10, 20, 30"


def test_normalize_template_rewrites_whiskers_dialect() -> None:
    text = "1=#{{ red.hex }} {{ if(flavor.dark, 'a', 'b') }}"
    assert render._normalize_template(text) == "1={{ red.hex }} {{ iif(flavor.dark, 'a', 'b') }}"


@pytest.mark.parametrize(
    ("relative", "expected"),
    [
        ("ghostty/theme.conf.jinja", "ghostty/morok.conf"),
        ("zed/zed.json.jinja", "zed/morok.json"),
        ("ghostty.conf.jinja", "ghostty/morok.conf"),
        ("telegram/macos.jinja", "telegram/morok-macos"),
    ],
)
def test_render_target_from_template(relative: str, expected: str) -> None:
    templates_dir = pathlib.Path("templates")
    output_dir = pathlib.Path("dist")
    target = render._render_target_from_template(
        templates_dir / relative,
        templates_dir,
        output_dir,
        "morok",
    )
    assert target == output_dir / expected


def test_render_target_rejects_non_jinja() -> None:
    templates_dir = pathlib.Path("templates")
    with pytest.raises(ValueError, match=r"must end with \.jinja"):
        render._render_target_from_template(
            templates_dir / "ghostty/theme.conf",
            templates_dir,
            pathlib.Path("dist"),
            "morok",
        )


PALETTE = {
    "name": "morok",
    "flavor": "dark",
    "colors": {"red": "#df7c7b", "base": "#000000"},
    "roles": {"bg": {"canvas": "base"}, "accent": {"error": "red"}},
}


def test_render_resolves_colors_roles_and_filters() -> None:
    template = render._build_env().from_string(
        render._normalize_template(
            "{{ name }} 1=#{{ red.hex }} {{ role.bg.canvas.hex }} "
            "{{ role.accent.error | rgb }} {{ if(flavor.dark, 'dark', 'light') }} "
            "{{ base | mix(color=red, amount=1.0) | get(key='hex') }}",
        ),
    )
    assert template.render(render._build_context(PALETTE)) == (
        "morok 1=#df7c7b #000000 223, 124, 123 dark #df7c7b"
    )


def test_render_fails_on_missing_slot() -> None:
    template = render._build_env().from_string("{{ green.hex }}")
    with pytest.raises(jinja2.UndefinedError):
        template.render(render._build_context(PALETTE))
