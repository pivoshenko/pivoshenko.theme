"""Module that contains tests for the userstyles bundler."""

from __future__ import annotations

import hashlib
import pathlib

import bundle
import pytest


def test_parse_select_options_marks_default() -> None:
    options = bundle._parse_select_options('["dark:Dark*", "light"]')
    assert options == [
        {"name": "dark", "value": "dark", "label": "Dark", "default": "1"},
        {"name": "light", "value": "light", "label": "light", "default": "0"},
    ]


def test_parse_select_options_invalid_json() -> None:
    assert bundle._parse_select_options("[not json") == []


def test_parse_var_value() -> None:
    select = bundle._parse_var_value("select", '["a:A", "b:B*"]')
    assert select["default"] == "b"
    assert select["value"] == "b"
    assert bundle._parse_var_value("text", '"16px"') == {"default": "16px", "value": "16px"}


def test_parse_var_line_recovers_duplicated_marker() -> None:
    line = '@var select darkFlavor @var select flavor "Flavor" ["dark:Dark*"]'
    assert bundle._parse_var_line(line) == ("select", "darkFlavor", "Flavor", '["dark:Dark*"]')
    assert bundle._parse_var_line("@var nonsense") is None


USERSTYLE = """/* ==UserStyle==
@name           GitHub Morok
@homepageURL    https://example.invalid/github
@var select     accent "Accent" ["mauve:Mauve*", "red:Red"]
@var text       radius "Radius" "4px"
==/UserStyle== */
body { color: red; }
"""


def test_parse_usercss_metadata() -> None:
    metadata = bundle.parse_usercss_metadata(USERSTYLE, pathlib.Path("style.user.less"))
    assert metadata["name"] == "GitHub Morok"
    assert metadata["url"] == "https://example.invalid/github"
    assert metadata["vars"]["accent"]["default"] == "mauve"
    assert metadata["vars"]["radius"]["value"] == "4px"


def test_parse_usercss_metadata_requires_header() -> None:
    with pytest.raises(ValueError, match="Missing ==UserStyle=="):
        bundle.parse_usercss_metadata("body {}", pathlib.Path("style.user.less"))


def test_calc_style_digest_branches() -> None:
    usercss = {"usercssData": {"name": "x"}, "sourceCode": "body {}"}
    sections = {"sections": [{"code": "body {}"}]}
    assert bundle.calc_style_digest(usercss) == hashlib.sha1(b"body {}").hexdigest()  # noqa: S324
    assert bundle.calc_style_digest(sections) != bundle.calc_style_digest(usercss)


def test_get_userstyles_files(tmp_path: pathlib.Path) -> None:
    for name in ("b", "a", "empty"):
        (tmp_path / name).mkdir()
    for name in ("a", "b"):
        (tmp_path / name / "style.user.less").write_text("")
    (tmp_path / "loose.user.less").write_text("")

    files = bundle.get_userstyles_files(tmp_path, "style.user.less")
    assert files == [tmp_path / "a" / "style.user.less", tmp_path / "b" / "style.user.less"]
