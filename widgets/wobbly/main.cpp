// SPDX-License-Identifier: GPL-2.0-or-later
#include "wobbly.h"

namespace KWin
{
KWIN_EFFECT_FACTORY_SUPPORTED_ENABLED(KorouiWobblyEffect, "metadata.json", return KorouiWobblyEffect::supported();, return false;)
}

#include "main.moc"
