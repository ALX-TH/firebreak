from __future__ import annotations

import dataclasses

from firebreak.cache import Download
from firebreak.devices.authors import GAMER92000
from firebreak.plugin import (
    Device,
    DeviceConfig,
    FastbootFlash,
    Feature,
    FireOs6,
    Reboot,
    Target,
    Unlock,
    Write,
)
from firebreak.states import State
from firebreak.targets import FIREOS6, STOCK
from firebreak.updates import cdn_ota

BCB = "cannoli-bcb-1"
BUILD = "8349"
# The recovery tree's releases hold everything this route downloads but the OTA.
# One release of the recovery tree holds everything this route downloads but the OTA.
RELEASE = "recovery-2026-11-30/"

SOLDERED_USB = (
    "This Echo has no button to hold: its bootloader's USB loader is reached over"
    " three test pads under the rubber foot. Solder D+, D- and ground to a USB cable"
    " or a breakout first, as this Echo's guide shows, and connect that to this"
    " computer. A step that needs the loader asks for the Echo's power to be cut and"
    " connected again while firebreak listens for it."
)
CANNOLI = Device(
    features=frozenset({Feature.AB_SLOTS, Feature.UBI}),
    models=frozenset({"AEOCA"}),
    name="cannoli",
    product="cannoli",
    short_gesture=SOLDERED_USB,
    title="Echo Dot (5th Generation)",
    twrp_models=frozenset({"Cannoli-TWRP", "omni_cannoli"}),
    unlock_keeps_misc=True,
)
TREE = "https://github.com/Gamer92000/twrp_device_amazon_cannoli/releases/download/"
ADBD = Download(
    directory="adbd-8c38b2eb",  # the archive's name: a new one unpacks anew
    name="adbd-8c38b2eb.zip",
    root="",
    sha256="d1cf42b109efde11722871b54c1aa459451e3f7af4ff95e8070a7aa0b90f2b13",
    size=423866,
    url=TREE + RELEASE + "adbd-8c38b2eb.zip",
)
# What Firebreak fetches for this Echo in place of a bundle. None of it is Amazon's.
# Each unpacks into a directory named for its archive, as every download here does: an
# archive replaced under a new name never meets the unpacked files of the old one.
RECOVERY = Download(
    directory="twrp-cannoli-3.7.0_9-0-2026-11-30",
    name="twrp-cannoli-3.7.0_9-0-2026-11-30.zip",
    root="",
    sha256="4131662335003d0e8baa578bb56167e59e4666ddf57095215d02f781529ad55f",
    size=11723898,
    url=TREE + RELEASE + "twrp-cannoli-3.7.0_9-0-2026-11-30.zip",
)
TOOLS = Download(
    directory="cannoli-tools-0ff82b74",
    name="cannoli-tools-0ff82b74.zip",
    root="",
    sha256="7a637662eea964da053e195a9487b95e9fe88405389df665222ee40700fec662",
    size=163912,
    url=TREE + RELEASE + "cannoli-tools-0ff82b74.zip",
)
UBIVOL = Download(
    name="ubivol.img",
    sha256="8b9aa06adf53a6d6eee3e76a91dbfcc14c4a5990186df1283d2f158341041eff",
    size=406036,
    url=TREE + RELEASE + "ubivol.img",
)


@dataclasses.dataclass(frozen=True)
class Backup:
    label: str = "back up slot A, slot B and misc to this computer"


@dataclasses.dataclass(frozen=True)
class LoadRam:
    """Start one of this unlock's images in the bootloader's USB loader, in RAM."""

    image: str
    product: str
    label: str = "start an image in the bootloader's USB loader"


@dataclasses.dataclass(frozen=True)
class Repack:
    label: str = "build the rooted system image on the Echo"


@dataclasses.dataclass(frozen=True)
class Upgrade:
    label: str = "bring the TEE, SCP and MCUPM up to 8349"


BL2_CANNOLI_V1_0_0 = Unlock(
    author=GAMER92000,
    device=CANNOLI,
    family="bl2",
    files={"adbd": ADBD, "tools": TOOLS, "ubivol": UBIVOL},
    plan=(
        LoadRam(image="access", product="cannoli"),
        LoadRam(image="select-a", label="keep slot A selected", product=BCB),
        FastbootFlash(image="boot_b", label="write TWRP to slot B", target="boot_b"),
        FastbootFlash(
            image="uboot_b", label="write slot B's bootloader", target="uboot_b"
        ),
        LoadRam(image="select-b", label="select slot B", product=BCB),
        Reboot(label="restart into slot B's TWRP"),
        Upgrade(),
        Backup(),
        Repack(),
        Write(image="system_a", label="write the rooted system", target="system_a"),
        Write(image="boot_a", label="write slot A's stock boot image", target="boot_a"),
        Write(
            image="uboot_a", label="write slot A's rooted bootloader", target="uboot_a"
        ),
        LoadRam(image="select-a", label="select slot A", product=BCB),
        Reboot(label="restart into rooted Fire OS"),
    ),
    requires=frozenset({Feature.AB_SLOTS, Feature.UBI}),
    source=RECOVERY,
    version="1.0.0",
)
CONFIG = DeviceConfig(
    adb_off_builds=frozenset({BUILD}),
    builds={
        BUILD: cdn_ota(
            path="2026/10/27/921388e7-b419-4ab1-a6ab-0aabcfe68e2e/"
            "update-kindle-cannoli-NS6575_user_8349_0013323246980.bin",
            sha256="a55e7223383ec0c3987b0bcdda4105049a5433b11b1ef3d0053566b10f5996d9",
            verified=True,
        )
    },
    default_build=BUILD,
    default_target=FIREOS6,
    device=CANNOLI,
    loader_unlock=BL2_CANNOLI_V1_0_0,
    targets=(
        Target(
            device=CANNOLI,
            goal=State.STOCK_BOOTED,
            installs=FireOs6(build=None),
            name=STOCK,
            summary="Amazon's Fire OS 8349 put back on both slots, TWRP gone, keeping"
            " userdata; needs the soldered USB connection",
            unlock=None,
        ),
        Target(
            device=CANNOLI,
            goal=State.UNLOCKED_BOOTED,
            installs=FireOs6(build=BUILD),
            name=FIREOS6,
            summary="root adb on Fire OS 6 8349, keeping the Echo's setup, with TWRP in"
            " slot B; firebreak makes the rooted system image itself, and a"
            " 2022 unit is brought to 8349 first, which burns the anti-rollback"
            " eFuse",
            unlock=BL2_CANNOLI_V1_0_0,
        ),
    ),
)
