"""Song registry: id -> module with META and compose()."""
import importlib

SONG_IDS = ["yozakura-signal", "hyperlane-2099", "hoshizora-orbit",
            # wave 3
            "mirage-boss-rush", "akatsuki-drive", "prism-diva", "aurora-bloom", "mare-dourada", "horizon-crown"]
MENU_ID = "menu"

_MODULES = {
    "yozakura-signal": "yozakura_signal", "hyperlane-2099": "hyperlane_2099", "hoshizora-orbit": "hoshizora_orbit",
    "menu": "menu_theme",
    "mirage-boss-rush": "mirage_boss_rush", "akatsuki-drive": "akatsuki_drive", "prism-diva": "prism_diva",
    "aurora-bloom": "aurora_bloom", "mare-dourada": "mare_dourada", "horizon-crown": "horizon_crown",
}


def load(song_id):
    return importlib.import_module(f"songs.{_MODULES[song_id]}")
