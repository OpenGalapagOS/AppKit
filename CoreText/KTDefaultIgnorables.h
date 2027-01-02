// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <stdbool.h>

// What CTRunGetGlyphs() gives for a character that has no glyph at all
#define KT_DELETED_GLYPH 0xFFFF

/* The characters that are not seen and take no room: those with the Unicode property Default_Ignorable_Code_Point
 * below U+10000, and the annotation controls after them. */
static inline bool KTIsDefaultIgnorableCharacter(unsigned short character)
{
    switch (character) {
    case 0x00AD:
    case 0x034F:
    case 0x061C:
    case 0x115F ... 0x1160:
    case 0x17B4 ... 0x17B5:
    case 0x180B ... 0x180F:
    case 0x200B ... 0x200F:
    case 0x202A ... 0x202E:
    case 0x2060 ... 0x206F:
    case 0x3164:
    case 0xFE00 ... 0xFE0F:
    case 0xFEFF:
    case 0xFFA0:
    case 0xFFF0 ... 0xFFFB:
        return true;
    default:
        return false;
    }
}

/* Those of them that say how the letters beside them join. They leave a blank glyph without an advance in a run. */
static inline bool KTIsZeroWidthBlankCharacter(unsigned short character)
{
    return character == 0x034F || character == 0x200C || character == 0x200D;
}

/* All the others, which leave none */
static inline bool KTIsDeletedCharacter(unsigned short character)
{
    return KTIsDefaultIgnorableCharacter(character) && !KTIsZeroWidthBlankCharacter(character);
}
