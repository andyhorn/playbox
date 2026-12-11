#!/usr/bin/env python3
"""Generate Warm Picture-Book SVG-to-PNG32 sprites for Playbox v2 Activities.

Uses ImageMagick 7 (`magick`) to rasterize hand-crafted Warm Picture-Book SVG
illustrations into crisp transparent PNG32 sprites (512x512 max) matching
Playbox's StorybookPalette and warm walnut outlines (#3B2F2F).

By default, preserves any existing higher-fidelity artwork (such as
`anchor_b_bus.png`) unless `--overwrite` is passed.
"""

from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

INK = "#3B2F2F"
CREAM = "#FFF8EC"
PARCHMENT = "#F6E9D4"
BIRCH = "#E2BE8A"
BIRCH_DARK = "#C69B61"
TERRACOTTA = "#D95D39"
TERRACOTTA_LIGHT = "#EC8563"
MARIGOLD = "#F2B63D"
MARIGOLD_LIGHT = "#FBE08B"
SAGE = "#7CA67B"
SAGE_DARK = "#598258"
SKY = "#82B7DC"
SKY_LIGHT = "#BCE0F5"
ROSE = "#EE9A9E"
ROSE_DARK = "#D9757B"
CORAL = "#E67A5B"
CINNAMON = "#B96B37"
TAUPE = "#BFA78F"
SLATE = "#617284"


def find_magick() -> str:
    for candidate in ("/opt/homebrew/bin/magick", shutil.which("magick")):
        if candidate and Path(candidate).exists():
            return str(candidate)
    sys.exit("Error: ImageMagick 7 (`magick`) is required.")


def wrap_svg(body: str, size: int = 512) -> str:
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" '
        f'width="{size}" height="{size}" viewBox="0 0 {size} {size}">\n'
        f"{body}\n"
        f"</svg>\n"
    )


def svg_apple() -> str:
    return wrap_svg(f"""
  <!-- Stem -->
  <path d="M 252 130 C 254 96 266 78 282 70" fill="none" stroke="#6E472B" stroke-width="18" stroke-linecap="round"/>
  <path d="M 252 130 C 254 96 266 78 282 70" fill="none" stroke="{INK}" stroke-width="6" stroke-linecap="round"/>
  <!-- Leaf -->
  <path d="M 262 114 C 296 72 354 78 362 112 C 334 142 288 140 262 114 Z" fill="{SAGE}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>
  <path d="M 272 114 C 302 104 328 104 348 110" fill="none" stroke="{SAGE_DARK}" stroke-width="5" stroke-linecap="round"/>
  <!-- Apple body -->
  <path d="M 256 150 C 206 116 116 140 108 232 C 100 326 164 434 226 432 C 244 432 250 420 256 420 C 262 420 268 432 286 432 C 348 434 412 326 404 232 C 396 140 306 116 256 150 Z" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="11" stroke-linejoin="round"/>
  <!-- Warm highlight -->
  <ellipse cx="184" cy="236" rx="24" ry="48" fill="{TERRACOTTA_LIGHT}" opacity="0.7"/>
  <ellipse cx="178" cy="218" rx="10" ry="24" fill="{CREAM}" opacity="0.65"/>
""")


def svg_duck() -> str:
    return wrap_svg(f"""
  <!-- Feet -->
  <path d="M 224 396 L 210 434 L 184 438 M 210 434 L 222 444" fill="none" stroke="#DF7B32" stroke-width="14" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M 294 396 L 288 434 L 264 438 M 288 434 L 304 442" fill="none" stroke="#DF7B32" stroke-width="14" stroke-linecap="round" stroke-linejoin="round"/>
  <!-- Body -->
  <path d="M 122 288 C 120 228 186 216 252 224 C 318 232 372 204 398 228 C 412 246 394 294 374 334 C 346 388 286 408 222 404 C 154 400 124 352 122 288 Z" fill="{MARIGOLD}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <!-- Head -->
  <circle cx="192" cy="180" r="76" fill="{MARIGOLD}" stroke="{INK}" stroke-width="10"/>
  <!-- Tuft -->
  <path d="M 184 106 C 176 80 198 76 206 98 C 216 82 232 92 220 110" fill="{MARIGOLD}" stroke="{INK}" stroke-width="8" stroke-linecap="round" stroke-linejoin="round"/>
  <!-- Bill -->
  <path d="M 126 184 C 86 182 78 208 104 222 C 124 230 148 222 152 204 Z" fill="#E68134" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>
  <!-- Wing -->
  <path d="M 220 278 C 264 256 334 274 338 318 C 312 346 244 350 214 322 C 204 308 206 286 220 278 Z" fill="{MARIGOLD_LIGHT}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>
  <!-- Eye & cheek -->
  <circle cx="170" cy="164" r="12" fill="{INK}"/>
  <circle cx="166" cy="160" r="4" fill="{CREAM}"/>
  <ellipse cx="196" cy="196" rx="16" ry="10" fill="{ROSE}" opacity="0.7"/>
""")


def svg_egg() -> str:
    return wrap_svg(f"""
  <!-- Egg silhouette -->
  <path d="M 256 80 C 334 80 388 198 388 296 C 388 382 332 436 256 436 C 180 436 124 382 124 296 C 124 198 178 80 256 80 Z" fill="{PARCHMENT}" stroke="{INK}" stroke-width="11" stroke-linejoin="round"/>
  <!-- Soft shading -->
  <path d="M 332 154 C 366 204 378 266 372 316 C 364 382 318 424 256 426 C 308 408 344 352 346 286 C 348 232 342 184 332 154 Z" fill="{BIRCH}" opacity="0.35"/>
  <!-- Highlight -->
  <ellipse cx="204" cy="212" rx="20" ry="44" fill="{CREAM}" opacity="0.85"/>
  <!-- Warm storybook speckles -->
  <circle cx="294" cy="194" r="10" fill="{TAUPE}"/>
  <circle cx="322" cy="264" r="14" fill="{TAUPE}" opacity="0.85"/>
  <circle cx="238" cy="316" r="12" fill="{TAUPE}" opacity="0.8"/>
  <circle cx="286" cy="354" r="9" fill="{TAUPE}"/>
  <circle cx="194" cy="336" r="8" fill="{TAUPE}" opacity="0.75"/>
  <circle cx="264" cy="244" r="7" fill="{TAUPE}" opacity="0.7"/>
""")


def svg_goat() -> str:
    return wrap_svg(f"""
  <!-- Legs -->
  <rect x="176" y="326" width="24" height="94" rx="10" fill="{TAUPE}" stroke="{INK}" stroke-width="9"/>
  <rect x="218" y="332" width="24" height="88" rx="10" fill="{PARCHMENT}" stroke="{INK}" stroke-width="9"/>
  <rect x="304" y="326" width="24" height="94" rx="10" fill="{TAUPE}" stroke="{INK}" stroke-width="9"/>
  <rect x="342" y="332" width="24" height="88" rx="10" fill="{PARCHMENT}" stroke="{INK}" stroke-width="9"/>
  <!-- Tail -->
  <path d="M 378 242 C 408 218 424 228 412 254" fill="{PARCHMENT}" stroke="{INK}" stroke-width="9" stroke-linecap="round"/>
  <!-- Body -->
  <rect x="164" y="216" width="224" height="134" rx="60" fill="{PARCHMENT}" stroke="{INK}" stroke-width="10"/>
  <!-- Horns -->
  <path d="M 152 146 C 146 96 176 74 202 90" fill="none" stroke="{BIRCH_DARK}" stroke-width="16" stroke-linecap="round"/>
  <path d="M 152 146 C 146 96 176 74 202 90" fill="none" stroke="{INK}" stroke-width="6" stroke-linecap="round"/>
  <path d="M 178 144 C 180 100 206 80 228 96" fill="none" stroke="{BIRCH_DARK}" stroke-width="14" stroke-linecap="round"/>
  <path d="M 178 144 C 180 100 206 80 228 96" fill="none" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>
  <!-- Head -->
  <ellipse cx="150" cy="198" rx="64" ry="54" fill="{PARCHMENT}" stroke="{INK}" stroke-width="10"/>
  <!-- Floppy ear -->
  <ellipse cx="206" cy="186" rx="18" ry="32" fill="{TAUPE}" stroke="{INK}" stroke-width="8"/>
  <!-- Beard -->
  <path d="M 114 240 C 108 268 126 286 144 274 C 154 266 150 248 140 242 Z" fill="{CREAM}" stroke="{INK}" stroke-width="8" stroke-linejoin="round"/>
  <!-- Eye & smile -->
  <circle cx="138" cy="184" r="9" fill="{INK}"/>
  <circle cx="135" cy="181" r="3" fill="{CREAM}"/>
  <path d="M 104 218 C 114 228 130 228 138 220" fill="none" stroke="{INK}" stroke-width="7" stroke-linecap="round"/>
""")


def svg_hat() -> str:
    return wrap_svg(f"""
  <!-- Wide brim -->
  <ellipse cx="256" cy="312" rx="196" ry="72" fill="{BIRCH}" stroke="{INK}" stroke-width="10"/>
  <ellipse cx="256" cy="316" rx="164" ry="48" fill="{MARIGOLD_LIGHT}" opacity="0.55"/>
  <!-- Crown -->
  <path d="M 138 296 C 140 184 184 136 256 136 C 328 136 372 184 374 296 C 330 322 182 322 138 296 Z" fill="{BIRCH}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <!-- Ribbon band -->
  <path d="M 140 262 C 194 286 318 286 372 262 L 374 296 C 318 320 194 320 138 296 Z" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>
  <!-- Ribbon bow -->
  <path d="M 332 288 C 362 256 396 266 382 296 C 370 310 346 306 332 288 Z" fill="{TERRACOTTA_LIGHT}" stroke="{INK}" stroke-width="8"/>
  <path d="M 332 294 L 376 340 M 322 298 L 348 348" stroke="{TERRACOTTA}" stroke-width="14" stroke-linecap="round"/>
  <circle cx="330" cy="292" r="14" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="8"/>
""")


def svg_igloo() -> str:
    return wrap_svg(f"""
  <!-- Main snow dome -->
  <path d="M 86 374 C 86 218 162 140 256 140 C 350 140 426 218 426 374 Z" fill="{SKY_LIGHT}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <!-- Highlight -->
  <path d="M 122 356 C 122 232 180 166 256 166 C 312 166 356 204 376 264 C 332 238 228 240 122 356 Z" fill="{CREAM}" opacity="0.6"/>
  <!-- Ice block seams -->
  <path d="M 118 258 C 196 244 316 244 394 258" fill="none" stroke="{SKY}" stroke-width="7"/>
  <path d="M 96 314 C 196 302 316 302 416 314" fill="none" stroke="{SKY}" stroke-width="7"/>
  <path d="M 256 144 L 256 248 M 184 168 L 176 250 M 328 168 L 336 250 M 148 256 L 140 310 M 364 256 L 372 310" fill="none" stroke="{SKY}" stroke-width="6"/>
  <!-- Tunnel entrance -->
  <path d="M 184 374 L 184 294 C 184 248 328 248 328 294 L 328 374 Z" fill="{CREAM}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <path d="M 210 374 L 210 306 C 210 274 302 274 302 306 L 302 374 Z" fill="{SLATE}" stroke="{INK}" stroke-width="8"/>
""")


def svg_jet() -> str:
    return wrap_svg(f"""
  <!-- Top wing -->
  <path d="M 214 232 L 154 128 L 222 128 L 300 226 Z" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>
  <!-- Tail fin -->
  <path d="M 114 244 L 78 156 L 138 156 L 178 238 Z" fill="{MARIGOLD}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>
  <!-- Fuselage -->
  <path d="M 92 260 C 92 226 164 212 278 214 C 362 216 426 238 430 264 C 426 292 362 308 266 308 C 160 308 92 292 92 260 Z" fill="{SKY}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <!-- Nose cone -->
  <path d="M 378 226 C 412 238 428 250 430 264 C 428 278 410 290 378 298 Z" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="8"/>
  <!-- Windows -->
  <circle cx="242" cy="256" r="18" fill="{CREAM}" stroke="{INK}" stroke-width="7"/>
  <circle cx="292" cy="256" r="18" fill="{CREAM}" stroke="{INK}" stroke-width="7"/>
  <circle cx="342" cy="256" r="18" fill="{CREAM}" stroke="{INK}" stroke-width="7"/>
  <!-- Bottom wing -->
  <path d="M 216 286 L 166 386 L 234 386 L 306 286 Z" fill="{TERRACOTTA_LIGHT}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>
""")


def svg_kite() -> str:
    return wrap_svg(f"""
  <!-- Tail string -->
  <path d="M 256 322 C 254 374 314 388 292 434 C 282 454 248 456 238 468" fill="none" stroke="{INK}" stroke-width="8" stroke-linecap="round"/>
  <!-- Tail bows -->
  <polygon points="274,368 250,356 250,382" fill="{MARIGOLD}" stroke="{INK}" stroke-width="6"/>
  <polygon points="274,368 298,356 298,382" fill="{MARIGOLD}" stroke="{INK}" stroke-width="6"/>
  <polygon points="292,418 268,406 268,432" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="6"/>
  <polygon points="292,418 316,406 316,432" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="6"/>
  <!-- Kite 4 quadrants -->
  <polygon points="256,70 132,196 256,196" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>
  <polygon points="256,70 380,196 256,196" fill="{MARIGOLD}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>
  <polygon points="132,196 256,324 256,196" fill="{SKY}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>
  <polygon points="380,196 256,324 256,196" fill="{SAGE}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>
  <!-- Center cross accent -->
  <circle cx="256" cy="196" r="14" fill="{CREAM}" stroke="{INK}" stroke-width="7"/>
""")


def svg_lion() -> str:
    # 12 scalloped mane petals around center (256, 256)
    import math
    petals = []
    for i in range(12):
        angle = i * (2 * math.pi / 12)
        cx = 256 + 128 * math.cos(angle)
        cy = 256 + 128 * math.sin(angle)
        petals.append(f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="54" fill="{CINNAMON}" stroke="{INK}" stroke-width="9"/>')
    mane = "\n  ".join(petals)
    return wrap_svg(f"""
  <!-- Scalloped mane -->
  {mane}
  <circle cx="256" cy="256" r="134" fill="{CINNAMON}"/>
  <!-- Ears -->
  <circle cx="170" cy="166" r="34" fill="{MARIGOLD}" stroke="{INK}" stroke-width="9"/>
  <circle cx="170" cy="166" r="16" fill="{ROSE}"/>
  <circle cx="342" cy="166" r="34" fill="{MARIGOLD}" stroke="{INK}" stroke-width="9"/>
  <circle cx="342" cy="166" r="16" fill="{ROSE}"/>
  <!-- Face -->
  <circle cx="256" cy="264" r="112" fill="{MARIGOLD}" stroke="{INK}" stroke-width="10"/>
  <!-- Muzzle -->
  <ellipse cx="256" cy="296" rx="54" ry="38" fill="{CREAM}"/>
  <!-- Eyes -->
  <circle cx="214" cy="242" r="13" fill="{INK}"/>
  <circle cx="210" cy="238" r="4" fill="{CREAM}"/>
  <circle cx="298" cy="242" r="13" fill="{INK}"/>
  <circle cx="294" cy="238" r="4" fill="{CREAM}"/>
  <!-- Nose & smile -->
  <polygon points="236,274 276,274 256,298" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="7" stroke-linejoin="round"/>
  <path d="M 256 298 L 256 312 M 234 310 C 242 324 252 322 256 312 C 260 322 270 324 278 310" fill="none" stroke="{INK}" stroke-width="7" stroke-linecap="round"/>
""")


def svg_moon() -> str:
    return wrap_svg(f"""
  <!-- Crescent moon -->
  <path d="M 314 96 C 204 82 108 164 108 270 C 108 366 190 434 288 424 C 336 420 378 394 402 356 C 344 374 282 354 248 308 C 210 256 218 176 274 128 C 286 116 300 106 314 96 Z" fill="{MARIGOLD}" stroke="{INK}" stroke-width="11" stroke-linejoin="round"/>
  <!-- Warm highlight -->
  <path d="M 262 124 C 194 140 144 202 146 274 C 148 338 194 388 258 398 C 214 372 186 322 186 266 C 186 206 216 154 262 124 Z" fill="{MARIGOLD_LIGHT}" opacity="0.75"/>
  <!-- Cute star companions -->
  <polygon points="354,154 364,178 390,180 370,196 376,222 354,208 332,222 338,196 318,180 344,178" fill="{MARIGOLD_LIGHT}" stroke="{INK}" stroke-width="7" stroke-linejoin="round"/>
  <circle cx="386" cy="264" r="10" fill="{MARIGOLD_LIGHT}" stroke="{INK}" stroke-width="5"/>
""")


def svg_nest() -> str:
    return wrap_svg(f"""
  <!-- Three robin-blue eggs peeking out -->
  <ellipse cx="192" cy="236" rx="44" ry="56" fill="{SKY_LIGHT}" stroke="{INK}" stroke-width="9"/>
  <ellipse cx="320" cy="238" rx="44" ry="56" fill="{SKY}" stroke="{INK}" stroke-width="9"/>
  <ellipse cx="256" cy="222" rx="46" ry="58" fill="{SKY_LIGHT}" stroke="{INK}" stroke-width="9"/>
  <!-- Nest bowl -->
  <path d="M 88 264 C 86 364 162 414 256 414 C 350 414 426 364 424 264 C 362 292 150 292 88 264 Z" fill="{BIRCH_DARK}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <!-- Woven twigs -->
  <path d="M 102 296 C 176 326 336 326 410 296" fill="none" stroke="{CINNAMON}" stroke-width="10" stroke-linecap="round"/>
  <path d="M 122 342 C 194 368 318 368 390 342" fill="none" stroke="{CINNAMON}" stroke-width="10" stroke-linecap="round"/>
  <path d="M 156 382 C 216 398 296 398 356 382" fill="none" stroke="{INK}" stroke-width="7" stroke-linecap="round" opacity="0.5"/>
  <path d="M 118 280 L 184 326 M 248 290 L 324 344 M 392 284 L 312 346" fill="none" stroke="{BIRCH}" stroke-width="8" stroke-linecap="round"/>
""")


def svg_octopus() -> str:
    return wrap_svg(f"""
  <!-- 6 curling tentacles -->
  <path d="M 178 292 C 118 308 86 350 112 390 C 128 412 162 404 162 376" fill="none" stroke="{CORAL}" stroke-width="34" stroke-linecap="round"/>
  <path d="M 178 292 C 118 308 86 350 112 390 C 128 412 162 404 162 376" fill="none" stroke="{INK}" stroke-width="9" stroke-linecap="round"/>
  <path d="M 218 308 C 190 360 176 418 212 430 C 236 436 248 410 238 386" fill="none" stroke="{CORAL}" stroke-width="34" stroke-linecap="round"/>
  <path d="M 218 308 C 190 360 176 418 212 430 C 236 436 248 410 238 386" fill="none" stroke="{INK}" stroke-width="9" stroke-linecap="round"/>
  <path d="M 294 308 C 322 360 336 418 300 430 C 276 436 264 410 274 386" fill="none" stroke="{CORAL}" stroke-width="34" stroke-linecap="round"/>
  <path d="M 294 308 C 322 360 336 418 300 430 C 276 436 264 410 274 386" fill="none" stroke="{INK}" stroke-width="9" stroke-linecap="round"/>
  <path d="M 334 292 C 394 308 426 350 400 390 C 384 412 350 404 350 376" fill="none" stroke="{CORAL}" stroke-width="34" stroke-linecap="round"/>
  <path d="M 334 292 C 394 308 426 350 400 390 C 384 412 350 404 350 376" fill="none" stroke="{INK}" stroke-width="9" stroke-linecap="round"/>
  <!-- Dome head -->
  <ellipse cx="256" cy="204" rx="120" ry="116" fill="{CORAL}" stroke="{INK}" stroke-width="10"/>
  <!-- Spots -->
  <circle cx="196" cy="146" r="14" fill="{TERRACOTTA_LIGHT}"/>
  <circle cx="318" cy="152" r="18" fill="{TERRACOTTA_LIGHT}"/>
  <!-- Eyes & smile -->
  <circle cx="212" cy="218" r="15" fill="{INK}"/>
  <circle cx="208" cy="213" r="5" fill="{CREAM}"/>
  <circle cx="300" cy="218" r="15" fill="{INK}"/>
  <circle cx="296" cy="213" r="5" fill="{CREAM}"/>
  <path d="M 228 256 C 244 274 268 274 284 256" fill="none" stroke="{INK}" stroke-width="8" stroke-linecap="round"/>
""")


def svg_pig() -> str:
    return wrap_svg(f"""
  <!-- Legs -->
  <rect x="164" y="346" width="32" height="72" rx="14" fill="{ROSE_DARK}" stroke="{INK}" stroke-width="9"/>
  <rect x="316" y="346" width="32" height="72" rx="14" fill="{ROSE_DARK}" stroke="{INK}" stroke-width="9"/>
  <!-- Curly tail -->
  <path d="M 386 266 C 424 256 432 288 408 294 C 394 298 392 280 406 276" fill="none" stroke="{ROSE_DARK}" stroke-width="11" stroke-linecap="round"/>
  <!-- Round body -->
  <ellipse cx="256" cy="272" rx="140" ry="116" fill="{ROSE}" stroke="{INK}" stroke-width="10"/>
  <!-- Ears -->
  <path d="M 148 184 L 122 114 L 194 142 Z" fill="{ROSE_DARK}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>
  <path d="M 364 184 L 390 114 L 318 142 Z" fill="{ROSE_DARK}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>
  <!-- Eyes -->
  <circle cx="204" cy="226" r="13" fill="{INK}"/>
  <circle cx="200" cy="222" r="4" fill="{CREAM}"/>
  <circle cx="308" cy="226" r="13" fill="{INK}"/>
  <circle cx="304" cy="222" r="4" fill="{CREAM}"/>
  <!-- Snout -->
  <ellipse cx="256" cy="276" rx="54" ry="38" fill="{ROSE_DARK}" stroke="{INK}" stroke-width="9"/>
  <ellipse cx="236" cy="276" rx="10" ry="15" fill="{INK}"/>
  <ellipse cx="276" cy="276" rx="10" ry="15" fill="{INK}"/>
  <!-- Smile -->
  <path d="M 226 330 C 244 344 268 344 286 330" fill="none" stroke="{INK}" stroke-width="7" stroke-linecap="round"/>
""")


def svg_queen() -> str:
    return wrap_svg(f"""
  <!-- Royal cape/shoulders -->
  <path d="M 122 430 C 128 348 184 316 256 316 C 328 316 384 348 390 430 Z" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <!-- Hair -->
  <circle cx="256" cy="238" r="106" fill="{CINNAMON}" stroke="{INK}" stroke-width="10"/>
  <!-- Face -->
  <circle cx="256" cy="248" r="82" fill="{PARCHMENT}" stroke="{INK}" stroke-width="9"/>
  <!-- Golden crown -->
  <polygon points="172,174 164,96 218,136 256,80 294,136 348,96 340,174" fill="{MARIGOLD}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>
  <!-- Crown jewels -->
  <circle cx="256" cy="144" r="12" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="5"/>
  <circle cx="206" cy="150" r="9" fill="{SKY}" stroke="{INK}" stroke-width="5"/>
  <circle cx="306" cy="150" r="9" fill="{SKY}" stroke="{INK}" stroke-width="5"/>
  <!-- Eyes, cheeks, warm smile -->
  <circle cx="226" cy="242" r="10" fill="{INK}"/>
  <circle cx="223" cy="239" r="3" fill="{CREAM}"/>
  <circle cx="286" cy="242" r="10" fill="{INK}"/>
  <circle cx="283" cy="239" r="3" fill="{CREAM}"/>
  <ellipse cx="204" cy="264" rx="14" ry="8" fill="{ROSE}" opacity="0.7"/>
  <ellipse cx="308" cy="264" rx="14" ry="8" fill="{ROSE}" opacity="0.7"/>
  <path d="M 232 280 C 246 296 266 296 280 280" fill="none" stroke="{INK}" stroke-width="7" stroke-linecap="round"/>
  <!-- Pearl necklace -->
  <circle cx="220" cy="340" r="9" fill="{CREAM}" stroke="{INK}" stroke-width="5"/>
  <circle cx="244" cy="348" r="9" fill="{CREAM}" stroke="{INK}" stroke-width="5"/>
  <circle cx="268" cy="348" r="9" fill="{CREAM}" stroke="{INK}" stroke-width="5"/>
  <circle cx="292" cy="340" r="9" fill="{CREAM}" stroke="{INK}" stroke-width="5"/>
""")


def svg_rocket() -> str:
    return wrap_svg(f"""
  <!-- Exhaust flame -->
  <path d="M 218 358 C 218 418 256 456 256 456 C 256 456 294 418 294 358 Z" fill="{MARIGOLD}" stroke="{INK}" stroke-width="8" stroke-linejoin="round"/>
  <path d="M 236 358 C 236 394 256 418 256 418 C 256 418 276 394 276 358 Z" fill="{TERRACOTTA_LIGHT}"/>
  <!-- Side fins -->
  <path d="M 178 274 L 116 364 L 182 356 Z" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>
  <path d="M 334 274 L 396 364 L 330 356 Z" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>
  <!-- Rocket hull -->
  <path d="M 256 64 C 318 118 340 206 334 356 L 178 356 C 172 206 194 118 256 64 Z" fill="{CREAM}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <!-- Nose cone -->
  <path d="M 256 64 C 288 94 308 130 318 164 L 194 164 C 204 130 224 94 256 64 Z" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>
  <!-- Porthole window -->
  <circle cx="256" cy="236" r="42" fill="{SKY}" stroke="{INK}" stroke-width="10"/>
  <circle cx="242" cy="222" r="12" fill="{CREAM}" opacity="0.75"/>
  <!-- Bottom stripe -->
  <rect x="182" y="324" width="148" height="32" fill="{MARIGOLD}" stroke="{INK}" stroke-width="8"/>
""")


def svg_sun() -> str:
    import math
    rays = []
    for i in range(12):
        angle = i * (2 * math.pi / 12)
        r1 = 134
        r2 = 198 if i % 2 == 0 else 174
        x1 = 256 + r1 * math.cos(angle)
        y1 = 256 + r1 * math.sin(angle)
        x2 = 256 + r2 * math.cos(angle)
        y2 = 256 + r2 * math.sin(angle)
        rays.append(
            f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" '
            f'stroke="{MARIGOLD}" stroke-width="26" stroke-linecap="round"/>'
            f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" '
            f'stroke="{INK}" stroke-width="8" stroke-linecap="round"/>'
        )
    return wrap_svg(f"""
  <!-- Rays -->
  {"".join(rays)}
  <!-- Sun disc -->
  <circle cx="256" cy="256" r="118" fill="{MARIGOLD}" stroke="{INK}" stroke-width="10"/>
  <circle cx="256" cy="256" r="96" fill="{MARIGOLD_LIGHT}" opacity="0.5"/>
  <!-- Smiling face -->
  <circle cx="218" cy="238" r="12" fill="{INK}"/>
  <circle cx="215" cy="235" r="4" fill="{CREAM}"/>
  <circle cx="294" cy="238" r="12" fill="{INK}"/>
  <circle cx="291" cy="235" r="4" fill="{CREAM}"/>
  <ellipse cx="192" cy="264" rx="16" ry="10" fill="{ROSE}" opacity="0.7"/>
  <ellipse cx="320" cy="264" rx="16" ry="10" fill="{ROSE}" opacity="0.7"/>
  <path d="M 224 282 C 242 304 270 304 288 282" fill="none" stroke="{INK}" stroke-width="8" stroke-linecap="round"/>
""")


def svg_turtle() -> str:
    return wrap_svg(f"""
  <!-- Legs -->
  <ellipse cx="176" cy="346" rx="30" ry="38" fill="{SAGE}" stroke="{INK}" stroke-width="9"/>
  <ellipse cx="312" cy="346" rx="30" ry="38" fill="{SAGE}" stroke="{INK}" stroke-width="9"/>
  <!-- Tail -->
  <polygon points="366,304 416,296 382,326" fill="{SAGE}" stroke="{INK}" stroke-width="8" stroke-linejoin="round"/>
  <!-- Head -->
  <circle cx="118" cy="260" r="52" fill="{SAGE}" stroke="{INK}" stroke-width="9"/>
  <circle cx="104" cy="248" r="9" fill="{INK}"/>
  <circle cx="101" cy="245" r="3" fill="{CREAM}"/>
  <path d="M 88 276 C 102 288 122 288 134 276" fill="none" stroke="{INK}" stroke-width="7" stroke-linecap="round"/>
  <!-- Shell -->
  <path d="M 142 322 C 142 204 202 152 272 152 C 342 152 386 212 386 322 Z" fill="{SAGE_DARK}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <!-- Shell pattern -->
  <polygon points="232,196 294,196 318,248 294,296 232,296 208,248" fill="{SAGE}" stroke="{INK}" stroke-width="7" stroke-linejoin="round"/>
  <!-- Shell rim -->
  <rect x="134" y="308" width="260" height="28" rx="14" fill="{BIRCH}" stroke="{INK}" stroke-width="9"/>
""")


def svg_umbrella() -> str:
    return wrap_svg(f"""
  <!-- Wooden handle -->
  <path d="M 256 124 L 256 386 C 256 424 202 424 202 388" fill="none" stroke="{CINNAMON}" stroke-width="18" stroke-linecap="round"/>
  <path d="M 256 124 L 256 386 C 256 424 202 424 202 388" fill="none" stroke="{INK}" stroke-width="6" stroke-linecap="round"/>
  <!-- Canopy dome -->
  <path d="M 80 264 C 86 154 162 112 256 112 C 350 112 426 154 432 264 C 396 244 362 246 336 264 C 304 244 274 246 256 264 C 238 246 208 244 176 264 C 150 246 116 244 80 264 Z" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <!-- Center stripe -->
  <path d="M 256 112 C 210 132 184 188 176 264 C 208 244 238 246 256 264 C 274 246 304 244 336 264 C 328 188 302 132 256 112 Z" fill="{MARIGOLD}" stroke="{INK}" stroke-width="8" stroke-linejoin="round"/>
  <!-- Tip -->
  <circle cx="256" cy="100" r="12" fill="{CINNAMON}" stroke="{INK}" stroke-width="7"/>
""")


def svg_van() -> str:
    return wrap_svg(f"""
  <!-- Van body -->
  <path d="M 88 336 L 88 228 C 88 176 128 156 196 156 L 316 156 C 366 156 398 188 414 238 L 426 276 C 430 296 426 336 400 336 Z" fill="{SKY}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <!-- Cream lower stripe -->
  <path d="M 92 266 L 422 266 L 424 332 L 92 332 Z" fill="{CREAM}" opacity="0.85"/>
  <line x1="92" y1="266" x2="420" y2="266" stroke="{INK}" stroke-width="7"/>
  <!-- Windows -->
  <rect x="116" y="182" width="76" height="62" rx="14" fill="{SKY_LIGHT}" stroke="{INK}" stroke-width="8"/>
  <rect x="210" y="182" width="76" height="62" rx="14" fill="{SKY_LIGHT}" stroke="{INK}" stroke-width="8"/>
  <path d="M 304 182 L 364 182 C 378 194 388 214 394 244 L 304 244 Z" fill="{SKY_LIGHT}" stroke="{INK}" stroke-width="8" stroke-linejoin="round"/>
  <!-- Headlight -->
  <circle cx="412" cy="296" r="14" fill="{MARIGOLD}" stroke="{INK}" stroke-width="6"/>
  <!-- Wheels -->
  <circle cx="164" cy="346" r="44" fill="{SLATE}" stroke="{INK}" stroke-width="9"/>
  <circle cx="164" cy="346" r="18" fill="{CREAM}" stroke="{INK}" stroke-width="6"/>
  <circle cx="348" cy="346" r="44" fill="{SLATE}" stroke="{INK}" stroke-width="9"/>
  <circle cx="348" cy="346" r="18" fill="{CREAM}" stroke="{INK}" stroke-width="6"/>
""")


def svg_wagon() -> str:
    return wrap_svg(f"""
  <!-- Pull handle -->
  <path d="M 374 282 L 434 156" fill="none" stroke="{INK}" stroke-width="12" stroke-linecap="round"/>
  <circle cx="442" cy="144" r="18" fill="{BIRCH}" stroke="{INK}" stroke-width="8"/>
  <!-- Wagon bed -->
  <rect x="108" y="218" width="268" height="106" rx="16" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="10"/>
  <!-- Wooden rail slats -->
  <rect x="118" y="184" width="248" height="24" rx="8" fill="{BIRCH}" stroke="{INK}" stroke-width="8"/>
  <line x1="156" y1="208" x2="156" y2="218" stroke="{INK}" stroke-width="8"/>
  <line x1="242" y1="208" x2="242" y2="218" stroke="{INK}" stroke-width="8"/>
  <line x1="328" y1="208" x2="328" y2="218" stroke="{INK}" stroke-width="8"/>
  <!-- Wheels -->
  <circle cx="164" cy="346" r="46" fill="{SLATE}" stroke="{INK}" stroke-width="9"/>
  <circle cx="164" cy="346" r="18" fill="{MARIGOLD}" stroke="{INK}" stroke-width="6"/>
  <circle cx="320" cy="346" r="46" fill="{SLATE}" stroke="{INK}" stroke-width="9"/>
  <circle cx="320" cy="346" r="18" fill="{MARIGOLD}" stroke="{INK}" stroke-width="6"/>
""")


def svg_fox() -> str:
    return wrap_svg(f"""
  <!-- Bushy tail -->
  <path d="M 322 332 C 404 330 436 272 410 226 C 386 188 338 228 318 286 Z" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <path d="M 410 226 C 392 214 374 224 366 244 C 384 252 400 250 416 244 Z" fill="{CREAM}" stroke="{INK}" stroke-width="7"/>
  <!-- Sitting body -->
  <path d="M 184 258 C 166 322 174 398 206 416 L 308 416 C 334 392 338 322 316 258 Z" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <ellipse cx="252" cy="344" rx="44" ry="56" fill="{CREAM}"/>
  <!-- Pointed ears -->
  <polygon points="168,186 154,90 226,144" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>
  <polygon points="336,186 350,90 278,144" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>
  <!-- Head -->
  <path d="M 150 200 C 154 148 202 126 252 126 C 302 126 350 148 354 200 C 350 248 296 276 252 280 C 208 276 154 248 150 200 Z" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <!-- Cream cheeks -->
  <path d="M 154 210 C 178 214 218 232 252 276 C 206 274 162 248 154 210 Z" fill="{CREAM}"/>
  <path d="M 350 210 C 326 214 286 232 252 276 C 298 274 342 248 350 210 Z" fill="{CREAM}"/>
  <!-- Eyes & nose -->
  <circle cx="212" cy="198" r="11" fill="{INK}"/>
  <circle cx="209" cy="195" r="3" fill="{CREAM}"/>
  <circle cx="292" cy="198" r="11" fill="{INK}"/>
  <circle cx="289" cy="195" r="3" fill="{CREAM}"/>
  <circle cx="252" cy="252" r="13" fill="{INK}"/>
""")


def svg_yoyo() -> str:
    return wrap_svg(f"""
  <!-- Looped string -->
  <path d="M 278 190 C 326 112 406 106 410 162 C 414 202 362 224 334 186 C 318 164 332 132 362 126" fill="none" stroke="{INK}" stroke-width="9" stroke-linecap="round"/>
  <!-- Back disc -->
  <circle cx="236" cy="292" r="126" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="10"/>
  <!-- Front wooden disc -->
  <circle cx="214" cy="284" r="126" fill="{MARIGOLD}" stroke="{INK}" stroke-width="10"/>
  <circle cx="214" cy="284" r="88" fill="{TERRACOTTA_LIGHT}" stroke="{INK}" stroke-width="8"/>
  <circle cx="214" cy="284" r="46" fill="{CREAM}" stroke="{INK}" stroke-width="8"/>
  <!-- Star center -->
  <circle cx="214" cy="284" r="18" fill="{SKY}" stroke="{INK}" stroke-width="6"/>
""")


def svg_zebra() -> str:
    return wrap_svg(f"""
  <!-- Legs -->
  <rect x="178" y="328" width="26" height="92" rx="10" fill="{CREAM}" stroke="{INK}" stroke-width="9"/>
  <rect x="220" y="334" width="26" height="86" rx="10" fill="{CREAM}" stroke="{INK}" stroke-width="9"/>
  <rect x="304" y="328" width="26" height="92" rx="10" fill="{CREAM}" stroke="{INK}" stroke-width="9"/>
  <rect x="344" y="334" width="26" height="86" rx="10" fill="{CREAM}" stroke="{INK}" stroke-width="9"/>
  <!-- Mane -->
  <path d="M 164 134 L 214 146 L 236 218 L 194 226 Z" fill="{INK}"/>
  <!-- Body -->
  <rect x="166" y="218" width="224" height="130" rx="58" fill="{CREAM}" stroke="{INK}" stroke-width="10"/>
  <!-- Zebra stripes on body -->
  <path d="M 220 222 L 232 290 M 262 222 L 274 304 M 304 222 L 316 296 M 344 228 L 352 288" stroke="{INK}" stroke-width="16" stroke-linecap="round"/>
  <!-- Neck & head -->
  <ellipse cx="152" cy="186" rx="64" ry="48" fill="{CREAM}" stroke="{INK}" stroke-width="10"/>
  <!-- Ears -->
  <ellipse cx="176" cy="126" rx="14" ry="26" fill="{CREAM}" stroke="{INK}" stroke-width="8"/>
  <!-- Muzzle & eye -->
  <ellipse cx="104" cy="202" rx="22" ry="28" fill="{SLATE}" stroke="{INK}" stroke-width="8"/>
  <circle cx="152" cy="174" r="9" fill="{INK}"/>
  <circle cx="149" cy="171" r="3" fill="{CREAM}"/>
  <!-- Tail -->
  <path d="M 388 264 C 418 280 420 314 406 334" fill="none" stroke="{INK}" stroke-width="9" stroke-linecap="round"/>
""")


def svg_wooden_block() -> str:
    return wrap_svg(f"""
  <!-- Top face -->
  <polygon points="256,88 408,164 256,240 104,164" fill="{MARIGOLD_LIGHT}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <!-- Left face -->
  <polygon points="104,164 256,240 256,416 104,340" fill="{BIRCH}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <!-- Right face -->
  <polygon points="408,164 256,240 256,416 408,340" fill="{BIRCH_DARK}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <!-- Painted playful toddler shapes (no letters/numbers) -->
  <circle cx="180" cy="292" r="36" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="7"/>
  <polygon points="332,248 370,322 294,322" fill="{SKY}" stroke="{INK}" stroke-width="7" stroke-linejoin="round"/>
  <ellipse cx="256" cy="164" rx="46" ry="24" fill="{SAGE}" stroke="{INK}" stroke-width="7"/>
""")


def svg_fx_star() -> str:
    return wrap_svg(f"""
  <!-- Outer golden storybook star -->
  <polygon points="256,54 312,172 442,190 348,280 370,410 256,348 142,410 164,280 70,190 200,172" fill="{MARIGOLD}" stroke="{INK}" stroke-width="12" stroke-linejoin="round"/>
  <!-- Inner warm glow -->
  <polygon points="256,110 294,188 380,200 318,260 332,344 256,304 180,344 194,260 132,200 218,188" fill="{MARIGOLD_LIGHT}" opacity="0.8"/>
""")


def svg_drop_zone_dump_truck_bed() -> str:
    return wrap_svg(f"""
  <!-- Open interior back wall (dark warm recess so toys sit visibly inside) -->
  <polygon points="84,180 428,180 398,344 114,344" fill="#9E6F24" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <!-- Front open-top bed wall -->
  <path d="M 68 206 L 444 206 L 414 374 C 410 390 396 398 380 398 L 132 398 C 116 398 102 390 98 374 Z" fill="{MARIGOLD}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <!-- Heavy top lip -->
  <rect x="54" y="188" width="404" height="32" rx="14" fill="{MARIGOLD_LIGHT}" stroke="{INK}" stroke-width="9"/>
  <!-- Side ribs -->
  <line x1="168" y1="224" x2="178" y2="392" stroke="{INK}" stroke-width="8" stroke-linecap="round"/>
  <line x1="256" y1="224" x2="256" y2="392" stroke="{INK}" stroke-width="8" stroke-linecap="round"/>
  <line x1="344" y1="224" x2="334" y2="392" stroke="{INK}" stroke-width="8" stroke-linecap="round"/>
  <!-- Wheel arches / wheels -->
  <circle cx="152" cy="404" r="40" fill="{SLATE}" stroke="{INK}" stroke-width="9"/>
  <circle cx="152" cy="404" r="16" fill="{CREAM}" stroke="{INK}" stroke-width="6"/>
  <circle cx="360" cy="404" r="40" fill="{SLATE}" stroke="{INK}" stroke-width="9"/>
  <circle cx="360" cy="404" r="16" fill="{CREAM}" stroke="{INK}" stroke-width="6"/>
""")


def svg_drop_zone_toy_crate() -> str:
    return wrap_svg(f"""
  <!-- Dark warm interior opening -->
  <polygon points="88,162 424,162 406,240 106,240" fill="#8C6239" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <!-- Front crate frame -->
  <rect x="74" y="210" width="364" height="206" rx="16" fill="{BIRCH}" stroke="{INK}" stroke-width="10"/>
  <!-- Horizontal wooden slats -->
  <rect x="92" y="232" width="328" height="44" rx="8" fill="{MARIGOLD_LIGHT}" stroke="{INK}" stroke-width="7"/>
  <rect x="92" y="290" width="328" height="44" rx="8" fill="{BIRCH}" stroke="{INK}" stroke-width="7"/>
  <rect x="92" y="348" width="328" height="44" rx="8" fill="{BIRCH_DARK}" stroke="{INK}" stroke-width="7"/>
  <!-- Corner posts & dowels -->
  <rect x="74" y="210" width="34" height="206" rx="10" fill="{BIRCH_DARK}" stroke="{INK}" stroke-width="8"/>
  <rect x="404" y="210" width="34" height="206" rx="10" fill="{BIRCH_DARK}" stroke="{INK}" stroke-width="8"/>
  <circle cx="91" cy="254" r="6" fill="{INK}"/>
  <circle cx="91" cy="370" r="6" fill="{INK}"/>
  <circle cx="421" cy="254" r="6" fill="{INK}"/>
  <circle cx="421" cy="370" r="6" fill="{INK}"/>
""")


def svg_drop_zone_woven_basket() -> str:
    return wrap_svg(f"""
  <!-- Side braided handles -->
  <path d="M 96 232 C 54 232 54 294 98 294" fill="none" stroke="{CINNAMON}" stroke-width="18" stroke-linecap="round"/>
  <path d="M 96 232 C 54 232 54 294 98 294" fill="none" stroke="{INK}" stroke-width="6" stroke-linecap="round"/>
  <path d="M 416 232 C 458 232 458 294 414 294" fill="none" stroke="{CINNAMON}" stroke-width="18" stroke-linecap="round"/>
  <path d="M 416 232 C 458 232 458 294 414 294" fill="none" stroke="{INK}" stroke-width="6" stroke-linecap="round"/>
  <!-- Open oval interior -->
  <ellipse cx="256" cy="212" rx="176" ry="52" fill="#8C5B32" stroke="{INK}" stroke-width="10"/>
  <!-- Woven basket body -->
  <path d="M 80 212 C 86 352 146 416 256 416 C 366 416 426 352 432 212 C 374 252 138 252 80 212 Z" fill="{BIRCH}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <!-- Horizontal weave bands -->
  <path d="M 94 278 C 166 308 346 308 418 278" fill="none" stroke="{CINNAMON}" stroke-width="9"/>
  <path d="M 114 338 C 180 364 332 364 398 338" fill="none" stroke="{CINNAMON}" stroke-width="9"/>
  <!-- Vertical weave ribs -->
  <path d="M 156 244 L 166 392 M 214 250 L 218 408 M 298 250 L 294 408 M 356 244 L 346 392" fill="none" stroke="{BIRCH_DARK}" stroke-width="8" stroke-linecap="round"/>
  <!-- Braided rim -->
  <path d="M 76 212 C 142 254 370 254 436 212" fill="none" stroke="{MARIGOLD_LIGHT}" stroke-width="22" stroke-linecap="round"/>
  <path d="M 76 212 C 142 254 370 254 436 212" fill="none" stroke="{INK}" stroke-width="8" stroke-linecap="round"/>
""")


def svg_home_count_play() -> str:
    return wrap_svg(f"""
  <!-- 3 Playbox props hopping cheerfully into an open-top woven basket -->
  <!-- Hop motion arcs -->
  <path d="M 134 190 C 168 136 220 150 236 216" fill="none" stroke="{TERRACOTTA}" stroke-width="7" stroke-dasharray="12,12" stroke-linecap="round"/>
  <path d="M 256 122 C 256 156 256 184 256 214" fill="none" stroke="{MARIGOLD}" stroke-width="7" stroke-dasharray="12,12" stroke-linecap="round"/>
  <path d="M 380 186 C 344 136 294 152 278 216" fill="none" stroke="{SKY}" stroke-width="7" stroke-dasharray="12,12" stroke-linecap="round"/>

  <!-- Prop 1: Red Apple (left) -->
  <circle cx="122" cy="186" r="42" fill="{TERRACOTTA}" stroke="{INK}" stroke-width="8"/>
  <path d="M 122 144 L 130 124" stroke="#6E472B" stroke-width="8" stroke-linecap="round"/>
  <ellipse cx="144" cy="136" rx="16" ry="9" fill="{SAGE}" stroke="{INK}" stroke-width="5"/>

  <!-- Prop 2: Traffic Cone (center-top) -->
  <polygon points="256,64 294,154 218,154" fill="#EB7B35" stroke="{INK}" stroke-width="8" stroke-linejoin="round"/>
  <polygon points="240,104 272,104 280,124 232,124" fill="{CREAM}" stroke="{INK}" stroke-width="5"/>
  <rect x="206" y="148" width="100" height="16" rx="6" fill="#EB7B35" stroke="{INK}" stroke-width="7"/>

  <!-- Prop 3: Wooden Block (right) -->
  <rect x="348" y="148" width="76" height="76" rx="14" fill="{MARIGOLD}" stroke="{INK}" stroke-width="8"/>
  <circle cx="386" cy="186" r="20" fill="{SKY}" stroke="{INK}" stroke-width="6"/>

  <!-- Open-top Woven Basket Drop Zone -->
  <ellipse cx="256" cy="272" rx="154" ry="42" fill="#8C5B32" stroke="{INK}" stroke-width="9"/>
  <path d="M 102 272 C 110 390 162 444 256 444 C 350 444 402 390 410 272 C 356 308 156 308 102 272 Z" fill="{BIRCH}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
  <path d="M 118 332 C 182 358 330 358 394 332" fill="none" stroke="{CINNAMON}" stroke-width="8"/>
  <path d="M 136 384 C 194 406 318 406 376 384" fill="none" stroke="{CINNAMON}" stroke-width="8"/>
  <path d="M 98 272 C 156 310 356 310 414 272" fill="none" stroke="{MARIGOLD_LIGHT}" stroke-width="18" stroke-linecap="round"/>
  <path d="M 98 272 C 156 310 356 310 414 272" fill="none" stroke="{INK}" stroke-width="7" stroke-linecap="round"/>
""")


SPRITE_GENERATORS: dict[str, object] = {
    "assets/images/activities/anchors/anchor_a_apple.png": svg_apple,
    "assets/images/activities/anchors/anchor_d_duck.png": svg_duck,
    "assets/images/activities/anchors/anchor_e_egg.png": svg_egg,
    "assets/images/activities/anchors/anchor_g_goat.png": svg_goat,
    "assets/images/activities/anchors/anchor_h_hat.png": svg_hat,
    "assets/images/activities/anchors/anchor_i_igloo.png": svg_igloo,
    "assets/images/activities/anchors/anchor_j_jet.png": svg_jet,
    "assets/images/activities/anchors/anchor_k_kite.png": svg_kite,
    "assets/images/activities/anchors/anchor_l_lion.png": svg_lion,
    "assets/images/activities/anchors/anchor_m_moon.png": svg_moon,
    "assets/images/activities/anchors/anchor_n_nest.png": svg_nest,
    "assets/images/activities/anchors/anchor_o_octopus.png": svg_octopus,
    "assets/images/activities/anchors/anchor_p_pig.png": svg_pig,
    "assets/images/activities/anchors/anchor_q_queen.png": svg_queen,
    "assets/images/activities/anchors/anchor_r_rocket.png": svg_rocket,
    "assets/images/activities/anchors/anchor_s_sun.png": svg_sun,
    "assets/images/activities/anchors/anchor_t_turtle.png": svg_turtle,
    "assets/images/activities/anchors/anchor_u_umbrella.png": svg_umbrella,
    "assets/images/activities/anchors/anchor_v_van.png": svg_van,
    "assets/images/activities/anchors/anchor_w_wagon.png": svg_wagon,
    "assets/images/activities/anchors/anchor_x_fox.png": svg_fox,
    "assets/images/activities/anchors/anchor_y_yoyo.png": svg_yoyo,
    "assets/images/activities/anchors/anchor_z_zebra.png": svg_zebra,
    "assets/images/activities/count_play/prop_wooden_block.png": svg_wooden_block,
    "assets/images/activities/count_play/fx_star.png": svg_fx_star,
    "assets/images/activities/count_play/drop_zone_dump_truck_bed.png": svg_drop_zone_dump_truck_bed,
    "assets/images/activities/count_play/drop_zone_toy_crate.png": svg_drop_zone_toy_crate,
    "assets/images/activities/count_play/drop_zone_woven_basket.png": svg_drop_zone_woven_basket,
    "assets/images/home_count_play.png": svg_home_count_play,
}


def render_svg_to_png32(magick: str, svg_xml: str, dst: Path) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".svg", mode="w", encoding="utf-8", delete=True) as tf:
        tf.write(svg_xml)
        tf.flush()
        cmd = [
            magick,
            "-background",
            "none",
            "-density",
            "144",
            tf.name,
            "-trim",
            "+repage",
            "-bordercolor",
            "none",
            "-border",
            "16x16",
            "-resize",
            "512x512>",
            "-strip",
            f"PNG32:{dst}",
        ]
        subprocess.run(cmd, check=True)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--overwrite",
        action="store_true",
        help="Regenerate even if destination PNG already exists.",
    )
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parent.parent
    magick = find_magick()

    generated = 0
    for rel_path, fn in SPRITE_GENERATORS.items():
        dst = repo_root / rel_path
        if dst.exists() and not args.overwrite:
            print(f"Skipping existing {rel_path}")
            continue
        svg_xml = fn()  # type: ignore[operator]
        render_svg_to_png32(magick, svg_xml, dst)
        generated += 1
        print(f"Rendered {rel_path}")

    print(f"Done! Rendered {generated} PNG32 sprites.")


if __name__ == "__main__":
    main()
