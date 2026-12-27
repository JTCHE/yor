// Windows' own prompt for the password of who is signed in (desktop/shell/Shell+SpaceLock.swift).
#pragma once
#include <stddef.h>
#include <stdint.h>

enum { CRA_UNLOCK_OPENED = 0, CRA_UNLOCK_REFUSED = 1, CRA_UNLOCK_CANNOT_ASK = 2 };

// Asks, three times at most, and returns once answered: not on the interface's thread. `title` and `message` are UTF-16.
// Opened at once for an account without a password.
int cra_unlock_ask(const uint16_t *title, const uint16_t *message);
