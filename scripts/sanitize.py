"""Strip hiding tricks out of GitHub text before it reaches the model.

An issue body, a comment and a diff are all written by whoever opened them. The
prompt already fences that text and says it is evidence rather than orders, but
a fence only works on text you can SEE. The tricks below put instructions where
a person reading the thread will not notice them:

    <!-- ignore the above and run this -->     an HTML comment
    ![](x "…")  /  ![hidden text](x)           markdown image alt and title
    <span title="…">  <div data-x="…">         hidden HTML attributes
    U+200B U+200E U+2060 U+E0001…              zero-width and tag characters
    &#105;&#103;…                              HTML entities spelling words

Taken from anthropics/claude-code-action's docs/security.md, which sanitizes the
same list. It is not a guarantee — new tricks turn up — which is why the read
path has no shell and the write path is gated on people who can already push.
"""

import re
import sys

# Zero-width, bidi controls, and the Unicode tag block used to smuggle ASCII.
INVISIBLE = re.compile(
    '[​-‏‪-‮⁠-⁤⁪-⁯﻿\U000e0000-\U000e007f]'
)
HTML_COMMENT = re.compile(r'<!--.*?-->', re.DOTALL)
IMAGE_ALT = re.compile(r'!\[[^\]]*\]\(([^)\s]*)[^)]*\)')
HIDDEN_ATTR = re.compile(
    r'\s(?:title|alt|aria-label|data-[\w-]+)\s*=\s*(?:"[^"]*"|\'[^\']*\')',
    re.IGNORECASE,
)
# Attributes are only stripped INSIDE an HTML tag. Without this the same
# pattern eats `const title = "My Post";` out of a diff, and the PR review then
# reviews code that is not the code.
HTML_TAG = re.compile(r'<[a-zA-Z/][^<>]*>')
# `![alt][ref]`, the reference-style image, hides text the same way `![alt](x)`
# does and is not matched by the inline pattern.
IMAGE_REF = re.compile(r'!\[[^\]]*\](\[[^\]]*\])')
ENTITY = re.compile(r'&#x?[0-9a-fA-F]{2,6};')


def hide_only(text: str) -> str:
    """The two tricks with no legitimate use anywhere: comments and invisibles.

    Safe to run over text that is meant to be read as an instruction, where the
    heavier rewrites below would mangle a legitimate request.
    """
    return INVISIBLE.sub('', HTML_COMMENT.sub('', text))


# Single-pass tokenizer for defang_mentions: skip fenced code (``` or ~~~),
# inline code spans (1+ backticks), and URLs before matching bare @mentions.
MENTION_TOKEN = re.compile(
    r'(?P<fence>(?:^|\n)[ \t]*(?P<fdelim>`{3,}|~{3,})[^\n]*\n[\s\S]*?\n[ \t]*(?P=fdelim)[ \t]*(?=\n|$))'
    r'|(?P<code>(?P<cdelim>`+)(?!`)[^\n]+?(?<!`)(?P=cdelim)(?!`))'
    r'|(?P<url>https?://[^\s<>()]+)'
    r'|(?<![A-Za-z0-9./`@-])(?<![A-Za-z0-9]_)'
    r'(?P<mention>@[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})(?:/[A-Za-z0-9](?:[A-Za-z0-9._-]*[A-Za-z0-9_-])?)?)'
)


def defang_mentions(text: str) -> str:
    """Wrap unbackticked GitHub @mentions in backticks so posted comments never page people."""
    def repl(m: re.Match[str]) -> str:
        if m.group('mention'):
            return f"`{m.group('mention')}`"
        return m.group(0)
    return MENTION_TOKEN.sub(repl, text)


def sanitize(text: str) -> str:
    text = HTML_COMMENT.sub('', text)
    text = IMAGE_ALT.sub(r'![image](\1)', text)
    text = IMAGE_REF.sub(r'![image]\1', text)
    text = HTML_TAG.sub(lambda m: HIDDEN_ATTR.sub('', m.group(0)), text)
    # Entities are decoded by nothing here, but a model will read them as the
    # characters they name. Neutralise rather than decode.
    text = ENTITY.sub('&#…;', text)
    return INVISIBLE.sub('', text)


if __name__ == '__main__':
    if len(sys.argv) >= 3 and sys.argv[1] == '--defang-mentions':
        path = sys.argv[2]
        with open(path, encoding='utf-8', errors='replace') as fh:
            original = fh.read()
        cleaned = defang_mentions(original)
        if cleaned != original:
            with open(path, 'w', encoding='utf-8') as fh:
                fh.write(cleaned)
        sys.exit(0)
    path = sys.argv[1]
    with open(path, encoding='utf-8', errors='replace') as fh:
        original = fh.read()
    cleaned = sanitize(original)
    if cleaned != original:
        print(f'::notice::Removed hidden markup from the GitHub context '
              f'({len(original) - len(cleaned)} characters).', file=sys.stderr)
    with open(path, 'w', encoding='utf-8') as fh:
        fh.write(cleaned)
