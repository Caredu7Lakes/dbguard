import sys

from dbguard.runner import Runner


def test_output_is_decoded_as_utf8_on_any_platform():
    code = "import sys; sys.stdout.buffer.write('a\\u00e7\\u00e3o \\u2713'.encode('utf-8'))"
    out = Runner(verbose=False).run([sys.executable, "-c", code], capture=True).stdout
    assert out == "a\u00e7\u00e3o \u2713"


def test_secret_masking():
    runner = Runner(verbose=False)
    runner.add_secret("s3nh4-forte")
    assert runner.mask("url=postgres://u:s3nh4-forte@h") == "url=postgres://u:***@h"
