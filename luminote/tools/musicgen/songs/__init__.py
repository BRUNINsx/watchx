"""Song registry: id -> module with META and compose()."""
import importlib

SONG_IDS = ["yozakura-signal", "hyperlane-2099", "hoshizora-orbit"]
MENU_ID = "menu"


def load(song_id):
    mod = {"yozakura-signal": "yozakura_signal", "hyperlane-2099": "hyperlane_2099",
           "hoshizora-orbit": "hoshizora_orbit", "menu": "menu_theme"}[song_id]
    return importlib.import_module(f"songs.{mod}")
