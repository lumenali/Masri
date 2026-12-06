from backend.engine import Engine
def wrapper():
    e=Engine.__new__(Engine)
    import threading
    e.lock=threading.Lock()
    e.translate_raw=lambda text,direction: {'hi':'اهلا','bye':'باي'}.get(text,text)
    return e
def test_emoji_graphemes_and_newlines_preserved():
    assert wrapper().translate(' hi 👨‍👩‍👧‍👦\nbye ❤️👍🏽 ','en-arz')==' اهلا 👨‍👩‍👧‍👦\nباي ❤️👍🏽 '
def test_punctuation_and_whitespace_only_need_no_model():
    assert wrapper().translate('  😂\n?!  ','en-arz')=='  😂\n?!  '
def test_no_emoji_is_not_duplicated():
    assert wrapper().translate('hi','en-arz')=='اهلا'
